#!/usr/bin/env python3
"""Run and compare windowed gameplay benchmarks."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import math
import os
from pathlib import Path
import re
from statistics import median
import subprocess
import sys
from typing import TypeAlias

ROOT = Path(__file__).resolve().parents[1]
RUN_REPORT = re.compile(r"(B[1-4])-([1-9]\d*)\.json")
FRAME_METRICS = (
    ("p50_frame_ms", "p50 frame time (ms)"),
    ("p95_frame_ms", "p95 frame time (ms)"),
    ("p99_frame_ms", "p99 frame time (ms)"),
    ("avg_draw_calls", "Draw calls/frame"),
)
STARTUP_METRIC = "startup_ms"
METRIC_KEYS = tuple(metric for metric, _ in FRAME_METRICS) + (STARTUP_METRIC,)
MATCH_FIELDS = ("adapter", "view", "requested_preset", "window", "hour")
Report: TypeAlias = dict[str, object]
Runs: TypeAlias = dict[str, list[Report]]


@dataclass(frozen=True)
class Scenario:
    view: str
    adapter: str
    preset: str
    launcher: tuple[str, ...] = ()
    p95_budget: float | None = None


ACCEPTANCE = {
    "B1": Scenario("office", "GTX 1650", "high", ("prime-run",), 16.7),
    "B2": Scenario("street", "GTX 1650", "high", ("prime-run",)),
    "B3": Scenario("office", "UHD Graphics", "auto", p95_budget=33.3),
    "B4": Scenario("street", "UHD Graphics", "auto"),
}
SCENARIO_SETS = {"acceptance": ACCEPTANCE}
STARTUP_SCENARIOS = {"B5 GTX 1650": "B1", "B5 UHD 630": "B3"}


def load_runs(directory: Path) -> Runs:
    if not directory.is_dir():
        raise ValueError(f"result directory does not exist: {directory}")
    by_number: dict[str, dict[int, Report]] = {name: {} for name in ACCEPTANCE}
    for path in directory.iterdir():
        match = RUN_REPORT.fullmatch(path.name)
        if match is None:
            continue
        name, run = match.groups()
        with path.open(encoding="utf-8") as stream:
            report = json.load(stream)
        if not isinstance(report, dict):
            raise ValueError(f"{path}: expected a JSON object")
        for key in METRIC_KEYS:
            value = report.get(key)
            if type(value) not in (float, int) or not math.isfinite(value) or value < 0:
                raise ValueError(f"{path}: invalid {key}")
        if any(report.get(field) is None for field in MATCH_FIELDS):
            raise ValueError(f"{path}: missing scenario metadata")
        scenario = ACCEPTANCE[name]
        if scenario.adapter.lower() not in str(report["adapter"]).lower() or report["view"] != scenario.view:
            raise ValueError(f"{path}: adapter or view does not match {name}")
        by_number[name][int(run)] = report

    expected_numbers = set(range(1, len(by_number["B1"]) + 1))
    if not expected_numbers:
        raise ValueError(f"{directory}: no B1 runs")
    reports: Runs = {}
    for name, runs in by_number.items():
        if runs.keys() != expected_numbers:
            raise ValueError(f"{directory}: {name} needs runs {sorted(expected_numbers)}")
        reports[name] = [runs[number] for number in sorted(runs)]
        if any(_setup(run) != _setup(runs[1]) for run in runs.values()):
            raise ValueError(f"{directory}: inconsistent {name} scenario metadata")
    return reports


def _setup(report: Report) -> tuple[object, ...]:
    return tuple(report[field] for field in MATCH_FIELDS)


def _median(runs: list[Report], metric: str) -> float:
    return median(float(run[metric]) for run in runs)


def summary_table(reports: Runs) -> str:
    rows = [
        "| Scenario | p50 (ms) | p95 (ms) | p99 (ms) | Draw calls/frame |",
        "| --- | ---: | ---: | ---: | ---: |",
    ]
    for scenario, runs in reports.items():
        values = " | ".join(f"{_median(runs, metric):.2f}" for metric, _ in FRAME_METRICS)
        rows.append(f"| {scenario} | {values} |")
    rows.extend(("", "| Scenario | Startup (ms) |", "| --- | ---: |"))
    for label, scenario in STARTUP_SCENARIOS.items():
        rows.append(f"| {label} | {_median(reports[scenario], STARTUP_METRIC):.2f} |")
    return "\n".join(rows)


def diff_table(before: Runs, after: Runs) -> str:
    rows = [
        "| Scenario | Metric | Before | After | Delta (after − before) |",
        "| --- | --- | ---: | ---: | ---: |",
    ]

    def append_row(label: str, scenario: str, metric: str, unit: str) -> None:
        old = _median(before[scenario], metric)
        new = _median(after[scenario], metric)
        rows.append(f"| {label} | {unit} | {old:.2f} | {new:.2f} | {new - old:+.2f} |")

    for scenario in ACCEPTANCE:
        if _setup(before[scenario][0]) != _setup(after[scenario][0]):
            raise ValueError(f"{scenario} scenario metadata differs between result directories")
        for metric, label in FRAME_METRICS:
            append_row(scenario, scenario, metric, label)
    for label, scenario in STARTUP_SCENARIOS.items():
        append_row(label, scenario, STARTUP_METRIC, "Startup (ms)")
    return "\n".join(rows)


def run_matrix(args: argparse.Namespace) -> int:
    scenarios = SCENARIO_SETS[args.set]
    directory = args.out.resolve()
    directory.mkdir(parents=True, exist_ok=True)
    if any(RUN_REPORT.fullmatch(path.name) for path in directory.iterdir()):
        raise ValueError(f"{directory}: use an output directory without previous runs")

    env = {**os.environ, "XDG_DATA_HOME": str(Path.home() / ".cache/vl-bench")}
    misses = 0
    for run in range(1, args.runs + 1):
        for name, scenario in scenarios.items():
            output = directory / f"{name}-{run}.json"
            log = output.with_suffix(".log")
            command = [
                *scenario.launcher, args.godot, "--windowed", "--path", str(ROOT),
                "-s", "res://tools/benchmark_fps.gd", "--", "--windowed",
                "--view", scenario.view, "--preset", scenario.preset,
                "--expect-adapter", scenario.adapter, "--width", str(args.width),
                "--height", str(args.height), "--hour", "12", "--seconds", str(args.seconds),
                "--warmup", str(args.warmup), "--out", str(output),
            ]
            if scenario.p95_budget is not None:
                command.extend(("--max-p95-ms", str(scenario.p95_budget)))
            print(f"{name} run {run}/{args.runs} ({scenario.adapter}, {scenario.preset})",
                  file=sys.stderr, flush=True)
            with log.open("xb") as stream:
                result = subprocess.run(command, env=env, cwd=ROOT, stdout=stream,
                                        stderr=subprocess.STDOUT, timeout=180 + args.seconds + args.warmup)
            if result.returncode not in (0, 2) or not output.is_file():
                raise ValueError(f"{name} run {run} exited {result.returncode}. See {log}")
            if result.returncode == 2:
                misses += 1
                print(f"{name} run {run} missed the p95 budget. See {log}", file=sys.stderr)

    reports = load_runs(directory)
    print(summary_table(reports))
    return 2 if misses else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--diff", nargs=2, type=Path, metavar=("BEFORE", "AFTER"))
    mode.add_argument("--set", choices=SCENARIO_SETS)
    parser.add_argument("--out", type=Path)
    parser.add_argument("--runs", type=int, default=3)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--width", type=int, default=1920)
    parser.add_argument("--height", type=int, default=1080)
    parser.add_argument("--seconds", type=float, default=20.0)
    parser.add_argument("--warmup", type=float, default=5.0)
    args = parser.parse_args()
    if args.set:
        if args.out is None:
            parser.error("--out is required with --set")
        if min(args.width, args.height, args.runs) < 1:
            parser.error("--width, --height, and --runs must be positive")
        if not math.isfinite(args.seconds) or args.seconds < 1:
            parser.error("--seconds must be finite and at least 1")
        if not math.isfinite(args.warmup) or args.warmup < 0:
            parser.error("--warmup must be finite and nonnegative")

    try:
        if args.diff:
            before, after = args.diff
            print(diff_table(load_runs(before), load_runs(after)))
            return 0
        return run_matrix(args)
    except (OSError, ValueError, subprocess.TimeoutExpired) as error:
        print(f"perf_matrix: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
