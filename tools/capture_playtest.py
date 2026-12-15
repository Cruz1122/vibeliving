#!/usr/bin/env python3
"""Start the normal game and record engine, process, and GPU timing for this run."""

import csv
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time

PROJECT = Path(__file__).resolve().parents[1]
CPU = Path("/sys/devices/system/cpu")
SUPPLY = Path("/sys/class/power_supply")
SENSOR = Path("/sys/class/hwmon")
GPU_FIELDS = (
    "timestamp,index,name,utilization.gpu,utilization.memory,temperature.gpu,"
    "power.draw,clocks.current.graphics,pstate,clocks_event_reasons.active,"
    "clocks_event_reasons.hw_thermal_slowdown,clocks_event_reasons.hw_power_brake_slowdown"
)


def read(path):
    try:
        return path.read_text().strip()
    except OSError:
        return ""


def sensor_paths():
    paths = {}
    for name in sorted(SENSOR.glob("hwmon*/name")):
        driver = read(name)
        if driver == "coretemp":
            package = next(
                (label for label in name.parent.glob("temp*_label")
                 if read(label).startswith("Package id")),
                None,
            )
            if package is not None:
                paths["cpu_millicelsius"] = package.with_name(package.name.replace("_label", "_input"))
        if driver == "asus":
            paths["fan_rpm"] = name.with_name("fan1_input")
    return paths


def collect_system(game, destination):
    cpu_clocks = {f"{path.parent.parent.name}_khz": path
                  for path in sorted(CPU.glob("cpu[0-9]*/cpufreq/scaling_cur_freq"))}
    throttle = CPU / "cpu0/thermal_throttle"
    paths = {
        **cpu_clocks,
        **sensor_paths(),
        "package_throttle_count": throttle / "package_throttle_count",
        "package_throttle_total_ms": throttle / "package_throttle_total_time_ms",
        "ac_online": SUPPLY / "ACAD/online",
        "battery_status": SUPPLY / "BAT1/status",
        "platform_profile": Path("/sys/firmware/acpi/platform_profile"),
    }
    scheduler = Path(f"/proc/{game.pid}/schedstat")
    with destination.open("w", buffering=1) as output:
        writer = csv.writer(output)
        writer.writerow(["unix_us", "main_cpu_ns", "main_runnable_wait_ns", *paths])
        while game.poll() is None:
            stamp = time.time_ns() // 1000
            stats = read(scheduler).split()
            if len(stats) >= 2:
                writer.writerow([stamp, *stats[:2], *(read(path) for path in paths.values())])
            time.sleep(0.2)


def collect_output(game, destination):
    with destination.open("w", buffering=1) as output:
        for line in game.stdout:
            print(f"{time.time_ns() // 1000} {line}", end="", file=output)
            print(line, end="", flush=True)


def main():
    godot = shutil.which("godot") or str(Path.home() / ".local/bin/godot")
    cache = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "vibeliving-playtest"
    cache.mkdir(parents=True, exist_ok=True)
    capture = Path(tempfile.mkdtemp(prefix="run-", dir=cache))
    env = {
        **os.environ,
        "VIBELIVING_CAPTURE_DIR": str(capture),
        "__NV_PRIME_RENDER_OFFLOAD": "1",
        "__GLX_VENDOR_LIBRARY_NAME": "nvidia",
        "__VK_LAYER_NV_optimus": "NVIDIA_only",
    }
    with (capture / "nvidia.csv").open("w") as gpu_log, (capture / "nvidia-errors.log").open("w") as gpu_errors:
        gpu = None
        if shutil.which("nvidia-smi") and "--headless" not in sys.argv[1:]:
            gpu = subprocess.Popen(
                ["nvidia-smi", f"--query-gpu={GPU_FIELDS}", "--format=csv,nounits", "--loop-ms=500"],
                stdout=gpu_log,
                stderr=gpu_errors,
                start_new_session=True,
            )
        try:
            print(f"Captura activa en {capture}", flush=True)
            game = subprocess.Popen(
                [godot, "--path", str(PROJECT), "--log-file", str(capture / "engine.log"),
                 *sys.argv[1:], "--", "--startup-trace"],
                env=env,
                cwd=PROJECT,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                errors="replace",
                start_new_session=True,
            )
            log = threading.Thread(target=collect_output, args=(game, capture / "timed-engine.log"))
            log.start()
            try:
                collect_system(game, capture / "system.csv")
            except KeyboardInterrupt:
                game.send_signal(signal.SIGINT)
            finally:
                returncode = game.wait()
                log.join()
            return returncode
        finally:
            if gpu is not None and gpu.poll() is None:
                gpu.terminate()
                gpu.wait()


if __name__ == "__main__":
    sys.exit(main())
