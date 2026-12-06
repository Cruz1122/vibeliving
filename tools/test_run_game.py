"""Unit tests for the cross-platform discrete-GPU launcher (tools/run_game.sh)."""
from __future__ import annotations

import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUN_GAME_SH = ROOT / "tools" / "run_game.sh"


def _make_stub_godot(path: Path) -> None:
    path.write_text(
        f"#!{sys.executable}\n"
        "import json, os, sys\n"
        "keys = [\n"
        "    '__NV_PRIME_RENDER_OFFLOAD',\n"
        "    '__GLX_VENDOR_LIBRARY_NAME',\n"
        "    '__VK_LAYER_NV_optimus',\n"
        "    'DRI_PRIME',\n"
        "    'PRIME_RUN_USED',\n"
        "    'TASKSET_ARGS',\n"
        "]\n"
        "print(json.dumps({\n"
        "    'argv': sys.argv[1:],\n"
        "    'env': {k: os.environ.get(k) for k in keys},\n"
        "}))\n",
        encoding="utf-8",
    )
    path.chmod(path.stat().st_mode | stat.S_IXUSR)


def _add_drm_card(
    drm_dir: Path,
    card_name: str,
    vendor: str,
    boot_vga: str,
    pci_slot: str = "",
) -> None:
    dev = drm_dir / card_name / "device"
    dev.mkdir(parents=True, exist_ok=True)
    (dev / "vendor").write_text(f"{vendor}\n", encoding="utf-8")
    (dev / "boot_vga").write_text(f"{boot_vga}\n", encoding="utf-8")
    if pci_slot:
        (dev / "uevent").write_text(f"PCI_SLOT_NAME={pci_slot}\n", encoding="utf-8")


@unittest.skipUnless(os.name == "posix", "POSIX bash launcher tests")
class RunGameLauncherTests(unittest.TestCase):
    def _run_launcher(
        self,
        drm_dir: Path,
        args: list[str] | None = None,
        extra_env: dict[str, str] | None = None,
        with_prime_run: bool = False,
        with_taskset_stub: bool = False,
    ) -> subprocess.CompletedProcess[str]:
        tmp_bin = drm_dir.parent / "bin"
        tmp_bin.mkdir(exist_ok=True)
        for tool in ("awk", "bash", "dirname", "env", "tr", "uname"):
            resolved = shutil.which(tool)
            if resolved:
                link = tmp_bin / tool
                if not link.exists():
                    link.symlink_to(resolved)

        godot_stub = tmp_bin / "fake-godot"
        _make_stub_godot(godot_stub)

        if with_prime_run:
            prime = tmp_bin / "prime-run"
            prime.write_text(
                "#!/usr/bin/env bash\n"
                "export PRIME_RUN_USED=1\n"
                'exec "$@"\n',
                encoding="utf-8",
            )
            prime.chmod(prime.stat().st_mode | stat.S_IXUSR)

        if with_taskset_stub:
            taskset = tmp_bin / "taskset"
            taskset.write_text(
                "#!/usr/bin/env bash\n"
                'export TASKSET_ARGS="$1 $2"\n'
                "shift 2\n"
                'exec "$@"\n',
                encoding="utf-8",
            )
            taskset.chmod(taskset.stat().st_mode | stat.S_IXUSR)

        env = {
            "PATH": str(tmp_bin),
            "GODOT_PATH": str(godot_stub),
            "VIBELIVING_DRM_DIR": str(drm_dir),
        }
        if extra_env:
            env.update(extra_env)

        return subprocess.run(
            ["bash", str(RUN_GAME_SH), *(args or [])],
            cwd=str(ROOT),
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )

    def test_single_gpu_amd_does_not_force_offload_or_cpu_pinning(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            drm = Path(tmp) / "drm"
            _add_drm_card(drm, "card0", "0x1002", "1", "0000:03:00.0")
            proc = self._run_launcher(drm, with_taskset_stub=True)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            payload = json.loads(proc.stdout)
            self.assertEqual(payload["argv"], ["--path", str(ROOT), "res://game/app/main.tscn"])
            self.assertIsNone(payload["env"]["__NV_PRIME_RENDER_OFFLOAD"])
            self.assertIsNone(payload["env"]["__GLX_VENDOR_LIBRARY_NAME"])
            self.assertIsNone(payload["env"]["DRI_PRIME"])
            self.assertIsNone(payload["env"]["TASKSET_ARGS"])

    def test_hybrid_intel_and_nvidia_without_prime_run_exports_offload_vars(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            drm = Path(tmp) / "drm"
            _add_drm_card(drm, "card0", "0x10de", "0", "0000:01:00.0")
            _add_drm_card(drm, "card1", "0x8086", "1", "0000:00:02.0")
            proc = self._run_launcher(drm, with_prime_run=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            payload = json.loads(proc.stdout)
            self.assertEqual(payload["env"]["__NV_PRIME_RENDER_OFFLOAD"], "1")
            self.assertEqual(payload["env"]["__GLX_VENDOR_LIBRARY_NAME"], "nvidia")
            self.assertEqual(payload["env"]["__VK_LAYER_NV_optimus"], "NVIDIA_only")
            self.assertIsNone(payload["env"]["DRI_PRIME"])

    def test_hybrid_intel_and_nvidia_uses_prime_run_when_available(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            drm = Path(tmp) / "drm"
            _add_drm_card(drm, "card0", "0x10de", "0", "0000:01:00.0")
            _add_drm_card(drm, "card1", "0x8086", "1", "0000:00:02.0")
            proc = self._run_launcher(drm, with_prime_run=True)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            payload = json.loads(proc.stdout)
            self.assertEqual(payload["env"]["PRIME_RUN_USED"], "1")

    def test_hybrid_intel_and_amd_sets_mesa_dri_prime_by_pci_slot(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            drm = Path(tmp) / "drm"
            _add_drm_card(drm, "card0", "0x8086", "1", "0000:00:02.0")
            _add_drm_card(drm, "card1", "0x1002", "0", "0000:03:00.0")
            proc = self._run_launcher(drm)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            payload = json.loads(proc.stdout)
            self.assertEqual(payload["env"]["DRI_PRIME"], "pci-0000_03_00_0")
            self.assertIsNone(payload["env"]["__NV_PRIME_RENDER_OFFLOAD"])

    def test_igpu_mode_clears_nvidia_offload_and_sets_dri_prime_zero(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            drm = Path(tmp) / "drm"
            _add_drm_card(drm, "card0", "0x10de", "0", "0000:01:00.0")
            _add_drm_card(drm, "card1", "0x8086", "1", "0000:00:02.0")
            proc = self._run_launcher(
                drm,
                extra_env={
                    "VIBELIVING_GPU": "igpu",
                    "__NV_PRIME_RENDER_OFFLOAD": "1",
                    "__GLX_VENDOR_LIBRARY_NAME": "nvidia",
                },
            )
            self.assertEqual(proc.returncode, 0, proc.stderr)
            payload = json.loads(proc.stdout)
            self.assertEqual(payload["env"]["DRI_PRIME"], "0")
            self.assertIsNone(payload["env"]["__NV_PRIME_RENDER_OFFLOAD"])
            self.assertIsNone(payload["env"]["__GLX_VENDOR_LIBRARY_NAME"])

    def test_opt_in_cpu_set_and_flag_forwarding(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            drm = Path(tmp) / "drm"
            _add_drm_card(drm, "card0", "0x8086", "1", "0000:00:02.0")
            proc = self._run_launcher(
                drm,
                args=["--verbose"],
                extra_env={"VIBELIVING_CPU_SET": "4-7"},
                with_taskset_stub=True,
            )
            self.assertEqual(proc.returncode, 0, proc.stderr)
            payload = json.loads(proc.stdout)
            self.assertEqual(payload["env"]["TASKSET_ARGS"], "-c 4-7")
            self.assertEqual(
                payload["argv"],
                ["--path", str(ROOT), "--verbose", "res://game/app/main.tscn"],
            )

    def test_unknown_gpu_mode_fails_with_exit_code_2(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            drm = Path(tmp) / "drm"
            proc = self._run_launcher(drm, extra_env={"VIBELIVING_GPU": "bogus"})
            self.assertEqual(proc.returncode, 2)
            self.assertIn("Unknown VIBELIVING_GPU value", proc.stderr)


if __name__ == "__main__":
    unittest.main()
