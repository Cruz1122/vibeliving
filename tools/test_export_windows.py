#!/usr/bin/env python3
"""Unit tests for tools/export_windows.py validation and error-handling logic."""
from __future__ import annotations

from pathlib import Path
import tempfile
import unittest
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

    def test_verify_export_templates_diagnostics_and_match(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            empty_dir = Path(tmp) / "empty"
            with self.assertRaisesRegex(
                export_windows.ExportConfigError,
                r"Missing Godot 4\.7\.2\.stable Windows x86_64 export templates",
            ):
                export_windows.verify_export_templates(
                    mode="release",
                    cli_templates_dir=str(empty_dir),
                    env={"XDG_DATA_HOME": str(empty_dir)},
                )

            tpl_dir = Path(tmp) / "godot" / "export_templates" / "4.7.2.stable"
            tpl_dir.mkdir(parents=True)
            (tpl_dir / "version.txt").write_text("4.7.2.stable\n", encoding="utf-8")
            for name in export_windows.REQUIRED_TEMPLATES["release"]:
                (tpl_dir / name).write_bytes(b"MZ" + b"\x00" * 64)

            found_dir, files = export_windows.verify_export_templates(
                mode="release",
                cli_templates_dir=str(tpl_dir),
                env={},
            )
            self.assertEqual(found_dir, tpl_dir.resolve())
            self.assertEqual(len(files), 2)

            (tpl_dir / "version.txt").write_text("4.6.0.stable\n", encoding="utf-8")
            with self.assertRaisesRegex(export_windows.ExportConfigError, "version mismatch"):
                export_windows.verify_export_templates(
                    mode="release",
                    cli_templates_dir=str(tpl_dir),
                    env={},
                )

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


if __name__ == "__main__":
    unittest.main()
