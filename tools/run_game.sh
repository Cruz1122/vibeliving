#!/usr/bin/env bash
## Runs VibeLiving on the discrete GPU by default on hybrid Linux and Windows PCs.
## On single-GPU systems it runs Godot without forcing offload variables.
##
##   tools/run_game.sh                                  # main scene = playtest (discrete GPU if present)
##   tools/run_game.sh res://game/app/app_root.tscn          # plain session (no playtest seeding)
##   VIBELIVING_GPU=igpu tools/run_game.sh              # prefer integrated GPU
##   VIBELIVING_GPU=default tools/run_game.sh           # leave OS/driver defaults
##   VIBELIVING_CPU_SET=4-7 tools/run_game.sh           # optional CPU affinity (Linux)
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$script_dir/.." && pwd)"

case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*)
		ps_script="$script_dir/run_game.ps1"
		if command -v cygpath >/dev/null 2>&1; then
			ps_script="$(cygpath -w "$ps_script")"
		fi
		exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$ps_script" "$@"
		;;
esac

resolve_godot() {
	local candidate
	for candidate in "${GODOT_PATH:-}" "${GODOT_BIN:-}" godot godot4 Godot_v4.7.2-stable_linux.x86_64; do
		if [[ -n "$candidate" ]] && command -v "$candidate" >/dev/null 2>&1; then
			command -v "$candidate"
			return 0
		fi
	done
	echo "ERROR: Godot executable not found. Set GODOT_PATH, set GODOT_BIN, or add 'godot' to PATH." >&2
	exit 127
}

enable_nvidia_offload() {
	if command -v prime-run >/dev/null 2>&1; then
		runner=(prime-run)
	else
		export __NV_PRIME_RENDER_OFFLOAD=1
		export __GLX_VENDOR_LIBRARY_NAME=nvidia
		export __VK_LAYER_NV_optimus=NVIDIA_only
	fi
}

enable_mesa_offload() {
	local pci_slot="${1:-}"
	if [[ -n "$pci_slot" ]]; then
		export DRI_PRIME="pci-${pci_slot//[:.]/_}"
	else
		export DRI_PRIME=1
	fi
}

detect_discrete_gpu() {
	local drm_dir="${VIBELIVING_DRM_DIR:-/sys/class/drm}"
	local gpu_count=0
	local discrete_vendor=""
	local discrete_pci=""
	local card dev vendor boot_vga pci_slot

	for card in "$drm_dir"/card[0-9]*; do
		[[ -d "$card/device" ]] || continue
		[[ "${card##*/}" == *-* ]] && continue
		dev="$card/device"
		[[ -r "$dev/vendor" ]] || continue
		vendor="$(tr '[:upper:]' '[:lower:]' < "$dev/vendor" | tr -d '[:space:]')"
		[[ -n "$vendor" ]] || continue
		gpu_count=$((gpu_count + 1))

		boot_vga=""
		if [[ -r "$dev/boot_vga" ]]; then
			boot_vga="$(tr -d '[:space:]' < "$dev/boot_vga")"
		fi
		if [[ "$boot_vga" == "0" ]]; then
			pci_slot=""
			if [[ -r "$dev/uevent" ]]; then
				pci_slot="$(awk -F= '$1 == "PCI_SLOT_NAME" { print $2; exit }' "$dev/uevent")"
			fi
			# Prefer an NVIDIA discrete GPU if multiple non-boot cards exist; otherwise first non-boot GPU.
			if [[ -z "$discrete_vendor" || "$vendor" == "0x10de" ]]; then
				discrete_vendor="$vendor"
				discrete_pci="$pci_slot"
			fi
		fi
	done

	if [[ "$gpu_count" -le 1 || -z "$discrete_vendor" ]]; then
		return 0
	fi
	if [[ "$discrete_vendor" == "0x10de" ]]; then
		enable_nvidia_offload
	else
		enable_mesa_offload "$discrete_pci"
	fi
}

godot_bin="$(resolve_godot)"
gpu_raw="${VIBELIVING_GPU:-discrete}"
gpu="$(printf '%s' "$gpu_raw" | tr '[:upper:]' '[:lower:]')"
cpu_set="${VIBELIVING_CPU_SET:-}"
cpu_runner=()
runner=()

if [[ -n "$cpu_set" ]]; then
	if command -v taskset >/dev/null 2>&1; then
		cpu_runner=(taskset -c "$cpu_set")
	else
		echo "WARNING: VIBELIVING_CPU_SET is set, but 'taskset' is not available." >&2
	fi
fi

case "$gpu" in
	""|discrete|high|high_performance)
		detect_discrete_gpu
		;;
	nvidia)
		enable_nvidia_offload
		;;
	amd)
		enable_mesa_offload ""
		;;
	igpu|integrated|intel|power_saving)
		unset __NV_PRIME_RENDER_OFFLOAD __GLX_VENDOR_LIBRARY_NAME __VK_LAYER_NV_optimus
		export DRI_PRIME=0
		;;
	default|auto|system)
		;;
	*)
		echo "ERROR: Unknown VIBELIVING_GPU value '$gpu_raw'. Use 'discrete' (default), 'igpu', 'default', 'nvidia', or 'amd'." >&2
		exit 2
		;;
esac

scene="res://game/app/main.tscn"
if [[ $# -gt 0 && "$1" != -* ]]; then
	scene="$1"
	shift
fi

exec "${cpu_runner[@]}" "${runner[@]}" "$godot_bin" --path "$root" "$@" "$scene"
