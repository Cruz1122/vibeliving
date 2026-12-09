<div align="center">

# VibeLiving

<p><em>You studied five years to end up writing prompts.</em></p>

[![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godot-engine&logoColor=white)](https://godotengine.org/)
[![CI](https://img.shields.io/github/actions/workflow/status/Cruz1122/vibeliving/ci.yml?branch=dev&label=CI)](https://github.com/Cruz1122/vibeliving/actions/workflows/ci.yml)

</div>

**VibeLiving** is planned as a first-person, single-player management sim for PC, set in a low-poly 3D world. It satirizes AI-assisted software development, productivity culture, and life inside a tech company.

Play as a recent computer science graduate starting out as a freelance vibecoder with a basic laptop. Find clients, negotiate contracts, and build apps by prompting AI tools. Use your earnings to upgrade equipment, hire other vibecoders, and grow from a solo freelancer into a startup and eventually a large company.

The joke is that your tools get more expensive and their interfaces more cluttered, while the app you deliver stays essentially the same.

## Life between deadlines

Money is only one part of the job. Manage **dopamine, sleep, stress, and rumination** for yourself and your employees. Taking another contract, staying up late, or getting distracted by your phone can affect work and relationships.

The game concept includes:

- **Contracts and reputation:** land jobs, meet deadlines, and reinvest earnings while paying rent and payroll.
- **A growing company:** hire vibecoders, improve the office, and delegate tasks until the operation is automated.
- **First-person daily life:** use computers and phones, shop for supplies, rest, and interact with characters.
- **Sawing meetings:** settle negotiations in a wood-cutting minigame where the player who saws the most wins.
- **Tech-world parodies:** fictional apps such as Crews and LinkedOut, and vibecoding tools that accompany your rise from freelancer to CEO.

## Technology

- **Godot 4.7.2 stable** with the **GL Compatibility** renderer.
- **GDScript** for planned game logic.
- **Python 3** for repository structure validation.
- **Git and GitHub** for version control and collaboration.
- **GitHub Actions** for structural checks, project import, and a headless scene launch.

## Development workflow

On Linux, run `tools/run_game.sh` for the main scene, `tools/run_game.sh res://game/app/model_playtest.tscn` for the 3D test yard, or `tools/run_game.sh res://game/app/office_playtest.tscn` for the Startup office with one hired employee already seated at a desk. On Windows, run `tools\run_game.cmd` (or `tools\run_game.ps1`, or `tools/run_game.sh` from Git Bash). Both launchers auto-select the discrete GPU on hybrid systems (NVIDIA Optimus or Mesa `DRI_PRIME` on Linux, leaving single-GPU systems untouched; Windows per-user High Performance graphics preference restored on exit on Windows). Set `VIBELIVING_GPU=igpu` to prefer the integrated GPU, or `VIBELIVING_GPU=default` to leave OS defaults untouched.

- **Default working and integration branch:** `dev`. Stable release integration branch: `main`.
- Always create short-lived branches off `dev` (for example `feat/<issue>-description` or `fix/<issue>-description`) and open Pull Requests targeting **`dev`** for Code Owner review and CI checks.
- Run local structure validation before opening a Pull Request:
  ```bash
  python3 tools/validate_structure.py
  ```
- See [Git and GitHub workflow](docs/git_and_github.md) and [Roles and file ownership](docs/roles_and_ownership.md) for branch rules, module ownership, and PR conventions.

## Status

The integration build opens at the title menu. Start a Freelancer run, take an offer on the phone, work on the laptop, deliver the project, and sleep to save. The build also includes the Startup and Enterprise progression paths. See the [session controls and integration test](game/app/README.md).

See the [game concept](docs/sources/vibeliving_game_concept.md) for more detail.
