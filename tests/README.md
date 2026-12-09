# Shared tests and headless validation

- **Integration tests and validation runner:** owned by R1 under `tests/integration/` and `tools/validate_godot.py`.
- **Module unit tests:** owned by each module owner beside their implementation (`game/<module>/**/tests/test_*.gd`).
- **Acceptance scenarios:** maintained by R5 under `docs/qa/`.

## Local validation commands

Run static repository structure validation:

```bash
python3 tools/validate_structure.py
```

Run the single headless Godot 4.7.2 validation command (same command executed in CI):

```bash
python3 tools/validate_godot.py
```

If `godot` is not on `PATH`, pass the binary path explicitly or set `GODOT_PATH`:

```bash
python3 tools/validate_godot.py --godot /path/to/Godot_v4.7.2-stable_linux.x86_64
# or
GODOT_PATH=/path/to/Godot_v4.7.2-stable_linux.x86_64 python3 tools/validate_godot.py
```

### What `tools/validate_godot.py` verifies

1. **Project import:** runs `godot --headless --path . --import` with a bounded timeout (`--import-timeout`, default `120s`).
2. **Module scene smoke checks:** opens every `res://game/**/*.tscn` scene headlessly for a bounded frame count (`--quit-after`, default `60` frames) and timeout (`--scene-timeout`, default `20s`).
3. **Executable GDScript tests:** runs every `test_*.gd` script under `game/` and `tests/` via `godot --headless --path . -s res://...` with a bounded timeout (`--test-timeout`, default `20s`).
4. **Strict error detection:** fails if any command exits non-zero, times out, or logs `SCRIPT ERROR:`, `SHADER ERROR:`, `USER ERROR:`, `ERROR:`, or test failure lines (a line starting with uppercase `FAIL` or `FAILED` followed by `:`, whitespace, or end of line) in combined `stdout`/`stderr`, even when Godot exits with code `0`. Intentional `WARNING:` lines do not fail the run.
5. **Timeouts:** a step that does not exit within its timeout is killed and reported as `TIMEOUT after <n>s`. A failed `assert()` in a `-s` script halts in the debugger and never exits, so it surfaces as a timeout. After `--max-timeouts` (default `3`) timeouts, remaining scenes/tests are reported as `NOT RUN` instead of being launched, so several hangs cannot exhaust the CI job budget (`0` disables the cap).

### Test script convention: failure = `quit(1)`

A `test_*.gd` script (`extends SceneTree`) **must** signal failure by calling `quit(1)` (any non-zero code) and success with `quit(0)`. The exit code is the contract. The `FAIL`/`FAILED` line match is only a safety net for scripts that print a failure but forget the exit code; do not rely on it, and do not use `assert()` for test checks (it hangs headless runs until the timeout).

```gdscript
extends SceneTree

func _initialize() -> void:
	if 1 + 1 != 2:
		printerr("FAILED test_math: 1 + 1 != 2")
		quit(1)
		return
	print("PASS test_math")
	quit(0)
```

## Running a single integration test

`tools/validate_godot.py` already runs every `test_*.gd` script. To iterate on one test, run it directly:

- **World interaction & FPS controller (`#44`):**
  ```bash
  godot --headless --path . -s res://tests/integration/test_world_interaction.gd
  ```

## Excluding a scene under construction

If a specific `.tscn` scene is actively under construction and cannot yet open standalone, exclude only that scene with a mandatory non-empty issue/reason. Exclusions never suppress errors in other scenes and never skip `test_*.gd` scripts.

1. **In-scene marker (usable by module owners inside `game/<module>/`):**
   Add root node metadata `headless_skip` in the `.tscn` file (or via the Godot Inspector under *Node → Metadata*):
   ```ini
   metadata/headless_skip = "WIP #45: waiting for contract wiring"
   ```
   This metadata is the only supported in-scene marker. Comment lines (e.g. `; headless-skip:`) are not honored, because the Godot editor drops them when the scene is re-saved.
2. **CLI flag for local runs (or `EXCLUDED_SCENES` in `tools/validate_godot.py`):**
   ```bash
   python3 tools/validate_godot.py --exclude-scene res://game/world/wip_room.tscn="WIP #46"
   ```

Every excluded scene is explicitly reported as `SKIP [scene] <res_path> (<reason>)`. An exclusion with an empty reason fails validation, and an `--exclude-scene` (or `EXCLUDED_SCENES`) target that does not match an existing `res://game/**/*.tscn` scene is an error (exit code `2`).

## Integration tests

`tools/validate_godot.py` runs every script below as part of step 3. To run one on its own:

- **HUD mounting and vitals wiring (#45):** `main.tscn` mounts R4's HUD in `PresentationMount` and a `VitalsState` change shows up in it (values, stress tint, rebinding, teardown). Contract doubles cover the effective capacity and the `bar_changed` stub signal.
  ```bash
  godot --headless --path . -s res://tests/integration/test_hud_vitals_composition.gd
  ```

## Runner regression tests

Run the deterministic regression suite for `tools/validate_godot.py` (false-green `ERROR:`/`SCRIPT ERROR:` detection, warning tolerance, `FAIL`/`FAILED` line detection, timeout enforcement and budget, and scene exclusion validation):

```bash
python3 -m unittest discover -s tests/integration -v
```
