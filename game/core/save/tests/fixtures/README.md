# Save compatibility fixtures

Never regenerate or replace a committed fixture. Add a new full-game fixture for each release, named `game_v<major>_<minor>_<patch>.save`. Record its source commit and the state that Continue must restore. Keep earlier load tests when adding new fields or providers. A build that adds a provider must still load every committed fixture: the provider keeps its defaults, and the next save rotates the fixture into the backup (`test_save_service.gd`, `tests/integration/test_v1_0_save_compat.gd`).

`save_v1.save` pins the version 1 encoding of the sample providers in `test_save_service.gd`. It also tests byte-for-byte output. Full-game fixtures test what the player gets back, not whether a newer build writes identical bytes.

## VibeLiving 1.0.0

`game_v1_0_0.save` is a day 3 autosave from `daedc03f` running Godot 4.7.2. A scripted session started `game/app/main.tscn`, delivered the intro contract, funded Startup, furnished a workstation, hired a developer, and slept twice. `SessionFlow` and `GameSession` registered all 17 providers.

Continue must restore 08:00, 13,970 lukas, four contract states, and the developer assigned to the desk and active project. Run the test from the repository root:

```sh
python3 tools/validate_godot.py --jobs 2 --kind test --under tests/integration/test_v1_0_save_compat.gd
```
