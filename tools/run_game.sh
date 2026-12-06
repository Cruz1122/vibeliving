#!/usr/bin/env bash
## Runs VibeLiving on the discrete GPU by default (Linux and Windows Git Bash).
##
##   tools/run_game.sh                                  # main scene
##   tools/run_game.sh res://game/app/model_playtest.tscn
##   VIBELIVING_GPU=intel tools/run_game.sh             # force the iGPU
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

godot_bin="${GODOT_PATH:-${GODOT_BIN:-godot}}"
gpu="${VIBELIVING_GPU:-nvidia}"
cpu_set="${VIBELIVING_CPU_SET:-4-7}"
cpu_runner=()
runner=()
if [[ -n "$cpu_set" ]] && command -v taskset >/dev/null 2>&1 && [[ "$(nproc)" -ge 8 ]]; then
	cpu_runner=(taskset -c "$cpu_set")
fi

if [[ "$gpu" == "nvidia" || "$gpu" == "discrete" ]]; then
	if command -v prime-run >/dev/null 2>&1; then
		runner=(prime-run)
	else
		export __NV_PRIME_RENDER_OFFLOAD=1
		export __GLX_VENDOR_LIBRARY_NAME=nvidia
	fi
fi

scene="res://game/app/main.tscn"
if [[ $# -gt 0 && "$1" != -* ]]; then
	scene="$1"
	shift
fi

exec "${cpu_runner[@]}" "${runner[@]}" "$godot_bin" --path "$root" "$@" "$scene"
