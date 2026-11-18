#!/usr/bin/env python3
"""Reproducible Windows Desktop export runner for VibeLiving (Godot 4.7.2-stable).

Validates the Godot 4.7.2-stable binary, export_presets.cfg ("Windows Desktop"
x86_64), safe output paths outside tracked source directories, and matching
4.7.2.stable Windows export templates before running a headless export.
"""
from __future__ import annotations

import argparse
import configparser
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from typing import Iterable, Mapping, Sequence
import zipfile

ROOT = Path(__file__).resolve().parents[1]
EXPECTED_GODOT_VERSION_PREFIX = "4.7.2.stable"
EXPECTED_TEMPLATE_VERSION = "4.7.2.stable"
DEFAULT_PRESET_NAME = "Windows Desktop"
DEFAULT_OUTPUT_REL = Path("build/windows/VibeLiving.exe")
DEFAULT_PACKAGE_ZIP_REL = Path("build/windows/VibeLiving-windows-x86_64.zip")
OFFICIAL_TEMPLATES_URL = (
    "https://github.com/godotengine/godot-builds/releases/download/"
    "4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz"
)
SAFE_REPO_OUTPUT_DIRS = ("build", "dist", "exports")
REQUIRED_TEMPLATES = {
    "release": ("windows_release_x86_64.exe", "windows_release_x86_64_console.exe"),
    "debug": ("windows_debug_x86_64.exe", "windows_debug_x86_64_console.exe"),
}


class ExportConfigError(RuntimeError):
    """Raised when prerequisites, paths, presets, or templates are invalid."""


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


def validate_output_path(output_path: Path, repo_root: Path = ROOT) -> Path:
    """Validate that the output .exe path cannot overwrite tracked repository files."""
    resolved_root = repo_root.resolve()
    candidate = output_path.expanduser()
    if not candidate.is_absolute():
        candidate = (resolved_root / candidate).resolve()
    else:
        candidate = candidate.resolve()

    if candidate.suffix.lower() != ".exe":
        raise ExportConfigError(
            f"Output path '{output_path}' must end with '.exe' (for example: {DEFAULT_OUTPUT_REL})."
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
    preset_name: str = DEFAULT_PRESET_NAME,
    repo_root: Path = ROOT,
) -> dict[str, str]:
    """Parse export_presets.cfg and verify preset platform, architecture, path, and secret hygiene."""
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
    if platform_val != "Windows Desktop":
        raise ExportConfigError(
            f"Preset '{preset_name}' has platform='{platform_val}', expected 'Windows Desktop'."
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
    validate_output_path(Path(export_path_val), repo_root=repo_root)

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
    required: Mapping[str, Sequence[str]] = REQUIRED_TEMPLATES,
    target_label: str = "Windows x86_64",
) -> tuple[Path, list[Path]]:
    """Validate matching 4.7.2.stable export templates in the directory Godot will search with ``env``."""
    if mode not in required:
        raise ExportConfigError(f"Unsupported export mode '{mode}'. Expected 'release' or 'debug'.")

    required_files = required[mode]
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
        f"Missing Godot {EXPECTED_TEMPLATE_VERSION} {target_label} export templates ({needed_summary}).\n"
        f"Godot will search: {template_dir}\n"
        f"Install them from the official release archive without modifying tracked repository files:\n"
        f"  {OFFICIAL_TEMPLATES_URL}\n"
        f"See tools/README.md for exact local and task-local cache commands."
    )


def export_output_paths(exe_path: Path) -> tuple[Path, Path, Path]:
    """Return the (.exe, .pck, .console.exe) paths Godot writes for a Windows export."""
    return (
        exe_path,
        exe_path.with_suffix(".pck"),
        exe_path.with_name(f"{exe_path.stem}.console.exe"),
    )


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
    """Return any tracked .blend files under game/ that would require Blender during import."""
    game_dir = repo_root / "game"
    if not game_dir.is_dir():
        return []
    return sorted(p.relative_to(repo_root) for p in game_dir.rglob("*.blend"))


def verify_exported_artifacts(exe_path: Path) -> list[Path]:
    """Verify the generated Windows PE32+ executable, .pck archive, and console wrapper."""
    _, pck_path, console_path = export_output_paths(exe_path)
    artifacts = [exe_path, pck_path]
    if console_path.is_file():
        artifacts.append(console_path)

    for artifact in (exe_path, pck_path):
        if not artifact.is_file() or artifact.stat().st_size == 0:
            raise ExportConfigError(f"Expected export output file was not created or is empty: {artifact}")

    with exe_path.open("rb") as f:
        mz_header = f.read(2)
    if mz_header != b"MZ":
        raise ExportConfigError(f"Exported binary '{exe_path}' does not have a valid Windows PE 'MZ' header.")

    with pck_path.open("rb") as f:
        pck_magic = f.read(4)
    if pck_magic != b"GDPC":
        raise ExportConfigError(f"Exported pack '{pck_path}' does not have a valid Godot 'GDPC' magic header.")

    return artifacts


def package_zip_archive(artifacts: Iterable[Path], zip_path: Path, repo_root: Path = ROOT) -> Path:
    """Bundle the exported Windows artifacts into a flat ZIP archive outside source control."""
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


def run_export(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Validate prerequisites and build the VibeLiving Windows Desktop (x86_64) demo export."
    )
    parser.add_argument(
        "--godot",
        help="Path to the Godot 4.7.2-stable executable (or set GODOT_PATH).",
    )
    parser.add_argument(
        "--preset",
        default=DEFAULT_PRESET_NAME,
        help=f"Export preset name in export_presets.cfg (default: '{DEFAULT_PRESET_NAME}').",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=DEFAULT_OUTPUT_REL,
        help=f"Output .exe path outside tracked files (default: '{DEFAULT_OUTPUT_REL}').",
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
        const=str(DEFAULT_PACKAGE_ZIP_REL),
        help=(
            "Optionally bundle the exported .exe/.pck into a .zip archive "
            f"(default path when flag is given without value: '{DEFAULT_PACKAGE_ZIP_REL}')."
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

    env = dict(os.environ)

    try:
        preset_info = validate_export_preset(
            ROOT / "export_presets.cfg",
            preset_name=args.preset,
            repo_root=ROOT,
        )
        output_exe = validate_output_path(args.output, repo_root=ROOT)
    except ExportConfigError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    if args.check_preset:
        print(
            f"OK: Export preset '{preset_info['name']}' "
            f"({preset_info['platform']}, {preset_info['architecture']}) "
            f"and output path '{output_exe}' validated."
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
                f"Tracked .blend assets found ({joined}), but 'blender' is not on PATH. "
                "Godot 4.7+ requires Blender >= 3.0 to import .blend files."
            )

        template_dir, _ = verify_export_templates(mode=args.mode, env=run_env)
    except (ExportConfigError, subprocess.CalledProcessError, OSError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    print(f"Godot binary:     {godot_bin} ({godot_version})")
    print(f"Export preset:    {preset_info['name']} ({preset_info['platform']}, {preset_info['architecture']})")
    print(f"Templates dir:    {template_dir}")
    print(f"Target output:    {output_exe}")

    if args.check_only:
        print("OK: Windows export prerequisites and templates verified (--check-only).")
        return 0

    try:
        output_exe.parent.mkdir(parents=True, exist_ok=True)
        for stale in remove_stale_outputs(export_output_paths(output_exe)):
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
        args.preset,
        str(output_exe),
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
        artifacts = verify_exported_artifacts(output_exe)
        for item in artifacts:
            print(f"Built artifact:   {item} ({item.stat().st_size} bytes)")
        if args.package_zip:
            zip_out = package_zip_archive(artifacts, Path(args.package_zip), repo_root=ROOT)
            print(f"Packaged archive: {zip_out} ({zip_out.stat().st_size} bytes)")
    except ExportConfigError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    print("OK: Windows Desktop export completed.")
    return 0


if __name__ == "__main__":
    sys.exit(run_export())
