#!/usr/bin/env python3
"""Deterministic regression tests for tools/validate_godot.py."""
from __future__ import annotations

import os
from pathlib import Path
import stat
import sys
import tempfile
import textwrap
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import validate_godot  # noqa: E402


def _make_executable(path: Path, content: str) -> Path:
    path.write_text(textwrap.dedent(content).lstrip(), encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    return path


def _scaffold_temp_project(base: Path) -> Path:
    (base / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="TempTest"\n',
        encoding="utf-8",
    )
    (base / "game" / "mod" / "tests").mkdir(parents=True, exist_ok=True)
    (base / "game" / "mod" / "ok_scene.tscn").write_text(
        '[gd_scene format=3]\n\n[node name="Root" type="Node"]\n',
        encoding="utf-8",
    )
    (base / "game" / "mod" / "tests" / "test_ok.gd").write_text(
        "extends SceneTree\nfunc _initialize() -> void:\n\tprint(\"PASS\")\n\tquit(0)\n",
        encoding="utf-8",
    )
    return base


class ValidateGodotRegressionTests(unittest.TestCase):
    def test_warnings_pass_when_exit_code_is_zero(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys
                print("WARNING: BarStateStub: unknown bar id 'hunger'.")
                print("PASS test_ok")
                sys.exit(0)
                """,
            )
            passed, results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
            )
            self.assertTrue(passed)
            self.assertTrue(all(r.passed for r in results))

    def test_false_green_engine_and_script_errors_fail_even_with_exit_zero(self) -> None:
        cases = [
            (
                "pr84_string_format_error",
                'ERROR: String formatting error: unsupported format character.\nPASS test_hud',
            ),
            (
                "pr91_grab_focus_error",
                'ERROR: Condition "!is_inside_tree()" is true.\n   at: grab_focus (scene/gui/control.cpp:3001)\ntest_linkedout_app: all checks passed',
            ),
            (
                "script_error",
                "SCRIPT ERROR: Parse Error: Unexpected identifier.",
            ),
            (
                "user_error",
                "USER ERROR: Something went wrong in push_error.",
            ),
        ]
        for label, log_line in cases:
            with self.subTest(case=label), tempfile.TemporaryDirectory() as tmp:
                project = _scaffold_temp_project(Path(tmp))
                fake_godot = _make_executable(
                    Path(tmp) / "fake_godot.py",
                    f"""
                    #!/usr/bin/env python3
                    import sys
                    if "-s" in sys.argv:
                        print({log_line!r})
                    sys.exit(0)
                    """,
                )
                passed, results = validate_godot.validate_project(
                    godot_bin=str(fake_godot),
                    project_root=project,
                )
                self.assertFalse(passed, f"Expected false-green failure for {label}")
                test_results = [r for r in results if r.kind == "test"]
                self.assertEqual(len(test_results), 1)
                self.assertFalse(test_results[0].passed)
                self.assertIn("runtime/script error", test_results[0].reason)

    def test_timeout_fails_deterministically(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys, time
                if "--quit-after" in sys.argv:
                    time.sleep(2.0)
                sys.exit(0)
                """,
            )
            passed, results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
                scene_timeout=0.15,
            )
            self.assertFalse(passed)
            scene_results = [r for r in results if r.kind == "scene"]
            self.assertEqual(len(scene_results), 1)
            self.assertFalse(scene_results[0].passed)
            self.assertIn("TIMEOUT", scene_results[0].reason)

    def test_scene_exclusion_requires_reason_and_never_omits_tests(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            wip_scene = project / "game" / "mod" / "wip_scene.tscn"
            wip_scene.write_text(
                '[gd_scene format=3]\n\n[node name="Root" type="Node"]\nmetadata/headless_skip = "WIP #46 under construction"\n',
                encoding="utf-8",
            )
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys
                if any("wip_scene.tscn" in arg for arg in sys.argv):
                    print("ERROR: wip_scene should not have been launched")
                    sys.exit(1)
                sys.exit(0)
                """,
            )
            passed, results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
            )
            self.assertTrue(passed)
            skipped = [r for r in results if r.kind == "scene" and r.skipped]
            self.assertEqual(len(skipped), 1)
            self.assertEqual(skipped[0].target, "res://game/mod/wip_scene.tscn")
            self.assertEqual(skipped[0].reason, "WIP #46 under construction")

            # Empty exclusion reason must fail validation
            wip_scene.write_text(
                '[gd_scene format=3]\n\n[node name="Root" type="Node"]\nmetadata/headless_skip = "   "\n',
                encoding="utf-8",
            )
            passed_empty, results_empty = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
            )
            self.assertFalse(passed_empty)
            failed_scenes = [r for r in results_empty if r.kind == "scene" and not r.passed]
            self.assertEqual(len(failed_scenes), 1)
            self.assertIn("non-empty reason", failed_scenes[0].reason)

    def test_real_godot_catches_false_green_string_format_error(self) -> None:
        try:
            godot_bin = validate_godot.resolve_godot_binary()
        except FileNotFoundError:
            self.skipTest("Godot binary not available in environment")

        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            bad_test = project / "game" / "mod" / "tests" / "test_false_green.gd"
            bad_test.write_text(
                textwrap.dedent(
                    """
                    extends SceneTree
                    func _initialize() -> void:
                    \tpush_warning("intentional warning allowed")
                    \tvar mid: float = 0.5
                    \tvar _bad: String = "100% (got %.2f)" % mid
                    \tprint("PASS test_false_green")
                    \tquit(0)
                    """
                ).lstrip(),
                encoding="utf-8",
            )
            passed, results = validate_godot.validate_project(
                godot_bin=godot_bin,
                project_root=project,
                quit_after_frames=5,
            )
            self.assertFalse(passed)
            by_target = {r.target: r for r in results}
            self.assertTrue(by_target["res://game/mod/ok_scene.tscn"].passed)
            self.assertTrue(by_target["res://game/mod/tests/test_ok.gd"].passed)
            self.assertFalse(by_target["res://game/mod/tests/test_false_green.gd"].passed)
            self.assertNotIn(
                "exit code",
                by_target["res://game/mod/tests/test_false_green.gd"].reason,
            )
            self.assertIn(
                "String formatting error",
                by_target["res://game/mod/tests/test_false_green.gd"].reason,
            )


if __name__ == "__main__":
    unittest.main()
