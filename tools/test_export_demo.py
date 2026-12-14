#!/usr/bin/env python3
"""Unit tests for the Linux target of tools/export_demo.py (#101)."""
from __future__ import annotations

from contextlib import redirect_stderr, redirect_stdout
import configparser
import io
import os
from pathlib import Path
import stat
import struct
import sys
import tempfile
import unittest
from unittest import mock
import zipfile

from tools import export_demo

ELF_HEADER = b"\x7fELF\x02\x01\x01" + b"\x00" * 57


def _make_linux_templates(tpl_dir: Path, version: str = "4.7.2.stable") -> None:
    tpl_dir.mkdir(parents=True, exist_ok=True)
    (tpl_dir / "version.txt").write_text(f"{version}\n", encoding="utf-8")
    for files in export_demo.TARGETS["linux"].templates.values():
        for name in files:
            (tpl_dir / name).write_bytes(ELF_HEADER)


class BlenderImportTests(unittest.TestCase):
    def test_export_keeps_blender_optional_for_source_only_assets(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "game" / "model.blend"
            source.parent.mkdir()
            source.touch()
            project = root / "project.godot"
            project.write_text("[filesystem]\nimport/blender/enabled = false\n", encoding="utf-8")
            self.assertEqual(export_demo.check_blender_project_requirement(root), [])

            project.write_text("[filesystem]\nimport/blender/enabled=true\n", encoding="utf-8")
            self.assertEqual(
                export_demo.check_blender_project_requirement(root),
                [source.relative_to(root)],
            )


class LinuxTargetValidationTests(unittest.TestCase):
    def test_linux_target_contract(self) -> None:
        spec = export_demo.TARGETS["linux"]
        self.assertEqual(spec.preset_name, "Linux")
        self.assertEqual(spec.templates["release"], ("linux_release.x86_64",))
        self.assertEqual(spec.templates["debug"], ("linux_debug.x86_64",))
        self.assertEqual(spec.binary_magic, b"\x7fELF")
        self.assertFalse(spec.console_wrapper)

    def test_unknown_platform_rejected(self) -> None:
        with self.assertRaisesRegex(export_demo.ExportConfigError, "Unsupported export platform"):
            export_demo.get_target("macos")

    def test_repo_linux_preset_matches_windows_resource_policy(self) -> None:
        cfg = export_demo.ROOT / "export_presets.cfg"
        linux = export_demo.validate_export_preset(cfg, repo_root=export_demo.ROOT, target="linux")
        windows = export_demo.validate_export_preset(cfg, repo_root=export_demo.ROOT, target="windows")
        self.assertEqual(linux["platform"], "Linux")
        self.assertEqual(linux["architecture"], "x86_64")
        self.assertEqual(linux["export_path"], "build/linux/VibeLiving.x86_64")
        self.assertEqual(linux["exclude_filter"], windows["exclude_filter"])
        self.assertEqual(linux["include_filter"], windows["include_filter"])
        self.assertIn("game/presentation/_stubs/*", linux["exclude_filter"])

        parser = configparser.ConfigParser(interpolation=None)
        parser.read(cfg, encoding="utf-8")
        for key in ("export_filter", "script_export_mode", "encrypt_pck"):
            self.assertEqual(
                parser.get(linux["section"], key), parser.get(windows["section"], key), key
            )

    def test_linux_preset_rejects_wrong_platform(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            cfg = root / "export_presets.cfg"
            cfg.write_text(
                '[preset.0]\nname="Linux"\nplatform="Windows Desktop"\n'
                'export_path="build/linux/VibeLiving.x86_64"\n'
                '[preset.0.options]\nbinary_format/architecture="x86_64"\n',
                encoding="utf-8",
            )
            with self.assertRaisesRegex(export_demo.ExportConfigError, "expected 'Linux'"):
                export_demo.validate_export_preset(cfg, repo_root=root, target="linux")

    def test_linux_output_path_requires_x86_64_suffix(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.assertEqual(
                export_demo.validate_output_path(
                    Path("build/linux/VibeLiving.x86_64"), repo_root=root, target="linux"
                ),
                (root / "build/linux/VibeLiving.x86_64").resolve(),
            )
            for bad in ("build/linux/VibeLiving.exe", "build/linux/VibeLiving", "game/VibeLiving.x86_64"):
                with self.subTest(path=bad), self.assertRaises(export_demo.ExportConfigError):
                    export_demo.validate_output_path(Path(bad), repo_root=root, target="linux")

    def test_linux_templates_lookup(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tpl = Path(tmp) / "godot" / "export_templates" / "4.7.2.stable"
            env = {"XDG_DATA_HOME": tmp}
            with self.assertRaisesRegex(export_demo.ExportConfigError, "linux_release.x86_64"):
                export_demo.verify_export_templates(mode="release", env=env, platform="linux", target="linux")
            _make_linux_templates(tpl)
            found, files = export_demo.verify_export_templates(
                mode="debug", env=env, platform="linux", target="linux"
            )
            self.assertEqual(found, tpl.resolve())
            self.assertEqual([f.name for f in files], ["linux_debug.x86_64"])

    def test_linux_output_paths_have_no_console_wrapper(self) -> None:
        out = Path("/x/VibeLiving.x86_64")
        self.assertEqual(
            export_demo.export_output_paths(out, target="linux"),
            (out, Path("/x/VibeLiving.pck")),
        )


@unittest.skipIf(sys.platform == "win32", "POSIX permissions and shell script fake Godot")
class LinuxArtifactTests(unittest.TestCase):
    def _write_outputs(self, out_dir: Path, header: bytes = ELF_HEADER) -> tuple[Path, Path]:
        out_dir.mkdir(parents=True, exist_ok=True)
        binary = out_dir / "VibeLiving.x86_64"
        pck = out_dir / "VibeLiving.pck"
        binary.write_bytes(header)
        binary.chmod(0o644)
        pck.write_bytes(b"GDPC" + b"\x00" * 32)
        return binary, pck

    def test_verify_sets_executable_bit_and_zip_preserves_it(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            binary, pck = self._write_outputs(root / "build" / "linux")
            artifacts = export_demo.verify_exported_artifacts(binary, target="linux")
            self.assertEqual(artifacts, [binary, pck])
            mode = binary.stat().st_mode
            self.assertTrue(mode & stat.S_IXUSR and mode & stat.S_IXGRP and mode & stat.S_IXOTH)
            self.assertFalse(pck.stat().st_mode & stat.S_IXUSR)

            zip_out = export_demo.package_zip_archive(
                artifacts, Path("build/linux/VibeLiving-linux-x86_64.zip"), repo_root=root
            )
            with zipfile.ZipFile(zip_out) as zf:
                info = zf.getinfo("VibeLiving.x86_64")
                self.assertTrue((info.external_attr >> 16) & stat.S_IXUSR)

    def test_verify_rejects_non_elf_binary(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            binary, _ = self._write_outputs(Path(tmp), header=b"MZ\x90\x00" + b"\x00" * 32)
            with self.assertRaisesRegex(export_demo.ExportConfigError, "valid ELF header"):
                export_demo.verify_exported_artifacts(binary, target="linux")

    def _run(self, argv: list[str]) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with mock.patch.dict(os.environ, {}, clear=False), redirect_stderr(err), redirect_stdout(out):
            os.environ.pop("GODOT_TEMPLATES_DIR", None)
            code = export_demo.run_export(argv)
        return code, out.getvalue(), err.getvalue()

    def test_run_export_linux_with_fake_godot(self) -> None:
        with tempfile.TemporaryDirectory() as tmp_str:
            tmp = Path(tmp_str)
            tpl = tmp / "data" / "godot" / "export_templates" / "4.7.2.stable"
            _make_linux_templates(tpl)
            out = tmp / "out" / "VibeLiving.x86_64"
            args_log = tmp / "args.txt"
            # Fake Godot: answers --version, otherwise records its argv and writes
            # a non-executable ELF binary + GDPC pack at the requested path ($6).
            godot = tmp / "godot"
            godot.write_text(
                "#!/bin/sh\nset -eu\n"  # -u: never write stray files into cwd on bad argv
                'if [ "$1" = "--version" ]; then echo "4.7.2.stable.official.ed1daf0bf"; exit 0; fi\n'
                f'printf "%s\\n" "$@" > "{args_log}"\n'
                'printf "\\177ELF\\002\\001\\001" > "$6"\n'
                'chmod 644 "$6"\n'
                'printf "GDPC" > "${6%.x86_64}.pck"\n',
                encoding="utf-8",
            )
            godot.chmod(0o755)
            code, stdout, err = self._run(
                ["--platform", "linux", "--godot", str(godot), "--templates-dir", str(tpl),
                 "--output", str(out), "--package-zip", str(tmp / "out" / "demo.zip")]
            )
            self.assertEqual(code, 0, err)
            self.assertIn("OK: Linux x86_64 export completed.", stdout)
            self.assertEqual(
                args_log.read_text(encoding="utf-8").split("\n")[3:6],
                ["--export-release", "Linux", str(out)],
            )
            self.assertTrue(out.stat().st_mode & stat.S_IXUSR)
            with zipfile.ZipFile(tmp / "out" / "demo.zip") as zf:
                self.assertEqual(sorted(zf.namelist()), ["VibeLiving.pck", "VibeLiving.x86_64"])

    def test_run_export_linux_missing_templates(self) -> None:
        with tempfile.TemporaryDirectory() as tmp_str:
            tmp = Path(tmp_str)
            tpl = tmp / "data" / "godot" / "export_templates" / "4.7.2.stable"
            tpl.mkdir(parents=True)
            godot = tmp / "godot"
            godot.write_text('#!/bin/sh\necho "4.7.2.stable.official.ed1daf0bf"\n', encoding="utf-8")
            godot.chmod(0o755)
            code, _, err = self._run(
                ["--platform", "linux", "--godot", str(godot), "--templates-dir", str(tpl), "--check-only"]
            )
            self.assertEqual(code, 1)
            self.assertIn("Linux x86_64 export templates (linux_release.x86_64)", err)

    def test_platform_flag_is_required(self) -> None:
        with redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as ctx:
            export_demo.run_export(["--check-preset"])
        self.assertEqual(ctx.exception.code, 2)

    def test_check_preset_linux(self) -> None:
        code, stdout, _ = self._run(["--platform", "linux", "--check-preset"])
        self.assertEqual(code, 0)
        self.assertIn("'Linux' (Linux, x86_64)", stdout)


def _write_fake_pck(path: Path, entries: list[str], fmt_ver: int = 4) -> None:
    """Build a minimal valid Godot 4 (v2 or v4) binary PCK directory table."""
    dir_buf = bytearray(struct.pack("<I", len(entries)))
    for entry in entries:
        encoded = entry.encode("utf-8")
        padded_len = (len(encoded) + 3) & ~3
        dir_buf += struct.pack("<I", padded_len)
        dir_buf += encoded.ljust(padded_len, b"\x00")
        dir_buf += struct.pack("<QQ16sI", 0, 0, b"\x00" * 16, 0)

    if fmt_ver >= 3:
        dir_base = 112
        header = struct.pack("<4sIIIIIQQ", b"GDPC", fmt_ver, 4, 7, 2, 0x2, dir_base, dir_base)
        header = header.ljust(dir_base, b"\x00")
    else:
        header = struct.pack("<4sIIIIIQ", b"GDPC", 2, 4, 7, 2, 0, 96) + b"\x00" * 64
    path.write_bytes(header + bytes(dir_buf))


class PckAuditTests(unittest.TestCase):
    def test_repo_presets_exclude_playgrounds_but_ship_the_playtest_main(self) -> None:
        cfg = export_demo.ROOT / "export_presets.cfg"
        for target in ("linux", "windows"):
            info = export_demo.validate_export_preset(cfg, repo_root=export_demo.ROOT, target=target)
            for pattern in ("*_playground.tscn", "*_playground.gd", "game/presentation/_stubs/*"):
                self.assertIn(pattern, info["exclude_filter"], f"{target} missing {pattern}")

    def test_list_and_verify_pck_entries_v4_and_v2(self) -> None:
        clean_entries = [
            "game/app/main.tscn.remap",
            "game/content/balance/tools/tool_tier_1_optical_studio.tres.remap",
            ".godot/exported/133200997/export-abc-hud.scn",
        ]
        with tempfile.TemporaryDirectory() as tmp:
            for fmt_ver in (2, 4):
                pck = Path(tmp) / f"clean_v{fmt_ver}.pck"
                _write_fake_pck(pck, clean_entries, fmt_ver=fmt_ver)
                self.assertEqual(export_demo.verify_pck_excludes(pck), clean_entries)

    def test_verify_pck_excludes_rejects_playgrounds_and_tests(self) -> None:
        bad_entries = [
            "game/app/main.tscn.remap",
            "game/presentation/hud/hud_playground.tscn.remap",
            ".godot/exported/133200997/export-abc-shop_playground.scn",
            "game/presentation/theme/theme_gallery.tscn.remap",
            "tests/integration/test_freelancer_run.gd",
        ]
        with tempfile.TemporaryDirectory() as tmp:
            pck = Path(tmp) / "dirty.pck"
            _write_fake_pck(pck, bad_entries, fmt_ver=4)
            with self.assertRaisesRegex(export_demo.ExportConfigError, "4 forbidden dev-only entries"):
                export_demo.verify_pck_excludes(pck)

    def test_verify_pck_excludes_rejects_blender_authoring_files(self) -> None:
        for authoring in ("game/world/furnishings/stores/cash_register.blend", "game/world/props/chair.blend1"):
            self.assertEqual(export_demo.find_forbidden_pck_entries([authoring]), [authoring])
        with tempfile.TemporaryDirectory() as tmp:
            pck = Path(tmp) / "blend.pck"
            _write_fake_pck(pck, ["game/world/furnishings/stores/cash_register.blend"], fmt_ver=4)
            with self.assertRaisesRegex(export_demo.ExportConfigError, "cash_register.blend"):
                export_demo.verify_pck_excludes(pck)

    @unittest.skipIf(sys.platform == "win32", "POSIX executable bit check")
    def test_verify_exported_artifacts_runs_pck_audit(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            binary = Path(tmp) / "VibeLiving.x86_64"
            pck = Path(tmp) / "VibeLiving.pck"
            binary.write_bytes(ELF_HEADER)
            _write_fake_pck(pck, ["game/presentation/menus/menus_playground.tscn.remap"], fmt_ver=4)
            with self.assertRaisesRegex(export_demo.ExportConfigError, "menus_playground"):
                export_demo.verify_exported_artifacts(binary, target="linux")


if __name__ == "__main__":
    unittest.main()
