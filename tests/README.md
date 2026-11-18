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
2. **Module scene smoke checks:** opens every `res://game/**/*.tscn` scene headlessly for a bounded frame count (`--quit-after`, default `60` frames) and timeout (`--scene-timeout`, default `30s`).
3. **Executable GDScript tests:** runs every `test_*.gd` script under `game/` and `tests/` via `godot --headless --path . -s res://...` with a bounded timeout (`--test-timeout`, default `60s`).
4. **Strict error detection:** fails if any command exits non-zero, times out, or logs `SCRIPT ERROR:`, `SHADER ERROR:`, `USER ERROR:`, `ERROR:`, or test `FAIL` lines in combined `stdout`/`stderr`, even when Godot exits with code `0`. Intentional `WARNING:` lines do not fail the run.

## Excluding a scene under construction

If a specific `.tscn` scene is actively under construction and cannot yet open standalone, exclude only that scene with a mandatory non-empty issue/reason. Exclusions never suppress errors in other scenes and never skip `test_*.gd` scripts.

1. **In-scene marker (usable by module owners inside `game/<module>/`):**
   Add root node metadata `headless_skip` in the `.tscn` file (or via the Godot Inspector under *Node → Metadata*):
   ```ini
   metadata/headless_skip = "WIP #45: waiting for contract wiring"
   ```
   Alternatively, place a comment line in the `.tscn` file:
   ```ini
   ; headless-skip: WIP #45 waiting for contract wiring
   ```
2. **CLI flag for local runs (or `EXCLUDED_SCENES` in `tools/validate_godot.py`):**
   ```bash
   python3 tools/validate_godot.py --exclude-scene res://game/world/wip_room.tscn="WIP #46"
   ```

Every excluded scene is explicitly reported as `SKIP [scene] <res_path> (<reason>)`. An exclusion marker with an empty reason fails validation.

## Runner regression tests

Run the deterministic regression suite for `tools/validate_godot.py` (false-green `ERROR:`/`SCRIPT ERROR:` detection, warning tolerance, timeout enforcement, and scene exclusion validation):

```bash
python3 -m unittest discover -s tests/integration -v
```
