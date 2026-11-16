# Shared tests

Future **integration tests** belong to R1 and live under `tests/integration/`.
Module **unit tests** belong beside their implementation.
R5 maintains acceptance scenarios in `docs/qa/`.
The current check (`tools/validate_structure.py`) validates repository conventions only.

## Running headless integration tests

- **HUD `PresentationMount` & Vitals contract composition (`#45`)**:
  ```bash
  godot --headless --path . -s res://tests/integration/test_hud_vitals_composition.gd
  ```
  Verifies that `res://game/app/main.tscn` (`AppRoot`) mounts a HUD node inside `AppRoot/PresentationMount`, synchronizes initial normalized bar values (`dopamine`, `sleep`, `stress`, `rumination`), forwards reactive `bar_changed` updates (including critical `stress = 1.0` state and `[0.0, 1.0]` clamping), and cleanly unbinds/frees without orphan signal errors.
