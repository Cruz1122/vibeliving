# Git and GitHub workflow

## Repository setup

- Team repository: https://github.com/Cruz1122/vibeliving
- Default integration branch for daily work: `dev`. Production/release branch: `main`. Do not push directly to either branch.
- Each contributor creates a short-lived issue branch off `dev`, such as `feat/3-gameplay-contract`, `fix/12-ui-layout`, or `docs/1-product-goal`.
- Open all feature/fix Pull Requests against **`dev`** first. Once reviewed by the corresponding Code Owner and merged into `dev`, integration into **`main`** is done via a Pull Request (`dev -> main`) using **Squash and merge**.
- Each module has an owner (`.github/CODEOWNERS`). Keep pull requests small and scoped to one owned area; no one approves their own PR.
- Changes to `project.godot`, the root scene, and public contracts require review from R1 and affected module owners.

## Basic commands

```bash
git init -b main
```
Initialize a local repository on `main`. Run this once from the project root when starting from downloaded files rather than a clone.

```bash
git add .
git status
```
Stage non-ignored files and inspect the result before committing so secrets are not included.

```bash
git commit -m "chore: repo init"
```
Record the staged files. Git identity must be configured.

```bash
git switch -c feat/123-module
git status
```
Create an isolated branch for an issue and inspect the worktree before opening a pull request.

The `origin` remote is `https://github.com/Cruz1122/vibeliving.git`. Cloning configures it automatically; verify with `git remote -v`. The local `main` branch tracks `origin/main`.

## Git LFS

Git LFS is not required yet. Before adding large models, audio, animations, or textures, decide whether those binary types should use LFS. Godot's official version-control guide recommends considering it for large assets.

## References

- Godot version control: https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html
- Git: https://git-scm.com/docs/git-init and https://git-scm.com/docs/git-switch
- GitHub CODEOWNERS: https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners
- GitHub branch protection: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches
