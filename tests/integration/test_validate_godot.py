#!/usr/bin/env python3
"""Deterministic regression tests for tools/validate_godot.py."""
from __future__ import annotations

import contextlib
import io
import os
from pathlib import Path
import re
import stat
import sys
import tempfile
import textwrap
import time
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

    def test_test_timeout_override_only_applies_to_the_named_script(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            (project / "game" / "mod" / "tests" / "test_unoverridden.gd").write_text(
                "extends SceneTree\n", encoding="utf-8"
            )
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys, time
                if "-s" in sys.argv:
                    time.sleep(0.12)
                sys.exit(0)
                """,
            )
            passed, results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
                test_timeout=0.03,
                test_timeout_overrides={"res://game/mod/tests/test_ok.gd": 0.5},
                skip_import=True,
                kinds=frozenset({"test"}),
            )

            self.assertFalse(passed)
            by_target = {result.target: result for result in results}
            self.assertTrue(by_target["res://game/mod/tests/test_ok.gd"].passed)
            self.assertIn("TIMEOUT", by_target["res://game/mod/tests/test_unoverridden.gd"].reason)

    def test_test_timeout_override_parser_rejects_invalid_and_duplicate_values(self) -> None:
        overrides, errors = validate_godot.parse_test_timeout_overrides(
            [
                "tests/integration/test_slow.gd=90",
                "res://tests/integration/test_slow.gd=120",
                "res://tests/integration/test_bad.gd=nan",
            ]
        )

        self.assertEqual(overrides, {"res://tests/integration/test_slow.gd": 90.0})
        self.assertEqual(len(errors), 2)
        self.assertTrue(any("repeated" in error for error in errors), errors)
        self.assertTrue(any("positive finite" in error for error in errors), errors)

    def test_cli_rejects_unknown_test_timeout_override_target(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys
                sys.exit(0)
                """,
            )
            args = [
                "--godot",
                str(fake_godot),
                "--project-root",
                str(project),
                "--test-timeout-override",
                "tests/integration/test_missing.gd=60",
            ]
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()) as err:
                code = validate_godot.main(args)

            self.assertEqual(code, 2)
            self.assertIn("does not match any test_*.gd", err.getvalue())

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

    def test_failed_line_with_exit_zero_fails(self) -> None:
        cases = ["FAILED test_bar: expected 3 got 2", "FAIL: hunger clamp", "  FAILED", "FAIL bar"]
        for log_line in cases:
            with self.subTest(line=log_line), tempfile.TemporaryDirectory() as tmp:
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
                self.assertFalse(passed)
                test_results = [r for r in results if r.kind == "test"]
                self.assertFalse(test_results[0].passed)
                self.assertIn(log_line.strip(), test_results[0].reason)

    def test_fail_like_words_do_not_false_positive(self) -> None:
        output = "\n".join(
            [
                "FAILSAFE engaged for bar decay",
                "failed lookups: 0",
                "Summary: 0 FAILED, 4 passed",
                "PASS test_ok",
            ]
        )
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                f"""
                #!/usr/bin/env python3
                import sys
                if "-s" in sys.argv:
                    print({output!r})
                sys.exit(0)
                """,
            )
            passed, results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
            )
            self.assertTrue(passed, [r.reason for r in results if not r.passed])

    def test_exclude_scene_with_unknown_path_is_an_error(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys
                sys.exit(0)
                """,
            )
            base_args = ["--godot", str(fake_godot), "--project-root", str(project)]
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()) as err:
                code = validate_godot.main(
                    base_args + ["--exclude-scene", "res://game/mod/typo_scene.tscn=WIP #46"]
                )
            self.assertEqual(code, 2)
            self.assertIn("res://game/mod/typo_scene.tscn", err.getvalue())

            with contextlib.redirect_stdout(io.StringIO()) as out:
                code_ok = validate_godot.main(
                    base_args + ["--exclude-scene", "res://game/mod/ok_scene.tscn=WIP #46"]
                )
            self.assertEqual(code_ok, 0)
            self.assertIn("SKIP [scene]  res://game/mod/ok_scene.tscn (WIP #46)", out.getvalue())

    def test_comment_skip_marker_is_no_longer_honored(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            (project / "game" / "mod" / "ok_scene.tscn").write_text(
                '[gd_scene format=3]\n; headless-skip: WIP #46\n\n[node name="Root" type="Node"]\n',
                encoding="utf-8",
            )
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys
                sys.exit(0)
                """,
            )
            passed, results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
            )
            self.assertTrue(passed)
            scene_results = [r for r in results if r.kind == "scene"]
            self.assertFalse(scene_results[0].skipped)

    def test_hanging_tests_time_out_and_cap_total_time(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            tests_dir = project / "game" / "mod" / "tests"
            for name in ("test_hang_a.gd", "test_hang_b.gd", "test_hang_c.gd"):
                (tests_dir / name).write_text("extends SceneTree\n", encoding="utf-8")
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys, time
                if any("test_hang" in arg for arg in sys.argv):
                    print("SCRIPT ERROR: Assertion failed.")
                    sys.stdout.flush()
                    time.sleep(5.0)
                sys.exit(0)
                """,
            )
            with contextlib.redirect_stdout(io.StringIO()) as out:
                passed, results = validate_godot.validate_project(
                    godot_bin=str(fake_godot),
                    project_root=project,
                    test_timeout=0.3,
                    max_timeouts=2,
                )
            self.assertFalse(passed)
            by_target = {r.target: r for r in results}
            for name in ("test_hang_a.gd", "test_hang_b.gd"):
                reason = by_target[f"res://game/mod/tests/{name}"].reason
                self.assertTrue(reason.startswith("TIMEOUT after 0.3s"), reason)
            self.assertIn("NOT RUN: timeout budget exhausted", by_target["res://game/mod/tests/test_hang_c.gd"].reason)
            # Tests after the cap are reported, not launched (test_ok sorts after test_hang_*).
            self.assertIn("NOT RUN", by_target["res://game/mod/tests/test_ok.gd"].reason)
            self.assertIn("FAIL [test]   res://game/mod/tests/test_hang_a.gd -> TIMEOUT", out.getvalue())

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

    def test_dummy_audio_driver_leak_is_ignored_when_exit_code_is_zero(self) -> None:
        leak_lines = [
            "ERROR: 3 resources still in use at exit (run with --verbose for details).",
            "ERROR: 1 resources still in use at exit.",
        ]
        for leak in leak_lines:
            with self.subTest(leak=leak), tempfile.TemporaryDirectory() as tmp:
                project = _scaffold_temp_project(Path(tmp))
                fake_godot = _make_executable(
                    Path(tmp) / "fake_godot.py",
                    f"""
                    #!/usr/bin/env python3
                    print({leak!r})
                    raise SystemExit(0)
                    """,
                )
                passed, results = validate_godot.validate_project(
                    godot_bin=str(fake_godot),
                    project_root=project,
                )
                self.assertTrue(passed, [r.reason for r in results if not r.passed])
                test_result = next(r for r in results if r.kind == "test")
                self.assertIn("ignored headless dummy-audio leak", test_result.reason)
                self.assertIn(leak, test_result.reason)

    def test_audio_leak_does_not_hide_a_real_error_or_a_nonzero_exit(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys
                print("ERROR: 3 resources still in use at exit (run with --verbose for details).")
                if "-s" in sys.argv:
                    print("ERROR: String formatting error: unsupported format character.")
                    sys.exit(0)
                sys.exit(1)
                """,
            )
            passed, results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
            )
            self.assertFalse(passed)
            by_kind = {r.kind: r for r in results}
            self.assertIn("exit code 1", by_kind["import"].reason)
            self.assertIn("exit code 1", by_kind["scene"].reason)
            self.assertIn("String formatting error", by_kind["test"].reason)
            self.assertNotIn("dummy-audio", by_kind["test"].reason)

    def test_unrelated_resource_wording_still_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys
                if "-s" in sys.argv:
                    print("ERROR: resources still in use at exit while saving the player.")
                sys.exit(0)
                """,
            )
            passed, results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
            )
            self.assertFalse(passed)
            test_result = next(r for r in results if r.kind == "test")
            self.assertIn("resources still in use at exit while saving", test_result.reason)

    def test_shards_partition_scenes_and_tests_without_overlap(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            (project / "game" / "mod" / "extra_scene.tscn").write_text(
                '[gd_scene format=3]\n\n[node name="Root" type="Node"]\n',
                encoding="utf-8",
            )
            tests_dir = project / "game" / "mod" / "tests"
            for name in ("test_a.gd", "test_b.gd"):
                (tests_dir / name).write_text(
                    "extends SceneTree\nfunc _initialize() -> void:\n\tquit(0)\n",
                    encoding="utf-8",
                )
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys
                sys.exit(0)
                """,
            )

            def targets(part: int) -> list[str]:
                _passed, results = validate_godot.validate_project(
                    godot_bin=str(fake_godot),
                    project_root=project,
                    shard=(part, 2),
                    skip_import=True,
                )
                return [r.target for r in results]

            first = targets(0)
            second = targets(1)
            self.assertEqual(set(first) & set(second), set())
            self.assertEqual(
                set(first + second),
                {
                    "res://game/mod/extra_scene.tscn",
                    "res://game/mod/ok_scene.tscn",
                    "res://game/mod/tests/test_a.gd",
                    "res://game/mod/tests/test_b.gd",
                    "res://game/mod/tests/test_ok.gd",
                },
            )
            self.assertTrue(all(not target.endswith("project.godot") for target in first + second))

    def test_parallel_jobs_overlap(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            tests_dir = project / "game" / "mod" / "tests"
            for name in ("test_a.gd", "test_b.gd", "test_c.gd"):
                (tests_dir / name).write_text("extends SceneTree\n", encoding="utf-8")
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys, time
                if "-s" in sys.argv:
                    time.sleep(0.4)
                sys.exit(0)
                """,
            )
            started = time.perf_counter()
            passed, results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
                jobs=4,
                skip_import=True,
            )
            elapsed = time.perf_counter() - started
            self.assertTrue(passed, [r.reason for r in results if not r.passed])
            self.assertEqual(sum(1 for r in results if r.kind == "test"), 4)
            # Four 0.4s tests in series take more than 1.6s. Overlapping them must not.
            self.assertLess(elapsed, 1.2, f"parallel run took {elapsed:.2f}s")

    def test_parallel_jobs_honor_the_timeout_budget(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            tests_dir = project / "game" / "mod" / "tests"
            for name in ("test_hang_a.gd", "test_hang_b.gd", "test_hang_c.gd"):
                (tests_dir / name).write_text("extends SceneTree\n", encoding="utf-8")
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import time
                time.sleep(5.0)
                raise SystemExit(0)
                """,
            )
            passed, results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
                jobs=2,
                test_timeout=0.3,
                scene_timeout=0.3,
                max_timeouts=1,
                skip_import=True,
            )
            self.assertFalse(passed)
            timeouts = [r for r in results if r.reason.startswith("TIMEOUT")]
            not_run = [r for r in results if r.reason.startswith("NOT RUN")]
            # Two workers start two processes, then the budget stops the rest.
            self.assertEqual(len(timeouts), 2, [r.reason for r in results])
            self.assertEqual(len(not_run), len(results) - 2)

    def test_shard_flag_rejects_out_of_range(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys
                sys.exit(0)
                """,
            )
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()) as err:
                code = validate_godot.main(
                    ["--godot", str(fake_godot), "--project-root", str(project), "--shard", "4/4"]
                )
            self.assertEqual(code, 2)
            self.assertIn("out of range", err.getvalue())

    def test_kind_and_under_select_a_slice_and_reject_an_empty_one(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project = _scaffold_temp_project(Path(tmp))
            (project / "game" / "mod" / "extra_scene.tscn").write_text(
                '[gd_scene format=3]\n\n[node name="Root" type="Node"]\n',
                encoding="utf-8",
            )
            fake_godot = _make_executable(
                Path(tmp) / "fake_godot.py",
                """
                #!/usr/bin/env python3
                import sys
                sys.exit(0)
                """,
            )
            passed, results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
                kinds=frozenset({"test"}),
                under=("game/mod/tests",),
                skip_import=True,
            )
            self.assertTrue(passed, [r.reason for r in results if not r.passed])
            self.assertEqual([r.kind for r in results], ["test"])
            self.assertEqual(results[0].target, "res://game/mod/tests/test_ok.gd")

            missed, missed_results = validate_godot.validate_project(
                godot_bin=str(fake_godot),
                project_root=project,
                kinds=frozenset({"scene"}),
                under=("game/does-not-exist",),
                skip_import=True,
            )
            self.assertFalse(missed)
            self.assertIn("No scene matched the selection", missed_results[0].reason)

    def test_ci_jobs_cover_every_scene_and_test_once(self) -> None:
        workflow = (ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
        slices = re.findall(r"^\s+- name: (.+)\n\s+args: (.+)$", workflow, re.MULTILINE)
        self.assertGreaterEqual(len(slices), 4, slices)
        parsed = []
        for name, args in slices:
            namespace = validate_godot.build_arg_parser().parse_args(args.split())
            kinds = {"scene", "test"} if namespace.kind == "all" else {namespace.kind}
            parsed.append((name, kinds, tuple(namespace.under), tuple(namespace.exclude_under)))

        def owners(kind: str, res_path: str) -> list[str]:
            return [
                name
                for name, kinds, under, exclude in parsed
                if kind in kinds and validate_godot.path_is_selected(res_path, under, exclude)
            ]

        project = ROOT
        for scene in validate_godot.find_scenes(project):
            res_path = validate_godot.to_res_path(scene, project)
            self.assertEqual(owners("scene", res_path), ["Scene smokes"], res_path)
        for test in validate_godot.find_test_scripts(project):
            res_path = validate_godot.to_res_path(test, project)
            found = owners("test", res_path)
            self.assertEqual(len(found), 1, f"{res_path} -> {found}")

    def test_ci_timeout_overrides_name_existing_test_scripts(self) -> None:
        workflow = (ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
        block = re.search(
            r"(?m)^\s+timeout_overrides: >-\n((?:\s+--test-timeout-override [^\n]+\n)+)",
            workflow,
        )
        self.assertIsNotNone(block)
        raw_items = re.findall(r"--test-timeout-override\s+(\S+)", block.group(1))
        overrides, errors = validate_godot.parse_test_timeout_overrides(raw_items)

        self.assertEqual(errors, [])
        self.assertEqual(validate_godot.find_unknown_test_timeout_overrides(overrides, ROOT), [])
        self.assertEqual(len(overrides), 24)
        self.assertIn("${{ matrix.timeout_overrides || '' }}", workflow)


if __name__ == "__main__":
    unittest.main()
