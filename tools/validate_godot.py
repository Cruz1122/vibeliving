#!/usr/bin/env python3
"""Headless Godot 4.7.2 validation runner for project import, scenes, and test_*.gd scripts."""
from __future__ import annotations

import argparse
from dataclasses import dataclass
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from typing import Sequence

ROOT = Path(__file__).resolve().parents[1]

# Narrowly scoped scene exclusions when a scene is under construction.
# Every entry must map a "res://game/.../*.tscn" path to a non-empty issue/reason.
EXCLUDED_SCENES: dict[str, str] = {}

# Per-step timeouts. Healthy scenes/tests finish in a few seconds; a hang (e.g. a failed
# assert() halting in the debugger) should fail fast instead of burning the CI job budget.
DEFAULT_SCENE_TIMEOUT = 20.0
DEFAULT_TEST_TIMEOUT = 20.0
DEFAULT_MAX_TIMEOUTS = 3

ANSI_ESCAPE_RE = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")
ERROR_LINE_RE = re.compile(
    r"^\s*(?:(?:USER|SCRIPT|SHADER)\s+)?ERROR:\s*(.+)$",
    re.MULTILINE,
)
# Test failure convention: a failing test_*.gd calls quit(1). As a safety net, a line that
# starts with an uppercase FAIL or FAILED token (followed by ":", whitespace, or end of line)
# is also a failure even with exit code 0. Case-sensitive and line-anchored so words such as
# "FAILSAFE", "failed", or "0 FAILED" in the middle of a line do not trip it.
TEST_FAIL_LINE_RE = re.compile(r"^[ \t]*FAIL(?:ED)?(?=[: \t\r]|$).*$", re.MULTILINE)
SCENE_META_SKIP_RE = re.compile(
    r'^\s*metadata/headless_skip\s*=\s*"([^"]*)"\s*$',
    re.MULTILINE,
)


@dataclass(frozen=True)
class StepResult:
    kind: str
    target: str
    passed: bool
    skipped: bool = False
    reason: str = ""
    output: str = ""


def strip_ansi(text: str) -> str:
    return ANSI_ESCAPE_RE.sub("", text)


def resolve_godot_binary(explicit: str | None = None) -> str:
    candidates: list[str] = []
    if explicit:
        candidates.append(explicit)
    for env_key in ("GODOT_PATH", "GODOT_BIN"):
        env_val = os.environ.get(env_key)
        if env_val:
            candidates.append(env_val)
    for binary_name in ("godot", "godot4"):
        found = shutil.which(binary_name)
        if found:
            candidates.append(found)

    for candidate in candidates:
        path = Path(candidate)
        if path.is_file() and os.access(path, os.X_OK):
            return str(path)
        resolved = shutil.which(candidate)
        if resolved:
            return resolved

    raise FileNotFoundError(
        "Godot binary not found. Pass --godot <path>, set GODOT_PATH, or put 'godot' on PATH."
    )


def to_res_path(path: Path, project_root: Path) -> str:
    rel = path.resolve().relative_to(project_root.resolve()).as_posix()
    return f"res://{rel}"


def find_scenes(project_root: Path) -> list[Path]:
    game_dir = project_root / "game"
    if not game_dir.is_dir():
        return []
    return sorted(game_dir.rglob("*.tscn"), key=lambda p: p.relative_to(project_root).as_posix())


def find_test_scripts(project_root: Path) -> list[Path]:
    found: list[Path] = []
    for folder_name in ("game", "tests"):
        base = project_root / folder_name
        if base.is_dir():
            found.extend(base.rglob("test_*.gd"))
    return sorted(found, key=lambda p: p.relative_to(project_root).as_posix())


def parse_cli_exclusions(raw_items: Sequence[str]) -> tuple[dict[str, str], list[str]]:
    exclusions: dict[str, str] = {}
    errors: list[str] = []
    for item in raw_items:
        sep = "=" if "=" in item else (":" if ":" in item and not item.endswith(".tscn") else "")
        if sep and not item.startswith("res://"):
            target, reason = item.split(sep, 1)
        elif "=" in item:
            target, reason = item.split("=", 1)
        else:
            # Split only after res://...
            without_scheme = item[len("res://") :] if item.startswith("res://") else item
            if ":" in without_scheme:
                rel_target, reason = without_scheme.split(":", 1)
                target = f"res://{rel_target}" if item.startswith("res://") else rel_target
            else:
                target, reason = item, ""
        target = target.strip()
        reason = reason.strip()
        if not target.startswith("res://"):
            target = f"res://{target.lstrip('/')}"
        if not reason:
            errors.append(
                f"Scene exclusion for {target} requires a non-empty reason (use --exclude-scene {target}=\"<reason>\")."
            )
        else:
            exclusions[target] = reason
    return exclusions, errors


def check_scene_exclusion(
    scene_path: Path,
    res_path: str,
    exclusions: dict[str, str],
) -> tuple[bool, str | None, str | None]:
    """Return (is_excluded, reason, error_message)."""
    if res_path in exclusions:
        reason = exclusions[res_path].strip()
        if not reason:
            return True, None, f"Exclusion entry for {res_path} has an empty reason."
        return True, reason, None

    # Only node metadata is supported: the Godot editor drops free-form comment lines from
    # .tscn files when the scene is re-saved, so a comment marker would silently vanish.
    text = scene_path.read_text(encoding="utf-8", errors="replace")
    match = SCENE_META_SKIP_RE.search(text)
    if match is not None:
        reason = match.group(1).strip()
        if not reason:
            return (
                True,
                None,
                f"In-scene exclusion marker in {res_path} requires a non-empty reason.",
            )
        return True, reason, None

    return False, None, None


def find_unknown_exclusions(exclusions: dict[str, str], project_root: Path) -> list[str]:
    """Return errors for exclusion targets that do not match any res://game/**/*.tscn scene."""
    known = {to_res_path(scene, project_root) for scene in find_scenes(project_root)}
    return [
        f"Scene exclusion target {target} does not match any scene under res://game/."
        for target in sorted(exclusions)
        if target not in known
    ]


def extract_error_messages(output: str, check_test_failures: bool = False) -> list[str]:
    clean = strip_ansi(output)
    messages: list[str] = []
    for match in ERROR_LINE_RE.finditer(clean):
        messages.append(match.group(0).strip())
    if check_test_failures:
        for match in TEST_FAIL_LINE_RE.finditer(clean):
            messages.append(match.group(0).strip())
    return messages


def run_godot_command(
    args: Sequence[str],
    cwd: Path,
    timeout_sec: float,
    kind: str,
    target: str,
    check_test_failures: bool = False,
) -> StepResult:
    try:
        completed = subprocess.run(
            list(args),
            cwd=str(cwd),
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout_sec,
            check=False,
        )
    except subprocess.TimeoutExpired as exc:
        partial = ""
        if exc.stdout:
            partial = exc.stdout if isinstance(exc.stdout, str) else exc.stdout.decode("utf-8", errors="replace")
        return StepResult(
            kind=kind,
            target=target,
            passed=False,
            reason=(
                f"TIMEOUT after {timeout_sec:.1f}s: process killed "
                "(missing quit(), infinite loop, or a failed assert() halting in the debugger)"
            ),
            output=partial,
        )

    output = completed.stdout or ""
    error_lines = extract_error_messages(output, check_test_failures=check_test_failures)
    if kind == "scene":
        # A 60-frame scene smoke cannot give the audio server a mix tick before
        # quitting. Active ambience loops can therefore leave their AudioStreamWAV
        # resources referenced at teardown. Test scripts still treat every error as
        # fatal; only the scene smoke ignores this exit-only engine message.
        error_lines = [
            line for line in error_lines
            if "resources still in use at exit" not in line
        ]
    reasons: list[str] = []
    if completed.returncode != 0:
        reasons.append(f"exit code {completed.returncode}")
    if error_lines:
        reasons.append(f"{len(error_lines)} runtime/script error(s): {error_lines[0]}")

    if reasons:
        return StepResult(
            kind=kind,
            target=target,
            passed=False,
            reason="; ".join(reasons),
            output=output,
        )

    return StepResult(
        kind=kind,
        target=target,
        passed=True,
        output=output,
    )


def validate_project(
    godot_bin: str,
    project_root: Path = ROOT,
    quit_after_frames: int = 60,
    import_timeout: float = 120.0,
    scene_timeout: float = DEFAULT_SCENE_TIMEOUT,
    test_timeout: float = DEFAULT_TEST_TIMEOUT,
    extra_exclusions: dict[str, str] | None = None,
    max_timeouts: int = DEFAULT_MAX_TIMEOUTS,
) -> tuple[bool, list[StepResult]]:
    """Run all checks.

    After ``max_timeouts`` timed-out scene/test steps, the remaining scene/test steps are
    reported as failed without being launched, so a batch of hangs cannot exhaust the CI
    job's time budget. ``max_timeouts <= 0`` disables the cap.
    """
    results: list[StepResult] = []
    timeouts = 0

    def budget_exhausted() -> bool:
        return 0 < max_timeouts <= timeouts

    def not_run(kind: str, target: str) -> StepResult:
        return StepResult(
            kind=kind,
            target=target,
            passed=False,
            reason=f"NOT RUN: timeout budget exhausted ({timeouts} timeout(s), --max-timeouts {max_timeouts})",
        )
    exclusions = dict(EXCLUDED_SCENES)
    if extra_exclusions:
        exclusions.update(extra_exclusions)

    # 1. Headless import check
    import_result = run_godot_command(
        [godot_bin, "--headless", "--path", str(project_root), "--import"],
        cwd=project_root,
        timeout_sec=import_timeout,
        kind="import",
        target="project.godot",
    )
    results.append(import_result)
    _print_step(import_result)

    # 2. Headless scene smoke check
    scenes = find_scenes(project_root)
    if not scenes:
        missing_scenes = StepResult(
            kind="scene",
            target="res://game/**/*.tscn",
            passed=False,
            reason="No scenes found under game/",
        )
        results.append(missing_scenes)
        _print_step(missing_scenes)

    for scene_path in scenes:
        res_path = to_res_path(scene_path, project_root)
        is_excluded, skip_reason, skip_error = check_scene_exclusion(scene_path, res_path, exclusions)
        if is_excluded:
            if skip_error:
                err_result = StepResult(
                    kind="scene",
                    target=res_path,
                    passed=False,
                    reason=skip_error,
                )
                results.append(err_result)
                _print_step(err_result)
            else:
                skip_result = StepResult(
                    kind="scene",
                    target=res_path,
                    passed=True,
                    skipped=True,
                    reason=skip_reason or "",
                )
                results.append(skip_result)
                _print_step(skip_result)
            continue

        if budget_exhausted():
            skipped_run = not_run("scene", res_path)
            results.append(skipped_run)
            _print_step(skipped_run)
            continue

        scene_result = run_godot_command(
            [
                godot_bin,
                "--headless",
                "--path",
                str(project_root),
                "--quit-after",
                str(quit_after_frames),
                res_path,
            ],
            cwd=project_root,
            timeout_sec=scene_timeout,
            kind="scene",
            target=res_path,
        )
        timeouts += scene_result.reason.startswith("TIMEOUT")
        results.append(scene_result)
        _print_step(scene_result)

    # 3. Executable test_*.gd scripts
    test_scripts = find_test_scripts(project_root)
    if not test_scripts:
        missing_tests = StepResult(
            kind="test",
            target="res://**/test_*.gd",
            passed=False,
            reason="No test_*.gd scripts found under game/ or tests/",
        )
        results.append(missing_tests)
        _print_step(missing_tests)

    for test_path in test_scripts:
        res_path = to_res_path(test_path, project_root)
        if budget_exhausted():
            skipped_run = not_run("test", res_path)
            results.append(skipped_run)
            _print_step(skipped_run)
            continue
        test_result = run_godot_command(
            [
                godot_bin,
                "--headless",
                "--path",
                str(project_root),
                "-s",
                res_path,
            ],
            cwd=project_root,
            timeout_sec=test_timeout,
            kind="test",
            target=res_path,
            check_test_failures=True,
        )
        timeouts += test_result.reason.startswith("TIMEOUT")
        results.append(test_result)
        _print_step(test_result)

    all_passed = all(r.passed for r in results)
    return all_passed, results


def _print_step(result: StepResult) -> None:
    label = f"[{result.kind}]"
    if result.skipped:
        print(f"SKIP {label:8s} {result.target} ({result.reason})")
        return
    if result.passed:
        print(f"PASS {label:8s} {result.target}")
        return
    print(f"FAIL {label:8s} {result.target} -> {result.reason}")
    if result.output.strip():
        for line in result.output.strip().splitlines():
            print(f"    {line}")


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Import the Godot project, open module scenes headlessly, and run all test_*.gd scripts."
    )
    parser.add_argument(
        "--godot",
        default=None,
        help="Path to the Godot 4.7.2 binary (defaults to $GODOT_PATH, $GODOT_BIN, or 'godot' on PATH).",
    )
    parser.add_argument(
        "--project-root",
        type=Path,
        default=ROOT,
        help="Path to the Godot project root containing project.godot.",
    )
    parser.add_argument(
        "--quit-after",
        type=int,
        default=60,
        help="Maximum frames to run each scene during headless smoke checks (default: 60).",
    )
    parser.add_argument(
        "--import-timeout",
        type=float,
        default=120.0,
        help="Timeout in seconds for headless project import (default: 120).",
    )
    parser.add_argument(
        "--scene-timeout",
        type=float,
        default=DEFAULT_SCENE_TIMEOUT,
        help=f"Timeout in seconds per scene smoke check (default: {DEFAULT_SCENE_TIMEOUT:g}).",
    )
    parser.add_argument(
        "--test-timeout",
        type=float,
        default=DEFAULT_TEST_TIMEOUT,
        help=f"Timeout in seconds per test_*.gd execution (default: {DEFAULT_TEST_TIMEOUT:g}).",
    )
    parser.add_argument(
        "--max-timeouts",
        type=int,
        default=DEFAULT_MAX_TIMEOUTS,
        help=(
            "Stop launching scenes/tests after this many timeouts and report the rest as NOT RUN "
            f"(default: {DEFAULT_MAX_TIMEOUTS}; 0 disables the cap)."
        ),
    )
    parser.add_argument(
        "--exclude-scene",
        action="append",
        default=[],
        metavar="RES_PATH=REASON",
        help="Exclude a scene under construction with a mandatory reason (e.g. res://game/world/wip.tscn=\"#46 WIP\").",
    )
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    parser = build_arg_parser()
    args = parser.parse_args(argv)

    cli_exclusions, cli_errors = parse_cli_exclusions(args.exclude_scene)
    if cli_errors:
        for err in cli_errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 2

    try:
        godot_bin = resolve_godot_binary(args.godot)
    except FileNotFoundError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    project_root = args.project_root.resolve()
    if not (project_root / "project.godot").is_file():
        print(f"ERROR: project.godot not found in {project_root}", file=sys.stderr)
        return 2

    unknown_exclusions = find_unknown_exclusions({**EXCLUDED_SCENES, **cli_exclusions}, project_root)
    if unknown_exclusions:
        for err in unknown_exclusions:
            print(f"ERROR: {err}", file=sys.stderr)
        return 2

    all_passed, results = validate_project(
        godot_bin=godot_bin,
        project_root=project_root,
        quit_after_frames=args.quit_after,
        import_timeout=args.import_timeout,
        scene_timeout=args.scene_timeout,
        test_timeout=args.test_timeout,
        extra_exclusions=cli_exclusions,
        max_timeouts=args.max_timeouts,
    )

    scenes_passed = sum(1 for r in results if r.kind == "scene" and r.passed and not r.skipped)
    scenes_skipped = sum(1 for r in results if r.kind == "scene" and r.skipped)
    tests_passed = sum(1 for r in results if r.kind == "test" and r.passed)
    failures = sum(1 for r in results if not r.passed)

    print(
        f"Summary: scenes={scenes_passed} passed/{scenes_skipped} skipped, "
        f"tests={tests_passed} passed, failures={failures}"
    )
    return 0 if all_passed else 1


if __name__ == "__main__":
    sys.exit(main())
