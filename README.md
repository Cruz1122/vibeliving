<div align="center">

<img src="game/presentation/menus/assets/vibeliving_logo.png" alt="VibeLiving" width="720">

<p><em>You studied five years to end up writing prompts.</em></p>

[![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godot-engine&logoColor=white)](https://godotengine.org/)
[![CI](https://img.shields.io/github/actions/workflow/status/Cruz1122/vibeliving/ci.yml?branch=dev&label=CI)](https://github.com/Cruz1122/vibeliving/actions/workflows/ci.yml)

</div>

VibeLiving is a first-person, single-player management sim for PC. You play a recent computer science graduate who freelances by prompting AI tools, then hires other vibecoders and grows the operation from a Startup into an Enterprise. The delivered app stays essentially the same. The tools get more expensive, and their interfaces get more cluttered.

Money is only one of the resources. The player and each employee have four bars: dopamine, sleep, stress, and rumination. Another contract, a late night, or the phone can move them.

The design intent is in the [game concept](docs/sources/vibeliving_game_concept.md). The repository is the Godot project that implements that loop, not only the pitch.

## Play

Godot **4.7.2 stable** must be on `PATH`, or set `GODOT_PATH`. The project uses the GL Compatibility renderer and a 1920×1080 UI canvas.

```bash
tools/run_game.sh
```

That opens `res://game/app/main.tscn`, the model playtest: a seeded run with shop items already bought, the intro skipped, and a debug console. On Windows, `tools\run_game.cmd` and `tools\run_game.ps1` do the same job. From Git Bash, `tools/run_game.sh` forwards to the PowerShell launcher.

The launchers prefer the discrete GPU on hybrid machines (NVIDIA PRIME or Mesa `DRI_PRIME` on Linux; the per-user High Performance preference on Windows, restored on exit). Single-GPU machines are left alone.

| Variable | Effect |
| --- | --- |
| `VIBELIVING_GPU=igpu` | Prefer the integrated GPU |
| `VIBELIVING_GPU=default` | Leave the OS GPU choice alone |
| `VIBELIVING_CPU_SET=4-7` | Pin the process to those CPUs (Linux) |

The plain session starts at the title menu instead of the seeded playtest:

```bash
tools/run_game.sh res://game/app/app_root.tscn
```

The Startup office playtest skips the walk there. The company already owns Startup, one employee is seated at a desk with a laptop, and a contract is waiting in Crews:

```bash
tools/run_game.sh res://game/app/office_playtest.tscn
```

In the world, the bindings in `project.godot` are:

| Action | Key |
| --- | --- |
| Move | W A S D |
| Look | Mouse |
| Run | Shift |
| Jump | Space |
| Interact | E |
| Use or place the selected item | F |
| Phone | P |
| Inventory | Tab |
| Quick slots | 1–4 |
| Pause | Esc |
| Dismiss a tutorial hint | F1 |

Accept and deliver contracts from the phone's messages. Work at the laptop and press Enter inside the timing zone. Sleep in the bed to save. Startup and Enterprise unlock at their street doors. Buy a computer in Ntronix, place it on a marked office spot, and assign the tool and the employee from Crews. Session wiring, narrative scenes, and the integration test are documented in [game/app/README.md](game/app/README.md).

## Repository

Presentation shows state and emits intents. Gameplay owns the rules. The world owns the 3D scenes. `game/app/` is the only place that connects them. There is no autoload game bus.

```text
game/app/           Session, player, and composition
game/core/          Shared infrastructure (clock, save)
game/gameplay/      Contracts, economy, company, vitals, vibecoding
game/world/         Environments, characters, collisions
game/presentation/  HUD, phone, menus, shop, cinematics
game/content/       Approved design data
docs/               Architecture, contracts, design, workflow
tests/integration/  Cross-module checks
tools/              Launchers, export, and validation
```

Ownership and the review path are in [Roles and file ownership](docs/roles_and_ownership.md). Module boundaries are in [Architecture](docs/architecture.md). Public APIs live under [docs/contracts/](docs/contracts/).

## Checks

Run the structure check before opening a pull request:

```bash
python3 tools/validate_structure.py
```

Import the project, smoke-test scenes, and run every `test_*.gd` script:

```bash
python3 tools/validate_godot.py
```

One integrated freelancer path:

```bash
godot --headless --path . -s res://tests/integration/test_freelancer_run.gd
```

[CI](.github/workflows/ci.yml) runs on `dev` and `main`: the structure check, the runner regression tests under `tests/integration/`, and the Godot slices (scene smokes, tests outside presentation, presentation tests, HUD and cinematics). It uses Python 3.12 and Godot 4.7.2.

## Export

Desktop packages are built locally or from the manual GitHub workflows. Output goes to `build/`, which is gitignored. Both presets need the matching **4.7.2 stable** export templates.

```bash
python3 tools/export_demo.py --platform linux --package-zip
python3 tools/export_windows.py --package-zip
```

`--check-only` validates the binary, the preset, and the templates without exporting. Details, template checksums, and install paths are in [tools/README.md](tools/README.md).

## Contributing

Daily work lands on **`dev`**. Open short-lived branches from it (`feat/<issue>-description`, `fix/<issue>-description`) and target **`dev`**. `main` receives squash merges from `dev` only. Nobody approves their own pull request. Changes to `project.godot`, the root scene, or a public contract need R1 and the affected owners.

Branch rules and the clone steps are in [Git and GitHub workflow](docs/git_and_github.md).
