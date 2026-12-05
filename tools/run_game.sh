#!/usr/bin/env bash
## Runs VibeLiving on the discrete NVIDIA GPU by default.
##
##   tools/run_game.sh                                  # main scene
##   tools/run_game.sh res://game/app/model_playtest.tscn
##   VIBELIVING_GPU=intel tools/run_game.sh             # force the iGPU
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
gpu="${VIBELIVING_GPU:-nvidia}"
runner=()

if [[ "$gpu" == "nvidia" ]]; then
	if command -v prime-run >/dev/null 2>&1; then
		runner=(prime-run)
	else
		export __NV_PRIME_RENDER_OFFLOAD=1
		export __GLX_VENDOR_LIBRARY_NAME=nvidia
	fi
fi

scene="${1:-res://game/app/main.tscn}"
if [[ $# -gt 0 ]]; then
	shift
fi

exec "${runner[@]}" godot --path "$root" "$@" "$scene"
