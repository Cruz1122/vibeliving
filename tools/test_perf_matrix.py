"""Exercise the acceptance report and before/after diff with fixture JSON."""

from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

from perf_matrix import diff_table, load_runs, summary_table


def write_fixtures(directory: Path, improvement: float = 0.0) -> None:
    directory.mkdir()
    for scenario in ("B1", "B2", "B3", "B4"):
        for run, p50 in enumerate((10.0, 90.0, 12.0), start=1):
            integrated = scenario in ("B3", "B4")
            payload = {
                "adapter": "UHD Graphics" if integrated else "GTX 1650",
                "view": "office" if scenario in ("B1", "B3") else "street",
                "requested_preset": "auto" if integrated else "high",
                "window": "1920x1080",
                "hour": 12,
                "p50_frame_ms": p50 - improvement,
                "p95_frame_ms": p50 + 4.0 - improvement,
                "p99_frame_ms": p50 + 8.0 - improvement,
                "avg_draw_calls": 200 + p50,
                "startup_ms": 1000 + p50,
            }
            (directory / f"{scenario}-{run}.json").write_text(json.dumps(payload), encoding="utf-8")


def test_medians_and_diff() -> None:
    with TemporaryDirectory() as temp:
        before_path = Path(temp) / "before"
        after_path = Path(temp) / "after"
        write_fixtures(before_path)
        write_fixtures(after_path, improvement=2.5)
        before = load_runs(before_path)
        after = load_runs(after_path)
        summary = summary_table(before)
        assert "| B1 | 12.00 | 16.00 | 20.00 | 212.00 |" in summary
        assert "| B5 GTX 1650 | 1012.00 |" in summary
        assert "| B5 UHD 630 | 1012.00 |" in summary
        diff = diff_table(before, after)
        assert "| B1 | p95 frame time (ms) | 16.00 | 13.50 | -2.50 |" in diff
        assert "| B4 | Draw calls/frame | 212.00 | 212.00 | +0.00 |" in diff
        assert "| B5 UHD 630 | Startup (ms) | 1012.00 | 1012.00 | +0.00 |" in diff
        cli = subprocess.run(
            [sys.executable, str(Path(__file__).with_name("perf_matrix.py")),
             "--diff", str(before_path), str(after_path)],
            check=True, capture_output=True, text=True,
        )
        assert cli.stdout.strip() == diff


def test_incomplete_matrix() -> None:
    with TemporaryDirectory() as temp:
        directory = Path(temp) / "incomplete"
        write_fixtures(directory)
        (directory / "B3-2.json").unlink()
        try:
            load_runs(directory)
        except ValueError as error:
            assert "B3" in str(error)
        else:
            raise AssertionError("accepted an incomplete B3 run set")


def test_mislabeled_run() -> None:
    with TemporaryDirectory() as temp:
        directory = Path(temp) / "mislabeled"
        write_fixtures(directory)
        path = directory / "B1-1.json"
        report = json.loads(path.read_text(encoding="utf-8"))
        report["view"] = "street"
        path.write_text(json.dumps(report), encoding="utf-8")
        try:
            load_runs(directory)
        except ValueError as error:
            assert "adapter or view does not match B1" in str(error)
        else:
            raise AssertionError("accepted a street run labeled B1")


if __name__ == "__main__":
    test_medians_and_diff()
    test_incomplete_matrix()
    test_mislabeled_run()
    print("PASS test_perf_matrix")
