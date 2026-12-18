# VibeLiving repository tools

Owned by **R1 (`@Cruz1122`)**. Scripts in this directory automate static validation and reproducible project builds without modifying host system state or committing generated artifacts.

## 1. Repository structure validation

Run before opening any Pull Request:

```bash
python3 tools/validate_structure.py
```

Besides the module/ownership/name checks, this script also enforces the itch.io page
draft: `docs/release/itch_page.md` must exist and must not reveal the ending (no
Admiria, 14-day interval, or D2). The rule lives in `check_itch_page` and is covered
by `tools/test_validate_structure.py`.

It also checks the tracked files (`git ls-files`):

- **Asset licences** (`check_asset_licenses`): every folder under `game/` that holds a `.glb`, `.blend`, `.png`, `.ogg` or `.wav` must have its own `LICENSES.md`, or a parent `LICENSES.md` that names the folder path (for example `game/world/LICENSES.md`).
- **Orphan `.uid` files** (`check_orphan_uid_files`): a tracked `<file>.uid` needs the tracked `<file>` next to it.

It also prints a warning, without failing, for each `game/app` script over 1500 lines
(`check_line_budget`, ADR-0006 `docs/adr/0006_session_flow_extraction.md`).

## 1b. Gameplay frame benchmark

```bash
XDG_DATA_HOME="$HOME/.cache/vl-bench" prime-run godot --windowed --path . \
  -s res://tools/benchmark_fps.gd -- --windowed --view office --preset high \
  --expect-adapter 'GTX 1650' --width 1920 --height 1080 --hour 12 \
  --seconds 20 --warmup 5 --max-p95-ms 16.7 --out /tmp/bench.json
```

The report gives the physical window, UI canvas, and effective 3D render size (`window × render_scale`). The default `spawn` view measures gameplay at the spawn camera. The `office` and `street` views lock to fixed poses after setup. Use `--trace-out /tmp/frames.csv` for individual frames.

Run [B1–B5](../docs/qa/performance.md#b1b5-commands) three times for acceptance. B1 and B2 cover the office and street on GTX 1650 high. B3 and B4 cover those views on UHD 630 auto. B5 uses the startup time from B1 and B3. The office p95 targets are **16.7 ms** on GTX 1650 and **33.3 ms** on UHD 630. Float the window on tiling compositors and use an idle machine.

Run the full set with `python3 tools/perf_matrix.py --set acceptance --runs 3 --out /tmp/vl-after`. Compare two result directories with `python3 tools/perf_matrix.py --diff /tmp/vl-before /tmp/vl-after`.

Use [the A/B runner](../docs/qa/performance.md#attribute-frame-cost-with-interleaved-conditions) to compare reversible conditions with adjacent baseline blocks. Each run includes a `noop` control.

## 2. Reproducible Windows Desktop export (`#60`)

The root [`export_presets.cfg`](../export_presets.cfg) defines a single reproducible preset:

- **Preset name:** `Windows Desktop`
- **Platform / Architecture:** `Windows Desktop` (`x86_64`)
- **Engine version:** Godot `4.7.2-stable` (`GL Compatibility`)
- **Default output path:** `build/windows/VibeLiving.exe` (with `VibeLiving.pck` alongside it, plus `VibeLiving.console.exe` in debug exports only, `debug/export_console_wrapper=1`; `/build/`, `/dist/`, and `/exports/` are ignored by `.gitignore`)
- **Cross-platform determinism:** `application/modify_resources=true` (icon `tools/packaging/app_icon.png`, file/product version `1.1.0`; Godot 4.7.2 patches the PE resources natively, verified on a Linux headless export, no `rcedit` or Wine) and `codesign/enable=false` so exports do not depend on signing certificates, and no encryption keys or credentials are stored in version control.

### Single documented local command

Once Godot `4.7.2-stable` and its matching `4.7.2.stable` Windows export templates are installed (or pointed to via `XDG_DATA_HOME` / `--templates-dir`, see below), build the Windows executable and optional `.zip` bundle with:

```bash
python3 tools/export_windows.py --package-zip
```

Useful flags:

- `python3 tools/export_windows.py --check-preset`: validates `export_presets.cfg` and output path safety without requiring local export templates.
- `python3 tools/export_windows.py --check-only`: verifies the Godot `4.7.2-stable` binary, `export_presets.cfg`, safe output path, and installed `4.7.2.stable` Windows export templates without running the export.
- `python3 tools/export_windows.py --godot /path/to/godot --output build/windows/VibeLiving.exe`: runs the headless release export.
- `python3 tools/export_windows.py --mode debug`: exports using `--export-debug` instead of `--export-release`.
- `python3 tools/export_windows.py --templates-dir /tmp/vibeliving-godot-data/godot/export_templates/4.7.2.stable` (or `GODOT_TEMPLATES_DIR=...`): Linux/BSD only. The path must end with `godot/export_templates/4.7.2.stable`; the script derives `XDG_DATA_HOME` from it for the Godot process and rejects any other layout, because Godot has no flag to point at arbitrary template directories.
- Template discovery checks exactly the one directory the spawned Godot will search for the given environment (`$XDG_DATA_HOME` when absolute, otherwise `~/.local/share`; `%APPDATA%\Godot` on Windows; `~/Library/Application Support/Godot` on macOS). Self-contained Godot installs (`._sc_`/`_sc_` next to the binary) are not supported.
- Before exporting, previous `VibeLiving.exe`, `VibeLiving.pck`, and `VibeLiving.console.exe` at the output path are deleted, so artifact verification never passes on stale files.
- The preset `exclude_filter` drops tests, tools, docs, every `*_playground.tscn`/`*_playground.gd`, `*playtest*`, `playtest_assets/`, `playground_backdrop`, and `theme_gallery`. After every export, `export_demo.verify_exported_artifacts()` reads the pack directory and fails if a forbidden path slipped in (`verify_pck_excludes`). Inspect the pack contents with `godot --headless --path . --export-pack "Windows Desktop" /tmp/check.pck` (no templates needed).
- `python3 -m unittest tools/test_export_windows.py -v`: runs unit tests for preset, version, path, and template validation.

### Installing Godot `4.7.2-stable` export templates

Godot requires exact version-matched export templates (`4.7.2.stable`). Official archive:

- **URL:** `https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz`
- **SHA-512 (`SHA512-SUMS.txt`):** `ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079`

Standard per-user template locations searched by Godot `4.7.2-stable`:

- **Linux:** `${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable/`
- **Windows:** `%APPDATA%\Godot\export_templates\4.7.2.stable\`
- **macOS:** `~/Library/Application Support/Godot/export_templates/4.7.2.stable/`

To extract only the Windows `x86_64` templates into a task-local cache (for example `/tmp/vibeliving-godot-data`) without altering your permanent user directory:

```bash
curl --fail --location --retry 3 \
  'https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz' \
  --output /tmp/godot_templates.tpz
echo "ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079  /tmp/godot_templates.tpz" | sha512sum -c -
mkdir -p /tmp/vibeliving-godot-data/godot/export_templates/4.7.2.stable
unzip -q -j /tmp/godot_templates.tpz \
  "templates/version.txt" \
  "templates/windows_*_x86_64*.exe" \
  -d /tmp/vibeliving-godot-data/godot/export_templates/4.7.2.stable
XDG_DATA_HOME=/tmp/vibeliving-godot-data python3 tools/export_windows.py --package-zip
```

### Blender (`.blend`) asset dependency note

- The world directory keeps the `.blend` authoring sources. The game uses Godot scenes and imported runtime assets, and `project.godot` disables direct Blender import.
- The export runner requires Blender on `PATH` when the project imports `.blend` files. If direct import is enabled, install Blender 3.0 or later on every export host, including CI.

### Manual GitHub Actions build workflow

[`.github/workflows/export_windows.yml`](../.github/workflows/export_windows.yml) (`Windows desktop export`) can be triggered manually via `workflow_dispatch` on GitHub to build and upload the `VibeLiving-windows-x86_64-<mode>` downloadable artifact for QA/Sprint Review without creating a GitHub Release or tagging `main`.

### Official references

- [Exporting for Windows — Godot Stable Docs](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_windows.html)
- [Exporting projects (CLI / headless) — Godot Stable Docs](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html)
- [Importing 3D scenes (Blender `.blend` import) — Godot Stable Docs](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/import_configuration.html)
- [Godot `4.7.2-stable` builds release](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)

## 3. Reproducible Linux x86_64 export (`#101`)

Same flow as the Windows export, driven by the shared script [`export_demo.py`](export_demo.py). `tools/export_windows.py` remains as a backward-compatible wrapper for `tools/export_demo.py --platform windows`.

- **Preset name:** `Linux` (`platform="Linux"`, `x86_64`), with the same `export_filter`, `include_filter`, and `exclude_filter` as `Windows Desktop` (dev-only scenes and tests excluded).
- **Default output:** `build/linux/VibeLiving.x86_64` plus `build/linux/VibeLiving.pck` (gitignored `/build/`). No console wrapper is produced on Linux.
- **Required templates:** `linux_release.x86_64` (release) or `linux_debug.x86_64` (debug) from the same official `4.7.2.stable` archive listed above, in `${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable/` together with `version.txt`.

Install only the Linux templates (per-user, no root):

```bash
curl --fail --location --retry 3 \
  'https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz' \
  --output /tmp/godot_templates.tpz
echo "ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079  /tmp/godot_templates.tpz" | sha512sum -c -
mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable"
unzip -q -j /tmp/godot_templates.tpz \
  "templates/version.txt" "templates/linux_*.x86_64" \
  -d "${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable"
rm /tmp/godot_templates.tpz
```

Build (validation, stale-output cleanup, ELF/GDPC header checks, and `chmod +x` on the binary are done by the script):

```bash
python3 tools/export_demo.py --platform linux                # release
python3 tools/export_demo.py --platform linux --mode debug   # debug template
python3 tools/export_demo.py --platform linux --check-only   # prerequisites only
python3 tools/export_demo.py --platform linux --package-zip  # also build/linux/VibeLiving-linux-x86_64.zip
```

`--godot`, `--output` (must end with `.x86_64`), `--templates-dir`/`GODOT_TEMPLATES_DIR`, and `--check-preset` behave exactly as for Windows.

Run the demo (keep `VibeLiving.pck` next to the binary):

```bash
chmod +x build/linux/VibeLiving.x86_64   # only needed if the bit was lost (e.g. copied via a non-POSIX filesystem)
./build/linux/VibeLiving.x86_64                         # windowed
./build/linux/VibeLiving.x86_64 --headless --quit-after 120   # smoke test, exits 0
```

The `.zip` produced by `--package-zip` stores Unix permissions, so `unzip` restores the executable bit. Distribution packaging (AppImage, Flatpak, `.deb`) is out of scope without an ADR.

### Offline Day 1 and cross-platform save (`#114`)

`tests/integration/test_export_smoke_offline.gd` plays the whole Day 1 flow (title menu, intro, intro contract, laptop, delivery, sleep), writes the Day 2 save, reloads it through the title screen, and removes it. Run it inside an empty network namespace so any accidental network dependency fails:

```bash
# Unprivileged user+net namespace; use `sudo unshare --net` when the kernel forbids it.
unshare --user --net godot --headless --path . \
  --script res://tests/integration/test_export_smoke_offline.gd
# Keep the save for a cross-platform check, then load it in a second process.
unshare --user --net godot --headless --path . \
  --script res://tests/integration/test_export_smoke_offline.gd -- --write-save=/tmp/vl_linux_day1.save
unshare --user --net godot --headless --path . \
  --script res://tests/integration/test_export_smoke_offline.gd -- --verify-save=/tmp/vl_linux_day1.save
```

The save is UTF-8 text (`vibeliving.save` JSON header plus a Base64 Variant payload) and never stores an absolute path, so the same file loads on Windows. To check it with the exported Windows build under Wine, copy it to the game's Windows user directory and start the build; the title screen shows **Continuar**:

```bash
WINEPREFIX=/tmp/vibeliving-wine-smoke wineboot --init
mkdir -p "$WINEPREFIX/drive_c/users/$USER/AppData/Roaming/Godot/app_userdata/VibeLiving"
cp /tmp/vl_linux_day1.save \
  "$WINEPREFIX/drive_c/users/$USER/AppData/Roaming/Godot/app_userdata/VibeLiving/save_game.save"
WINEPREFIX=/tmp/vibeliving-wine-smoke wine build/windows/VibeLiving.console.exe
```

The manual Linux workflow runs both offline passes and the exported binary, and uploads `vl_linux_day1.save` next to the demo zip. The manual Windows workflow audits the pack and uploads the Windows artifact; the cross-platform save check above is the manual acceptance step for `#114`.

Unit tests for the Linux target: `python3 -m unittest tools/test_export_demo.py -v`.

The manual workflow [`.github/workflows/export_linux.yml`](../.github/workflows/export_linux.yml) (`Linux desktop export`, `workflow_dispatch`) builds and uploads the `VibeLiving-linux-x86_64-<mode>` artifact.

- [Exporting for Linux — Godot Stable Docs](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_linux.html)

## 4. Requirements catalog scripts (`#108`)

[`tools/requirements/`](requirements/README.md) holds the three scripts that write and check the generated parts of the requirements catalog in `docs/design/requirements/`:

```bash
python3 -I tools/requirements/decisions.py docs/design/requirements
python3 -I tools/requirements/trace.py <gdd.txt> docs/design/requirements --write
python3 -I tools/requirements/balance.py docs/design/requirements/18_balance_baseline.md
```

`<gdd.txt>` is the GDD v1.1.0 as plain text, which is not in the repository. See [`requirements/README.md`](requirements/README.md) for inputs, run order, and failure modes.
