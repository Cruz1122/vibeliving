#!/usr/bin/env python3
"""Headless Godot 4.7.2 validation runner for project import, scenes, and test_*.gd scripts.

After import, scene smokes and tests run in parallel (``--jobs``, default: CPU count).
``--kind`` and ``--under`` / ``--exclude-under`` give each CI job a named slice of that work.
``--shard INDEX/COUNT`` remains for an even split that ignores directory names.
"""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass, replace
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import threading
import time
from typing import Sequence

ROOT = Path(__file__).resolve().parents[1]
_PRINT_LOCK = threading.Lock()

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
# Headless Godot uses a dummy audio driver. A playback can still be referenced when the
# process exits, and the engine prints this even after stop() and a wait. It is one line,
# the exit code stays 0, and it is not a test assertion. Verbose mode drops the parenthetical.
AUDIO_DRIVER_LEAK_RE = re.compile(
    r"^ERROR:\s+\d+ resources still in use at exit(?: \(run with --verbose for details\))?\.$"
)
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
    seconds: float = 0.0
    ran: bool = False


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


def parse_test_timeout_overrides(raw_items: Sequence[str]) -> tuple[dict[str, float], list[str]]:
    overrides: dict[str, float] = {}
    errors: list[str] = []
    for item in raw_items:
        if "=" not in item:
            errors.append(f"Test timeout override must be RES_PATH=SECONDS, got {item!r}.")
            continue
        target, raw_timeout = item.split("=", 1)
        target = target.strip()
        if not target.startswith("res://"):
            target = f"res://{target.lstrip('/')}"
        try:
            timeout = float(raw_timeout.strip())
        except ValueError:
            errors.append(f"Test timeout for {target} must be a positive number, got {raw_timeout!r}.")
            continue
        if not target.endswith(".gd") or not math.isfinite(timeout) or timeout <= 0.0:
            errors.append(f"Test timeout override must name a .gd test and a positive finite number, got {item!r}.")
            continue
        if target in overrides:
            errors.append(f"Test timeout override for {target} is repeated.")
            continue
        overrides[target] = timeout
    return overrides, errors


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


def find_unknown_test_timeout_overrides(overrides: dict[str, float], project_root: Path) -> list[str]:
    """Return errors for timeout overrides that do not match a test script."""
    known = {to_res_path(test, project_root) for test in find_test_scripts(project_root)}
    return [
        f"Test timeout target {target} does not match any test_*.gd script under game/ or tests/."
        for target in sorted(overrides)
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
    leak_lines = [line for line in error_lines if AUDIO_DRIVER_LEAK_RE.match(line)]
    error_lines = [line for line in error_lines if line not in leak_lines]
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

    leak_note = f"ignored headless dummy-audio leak: {leak_lines[0]}" if leak_lines else ""
    return StepResult(
        kind=kind,
        target=target,
        passed=True,
        reason=leak_note,
        output=output,
    )


@dataclass(frozen=True)
class _Step:
    """One scene/test slot. ``immediate`` is a skip or a static failure; ``launch`` runs Godot."""

    immediate: StepResult | None = None
    launch: _Launch | None = None


@dataclass(frozen=True)
class _Launch:
    kind: str
    target: str
    args: tuple[str, ...]
    timeout: float
    check_test_failures: bool = False


def _normalize_prefix(prefix: str) -> str:
    text = prefix.strip().replace("\\", "/")
    if text.startswith("res://"):
        text = text[len("res://") :]
    return text.strip("/")


def path_is_selected(
    res_path: str,
    under: Sequence[str] = (),
    exclude_under: Sequence[str] = (),
) -> bool:
    """Return whether ``res_path`` survives ``--under`` and ``--exclude-under``.

    A prefix matches the path itself or a descendant (``game/presentation`` matches
    ``game/presentation/hud/hud.tscn`` and does not match ``game/presentation_extra``).
    ``--under`` is empty means no inclusion limit. Exclusions win.
    """
    rel = res_path[len("res://") :] if res_path.startswith("res://") else res_path

    def hits(prefixes: Sequence[str]) -> bool:
        for prefix in prefixes:
            normalized = _normalize_prefix(prefix)
            if not normalized:
                continue
            if rel == normalized or rel.startswith(normalized + "/"):
                return True
        return False

    if under and not hits(under):
        return False
    if exclude_under and hits(exclude_under):
        return False
    return True


def _keep_shard(index: int, shard: tuple[int, int] | None) -> bool:
    if shard is None:
        return True
    part, count = shard
    return index % count == part


def _not_run(launch: _Launch, timeouts: int, max_timeouts: int) -> StepResult:
    return StepResult(
        kind=launch.kind,
        target=launch.target,
        passed=False,
        reason=(
            f"NOT RUN: timeout budget exhausted ({timeouts} timeout(s), --max-timeouts {max_timeouts})"
        ),
    )


def _run_launch(launch: _Launch, project_root: Path) -> StepResult:
    started = time.perf_counter()
    result = run_godot_command(
        launch.args,
        cwd=project_root,
        timeout_sec=launch.timeout,
        kind=launch.kind,
        target=launch.target,
        check_test_failures=launch.check_test_failures,
    )
    return replace(result, seconds=time.perf_counter() - started, ran=True)


def _run_steps(
    steps: list[_Step],
    project_root: Path,
    jobs: int,
    max_timeouts: int,
) -> list[StepResult]:
    """Run scene and test steps.

    ``jobs <= 1`` keeps launch order and stops scheduling after ``max_timeouts`` timeouts.
    More jobs share that budget: a worker does not start a new process once the cap is
    reached, and anything not started is ``NOT RUN``. ``max_timeouts <= 0`` disables the cap.
    """
    if not steps:
        return []
    if jobs <= 1:
        results: list[StepResult] = []
        timeouts = 0
        for step in steps:
            if step.immediate is not None:
                results.append(step.immediate)
                _print_step(step.immediate)
                continue
            assert step.launch is not None
            if 0 < max_timeouts <= timeouts:
                skipped_run = _not_run(step.launch, timeouts, max_timeouts)
                results.append(skipped_run)
                _print_step(skipped_run)
                continue
            result = _run_launch(step.launch, project_root)
            timeouts += result.reason.startswith("TIMEOUT")
            results.append(result)
            _print_step(result)
        return results

    results_by_index: list[StepResult | None] = [None] * len(steps)
    launch_indexes = [index for index, step in enumerate(steps) if step.launch is not None]
    for index, step in enumerate(steps):
        if step.immediate is not None:
            results_by_index[index] = step.immediate
            _print_step(step.immediate)

    timeouts = 0
    cursor = 0
    lock = threading.Lock()

    def worker() -> None:
        nonlocal timeouts, cursor
        while True:
            with lock:
                if cursor >= len(launch_indexes) or 0 < max_timeouts <= timeouts:
                    return
                step_index = launch_indexes[cursor]
                cursor += 1
            launch = steps[step_index].launch
            assert launch is not None
            result = _run_launch(launch, project_root)
            with lock:
                if result.reason.startswith("TIMEOUT"):
                    timeouts += 1
                results_by_index[step_index] = result
                _print_step(result)

    worker_count = min(jobs, len(launch_indexes))
    if worker_count:
        with ThreadPoolExecutor(max_workers=worker_count) as pool:
            futures = [pool.submit(worker) for _ in range(worker_count)]
            for future in futures:
                future.result()

    finished: list[StepResult] = []
    for index, step in enumerate(steps):
        result = results_by_index[index]
        if result is None:
            assert step.launch is not None
            result = _not_run(step.launch, timeouts, max_timeouts)
            _print_step(result)
        finished.append(result)
    return finished


def validate_project(
    godot_bin: str,
    project_root: Path = ROOT,
    quit_after_frames: int = 60,
    import_timeout: float = 120.0,
    scene_timeout: float = DEFAULT_SCENE_TIMEOUT,
    test_timeout: float = DEFAULT_TEST_TIMEOUT,
    extra_exclusions: dict[str, str] | None = None,
    max_timeouts: int = DEFAULT_MAX_TIMEOUTS,
    jobs: int = 1,
    shard: tuple[int, int] | None = None,
    skip_import: bool = False,
    kinds: frozenset[str] = frozenset({"scene", "test"}),
    under: Sequence[str] = (),
    exclude_under: Sequence[str] = (),
    test_timeout_overrides: dict[str, float] | None = None,
) -> tuple[bool, list[StepResult]]:
    """Run all checks.

    Import runs first. Scene smokes and ``test_*.gd`` scripts then run in sorted order.
    ``jobs`` is the number of Godot processes after import (``1`` keeps that order).
    ``kinds`` limits the run to ``scene``, ``test``, or both. ``under`` / ``exclude_under``
    keep only ``res://`` paths under those prefixes. ``shard`` is ``(index, count)``: only
    items whose sorted index modulo ``count`` equals ``index`` run, so several runners can
    split one suite without overlap. Shard indexes are assigned after the path filter.

    After ``max_timeouts`` timed-out scene/test steps, the remaining scene/test steps are
    reported as failed without being launched, so a batch of hangs cannot exhaust the CI
    job's time budget. ``max_timeouts <= 0`` disables the cap.
    """
    if jobs < 1:
        raise ValueError(f"jobs must be >= 1, got {jobs}")
    unknown_kinds = set(kinds) - {"scene", "test"}
    if not kinds or unknown_kinds:
        raise ValueError(f"kinds must be a non-empty subset of scene and test, got {sorted(kinds)}")
    if shard is not None:
        index, count = shard
        if count < 1 or index < 0 or index >= count:
            raise ValueError(f"shard must satisfy 0 <= index < count, got {shard}")
    timeout_overrides = test_timeout_overrides or {}
    for target, timeout in timeout_overrides.items():
        if (
            not target.startswith("res://")
            or not target.endswith(".gd")
            or not math.isfinite(timeout)
            or timeout <= 0.0
        ):
            raise ValueError(f"invalid test timeout override for {target}: {timeout}")

    exclusions = dict(EXCLUDED_SCENES)
    if extra_exclusions:
        exclusions.update(extra_exclusions)

    results: list[StepResult] = []
    if not skip_import:
        import_launch = _Launch(
            kind="import",
            target="project.godot",
            args=(godot_bin, "--headless", "--path", str(project_root), "--import"),
            timeout=import_timeout,
        )
        import_result = _run_launch(import_launch, project_root)
        results.append(import_result)
        _print_step(import_result)

    steps: list[_Step] = []
    path_filter = bool(under or exclude_under)
    report_gaps = shard is None or shard[0] == 0

    def unmatched(kind: str, wildcard: str) -> _Step:
        bits: list[str] = []
        if under:
            bits.append("under " + ", ".join(under))
        if exclude_under:
            bits.append("excluding " + ", ".join(exclude_under))
        suffix = f" ({'; '.join(bits)})" if bits else ""
        return _Step(
            immediate=StepResult(
                kind=kind,
                target=wildcard,
                passed=False,
                reason=f"No {kind} matched the selection{suffix}",
            )
        )

    scenes = find_scenes(project_root) if "scene" in kinds else []
    if "scene" in kinds and not scenes and report_gaps:
        steps.append(
            _Step(
                immediate=StepResult(
                    kind="scene",
                    target="res://game/**/*.tscn",
                    passed=False,
                    reason="No scenes found under game/",
                )
            )
        )
    selected_scenes = [
        scene
        for scene in scenes
        if path_is_selected(to_res_path(scene, project_root), under, exclude_under)
    ]
    if "scene" in kinds and scenes and not selected_scenes and path_filter:
        steps.append(unmatched("scene", "res://game/**/*.tscn"))

    for index, scene_path in enumerate(selected_scenes):
        if not _keep_shard(index, shard):
            continue
        res_path = to_res_path(scene_path, project_root)
        is_excluded, skip_reason, skip_error = check_scene_exclusion(scene_path, res_path, exclusions)
        if is_excluded:
            if skip_error:
                steps.append(
                    _Step(
                        immediate=StepResult(
                            kind="scene",
                            target=res_path,
                            passed=False,
                            reason=skip_error,
                        )
                    )
                )
            else:
                steps.append(
                    _Step(
                        immediate=StepResult(
                            kind="scene",
                            target=res_path,
                            passed=True,
                            skipped=True,
                            reason=skip_reason or "",
                        )
                    )
                )
            continue
        steps.append(
            _Step(
                launch=_Launch(
                    kind="scene",
                    target=res_path,
                    args=(
                        godot_bin,
                        "--headless",
                        "--path",
                        str(project_root),
                        "--quit-after",
                        str(quit_after_frames),
                        res_path,
                    ),
                    timeout=scene_timeout,
                )
            )
        )

    test_scripts = find_test_scripts(project_root) if "test" in kinds else []
    if "test" in kinds and not test_scripts and report_gaps:
        steps.append(
            _Step(
                immediate=StepResult(
                    kind="test",
                    target="res://**/test_*.gd",
                    passed=False,
                    reason="No test_*.gd scripts found under game/ or tests/",
                )
            )
        )
    selected_tests = [
        test
        for test in test_scripts
        if path_is_selected(to_res_path(test, project_root), under, exclude_under)
    ]
    if "test" in kinds and test_scripts and not selected_tests and path_filter:
        steps.append(unmatched("test", "res://**/test_*.gd"))

    for index, test_path in enumerate(selected_tests):
        if not _keep_shard(index, shard):
            continue
        res_path = to_res_path(test_path, project_root)
        timeout = timeout_overrides.get(res_path, test_timeout)
        steps.append(
            _Step(
                launch=_Launch(
                    kind="test",
                    target=res_path,
                    args=(godot_bin, "--headless", "--path", str(project_root), "-s", res_path),
                    timeout=timeout,
                    check_test_failures=True,
                )
            )
        )

    results.extend(_run_steps(steps, project_root, jobs=jobs, max_timeouts=max_timeouts))
    return all(result.passed for result in results), results


def _print_step(result: StepResult) -> None:
    label = f"[{result.kind}]"
    clock = f"  {result.seconds:.2f}s" if result.ran else ""
    with _PRINT_LOCK:
        if result.skipped:
            print(f"SKIP {label:8s} {result.target} ({result.reason})", flush=True)
            return
        if result.passed:
            note = f" ({result.reason})" if result.reason else ""
            print(f"PASS {label:8s} {result.target}{note}{clock}", flush=True)
            return
        print(f"FAIL {label:8s} {result.target} -> {result.reason}{clock}", flush=True)
        if result.output.strip():
            for line in result.output.strip().splitlines():
                print(f"    {line}", flush=True)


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
        "--test-timeout-override",
        action="append",
        default=[],
        metavar="RES_PATH=SECONDS",
        help="Set the timeout for one test script. Repeat for additional tests.",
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
    parser.add_argument(
        "--jobs",
        type=int,
        default=0,
        help="Godot processes to run at once after import. 0 uses the CPU count (default). 1 is sequential.",
    )
    parser.add_argument(
        "--kind",
        choices=("all", "scene", "test"),
        default="all",
        help="Limit the run to scene smokes, test scripts, or both (default: all).",
    )
    parser.add_argument(
        "--under",
        action="append",
        default=[],
        metavar="PREFIX",
        help="Only run res:// paths under this prefix. Repeat for several prefixes.",
    )
    parser.add_argument(
        "--exclude-under",
        action="append",
        default=[],
        metavar="PREFIX",
        help="Skip res:// paths under this prefix. Repeat for several prefixes.",
    )
    parser.add_argument(
        "--shard",
        default=None,
        metavar="INDEX/COUNT",
        help="After the path filter, run sorted items whose index modulo COUNT equals INDEX.",
    )
    parser.add_argument(
        "--skip-import",
        action="store_true",
        help="Skip the headless import. Use only when this project was already imported.",
    )
    return parser


def parse_shard(raw: str | None) -> tuple[int, int] | None:
    if raw is None or raw == "":
        return None
    pieces = raw.split("/")
    if len(pieces) != 2:
        raise ValueError(f"--shard must be INDEX/COUNT, got {raw!r}")
    try:
        index = int(pieces[0])
        count = int(pieces[1])
    except ValueError as exc:
        raise ValueError(f"--shard must be INDEX/COUNT, got {raw!r}") from exc
    if count < 1 or index < 0 or index >= count:
        raise ValueError(f"--shard {raw} is out of range (need 0 <= INDEX < COUNT)")
    return index, count


def resolve_job_count(requested: int) -> int:
    if requested < 0:
        raise ValueError(f"--jobs must be >= 0, got {requested}")
    if requested == 0:
        return max(1, os.cpu_count() or 1)
    return requested


def main(argv: Sequence[str] | None = None) -> int:
    parser = build_arg_parser()
    args = parser.parse_args(argv)

    cli_exclusions, cli_errors = parse_cli_exclusions(args.exclude_scene)
    if cli_errors:
        for err in cli_errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 2
    cli_timeout_overrides, timeout_errors = parse_test_timeout_overrides(args.test_timeout_override)
    if timeout_errors:
        for err in timeout_errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 2

    try:
        shard = parse_shard(args.shard)
        jobs = resolve_job_count(args.jobs)
    except ValueError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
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
    unknown_timeout_overrides = find_unknown_test_timeout_overrides(cli_timeout_overrides, project_root)
    if unknown_timeout_overrides:
        for err in unknown_timeout_overrides:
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
        jobs=jobs,
        shard=shard,
        skip_import=args.skip_import,
        kinds=frozenset({"scene", "test"} if args.kind == "all" else {args.kind}),
        under=tuple(args.under),
        exclude_under=tuple(args.exclude_under),
        test_timeout_overrides=cli_timeout_overrides,
    )

    scenes_passed = sum(1 for r in results if r.kind == "scene" and r.passed and not r.skipped)
    scenes_skipped = sum(1 for r in results if r.kind == "scene" and r.skipped)
    tests_passed = sum(1 for r in results if r.kind == "test" and r.passed)
    failures = sum(1 for r in results if not r.passed)
    notes: list[str] = []
    if shard is not None:
        notes.append(f"shard={shard[0] + 1}/{shard[1]}")
    if args.kind != "all":
        notes.append(f"kind={args.kind}")
    if jobs > 1:
        notes.append(f"jobs={jobs}")
    suffix = f", {', '.join(notes)}" if notes else ""

    print(
        f"Summary: scenes={scenes_passed} passed/{scenes_skipped} skipped, "
        f"tests={tests_passed} passed, failures={failures}{suffix}",
        flush=True,
    )
    return 0 if all_passed else 1


if __name__ == "__main__":
    sys.exit(main())
