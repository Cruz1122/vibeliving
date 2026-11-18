# VibeLiving repository tools

Owned by **R1 (`@Cruz1122`)**. Scripts in this directory automate static validation and reproducible project builds without modifying host system state or committing generated artifacts.

## 1. Repository structure validation

Run before opening any Pull Request:

```bash
python3 tools/validate_structure.py
```

## 2. Reproducible Windows Desktop export (`#60`)

The root [`export_presets.cfg`](../export_presets.cfg) defines a single reproducible preset:

- **Preset name:** `Windows Desktop`
- **Platform / Architecture:** `Windows Desktop` (`x86_64`)
- **Engine version:** Godot `4.7.2-stable` (`GL Compatibility`)
- **Default output path:** `build/windows/VibeLiving.exe` (with `VibeLiving.pck` and `VibeLiving.console.exe` alongside it; `/build/`, `/dist/`, and `/exports/` are ignored by `.gitignore`)
- **Cross-platform determinism:** `application/modify_resources=false` and `codesign/enable=false` so Linux/macOS/CI headless exports do not depend on `rcedit`, Wine, or signing certificates, and no encryption keys or credentials are stored in version control.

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
- The preset `exclude_filter` drops tests plus dev-only scenes not reachable from `res://game/app/main.tscn` (`game/presentation/_stubs/`, `menus_playground`, `theme_gallery`). Inspect the pack contents with `godot --headless --path . --export-pack "Windows Desktop" /tmp/check.pck` (no templates needed).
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

- Currently, the repository contains **zero `.blend` files**, so headless imports and exports require **only** Godot `4.7.2-stable` and its export templates.
- When 3D world assets (`game/world/`) are committed as `.blend` source files in future tasks, Godot 4.7's native `.blend` importer invokes **`blender --background --python ...`** whenever a `.blend` file has not yet been imported into `.godot/imported/` (such as in a clean checkout or CI runner).
- `tools/export_windows.py` automatically checks `game/` for `.blend` files and fails fast with a clear diagnostic if `.blend` files are present without `blender` (Blender `>= 3.0`) on `PATH`. If the workflow in `.github/workflows/export_windows.yml` is run after `.blend` files are added, install `blender` in the runner step before invoking `tools/export_windows.py`.

### Manual GitHub Actions build workflow

[`.github/workflows/export_windows.yml`](../.github/workflows/export_windows.yml) (`Windows desktop export`) can be triggered manually via `workflow_dispatch` on GitHub to build and upload the `VibeLiving-windows-x86_64-<mode>` downloadable artifact for QA/Sprint Review without creating a GitHub Release or tagging `main`.

### Official references

- [Exporting for Windows — Godot Stable Docs](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_windows.html)
- [Exporting projects (CLI / headless) — Godot Stable Docs](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html)
- [Importing 3D scenes (Blender `.blend` import) — Godot Stable Docs](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/import_configuration.html)
- [Godot `4.7.2-stable` builds release](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)
