#!/usr/bin/env python3
"""Static validation for the project foundation; this does not replace Godot."""
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
REQUIRED = [
    'project.godot', 'game/app/main.tscn', 'game/app/boot.tscn', 'docs/architecture.md',
    'docs/roles_and_ownership.md', 'docs/contracts/module_contract_template.md',
    '.gitignore', '.gitattributes', '.editorconfig',
]
MODULES = ['app', 'core', 'gameplay', 'world', 'presentation', 'content']
# ADR-0004: files at or above 10 MiB must be stored in Git LFS.
LFS_THRESHOLD_BYTES = 10 * 1024 * 1024
GITLINK_MODE = '160000'

# The itch.io page draft (#202) must not reveal the ending: no Admiria, no 14-day
# interval, and no D2. Each (pattern, label) is checked case-insensitively.
ITCH_PAGE = 'docs/release/itch_page.md'
ITCH_FORBIDDEN = (
    (r'\badmiria\b', 'Admiria'),
    (r'\b14\s*d[ií]a[s]?\b', 'the 14-day interval'),
    (r'\b14\s*days?\b', 'the 14-day interval'),
    (r'\bd2\b', 'D2'),
)

# The game starts in a light boot scene that animates the logo while it loads the
# real composition root on a thread and then switches to it.
BOOT_SCENE = 'game/app/boot.tscn'
BOOT_SCRIPT = 'game/app/boot.gd'
MAIN_SCENE = 'game/app/main.tscn'


def check_entry_scene(root, config, errors):
    """The engine opens the boot scene, and the boot scene hands over to main.tscn."""
    if f'run/main_scene="res://{BOOT_SCENE}"' not in config:
        errors.append(f'The main scene must be the boot scene res://{BOOT_SCENE}, '
                      f'which loads res://{MAIN_SCENE}')
        return
    texts = []
    for relative in (BOOT_SCENE, BOOT_SCRIPT):
        path = root / relative
        if path.is_file():
            texts.append(path.read_text(encoding='utf-8'))
    if not any(f'"res://{MAIN_SCENE}"' in text for text in texts):
        errors.append(f'The boot scene must load res://{MAIN_SCENE} '
                      f'(target_scene in {BOOT_SCRIPT} or {BOOT_SCENE})')


# ADR-0006: a composition script under game/app past this many lines is a signal to
# extract a module. Warn only; the build still passes while the extraction is staged.
APP_SCRIPT_LINE_BUDGET = 1500


def find_large_non_lfs_files(root, threshold=LFS_THRESHOLD_BYTES):
    """Return (path, size) for staged files whose Git blob is >= threshold.

    The size of the blob stored in the index is what Git keeps in history.
    A file converted by the LFS clean filter is stored as a ~130-byte pointer,
    so any blob at or above the threshold was not stored in LFS. This needs
    neither git-lfs nor LFS objects to be present (CI checks out pointers).
    """
    listing = subprocess.run(
        ['git', 'ls-files', '--stage', '-z'],
        cwd=root, capture_output=True, check=True,
    ).stdout.decode('utf-8', 'surrogateescape')
    entries = []
    for record in filter(None, listing.split('\0')):
        meta, path = record.split('\t', 1)
        mode, object_id, _stage = meta.split(' ')
        if mode != GITLINK_MODE:  # Submodule commits are not blobs.
            entries.append((object_id, path))
    if not entries:
        return []
    sizes = subprocess.run(
        ['git', 'cat-file', '--batch-check=%(objectsize)'],
        cwd=root, input=''.join(f'{oid}\n' for oid, _ in entries).encode(),
        capture_output=True, check=True,
    ).stdout.decode().split()
    if len(sizes) != len(entries):
        raise RuntimeError('git cat-file returned an unexpected number of sizes')
    return [
        (path, int(size)) for (_, path), size in zip(entries, sizes)
        if int(size) >= threshold
    ]


def check_lfs_threshold(root, errors):
    try:
        offenders = find_large_non_lfs_files(root)
    except (OSError, subprocess.CalledProcessError, RuntimeError) as exc:
        stderr = getattr(exc, 'stderr', None) or b''
        errors.append(f'Git LFS size check could not run: {exc} {stderr.decode(errors="replace").strip()}')
        return
    for path, size in offenders:
        errors.append(
            f'{path} is {size:,} bytes (>= {LFS_THRESHOLD_BYTES:,}) but is not stored in Git LFS; '
            'see docs/adr/0004_git_lfs_and_blender_asset_policy.md'
        )


# Every game folder that ships these files must be declared in a LICENSES.md (REL-007).
ASSET_EXTENSIONS = ('.glb', '.blend', '.png', '.ogg', '.wav')
LICENSES_FILE = 'LICENSES.md'
ASSET_ROOT = 'game'


def list_tracked_paths(root):
    """Return every path in the Git index as a POSIX string, relative to root."""
    listing = subprocess.run(
        ['git', 'ls-files', '--cached', '-z'],
        cwd=root, capture_output=True, check=True,
    ).stdout.decode('utf-8', 'surrogateescape')
    return [path for path in listing.split('\0') if path]


def _names_folder(text, folder):
    """True when text names folder as a path: the folder itself, optionally with
    one file or glob segment below it (`props/`, `props/chair.glb`, `props/*.glb`).
    A longer path (`props/old/x.glb`), a longer name (`props_old`) or a path that
    only ends in the folder (`my/props`) does not count."""
    pattern = (
        r'(?<![\w./-])' + re.escape(folder)
        + r'(?:/[^\s`|)\]/]*)?(?![\w/-])'
    )
    return re.search(pattern, text) is not None


def find_uncovered_asset_folders(root, tracked=None):
    """Return the tracked game folders that hold asset files without a LICENSES.md entry.

    A folder is covered by a LICENSES.md in the folder itself, or by a LICENSES.md
    in an ancestor under game/ that names the folder (repo-relative or relative to
    that LICENSES.md).
    """
    tracked = list_tracked_paths(root) if tracked is None else tracked
    tracked_set = set(tracked)
    folders = sorted({
        path.rsplit('/', 1)[0] for path in tracked
        if path.startswith(ASSET_ROOT + '/') and '/' in path
        and path.lower().endswith(ASSET_EXTENSIONS)
    })
    texts = {}

    def licenses_text(directory):
        licenses = f'{directory}/{LICENSES_FILE}'
        if licenses not in tracked_set:
            return None
        if licenses not in texts:
            texts[licenses] = (Path(root) / licenses).read_text(encoding='utf-8', errors='replace')
        return texts[licenses]

    uncovered = []
    for folder in folders:
        directory = folder
        covered = False
        while True:
            text = licenses_text(directory)
            if text is not None:
                relative = folder[len(directory) + 1:]
                if directory == folder or _names_folder(text, folder) or (relative and _names_folder(text, relative)):
                    covered = True
                    break
            if directory == ASSET_ROOT:
                break
            directory = directory.rsplit('/', 1)[0]
        if not covered:
            uncovered.append(folder)
    return uncovered


def check_asset_licenses(root, errors):
    try:
        uncovered = find_uncovered_asset_folders(root)
    except (OSError, subprocess.CalledProcessError) as exc:
        stderr = getattr(exc, 'stderr', None) or b''
        errors.append(f'Asset licence check could not run: {exc} {stderr.decode(errors="replace").strip()}')
        return
    for folder in uncovered:
        errors.append(
            f'{folder} holds asset files but no {LICENSES_FILE} in it or in a parent folder names it; '
            'see docs/qa/rights_and_licenses_registry.md'
        )


def find_orphan_uid_files(root, tracked=None):
    """Return tracked `<file>.uid` sidecars whose `<file>` is not tracked.

    Godot writes a `.uid` next to each script, shader and resource. When the
    owner is deleted or renamed and the sidecar stays, the stale uid keeps
    resolving to nothing and collides with the next file that reuses it.
    """
    tracked = list_tracked_paths(root) if tracked is None else tracked
    tracked_set = set(tracked)
    return sorted(
        path for path in tracked_set
        if path.endswith('.uid') and path[:-len('.uid')] not in tracked_set
    )


def check_orphan_uid_files(root, errors):
    try:
        orphans = find_orphan_uid_files(root)
    except (OSError, subprocess.CalledProcessError) as exc:
        stderr = getattr(exc, 'stderr', None) or b''
        errors.append(f'Orphan .uid check could not run: {exc} {stderr.decode(errors="replace").strip()}')
        return
    for path in orphans:
        errors.append(f'{path} is a .uid sidecar without its tracked script or resource; delete it or restore the file')


def check_game_filenames(root, errors):
    """Tracked paths under game/ must be plain ASCII without spaces (#125).

    Spaces and accents break shell tooling, make Godot extract textures under
    names that cannot be quoted safely, and differ between Unicode
    normalisation forms on macOS and Linux.
    """
    try:
        tracked = list_tracked_paths(root)
    except (OSError, subprocess.CalledProcessError) as exc:
        stderr = getattr(exc, 'stderr', None) or b''
        errors.append(f'Filename check could not run: {exc} {stderr.decode(errors="replace").strip()}')
        return
    for path in sorted(tracked):
        if path.startswith(ASSET_ROOT + '/') and (' ' in path or not path.isascii()):
            errors.append(f'{path} has a space or a non-ASCII character in its path; rename it to ASCII with underscores')


def check_itch_page(root, errors):
    """The itch.io page draft must exist and must not reveal the ending (#202).

    A missing draft is an error. A draft that names Admiria, the 14-day interval,
    or D2 fails the forbidden-words check.
    """
    path = root / ITCH_PAGE
    if not path.is_file():
        errors.append(f'Required file is missing: {ITCH_PAGE}')
        return
    text = path.read_text(encoding='utf-8')
    for pattern, label in ITCH_FORBIDDEN:
        if re.search(pattern, text, re.IGNORECASE):
            errors.append(f'{ITCH_PAGE} reveals {label}, which the itch page must not mention')


def find_app_scripts_over_budget(root, budget=APP_SCRIPT_LINE_BUDGET):
    """Return (relative path, line count) for each game/app script longer than budget."""
    offenders = []
    for path in sorted((root / 'game' / 'app').rglob('*.gd')):
        with path.open(encoding='utf-8') as handle:
            lines = sum(1 for _ in handle)
        if lines > budget:
            offenders.append((path.relative_to(root).as_posix(), lines))
    return offenders


def check_line_budget(root, warnings):
    for path, lines in find_app_scripts_over_budget(root):
        warnings.append(
            f'{path} has {lines} lines (budget {APP_SCRIPT_LINE_BUDGET}); '
            'see docs/adr/0006_session_flow_extraction.md'
        )


def main():
    errors = []
    warnings = []
    for path in REQUIRED:
        if not (ROOT / path).is_file():
            errors.append(f'Required file is missing: {path}')
    for module in MODULES:
        if not (ROOT / 'game' / module / 'README.md').exists():
            errors.append(f'Missing ownership declaration: game/{module}/README.md')
    config = (ROOT / 'project.godot').read_text(encoding='utf-8')
    check_entry_scene(ROOT, config, errors)
    for extension in ('*.gd', '*.tscn', '*.tres'):
        for path in (ROOT / 'game').rglob(extension):
            if path.stem != path.stem.lower() or ' ' in path.name:
                errors.append(f'Invalid scene/resource filename: {path.relative_to(ROOT)}')
    for extension in ('*.gd', '*.tscn', '*.tres'):
        for path in (ROOT / 'game').rglob(extension):
            relative = path.relative_to(ROOT)
            if relative.parts[:2] == ('game', 'app'):
                continue  # The composition root is allowed to assemble modules.
            owner = relative.parts[1]
            allowed = {owner, 'core'}
            if owner == 'gameplay':
                allowed.add('content')  # Gameplay may consume approved design data.
            data = path.read_text(encoding='utf-8')
            matches = re.findall(r'res://game/(app|core|gameplay|world|presentation|content)/', data)
            for imported in matches:
                if imported not in allowed:
                    errors.append(f'Hard reference from {owner} to {imported} in {relative}; use a contract/injection')
    check_lfs_threshold(ROOT, errors)
    check_asset_licenses(ROOT, errors)
    check_orphan_uid_files(ROOT, errors)
    check_game_filenames(ROOT, errors)
    check_itch_page(ROOT, errors)
    check_line_budget(ROOT, warnings)
    for warning in warnings:
        print(f'Warning: {warning}')
    if (ROOT / '.godot').exists():
        print('Notice: .godot/ exists locally; Git should ignore it.')
    if errors:
        print('Structure errors:')
        for error in errors:
            print(f' - {error}')
        sys.exit(1)
    print('OK: initial structure and conventions validated. This does not replace a Godot smoke test.')


if __name__ == '__main__':
    main()
