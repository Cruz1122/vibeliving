#!/usr/bin/env python3
"""Unit tests for tools/export_windows.py validation and error-handling logic."""
from __future__ import annotations

import configparser
from contextlib import redirect_stderr, redirect_stdout
import io
import os
from pathlib import Path
import re
import sys
import tempfile
import unittest
from unittest import mock
import zipfile

from tools import export_windows


class ExportWindowsValidationTests(unittest.TestCase):
    def test_verify_godot_version_accepts_4_7_2_stable(self) -> None:
        self.assertEqual(
            export_windows.verify_godot_version("4.7.2.stable.official.ed1daf0bf\n"),
            "4.7.2.stable.official.ed1daf0bf",
        )

    def test_verify_godot_version_rejects_mismatched_version(self) -> None:
        with self.assertRaises(export_windows.ExportConfigError):
            export_windows.verify_godot_version("4.6.1.stable.official\n")

    def test_validate_output_path_allows_gitignored_repo_dirs(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            resolved = export_windows.validate_output_path(
                Path("build/windows/VibeLiving.exe"),
                repo_root=root,
            )
            self.assertEqual(resolved, (root / "build/windows/VibeLiving.exe").resolve())

    def test_validate_output_path_rejects_tracked_repo_locations_and_non_exe(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            with self.assertRaises(export_windows.ExportConfigError):
                export_windows.validate_output_path(Path("VibeLiving.exe"), repo_root=root)
            with self.assertRaises(export_windows.ExportConfigError):
                export_windows.validate_output_path(Path("game/app/VibeLiving.exe"), repo_root=root)
            with self.assertRaises(export_windows.ExportConfigError):
                export_windows.validate_output_path(Path("build/windows/VibeLiving.pck"), repo_root=root)

    def test_validate_export_preset_accepts_repo_preset(self) -> None:
        info = export_windows.validate_export_preset(
            export_windows.ROOT / "export_presets.cfg",
            preset_name="Windows Desktop",
            repo_root=export_windows.ROOT,
        )
        self.assertEqual(info["platform"], "Windows Desktop")
        self.assertEqual(info["architecture"], "x86_64")
        self.assertEqual(info["export_path"], "build/windows/VibeLiving.exe")

    def test_validate_export_preset_rejects_secrets_and_wrong_arch(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            cfg = root / "export_presets.cfg"
            cfg.write_text(
                '[preset.0]\nname="Windows Desktop"\nplatform="Windows Desktop"\n'
                'export_path="build/windows/VibeLiving.exe"\nscript_encryption_key="deadbeef"\n'
                '[preset.0.options]\nbinary_format/architecture="x86_64"\n',
                encoding="utf-8",
            )
            with self.assertRaisesRegex(export_windows.ExportConfigError, "script_encryption_key"):
                export_windows.validate_export_preset(cfg, repo_root=root)

            cfg.write_text(
                '[preset.0]\nname="Windows Desktop"\nplatform="Windows Desktop"\n'
                'export_path="build/windows/VibeLiving.exe"\n'
                '[preset.0.options]\nbinary_format/architecture="arm64"\n',
                encoding="utf-8",
            )
            with self.assertRaisesRegex(export_windows.ExportConfigError, "x86_64"):
                export_windows.validate_export_preset(cfg, repo_root=root)

    @staticmethod
    def _make_templates(tpl_dir: Path, version: str = "4.7.2.stable") -> None:
        tpl_dir.mkdir(parents=True, exist_ok=True)
        (tpl_dir / "version.txt").write_text(f"{version}\n", encoding="utf-8")
        for files in export_windows.REQUIRED_TEMPLATES.values():
            for name in files:
                (tpl_dir / name).write_bytes(b"MZ" + b"\x00" * 64)

    def test_godot_templates_dir_mirrors_godot_search_rules(self) -> None:
        tail = Path("godot/export_templates/4.7.2.stable")
        self.assertEqual(
            export_windows.godot_templates_dir({"HOME": "/home/u"}, platform="linux"),
            Path("/home/u/.local/share") / tail,
        )
        self.assertEqual(
            export_windows.godot_templates_dir(
                {"HOME": "/home/u", "XDG_DATA_HOME": "/data"}, platform="linux"
            ),
            Path("/data") / tail,
        )
        # Godot ignores a relative XDG_DATA_HOME and falls back to ~/.local/share.
        self.assertEqual(
            export_windows.godot_templates_dir(
                {"HOME": "/home/u", "XDG_DATA_HOME": "rel/data"}, platform="linux"
            ),
            Path("/home/u/.local/share") / tail,
        )
        self.assertEqual(
            export_windows.godot_templates_dir({"APPDATA": "C:/AppData"}, platform="win32"),
            Path("C:/AppData/Godot/export_templates/4.7.2.stable"),
        )
        self.assertEqual(
            export_windows.godot_templates_dir({"HOME": "/Users/u"}, platform="darwin"),
            Path("/Users/u/Library/Application Support/Godot/export_templates/4.7.2.stable"),
        )

    def test_verify_export_templates_only_checks_dir_godot_will_search(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp) / "home"
            xdg = Path(tmp) / "xdg"
            self._make_templates(home / ".local/share/godot/export_templates/4.7.2.stable")
            # Templates exist in ~/.local/share, but XDG_DATA_HOME points elsewhere:
            # Godot would not find them, so the check must fail too.
            with self.assertRaisesRegex(export_windows.ExportConfigError, re.escape(str(xdg))):
                export_windows.verify_export_templates(
                    mode="release",
                    env={"HOME": str(home), "XDG_DATA_HOME": str(xdg)},
                    platform="linux",
                )
            found_dir, files = export_windows.verify_export_templates(
                mode="release", env={"HOME": str(home)}, platform="linux"
            )
            self.assertEqual(found_dir, (home / ".local/share/godot/export_templates/4.7.2.stable").resolve())
            self.assertEqual(len(files), 2)

    def test_verify_export_templates_rejects_version_mismatch(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tpl_dir = Path(tmp) / "godot" / "export_templates" / "4.7.2.stable"
            self._make_templates(tpl_dir, version="4.6.0.stable")
            with self.assertRaisesRegex(export_windows.ExportConfigError, "version mismatch"):
                export_windows.verify_export_templates(
                    mode="release", env={"XDG_DATA_HOME": tmp}, platform="linux"
                )

    def test_templates_override_requires_xdg_layout(self) -> None:
        for bad in ("/x/4.7.2.stable", "/x/export_templates/4.7.2.stable", "/x/godot/export_templates/4.7.1.stable"):
            with self.subTest(path=bad), self.assertRaisesRegex(
                export_windows.ExportConfigError, "must end with 'godot/export_templates/4.7.2.stable'"
            ):
                export_windows.build_godot_environment({}, templates_override=bad, platform="linux")
        with self.assertRaisesRegex(export_windows.ExportConfigError, "only supported on Linux"):
            export_windows.build_godot_environment(
                {}, templates_override="/x/godot/export_templates/4.7.2.stable", platform="win32"
            )

    def test_build_godot_environment_derives_xdg_data_home(self) -> None:
        base = {"HOME": "/home/u", "XDG_DATA_HOME": "/old", "PATH": "/bin"}
        env = export_windows.build_godot_environment(
            base,
            templates_override="/tmp/cache/godot/export_templates/4.7.2.stable/",
            platform="linux",
        )
        self.assertEqual(env["XDG_DATA_HOME"], str(Path("/tmp/cache")))
        self.assertEqual(env["PATH"], "/bin")
        self.assertEqual(base["XDG_DATA_HOME"], "/old")  # input not mutated
        self.assertEqual(
            export_windows.godot_templates_dir(env, platform="linux"),
            Path("/tmp/cache/godot/export_templates/4.7.2.stable"),
        )
        self.assertEqual(export_windows.build_godot_environment(base, platform="linux"), base)

    def test_remove_stale_outputs(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            exe = Path(tmp) / "VibeLiving.exe"
            paths = export_windows.export_output_paths(exe)
            for p in paths[:2]:
                p.write_bytes(b"old")
            removed = export_windows.remove_stale_outputs(paths)
            self.assertEqual(removed, list(paths[:2]))
            self.assertFalse(any(p.exists() for p in paths))

            paths[1].mkdir()
            with self.assertRaisesRegex(export_windows.ExportConfigError, "is a directory"):
                export_windows.remove_stale_outputs(paths)


@unittest.skipIf(sys.platform == "win32", "fake Godot binary is a POSIX shell script")
class RunExportTests(unittest.TestCase):
    def _fake_godot(self, tmp: Path, body: str) -> Path:
        godot = tmp / "godot"
        godot.write_text("#!/bin/sh\n" + body, encoding="utf-8")
        godot.chmod(0o755)
        return godot

    def _run(self, argv: list[str]) -> tuple[int, str]:
        err = io.StringIO()
        with mock.patch.dict(os.environ, {}, clear=False), redirect_stderr(err), redirect_stdout(io.StringIO()):
            os.environ.pop("GODOT_TEMPLATES_DIR", None)
            code = export_windows.run_export(argv)
        return code, err.getvalue()

    def test_non_executable_godot_reports_error(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            godot = Path(tmp) / "godot"
            godot.write_text("not a binary", encoding="utf-8")
            godot.chmod(0o644)
            code, err = self._run(["--godot", str(godot), "--check-only"])
            self.assertEqual(code, 1)
            self.assertIn("ERROR: Cannot run Godot binary", err)

    def test_export_does_not_pass_on_stale_outputs(self) -> None:
        with tempfile.TemporaryDirectory() as tmp_str:
            tmp = Path(tmp_str)
            tpl = tmp / "data" / "godot" / "export_templates" / "4.7.2.stable"
            ExportWindowsValidationTests._make_templates(tpl)
            # Fake Godot: reports the right version, "exports" successfully but writes nothing.
            godot = self._fake_godot(tmp, 'echo "4.7.2.stable.official.ed1daf0bf"\nexit 0\n')
            out = tmp / "out" / "VibeLiving.exe"
            out.parent.mkdir()
            out.write_bytes(b"MZ stale")
            out.with_suffix(".pck").write_bytes(b"GDPC stale")
            code, err = self._run(
                ["--godot", str(godot), "--templates-dir", str(tpl), "--output", str(out)]
            )
            self.assertEqual(code, 1)
            self.assertIn("was not created or is empty", err)
            self.assertFalse(out.exists())

    def test_rejects_non_xdg_templates_dir(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            godot = self._fake_godot(Path(tmp), 'echo "4.7.2.stable.official.ed1daf0bf"\n')
            code, err = self._run(
                ["--godot", str(godot), "--templates-dir", f"{tmp}/4.7.2.stable", "--check-only"]
            )
            self.assertEqual(code, 1)
            self.assertIn("ERROR: Templates directory", err)


class ExportWindowsArtifactTests(unittest.TestCase):
    def test_verify_exported_artifacts_and_package_zip(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            out_dir = root / "build" / "windows"
            out_dir.mkdir(parents=True)
            exe = out_dir / "VibeLiving.exe"
            pck = out_dir / "VibeLiving.pck"
            console = out_dir / "VibeLiving.console.exe"
            exe.write_bytes(b"MZ\x90\x00" + b"\x00" * 32)
            pck.write_bytes(b"GDPC" + b"\x00" * 32)
            console.write_bytes(b"MZ\x90\x00" + b"\x00" * 16)

            artifacts = export_windows.verify_exported_artifacts(exe)
            self.assertEqual(artifacts, [exe, pck, console])

            zip_out = export_windows.package_zip_archive(
                artifacts,
                Path("build/windows/VibeLiving-windows-x86_64.zip"),
                repo_root=root,
            )
            self.assertTrue(zip_out.is_file())
            with zipfile.ZipFile(zip_out, "r") as zf:
                self.assertEqual(
                    sorted(zf.namelist()),
                    ["VibeLiving.console.exe", "VibeLiving.exe", "VibeLiving.pck"],
                )

    def test_release_packaging_drops_console_wrapper(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            out_dir = root / "build" / "windows"
            out_dir.mkdir(parents=True)
            exe = out_dir / "VibeLiving.exe"
            pck = out_dir / "VibeLiving.pck"
            console = out_dir / "VibeLiving.console.exe"
            exe.write_bytes(b"MZ\x90\x00" + b"\x00" * 32)
            pck.write_bytes(b"GDPC" + b"\x00" * 32)
            console.write_bytes(b"MZ\x90\x00" + b"\x00" * 16)

            artifacts = export_windows._impl.release_artifacts(export_windows.verify_exported_artifacts(exe))
            self.assertEqual(artifacts, [exe, pck])
            zip_out = export_windows.package_zip_archive(
                artifacts, Path("build/windows/VibeLiving-windows-x86_64.zip"), repo_root=root
            )
            with zipfile.ZipFile(zip_out, "r") as zf:
                self.assertEqual(sorted(zf.namelist()), ["VibeLiving.exe", "VibeLiving.pck"])


class WindowsPresetHardeningTests(unittest.TestCase):
    def _options(self) -> dict[str, str]:
        parser = configparser.ConfigParser(interpolation=None)
        parser.read_string((export_windows.ROOT / "export_presets.cfg").read_text(encoding="utf-8"))
        return {k: v.strip('"') for k, v in parser.items("preset.0.options")}

    def test_release_console_wrapper_is_debug_only(self) -> None:
        # Godot: 0 = none, 1 = debug only, 2 = debug and release.
        self.assertEqual(self._options()["debug/export_console_wrapper"], "1")

    def test_windows_metadata_is_filled(self) -> None:
        options = self._options()
        self.assertEqual(options["application/modify_resources"], "true")
        self.assertEqual(options["application/file_version"], "1.1.0")
        self.assertEqual(options["application/product_version"], "1.1.0")
        icon = options["application/icon"]
        self.assertTrue(icon.startswith("res://"))
        self.assertTrue((export_windows.ROOT / icon.removeprefix("res://")).is_file())


if __name__ == "__main__":
    unittest.main()
