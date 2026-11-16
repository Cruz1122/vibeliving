# Shared tests

Future **integration tests** belong to R1 and live under `tests/integration/`.
Module **unit tests** belong beside their implementation.
R5 maintains acceptance scenarios in `docs/qa/`.
The current check (`tools/validate_structure.py`) validates repository conventions only.

## Running headless integration tests

- **World interaction & FPS controller (`#44`):**
  ```bash
  godot --headless --path . -s res://tests/integration/test_world_interaction.gd
  ```

