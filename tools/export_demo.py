#!/usr/bin/env python3
"""Reproducible desktop demo export runner for VibeLiving (Godot 4.7.2-stable).

Supports the Windows Desktop (#60) and Linux (#101) x86_64 presets. Validates the
Godot 4.7.2-stable binary, the platform preset in export_presets.cfg, safe output
paths outside tracked source directories, and matching 4.7.2.stable export
templates before running a headless export.

Usage: python3 tools/export_demo.py --platform {windows,linux} [options]
"""
from __future__ import annotations

import argparse
import configparser
from dataclasses import dataclass
import os
from pathlib import Path
import re
import shutil
import stat
import struct
import subprocess
import sys
from typing import Iterable, Mapping, Sequence
import zipfile

ROOT = Path(__file__).resolve().parents[1]
EXPECTED_GODOT_VERSION_PREFIX = "4.7.2.stable"
EXPECTED_TEMPLATE_VERSION = "4.7.2.stable"
OFFICIAL_TEMPLATES_URL = (
    "https://github.com/godotengine/godot-builds/releases/download/"
    "4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz"
)
SAFE_REPO_OUTPUT_DIRS = ("build", "dist", "exports")


@dataclass(frozen=True)
class ExportTarget:
    """Per-platform export contract: preset, templates, output naming, and binary checks."""

    key: str
    label: str
    preset_name: str
    preset_platform: str
    output_suffix: str
    default_output: Path
    default_package_zip: Path
    templates: Mapping[str, tuple[str, ...]]
    binary_magic: bytes
    binary_kind: str
    console_wrapper: bool
    set_executable_bit: bool


TARGETS: dict[str, ExportTarget] = {
    "windows": ExportTarget(
        key="windows",
        label="Windows x86_64",
        preset_name="Windows Desktop",
        preset_platform="Windows Desktop",
        output_suffix=".exe",
        default_output=Path("build/windows/VibeLiving.exe"),
        default_package_zip=Path("build/windows/VibeLiving-windows-x86_64.zip"),
        templates={
            "release": ("windows_release_x86_64.exe", "windows_release_x86_64_console.exe"),
            "debug": ("windows_debug_x86_64.exe", "windows_debug_x86_64_console.exe"),
        },
        binary_magic=b"MZ",
        binary_kind="Windows PE 'MZ'",
        console_wrapper=True,
        set_executable_bit=False,
    ),
    "linux": ExportTarget(
        key="linux",
        label="Linux x86_64",
        preset_name="Linux",
        preset_platform="Linux",
        output_suffix=".x86_64",
        default_output=Path("build/linux/VibeLiving.x86_64"),
        default_package_zip=Path("build/linux/VibeLiving-linux-x86_64.zip"),
        templates={
            "release": ("linux_release.x86_64",),
            "debug": ("linux_debug.x86_64",),
        },
        binary_magic=b"\x7fELF",
        binary_kind="ELF",
        console_wrapper=False,
        set_executable_bit=True,
    ),
}
DEFAULT_TARGET = "windows"


class ExportConfigError(RuntimeError):
    """Raised when prerequisites, paths, presets, or templates are invalid."""


def get_target(target: str | ExportTarget) -> ExportTarget:
    if isinstance(target, ExportTarget):
        return target
    try:
        return TARGETS[target]
    except KeyError:
        raise ExportConfigError(
            f"Unsupported export platform '{target}'. Expected one of: {', '.join(TARGETS)}."
        ) from None


def resolve_godot_binary(
    cli_godot: str | None = None,
    env: Mapping[str, str] | None = None,
) -> Path:
    """Locate the Godot executable from CLI flag, GODOT_PATH/GODOT_BIN, or PATH."""
    env_map = env if env is not None else {}
    candidates: list[str] = []
    if cli_godot:
        candidates.append(cli_godot)
    for var in ("GODOT_PATH", "GODOT_BIN"):
        val = env_map.get(var, "").strip()
        if val:
            candidates.append(val)
    for bin_name in ("godot", "godot4"):
        found = shutil.which(bin_name)
        if found:
            candidates.append(found)

    for candidate in candidates:
        path = Path(candidate).expanduser()
        if path.is_file():
            return path.resolve()

    raise ExportConfigError(
        "Godot 4.7.2 binary not found. Pass --godot /path/to/godot, "
        "set GODOT_PATH, or put 'godot' on PATH."
    )


def verify_godot_version(version_output: str) -> str:
    """Ensure the Godot version output matches 4.7.2.stable."""
    first_line = version_output.strip().splitlines()[0].strip() if version_output.strip() else ""
    if not first_line.startswith(EXPECTED_GODOT_VERSION_PREFIX):
        raise ExportConfigError(
            f"Unsupported Godot version '{first_line or 'unknown'}'. "
            f"Expected '{EXPECTED_GODOT_VERSION_PREFIX}.*' (Godot 4.7.2-stable)."
        )
    return first_line


def validate_output_path(
    output_path: Path,
    repo_root: Path = ROOT,
    target: str | ExportTarget = DEFAULT_TARGET,
) -> Path:
    """Validate that the output binary path cannot overwrite tracked repository files."""
    spec = get_target(target)
    resolved_root = repo_root.resolve()
    candidate = output_path.expanduser()
    if not candidate.is_absolute():
        candidate = (resolved_root / candidate).resolve()
    else:
        candidate = candidate.resolve()

    if candidate.suffix.lower() != spec.output_suffix:
        raise ExportConfigError(
            f"Output path '{output_path}' must end with '{spec.output_suffix}' "
            f"(for example: {spec.default_output})."
        )

    try:
        rel = candidate.relative_to(resolved_root)
    except ValueError:
        return candidate

    if len(rel.parts) < 2 or rel.parts[0] not in SAFE_REPO_OUTPUT_DIRS:
        allowed = ", ".join(f"{d}/" for d in SAFE_REPO_OUTPUT_DIRS)
        raise ExportConfigError(
            f"Refusing unsafe in-repository output path '{rel}'. "
            f"Inside the repository, outputs must be placed under gitignored directories ({allowed})."
        )
    return candidate


def validate_export_preset(
    presets_file: Path,
    preset_name: str | None = None,
    repo_root: Path = ROOT,
    target: str | ExportTarget = DEFAULT_TARGET,
) -> dict[str, str]:
    """Parse export_presets.cfg and verify preset platform, architecture, path, and secret hygiene."""
    spec = get_target(target)
    preset_name = preset_name or spec.preset_name
    if not presets_file.is_file():
        raise ExportConfigError(f"Missing export preset file: {presets_file}")

    raw_text = presets_file.read_text(encoding="utf-8")
    parser = configparser.ConfigParser(interpolation=None)
    parser.read_string(raw_text)

    matched_section: str | None = None
    for section in parser.sections():
        if re.fullmatch(r"preset\.\d+", section):
            name_val = parser.get(section, "name", fallback="").strip().strip('"')
            if name_val == preset_name:
                matched_section = section
                break

    if matched_section is None:
        raise ExportConfigError(
            f"Preset '{preset_name}' not found in {presets_file}."
        )

    options_section = f"{matched_section}.options"
    if not parser.has_section(options_section):
        raise ExportConfigError(
            f"Missing options section [{options_section}] for preset '{preset_name}' in {presets_file}."
        )

    platform_val = parser.get(matched_section, "platform", fallback="").strip().strip('"')
    if platform_val != spec.preset_platform:
        raise ExportConfigError(
            f"Preset '{preset_name}' has platform='{platform_val}', expected '{spec.preset_platform}'."
        )

    arch_val = parser.get(options_section, "binary_format/architecture", fallback="").strip().strip('"')
    if arch_val != "x86_64":
        raise ExportConfigError(
            f"Preset '{preset_name}' has binary_format/architecture='{arch_val}', expected 'x86_64'."
        )

    export_path_val = parser.get(matched_section, "export_path", fallback="").strip().strip('"')
    if not export_path_val:
        raise ExportConfigError(
            f"Preset '{preset_name}' in {presets_file} has an empty export_path."
        )
    validate_output_path(Path(export_path_val), repo_root=repo_root, target=spec)

    # Ensure no encryption keys or signing passwords/certificates are committed.
    secret_keys = (
        (matched_section, "script_encryption_key"),
        (options_section, "codesign/identity"),
        (options_section, "codesign/password"),
        (options_section, "codesign/certificate_file"),
        (options_section, "codesign/certificate_password"),
    )
    for sec, key in secret_keys:
        val = parser.get(sec, key, fallback="").strip().strip('"')
        if val:
            raise ExportConfigError(
                f"Refusing non-empty secret/credential key '{key}' in [{sec}] of {presets_file}."
            )

    return {
        "section": matched_section,
        "name": preset_name,
        "platform": platform_val,
        "architecture": arch_val,
        "export_path": export_path_val,
        "include_filter": parser.get(matched_section, "include_filter", fallback="").strip().strip('"'),
        "exclude_filter": parser.get(matched_section, "exclude_filter", fallback="").strip().strip('"'),
    }


def _is_linux_like(platform: str) -> bool:
    return platform.startswith(("linux", "freebsd", "openbsd", "netbsd"))


def godot_templates_dir(
    env: Mapping[str, str],
    platform: str = sys.platform,
    version: str = EXPECTED_TEMPLATE_VERSION,
) -> Path:
    """Return the single export templates directory Godot searches for ``env`` on ``platform``.

    Mirrors Godot's ``OS::get_data_path()`` + ``get_godot_dir_name()`` for a
    non-self-contained editor, so the check matches exactly what the spawned
    Godot process will look at (no extra fallbacks that Godot would ignore).
    """
    home = Path(env.get("HOME", "").strip() or Path.home())
    if _is_linux_like(platform):
        # Godot only honours XDG_DATA_HOME when it is an absolute path.
        xdg = env.get("XDG_DATA_HOME", "").strip()
        data_dir = Path(xdg) if xdg and Path(xdg).is_absolute() else home / ".local" / "share"
        godot_dir = data_dir / "godot"
    elif platform == "win32":
        appdata = env.get("APPDATA", "").strip()
        if not appdata:
            raise ExportConfigError("APPDATA is not set; cannot locate Godot export templates.")
        godot_dir = Path(appdata) / "Godot"
    elif platform == "darwin":
        godot_dir = home / "Library" / "Application Support" / "Godot"
    else:
        raise ExportConfigError(f"Unsupported host platform '{platform}' for locating Godot export templates.")
    return godot_dir / "export_templates" / version


def xdg_data_home_for_templates_override(
    templates_dir: str,
    platform: str = sys.platform,
    version: str = EXPECTED_TEMPLATE_VERSION,
) -> Path:
    """Validate a --templates-dir/GODOT_TEMPLATES_DIR override and return the XDG_DATA_HOME it implies.

    Godot has no CLI flag for the templates location; the only portable lever is
    XDG_DATA_HOME on Linux/BSD hosts. The override must therefore use the exact
    layout ``<XDG_DATA_HOME>/godot/export_templates/<version>``.
    """
    if not _is_linux_like(platform):
        raise ExportConfigError(
            "--templates-dir/GODOT_TEMPLATES_DIR is only supported on Linux/BSD hosts "
            "(Godot locates templates via XDG_DATA_HOME there). Install the templates in "
            "the standard per-user location for this OS instead."
        )
    path = Path(templates_dir).expanduser()
    if not path.is_absolute():
        path = Path.cwd() / path
    if path.parts[-3:] != ("godot", "export_templates", version):
        raise ExportConfigError(
            f"Templates directory '{templates_dir}' must end with 'godot/export_templates/{version}' "
            f"(Godot only finds templates at <XDG_DATA_HOME>/godot/export_templates/{version}). "
            f"Example: /tmp/vibeliving-godot-data/godot/export_templates/{version}"
        )
    return path.parents[2]


def build_godot_environment(
    base_env: Mapping[str, str],
    templates_override: str | None = None,
    platform: str = sys.platform,
) -> dict[str, str]:
    """Return the environment for the Godot process, applying a validated templates override."""
    env = dict(base_env)
    if templates_override:
        env["XDG_DATA_HOME"] = str(
            xdg_data_home_for_templates_override(templates_override, platform=platform)
        )
    return env


def verify_export_templates(
    mode: str = "release",
    env: Mapping[str, str] | None = None,
    platform: str = sys.platform,
    target: str | ExportTarget = DEFAULT_TARGET,
) -> tuple[Path, list[Path]]:
    """Validate matching 4.7.2.stable export templates in the directory Godot will search with ``env``."""
    spec = get_target(target)
    if mode not in spec.templates:
        raise ExportConfigError(f"Unsupported export mode '{mode}'. Expected 'release' or 'debug'.")

    required_files = spec.templates[mode]
    template_dir = godot_templates_dir(env if env is not None else {}, platform=platform)

    if template_dir.is_dir():
        version_file = template_dir / "version.txt"
        if version_file.is_file():
            ver_text = version_file.read_text(encoding="utf-8").strip()
            if ver_text != EXPECTED_TEMPLATE_VERSION:
                raise ExportConfigError(
                    f"Export template version mismatch in {version_file}: "
                    f"found '{ver_text}', expected '{EXPECTED_TEMPLATE_VERSION}'."
                )
        missing = [
            name for name in required_files
            if not (template_dir / name).is_file() or (template_dir / name).stat().st_size == 0
        ]
        if not missing:
            return template_dir.resolve(), [(template_dir / name).resolve() for name in required_files]

    needed_summary = ", ".join(required_files)
    raise ExportConfigError(
        f"Missing Godot {EXPECTED_TEMPLATE_VERSION} {spec.label} export templates ({needed_summary}).\n"
        f"Godot will search: {template_dir}\n"
        f"Install them from the official release archive without modifying tracked repository files:\n"
        f"  {OFFICIAL_TEMPLATES_URL}\n"
        f"See tools/README.md for exact local and task-local cache commands."
    )


def export_output_paths(binary_path: Path, target: str | ExportTarget = DEFAULT_TARGET) -> tuple[Path, ...]:
    """Return every path Godot writes for an export: binary, .pck, and the Windows console wrapper."""
    spec = get_target(target)
    paths: tuple[Path, ...] = (binary_path, binary_path.with_suffix(".pck"))
    if spec.console_wrapper:
        paths += (binary_path.with_name(f"{binary_path.stem}.console{spec.output_suffix}"),)
    return paths


def remove_stale_outputs(paths: Iterable[Path]) -> list[Path]:
    """Delete previous export outputs so artifact verification cannot pass on stale files."""
    removed: list[Path] = []
    for path in paths:
        if path.is_dir() and not path.is_symlink():
            raise ExportConfigError(f"Refusing to export: output path '{path}' is a directory.")
        if path.exists() or path.is_symlink():
            try:
                path.unlink()
            except OSError as exc:
                raise ExportConfigError(f"Cannot remove stale export output '{path}': {exc}") from exc
            removed.append(path)
    return removed


def check_blender_project_requirement(repo_root: Path = ROOT) -> list[Path]:
    """Return .blend files that the Godot project will attempt to import."""
    project = repo_root / "project.godot"
    if project.is_file():
        filesystem = False
        for line in project.read_text(encoding="utf-8").splitlines():
            setting = line.partition(";")[0].strip()
            if setting.startswith("["):
                filesystem = setting == "[filesystem]"
            if filesystem and re.fullmatch(r"import/blender/enabled\s*=\s*false", setting):
                return []
    game_dir = repo_root / "game"
    if not game_dir.is_dir():
        return []
    return sorted(p.relative_to(repo_root) for p in game_dir.rglob("*.blend"))


def ensure_executable(path: Path) -> None:
    """Add user/group/other execute bits (respecting read bits) so the binary runs after export."""
    mode = path.stat().st_mode
    exec_bits = stat.S_IXUSR
    if mode & stat.S_IRGRP:
        exec_bits |= stat.S_IXGRP
    if mode & stat.S_IROTH:
        exec_bits |= stat.S_IXOTH
    if mode & exec_bits != exec_bits:
        path.chmod(mode | exec_bits)


PCK_MAGIC = b"GDPC"
PCK_FLAG_DIR_ENCRYPTED = 1 << 0
FORBIDDEN_PCK_PREFIXES = ("tests/", "tools/", "docs/", "game/presentation/_stubs/")
FORBIDDEN_PCK_PATH_MARKERS = ("/tests/", "/_stubs/", "playground_backdrop")
FORBIDDEN_PCK_NAME_TOKENS = ("_playground", "theme_gallery", ".blend")


def list_pck_entries(pck_path: Path) -> list[str]:
    """Read file paths from a Godot 4 (PCK format v2/v3/v4) directory table."""
    file_size = pck_path.stat().st_size
    with pck_path.open("rb") as f:
        header = f.read(40)
        if len(header) < 32 or header[:4] != PCK_MAGIC:
            raise ExportConfigError(f"Exported pack '{pck_path}' does not have a valid Godot 'GDPC' header.")
        _, fmt_ver, _, _, _, flags, _ = struct.unpack_from("<4sIIIIIQ", header, 0)
        if flags & PCK_FLAG_DIR_ENCRYPTED:
            raise ExportConfigError(f"Exported pack '{pck_path}' has an encrypted directory and cannot be audited.")
        if fmt_ver >= 3:
            if len(header) < 40:
                raise ExportConfigError(f"Exported pack '{pck_path}' has a truncated PCK v{fmt_ver} header.")
            dir_base = struct.unpack_from("<Q", header, 32)[0]
        elif fmt_ver == 2:
            dir_base = 96
        else:
            raise ExportConfigError(f"Unsupported Godot PCK format version {fmt_ver} in '{pck_path}'.")

        if dir_base + 4 > file_size:
            raise ExportConfigError(f"Exported pack '{pck_path}' has an invalid directory offset ({dir_base}).")

        f.seek(dir_base)
        count_bytes = f.read(4)
        if len(count_bytes) < 4:
            raise ExportConfigError(f"Exported pack '{pck_path}' ended before file count.")
        file_count = struct.unpack("<I", count_bytes)[0]
        entries: list[str] = []
        for _ in range(file_count):
            plen_bytes = f.read(4)
            if len(plen_bytes) < 4:
                raise ExportConfigError(f"Exported pack '{pck_path}' ended mid-directory.")
            plen = struct.unpack("<I", plen_bytes)[0]
            raw_path = f.read(plen)
            if len(raw_path) < plen:
                raise ExportConfigError(f"Exported pack '{pck_path}' ended mid-entry path.")
            meta = f.read(36)
            if len(meta) < 36:
                raise ExportConfigError(f"Exported pack '{pck_path}' ended mid-entry metadata.")
            entries.append(raw_path.rstrip(b"\x00").decode("utf-8", errors="replace"))
        return entries


def find_forbidden_pck_entries(entries: Iterable[str]) -> list[str]:
    """Return packed paths that violate the release exclusion policy (playgrounds, tests, stubs)."""
    forbidden: list[str] = []
    for raw in entries:
        norm = raw.replace("\\", "/").lstrip("/")
        if norm.startswith("res://"):
            norm = norm[6:]
        lower = norm.lower()
        name = lower.rsplit("/", 1)[-1]
        if (
            lower.startswith(FORBIDDEN_PCK_PREFIXES)
            or any(marker in lower for marker in FORBIDDEN_PCK_PATH_MARKERS)
            or any(token in name for token in FORBIDDEN_PCK_NAME_TOKENS)
        ):
            forbidden.append(raw)
    return sorted(forbidden)


def verify_pck_excludes(pck_path: Path) -> list[str]:
    """Audit a Godot 4 .pck archive and reject forbidden dev-only scenes or assets."""
    entries = list_pck_entries(pck_path)
    forbidden = find_forbidden_pck_entries(entries)
    if forbidden:
        sample = ", ".join(forbidden[:10])
        suffix = f" (+{len(forbidden) - 10} more)" if len(forbidden) > 10 else ""
        raise ExportConfigError(
            f"Exported pack '{pck_path}' contains {len(forbidden)} forbidden dev-only entries: {sample}{suffix}"
        )
    return entries


def verify_exported_artifacts(
    binary_path: Path,
    target: str | ExportTarget = DEFAULT_TARGET,
) -> list[Path]:
    """Verify the generated executable header, .pck archive, and optional console wrapper."""
    spec = get_target(target)
    paths = export_output_paths(binary_path, target=spec)
    pck_path = paths[1]
    artifacts = [binary_path, pck_path]
    artifacts.extend(p for p in paths[2:] if p.is_file())

    for artifact in (binary_path, pck_path):
        if not artifact.is_file() or artifact.stat().st_size == 0:
            raise ExportConfigError(f"Expected export output file was not created or is empty: {artifact}")

    with binary_path.open("rb") as f:
        header = f.read(len(spec.binary_magic))
    if header != spec.binary_magic:
        raise ExportConfigError(
            f"Exported binary '{binary_path}' does not have a valid {spec.binary_kind} header."
        )

    with pck_path.open("rb") as f:
        pck_head = f.read(8)
    if pck_head[:4] != PCK_MAGIC:
        raise ExportConfigError(f"Exported pack '{pck_path}' does not have a valid Godot 'GDPC' magic header.")
    if len(pck_head) >= 8 and struct.unpack_from("<I", pck_head, 4)[0] >= 2:
        verify_pck_excludes(pck_path)

    if spec.set_executable_bit:
        try:
            ensure_executable(binary_path)
        except OSError as exc:
            raise ExportConfigError(f"Cannot set executable bit on '{binary_path}': {exc}") from exc

    return artifacts


def release_artifacts(artifacts: Iterable[Path]) -> list[Path]:
    """Drop the Windows console wrapper: release packages must not ship ``*.console.exe``."""
    return [item for item in artifacts if ".console." not in item.name]


def package_zip_archive(artifacts: Iterable[Path], zip_path: Path, repo_root: Path = ROOT) -> Path:
    """Bundle exported artifacts into a flat ZIP outside source control.

    ``ZipFile.write`` stores each file's Unix mode, so the Linux executable bit
    survives ``unzip`` on the receiving machine.
    """
    resolved_zip = zip_path.expanduser()
    if not resolved_zip.is_absolute():
        resolved_zip = (repo_root.resolve() / resolved_zip).resolve()
    else:
        resolved_zip = resolved_zip.resolve()

    try:
        rel = resolved_zip.relative_to(repo_root.resolve())
        if len(rel.parts) < 2 or rel.parts[0] not in SAFE_REPO_OUTPUT_DIRS:
            raise ExportConfigError(
                f"Refusing unsafe in-repository ZIP path '{rel}'. Use build/, dist/, or exports/."
            )
    except ValueError:
        pass

    resolved_zip.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(resolved_zip, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for item in artifacts:
            zf.write(item, arcname=item.name)
    return resolved_zip


def run_export(argv: Sequence[str] | None = None, default_platform: str | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Validate prerequisites and build a VibeLiving desktop (x86_64) demo export."
    )
    parser.add_argument(
        "--platform",
        choices=tuple(TARGETS),
        default=default_platform,
        required=default_platform is None,
        help="Target platform: windows (preset 'Windows Desktop') or linux (preset 'Linux').",
    )
    parser.add_argument(
        "--godot",
        help="Path to the Godot 4.7.2-stable executable (or set GODOT_PATH).",
    )
    parser.add_argument(
        "--preset",
        help="Export preset name in export_presets.cfg (default: the platform's preset).",
    )
    parser.add_argument(
        "--output",
        type=Path,
        help=(
            "Output binary path outside tracked files (default: "
            + ", ".join(f"{k}: '{t.default_output}'" for k, t in TARGETS.items())
            + ")."
        ),
    )
    parser.add_argument(
        "--mode",
        choices=("release", "debug"),
        default="release",
        help="Godot export mode: release (--export-release) or debug (--export-debug).",
    )
    parser.add_argument(
        "--templates-dir",
        help=(
            "Linux/BSD only: templates directory laid out as "
            "<XDG_DATA_HOME>/godot/export_templates/4.7.2.stable (or set GODOT_TEMPLATES_DIR). "
            "XDG_DATA_HOME is derived from it for the Godot process."
        ),
    )
    parser.add_argument(
        "--package-zip",
        nargs="?",
        const="",
        help=(
            "Optionally bundle the exported binary/.pck into a .zip archive "
            "(default path when the flag is given without value: build/<platform>/VibeLiving-<platform>-x86_64.zip)."
        ),
    )
    parser.add_argument(
        "--check-preset",
        action="store_true",
        help="Validate export_presets.cfg and safe output paths without requiring local export templates.",
    )
    parser.add_argument(
        "--check-only",
        action="store_true",
        help="Validate preset, Godot version, output path, and export templates without invoking the export.",
    )
    args = parser.parse_args(argv)

    spec = get_target(args.platform)
    preset_name = args.preset or spec.preset_name
    output_arg = args.output if args.output is not None else spec.default_output
    env = dict(os.environ)

    try:
        preset_info = validate_export_preset(
            ROOT / "export_presets.cfg",
            preset_name=preset_name,
            repo_root=ROOT,
            target=spec,
        )
        output_bin = validate_output_path(output_arg, repo_root=ROOT, target=spec)
    except ExportConfigError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    if args.check_preset:
        print(
            f"OK: Export preset '{preset_info['name']}' "
            f"({preset_info['platform']}, {preset_info['architecture']}) "
            f"and output path '{output_bin}' validated."
        )
        return 0

    try:
        godot_bin = resolve_godot_binary(cli_godot=args.godot, env=env)

        run_env = build_godot_environment(
            env,
            templates_override=args.templates_dir or env.get("GODOT_TEMPLATES_DIR", "").strip() or None,
        )

        try:
            ver_proc = subprocess.run(
                [str(godot_bin), "--version"],
                check=True,
                capture_output=True,
                text=True,
            )
        except OSError as exc:
            raise ExportConfigError(f"Cannot run Godot binary '{godot_bin}': {exc}") from exc
        godot_version = verify_godot_version(ver_proc.stdout)

        blend_files = check_blender_project_requirement(repo_root=ROOT)
        if blend_files and not shutil.which("blender"):
            joined = ", ".join(str(p) for p in blend_files)
            raise ExportConfigError(
                f"Importable .blend assets found ({joined}), but 'blender' is not on PATH. "
                "Godot 4.7+ requires Blender >= 3.0 to import .blend files."
            )

        template_dir, _ = verify_export_templates(mode=args.mode, env=run_env, target=spec)
    except (ExportConfigError, subprocess.CalledProcessError, OSError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    print(f"Godot binary:     {godot_bin} ({godot_version})")
    print(f"Export preset:    {preset_info['name']} ({preset_info['platform']}, {preset_info['architecture']})")
    print(f"Templates dir:    {template_dir}")
    print(f"Target output:    {output_bin}")

    if args.check_only:
        print(f"OK: {spec.label} export prerequisites and templates verified (--check-only).")
        return 0

    try:
        output_bin.parent.mkdir(parents=True, exist_ok=True)
        for stale in remove_stale_outputs(export_output_paths(output_bin, target=spec)):
            print(f"Removed stale:    {stale}")
    except (ExportConfigError, OSError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    export_flag = "--export-release" if args.mode == "release" else "--export-debug"
    cmd = [
        str(godot_bin),
        "--headless",
        "--path",
        str(ROOT),
        export_flag,
        preset_name,
        str(output_bin),
    ]
    print(f"Running: {' '.join(cmd)}")
    try:
        proc = subprocess.run(cmd, check=False, cwd=str(ROOT), env=run_env)
    except OSError as exc:
        print(f"ERROR: Cannot run Godot binary '{godot_bin}': {exc}", file=sys.stderr)
        return 1
    if proc.returncode != 0:
        print(f"ERROR: Godot export exited with code {proc.returncode}.", file=sys.stderr)
        return proc.returncode

    try:
        artifacts = verify_exported_artifacts(output_bin, target=spec)
        for item in artifacts:
            print(f"Built artifact:   {item} ({item.stat().st_size} bytes)")
        if args.package_zip is not None:
            zip_arg = Path(args.package_zip) if args.package_zip else spec.default_package_zip
            packaged = release_artifacts(artifacts) if args.mode == "release" else artifacts
            zip_out = package_zip_archive(packaged, zip_arg, repo_root=ROOT)
            print(f"Packaged archive: {zip_out} ({zip_out.stat().st_size} bytes)")
    except ExportConfigError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    print(f"OK: {spec.label} export completed.")
    return 0


if __name__ == "__main__":
    sys.exit(run_export())
