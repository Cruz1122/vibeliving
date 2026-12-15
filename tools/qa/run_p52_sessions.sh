#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export_bin="${VIBELIVING_LINUX_EXPORT:-$root/build/linux/VibeLiving.x86_64}"
slot_runner="${GODOT_SLOT:-$HOME/.local/state/vibeliving-hardening/tools/godot_slot.sh}"
evidence_root="${P52_EVIDENCE_DIR:-/tmp/p52a/sessions}"
seeds=(5201 5202 5203 5204 5205)
session_limit="${P52_SESSION_LIMIT:-${#seeds[@]}}"
read -r screen_width screen_height < <(xdotool getdisplaygeometry)

click_at() {
	local x=$(( $1 * screen_width / 1920 ))
	local y=$(( $2 * screen_height / 1080 ))
	xdotool windowactivate --sync "$window_id"
	xdotool mousemove "$x" "$y" click 1
}

for tool in xdotool grim; do
	command -v "$tool" >/dev/null || { echo "Missing required command: $tool" >&2; exit 127; }
done
[[ -x "$export_bin" ]] || { echo "Linux export not found: $export_bin" >&2; exit 1; }
[[ -x "$slot_runner" ]] || { echo "Godot slot runner not found: $slot_runner" >&2; exit 1; }

mkdir -p "$evidence_root"
runner=()
if command -v prime-run >/dev/null; then
	runner=(prime-run)
fi

for index in "${!seeds[@]}"; do
	session=$((index + 1))
	(( session <= session_limit )) || break
	seed="${seeds[$index]}"
	session_dir="$evidence_root/session-$session"
	xdg_dir="$session_dir/xdg"
	mkdir -p "$session_dir" "$xdg_dir"
	setsid env XDG_DATA_HOME="$xdg_dir" "$slot_runner" "${runner[@]}" "$export_bin" \
		--windowed --seed "$seed" >"$session_dir/runtime.log" 2>&1 &
	process_id=$!
	process_owns_window() {
		local candidate="$1"
		while [[ -n "$candidate" && "$candidate" -gt 1 ]]; do
			[[ "$candidate" == "$process_id" ]] && return 0
			candidate="$(ps -o ppid= -p "$candidate" 2>/dev/null | tr -d '[:space:]')"
		done
		return 1
	}
	find_window() {
		local candidate window_pid
		while read -r candidate; do
			[[ -n "$candidate" ]] || continue
			window_pid="$(xdotool getwindowpid "$candidate" 2>/dev/null || true)"
			if [[ -n "$window_pid" ]] && process_owns_window "$window_pid"; then
				printf '%s\n' "$candidate"
				return 0
			fi
		done < <(xdotool search --onlyvisible --name 'VibeLiving' 2>/dev/null || true)
		return 1
	}
	cleanup() {
		if kill -0 "$process_id" 2>/dev/null; then
			window_id="$(find_window || true)"
			if [[ -n "$window_id" ]]; then
				xdotool windowactivate --sync "$window_id" key Alt+F4 || true
			fi
			for _ in $(seq 1 10); do
				kill -0 "$process_id" 2>/dev/null || break
				sleep 1
			done
			kill -TERM -- "-$process_id" 2>/dev/null || true
			for _ in $(seq 1 5); do
				kill -0 "$process_id" 2>/dev/null || break
				sleep 1
			done
			kill -KILL -- "-$process_id" 2>/dev/null || true
		fi
	}
	interrupt() {
		cleanup
		exit 130
	}
	trap cleanup EXIT
	trap interrupt INT TERM

	window_id=""
	for _ in $(seq 1 120); do
		window_id="$(find_window || true)"
		[[ -n "$window_id" ]] && break
		sleep 1
	done
	[[ -n "$window_id" ]] || { echo "Session $session did not open a window" >&2; exit 1; }
	xdotool windowactivate --sync "$window_id"
	sleep 8
	# New isolated profiles show the content notice before the title screen.
	click_at 960 790
	sleep 3
	grim "$session_dir/01-title.png"
	click_at 960 735
	sleep 12
	grim "$session_dir/02-character-creator.png"
	click_at 1120 1005
	sleep 4
	grim "$session_dir/03-character-appearance.png"
	click_at 1120 1005
	sleep 4
	# The introduction advances on a click after each text panel finishes.
	for _ in $(seq 1 10); do
		click_at 900 960
		sleep 1.5
	done
	sleep 10
	grim "$session_dir/04-first-mission-objective.png"
	xdotool key Tab
	sleep 5
	grim "$session_dir/05-inventory-tutorial.png"
	xdotool key Tab
	sleep 1
	xdotool key p
	sleep 3
	grim "$session_dir/06-phone.png"
	cleanup
	trap - EXIT INT TERM
	wait "$process_id" 2>/dev/null || true
	done
