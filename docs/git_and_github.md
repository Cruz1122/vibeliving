# Git and GitHub workflow

## Repository setup

- Team repository: https://github.com/Cruz1122/vibeliving
- Default integration branch for daily work: `dev`. Production/release branch: `main`. Do not push directly to either branch.
- Each contributor creates a short-lived issue branch off `dev`, such as `feat/3-gameplay-contract`, `fix/12-ui-layout`, or `docs/1-product-goal`.
- Open all feature/fix Pull Requests against **`dev`** first. Once reviewed by the corresponding Code Owner and merged into `dev`, integration into **`main`** is done via a Pull Request (`dev -> main`) using **Squash and merge**.
- Each module has an owner (`.github/CODEOWNERS`). Keep pull requests small and scoped to one owned area; no one approves their own PR.
- Changes to `project.godot`, the root scene, and public contracts require review from R1 and affected module owners.

## Branch rules and team policy (`dev` and `main`)

Repository rulesets are active on GitHub and complemented by team policy:

- **`dev` (`Protect dev (Feature Integration)`):**
  - Default repository branch; direct pushes, branch deletion, and force-pushes are blocked.
  - Requires a Pull Request with at least **1 approving review**, **Code Owner approval** (`.github/CODEOWNERS`), and **resolved review threads**.
  - Requires CI status checks (`Structure validation` and `Godot headless import and launch`) to pass in green before merging.
- **`main` (`Protect main (Integration)`):**
  - Release/sprint integration branch; only receives Pull Requests from `dev` (`dev -> main`).
  - Requires a Pull Request with at least **1 approving review**, **Code Owner approval**, **stale review dismissal on new pushes**, **resolved review threads**, and passing CI status checks.
  - Merge method is restricted exclusively to **Squash and merge**.
- **Team enforcement policy:**
  - Even if repository administrators hold technical bypass permissions in GitHub settings, **no contributor (including R1) merges into `dev` or `main` without a Pull Request, green CI, and peer/Code Owner review**.

## Basic commands

```bash
git clone https://github.com/Cruz1122/vibeliving.git
cd vibeliving
git switch dev
git pull --ff-only origin dev
```
Clone the repository and make sure your local `dev` branch is up to date with `origin/dev` (the default branch). If starting from a local directory without cloning, initialize on `dev` with `git init -b dev`.

```bash
git switch -c feat/30-module-task
git status
```
Create an isolated issue branch from `dev` and inspect the working tree before making changes.

```bash
python3 tools/validate_structure.py
git add .
git status
git commit -m "chore: describe change (#30)"
git push -u origin feat/30-module-task
```
Validate the repository structure, stage non-ignored files, inspect `git status` so secrets or `.godot/` cache files are not included, commit, and push the branch to open a Pull Request targeting **`dev`**.

The `origin` remote is `https://github.com/Cruz1122/vibeliving.git`. Cloning configures it automatically; verify with `git remote -v`. The local `dev` branch tracks `origin/dev`.

## Git LFS

Git LFS is not required yet. Before adding large models, audio, animations, or textures, decide whether those binary types should use LFS. Godot's official version-control guide recommends considering it for large assets.

## References

- Godot version control: https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html
- Git: https://git-scm.com/docs/git-init and https://git-scm.com/docs/git-switch
- GitHub CODEOWNERS: https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners
- GitHub branch rulesets and protection: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets
