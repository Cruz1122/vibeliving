# ADR-0004 — Git LFS 10 MiB exact-path policy and Blender (`.blend`) asset workflow

- Status: **Proposed (pending pull request review by R3 and R4); revisable through a pull request**
- Date: 2026-11-17
- Issue: [#47](https://github.com/Cruz1122/vibeliving/issues/47) (`R1-09`)
- Technical owner: **R1 (`@Cruz1122`)**
- Related issues: `#25` (`R4-20`), `#26` (`R4-21`), `#37` (`R3-01`), `#38` (`R3-02`), `#52` (`R3-03`), `#53` (`R3-04`), `#54` (`R3-05`), `#66` (`R3-07`), `#67` (`R3-08`)

## Context

In VibeLiving, **R3 (`@juanDiegoR63`)** builds 3D environments and low-poly props under `game/world/`, and **R4 (`@GuzGuz0208`)** builds 2D UI, custom cursors, pixel-art sprites, fonts, and audio feedback/music under `game/presentation/`. Both modules commit binary assets alongside Godot `.import` and `.uid` metadata files.

Project clarification and constraints for Sprint 2 (`#47`):

1. **Source 3D models will be Blender `.blend` files:** R3 will author and commit editable `.blend` source models rather than only pre-exported runtime meshes.
2. **10 MiB threshold for Git LFS:** The team wants a simple, deterministic Git LFS policy where only large binary assets at or above **10 MiB (`10 * 1024 * 1024 = 10,485,760` bytes)** are stored in Git LFS, while small binaries (such as 3 KB cursor PNGs, pixel-art sprites, short UI sound effects, and compact low-poly `.blend` props) stay in regular Git.
3. **`.gitattributes` cannot express file-size conditions:** Standard Git attributes (`git-scm.com/docs/gitattributes`) match path globs only; they have no native syntax for `size >= 10 MiB`. Using wildcard LFS rules (such as `*.png filter=lfs...` or `*.blend filter=lfs...`) would send every new or modified 2 KB icon, cursor, or small prop into Git LFS storage and bandwidth quotas. Adding such a rule does not require rewriting history: already-committed blobs stay in regular Git and are only converted to LFS pointers the next time each file is modified and staged, which leaves a mixed pointer/blob state across the repository until every matching file has changed (or until someone runs `git lfs migrate`, which does rewrite history).
4. **Repository binary audit before changing attributes (`origin/dev` at `d908760` and all active branches):**
   - `game/presentation/menus/assets/fonts/fredoka_variable.ttf`: `159,184` bytes (~155 KiB)
   - `game/presentation/theme/cursor/cursor_arrow.png`: `3,005` bytes (~2.9 KiB)
   - `game/presentation/theme/cursor/cursor_pointer.png`: `2,819` bytes (~2.8 KiB)
   - **Qualifying assets (`>= 10,485,760` bytes): `0` files** across all branches.
5. **Ownership & non-intrusiveness:** Under [`docs/roles_and_ownership.md`](../roles_and_ownership.md), R1 owns `.gitattributes` and `docs/adr/`. R1 must not rewrite Git history, migrate existing small files, invent dummy binary assets, or modify CI workflows/export scripts owned by other active tasks.

## Decision Drivers

- **Keep small binaries in regular Git:** Low-poly props, pixel art, UI icons, and short audio clips (`< 10 MiB`) work without LFS pointer overhead, extra HTTP round-trips, or GitHub LFS quota drain. GitHub meters Git LFS storage and bandwidth per account against a quota (see [About storage and bandwidth usage](https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-storage-and-bandwidth-usage)); every LFS download counts, including CI runs.
- **Prevent repository bloat from heavy binaries (`>= 10 MiB`):** Any `.blend` scene, multi-track/uncompressed audio file, high-resolution texture atlas, or 3D model bundle at or above `10,485,760` bytes must be offloaded to Git LFS (`filter=lfs diff=lfs merge=lfs -text`).
- **Respect Git's path-only `.gitattributes` model:** Because `.gitattributes` cannot filter by byte size, the policy must use **exact repository-relative path tracking** (`git lfs track "game/..."`) for qualifying files instead of blind extension wildcards.
- **Preserve existing history and text normalization:** Existing LF rules (`* text=auto eol=lf`, `*.gd`, `*.tscn`, `*.tres`, `*.godot`, `*.md`, `*.yml`, `*.yaml`, `*.py`) and existing committed binaries (`fredoka_variable.ttf`, `cursor_*.png`) must remain untouched without `git lfs migrate` history rewrites.
- **Make the Blender 3D import dependency explicit:** Direct `.blend` import in Godot 4.7.2 invokes Blender headlessly (`blender --background --python ...`) to export glTF behind the scenes, creating an explicit workstation and CI dependency whenever `.blend` files are imported by Godot.

## Considered Options

### Option 1: Wildcard Git LFS by extension (`*.blend`, `*.glb`, `*.png`, `*.ogg`, `*.wav` in LFS)

- **Pros:** Follows the generic starter snippet in Godot's documentation; authors never check file sizes before `git add`.
- **Cons:** **Rejected.**
  - Violates the 10 MiB threshold by sending 3 KB UI cursors, pixel-art sprites, and small low-poly props to Git LFS.
  - Leaves already-tracked `cursor_arrow.png`, `cursor_pointer.png`, and `fredoka_variable.ttf` on `dev` as regular blobs until they are next modified, creating mixed pointer/blob states (no history rewrite is needed, but none is undone either).
  - Consumes the account's GitHub LFS storage and bandwidth quota on tiny assets, and every CI checkout with `lfs: true` downloads them again.

### Option 2: No Git LFS at all (store all binaries in regular Git regardless of size)

- **Pros:** Zero client setup beyond `git`.
- **Cons:** **Rejected.**
  - Multi-megabyte `.blend` scenes or uncompressed `.wav` stems (`>= 10 MiB`) permanently bloat `.git/objects/` on every revision, slowing down clones and fetches for all five team members and CI runners.

### Option 3 (Selected): 10 MiB (`10,485,760` bytes) threshold with exact-path Git LFS tracking in `.gitattributes`

- **Pros:**
  - Works within Git's actual `.gitattributes` capabilities: `*.png binary`, `*.blend binary`, etc. remain the default for files `< 10 MiB`, while qualifying files `>= 10 MiB` override the wildcard rule via a later exact-path rule (`game/.../file.ext filter=lfs diff=lfs merge=lfs -text`).
  - Requires zero history rewriting and zero dummy files when no `>= 10 MiB` assets exist yet.
  - Gives R3 and R4 a deterministic byte check (`10,485,760` bytes) and a single `git lfs track "<exact-path>"` command before staging.
- **Cons:**
  - Requires R3/R4 to check file size before committing a large binary and include the updated `.gitattributes` line in the same commit/PR (CI enforces the threshold, but only after the commit exists).
  - Exact-path rules must follow file moves and renames (see Decision §1).

## Decision

We adopt **Option 3**:

### 1. 10 MiB (`10,485,760` bytes) size threshold and exact-path `.gitattributes` mechanism

- **Threshold:** Any binary asset whose size on disk is **`>= 10 MiB` (`10 * 1024 * 1024 = 10,485,760` bytes)** MUST be tracked with Git LFS before staging (`git add`).
- **Why exact paths are required:** Git's `.gitattributes` evaluator matches path patterns top-to-bottom and **cannot evaluate file size**. Therefore:
  1. `.gitattributes` keeps extension-level `binary` (`-text -diff -merge`) rules for common asset extensions (`*.png`, `*.jpg`, `*.jpeg`, `*.webp`, `*.ogg`, `*.wav`, `*.mp3`, `*.ttf`, `*.otf`, `*.glb`, `*.blend`) so files `< 10 MiB` are stored directly in Git without CRLF corruption.
  2. When a new or updated binary file reaches `>= 10,485,760` bytes, the author runs `git lfs track "<repo-relative-path>"` **before** `git add`. This appends an exact-path rule at the bottom of `.gitattributes`:
     ```gitattributes
     game/world/<scene>/assets/<file>.blend filter=lfs diff=lfs merge=lfs -text
     ```
     Because later rules in `.gitattributes` override earlier wildcard rules (`*.blend binary`), Git applies `filter=lfs diff=lfs merge=lfs -text` exclusively to that qualifying file while keeping smaller `.blend` files in standard Git.
- **Moving or renaming an LFS file:** An exact-path rule matches only that path. If a file covered by such a rule is moved or renamed (`git mv`, or moved in the Godot/Blender file browser), the new path no longer matches and the next staged version is stored as a regular blob. The `.gitattributes` rule MUST be updated to the new path (`git lfs untrack "<old>"` + `git lfs track "<new>"`) in the **same commit** as the move.
- **Automated enforcement:** `tools/validate_structure.py` (run by the CI `Structure validation` job) fails when any blob staged in the index is `>= 10,485,760` bytes. It reads the stored blob size (`git ls-files --stage` + `git cat-file --batch-check`), so it needs neither `git-lfs` nor downloaded LFS objects: an LFS file is stored as a ~130-byte pointer and passes; a file with only an LFS attribute but no `git-lfs` client is stored raw and fails. Contributors can run it locally before pushing; its unit tests run with `python3 -m unittest discover -s tools`.
- **Audited baseline (`#47`):** Because the repository currently contains `0` files `>= 10,485,760` bytes (largest binary is `fredoka_variable.ttf` at `159,184` bytes), `.gitattributes` records the policy and section header with no invented path entries.

### 2. Treatment by asset category and explicit exclusions

| Asset category | Formats | `< 10 MiB` (`< 10,485,760` B) | `>= 10 MiB` (`>= 10,485,760` B) | Forbidden / never commit |
|---|---|---|---|---|
| **3D source models (R3)** | `.blend` | Regular Git (`*.blend binary`) + `.blend.import` (if imported directly) | Exact-path Git LFS (`filter=lfs diff=lfs merge=lfs -text`) + `.blend.import` | Blender backup files (`*.blend1`, `*.blend2`, `*.blend@`) |
| **3D runtime/exchange meshes (R3)** | `.glb`, `.gltf`, `.bin`, `.obj`, `.fbx` | Regular Git (`*.glb binary`, etc.) + `.import` / `.uid` | Exact-path Git LFS (`filter=lfs diff=lfs merge=lfs -text`) + `.import` / `.uid` | Unreferenced duplicate exports alongside imported `.blend` |
| **Audio — music & SFX (R4)** | `.ogg`, `.wav`, `.mp3` | Regular Git (`*.ogg binary`, `*.wav binary`, `*.mp3 binary`) + `.import` | Exact-path Git LFS (`filter=lfs diff=lfs merge=lfs -text`) + `.import` (prefer `.ogg` Vorbis compression before resorting to >10 MiB `.wav`) | Unlicensed generative audio (see `#25` / `#70`) |
| **Textures, sprites & fonts (R3/R4)** | `.png`, `.webp`, `.jpg`, `.jpeg`, `.ttf`, `.otf` | Regular Git (`binary`) + `.import` | Exact-path Git LFS (`filter=lfs diff=lfs merge=lfs -text`) + `.import` | Unpacked raw PSD/KRA workfiles unless required by an issue |
| **Engine cache & build outputs** | `.godot/`, `*.translation`, `/build/`, `/dist/`, `/exports/` | **Ignored via `.gitignore`** | **Ignored via `.gitignore` — NEVER track in Git or Git LFS** | `.godot/imported/*`, `.exe`, `.pck`, `.zip` build artifacts |
| **Godot text metadata** | `.gd`, `.tscn`, `.tres`, `.godot`, `.import`, `.uid` | Regular Git (`text eol=lf`) | N/A (text files stay in regular Git) | Storing `.import` or `.tscn` in LFS |

> **Ownership note on `.gitattributes`:** Under [`docs/roles_and_ownership.md`](../roles_and_ownership.md), R1 owns `.gitattributes`. When R3 or R4 adds a qualifying `>= 10 MiB` asset in their module PR, they include the single exact-path line appended to `.gitattributes` by `git lfs track` and request R1 review on that PR.

### 3. Blender (`.blend`) import dependency in Godot 4.7.2: editable source vs. runtime assets

Per the official Godot 4 documentation ([Available 3D formats — Importing `.blend` files directly within Godot](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html#importing-blend-files-directly-within-godot)):

1. **How direct `.blend` import works:**
   - Godot does **not** parse `.blend` geometry natively at runtime. Instead, when importing a `.blend` file located inside the project (`res://game/world/...`), the Godot editor/headless importer invokes the external **Blender** executable (Blender 3.0+ required; **Blender 3.5+ official release recommended**) to transparently export a glTF 2.0 scene and compile it into `.godot/imported/` cache artifacts referenced by `<file>.blend.import`.
2. **Workstation & CI impact of direct `.blend` import:**
   - **Every machine and CI runner** that runs `godot --headless --path . --import` on a branch where Godot imports `.blend` files **must have `blender` installed and discoverable** (either on `PATH` or configured via Editor Settings `filesystem/import/blender/blender_path` / Project Settings `filesystem/import/blender/enabled`).
   - Currently, `.github/workflows/ci.yml` runs `Godot_v4.7.2-stable_linux.x86_64 --headless --path . --import` on `ubuntu-latest` without installing Blender. If a `.blend` file is committed inside `game/world/` with Godot's Blender importer enabled and CI lacks Blender (or if LFS objects are not pulled in CI when `>= 10 MiB`), `--import` will fail on that `.blend` resource.
3. **Distinguishing editable `.blend` sources from exported runtime assets (without adding an unasked export pipeline):**
   - **Workflow A — Direct `.blend` import in Godot:** R3 commits `<asset>.blend` (plus `<asset>.blend.import`) under `game/world/<scene>/assets/`. Every developer opening the project and the CI `godot_headless` job must have Blender installed.
   - **Workflow B — Editable `.blend` source + runtime `.glb`:** If `.blend` files are kept as editable authoring sources while Godot scenes instantiate exported `.glb` runtime meshes (which Godot imports natively **without** Blender installed), either:
     - keep the `.blend` files in a subfolder ignored by Godot's importer (containing an empty `.gdignore` file, e.g., `game/world/<scene>/source_blend/.gdignore`) while still tracking the `.blend` file in Git / Git LFS, **or**
     - disable `.blend` import in `project.godot` (`filesystem/import/blender/enabled=false`, coordinated with R1).
   - This ADR does **not** add an automated Blender export pipeline; R1 and R3 will coordinate any CI Blender installation (`chore/30` / CI owner) before merging the first directly imported `.blend` file into `dev`.

```mermaid
flowchart TD
    Start["New or updated binary asset in game/world/ (R3) or game/presentation/ (R4)"] --> CheckForbidden{"Is it .blend1/.blend2,\n.godot/ cache, or build export?"}
    CheckForbidden -->|Yes| Reject["Do NOT stage or commit\n(delete backup or keep ignored)"]
    CheckForbidden -->|No| CheckSize{"File size >= 10 MiB?\n(>= 10,485,760 bytes)"}
    CheckSize -->|No (< 10 MiB)| RegularGit["Keep in regular Git\nMatched by *.ext binary in .gitattributes"]
    CheckSize -->|Yes (>= 10 MiB)| TrackLFS["Run: git lfs track &quot;game/.../file.ext&quot;\nAppends exact path with\nfilter=lfs diff=lfs merge=lfs -text"]
    RegularGit --> Stage["git add <asset> <asset>.import\nVerify with git check-attr & git status"]
    TrackLFS --> StageLFS["git add .gitattributes <asset> <asset>.import\nVerify with git check-attr & git lfs ls-files"]
```

## Onboarding & Daily Recipe for R3 and R4

### One-time setup per machine

Run once after installing `git-lfs` (`>= 3.x`) on your workstation:

```bash
git lfs install
git lfs version
```

### Step-by-step: Checking and adding a new binary asset (`.blend`, `.glb`, `.ogg`, `.wav`, `.png`)

1. **Never stage Blender backup files or `.godot/` cache:** Blender backups (`*.blend1`, `*.blend2`, …, and crash-recovery `*.blend@`) and `.godot/` are ignored by `.gitignore`, so `git add` skips them. Do not force-add them (`git add -f`).

2. **Check the exact byte size against the 10 MiB (`10,485,760` bytes) threshold:**
   ```bash
   # Linux / macOS / Git Bash on Windows (portable Python one-liner):
   python3 -c 'import pathlib, sys; p = pathlib.Path(sys.argv[1]); s = p.stat().st_size; print(f"{p}: {s:,} bytes ->", "USE GIT LFS (>= 10 MiB)" if s >= 10*1024*1024 else "REGULAR GIT (< 10 MiB)")' game/world/apartamento/assets/apartamento_source.blend
   ```
   *(On Windows Git Bash where Python is invoked as `python`, replace `python3` with `python`.)*

3. **If the file is `< 10,485,760` bytes (Regular Git):**
   ```bash
   git add game/world/apartamento/assets/prop_mug.blend game/world/apartamento/assets/prop_mug.blend.import
   git check-attr -a -- game/world/apartamento/assets/prop_mug.blend
   # Expected: binary: set / text: unset (filter: unspecified)
   ```

4. **If the file is `>= 10,485,760` bytes (Exact-Path Git LFS — MUST run BEFORE `git add`):**
   ```bash
   # 1. Register the exact repo-relative path in .gitattributes BEFORE staging the binary:
   git lfs track "game/world/apartamento/assets/apartamento_source.blend"

   # 2. Stage .gitattributes first, then the binary and its Godot .import sidecar:
   git add .gitattributes
   git add game/world/apartamento/assets/apartamento_source.blend game/world/apartamento/assets/apartamento_source.blend.import

   # 3. Verify that Git attributes resolve to LFS for this exact path:
   git check-attr filter diff merge text -- game/world/apartamento/assets/apartamento_source.blend
   # Expected output:
   #   ...: filter: lfs
   #   ...: diff: lfs
   #   ...: merge: lfs
   #   ...: text: unset

   # 4. Verify that Git LFS staged the file as an LFS object (asterisk '*' indicates LFS pointer):
   git lfs ls-files
   git lfs status
   ```

   The same exact-path command applies to any other qualifying large format (`>= 10 MiB`):
   - **Large 3D export (`.glb`):** `git lfs track "game/world/<scene>/assets/<model>.glb"`
   - **Large audio track (`.ogg` / `.wav`):** `git lfs track "game/presentation/<feature>/assets/<track>.ogg"`
   - **Large texture atlas (`.png` / `.webp`):** `git lfs track "game/world/<scene>/assets/<atlas>.png"`

### Fresh-clone and branch-switch implications

- **Contributors cloning the repository:**
  - If `git-lfs` is installed and initialized (`git lfs install`) **before** `git clone`, `git clone https://github.com/Cruz1122/vibeliving.git` automatically downloads both regular Git blobs and any LFS-tracked binaries (`>= 10 MiB`).
  - If a teammate cloned the repository **before** installing `git-lfs`, any LFS-tracked file on disk will only contain a ~130-byte text pointer (`version https://git-lfs.github.com/spec/v1`), causing Godot or Blender to fail with a corrupt-file error. Fix it immediately with:
    ```bash
    git lfs install
    git lfs pull
    ```
- **CI (`actions/checkout@v4`) implications:**
  - By default, `actions/checkout@v4` has `lfs: false` (it checks out pointer files unless `with: lfs: true` is configured). As long as `0` files are tracked in LFS, CI is unaffected. Before merging the first PR that adds an exact-path LFS entry to `.gitattributes`, R1 must ensure `.github/workflows/ci.yml` sets `lfs: true` on `actions/checkout@v4` for jobs that need real file contents, such as `godot_headless` (and installs `blender` if `.blend` files are imported directly by Godot).
  - **Bandwidth cost:** each CI checkout with `lfs: true` downloads every LFS object of that commit and counts against the account's GitHub LFS bandwidth quota ([About storage and bandwidth usage](https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-storage-and-bandwidth-usage)). Only enable it on jobs that read asset contents; the `Structure validation` job does not need it (the size check reads blob sizes from Git, not LFS objects). Caching LFS objects in CI can reduce repeated downloads and is left to the CI owner.

## Consequences

- **Benefits:**
  - **Deterministic and minimal:** Zero impact on small UI assets, fonts, pixel art, and compact low-poly models (`< 10 MiB`), while preventing `>= 10 MiB` `.blend`, audio, or texture files from bloating `.git/objects/`.
  - **Safe for existing branches:** Does not rewrite history or invalidate open Sprint 1 / Sprint 2 PRs (`#73`–`#96`).
  - **Explicit tool contracts:** Documents the exact `git lfs track "<path>"`, `git check-attr`, and `git lfs ls-files` verification sequence and the Godot 4.7.2 Blender dependency before R3 or R4 commits 3D/audio assets.
- **Costs and risks:**
  - *Risk:* A contributor runs `git add` on a `>= 10 MiB` `.blend` or `.wav` file without running `git lfs track "<exact-path>"` first.
  - *Mitigation:* `tools/validate_structure.py` fails CI on any staged blob `>= 10,485,760` bytes, and PR review checks `.gitattributes`. If caught before merge, the author fixes it on the feature branch (see Rollback and Recovery) without affecting `dev`.
  - *Risk:* A contributor commits Blender backup files (`*.blend1`, `*.blend2`, `*.blend@`) or `.godot/` cache files.
  - *Mitigation:* `.gitignore` ignores `*.blend[0-9]`, `*.blend[0-9][0-9]`, `*.blend@`, and `.godot/`; only `git add -f` would bypass it.

## Rollback and Recovery

1. **If a file `>= 10 MiB` was accidentally staged or committed on a feature branch WITHOUT LFS (before merging to `dev`):**
   ```bash
   git rm --cached "game/world/path/to/large_file.blend"
   git lfs track "game/world/path/to/large_file.blend"
   git add .gitattributes "game/world/path/to/large_file.blend"
   git commit --amend
   ```
2. **If a file `< 10 MiB` was accidentally added to LFS on a feature branch (before merging to `dev`):**
   ```bash
   git lfs untrack "game/world/path/to/small_file.blend"
   git rm --cached "game/world/path/to/small_file.blend"
   git add .gitattributes "game/world/path/to/small_file.blend"
   git commit --amend
   ```
3. **`git commit --amend` only rewrites the last commit.** If the wrong blob was introduced in an earlier commit of the branch, amending leaves it in that earlier commit, and it still reaches `dev` with a regular merge. Choose one:
   - **Branch not pushed yet (or pushed but used only by you):** run `git rebase -i <base>` and mark the commit that added the file as `edit`, apply the commands above, then `git rebase --continue`. Pushing the result needs `git push --force-with-lease` on that personal feature branch only.
   - **Branch shared with others:** do not rewrite it. Commit the fix on top and merge the PR with **Squash and merge**, so `dev` receives a single commit without the oversized blob.
   - Never rewrite history on `dev`, `main`, or any branch other people have based work on.
4. **Policy rollback / supersession:**
   - If the team later decides to switch to directory-scoped LFS (e.g., `game/world/**/heavy/*.blend`) or adjust the 10 MiB byte threshold, a superseding ADR and `.gitattributes` PR against `dev` can update the rules without rewriting prior history.

## References

- Godot Engine 4.x stable — [Version control systems (Git & Git LFS)](https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html#git-lfs)
- Godot Engine 4.x stable — [Available 3D formats: Importing `.blend` files directly within Godot](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html#importing-blend-files-directly-within-godot)
- Git Documentation — [`gitattributes(5)`](https://git-scm.com/docs/gitattributes)
- GitHub Docs — [About storage and bandwidth usage](https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-storage-and-bandwidth-usage)
- GitHub Docs — [Configuring Git Large File Storage](https://docs.github.com/en/repositories/working-with-files/managing-large-files/configuring-git-large-file-storage)
