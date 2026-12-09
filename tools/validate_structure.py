#!/usr/bin/env python3
"""Static validation for the project foundation; this does not replace Godot."""
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
REQUIRED = [
    'project.godot', 'game/app/main.tscn', 'docs/architecture.md',
    'docs/roles_and_ownership.md', 'docs/contracts/module_contract_template.md',
    '.gitignore', '.gitattributes', '.editorconfig',
]
MODULES = ['app', 'core', 'gameplay', 'world', 'presentation', 'content']
# ADR-0004: files at or above 10 MiB must be stored in Git LFS.
LFS_THRESHOLD_BYTES = 10 * 1024 * 1024
GITLINK_MODE = '160000'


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


def main():
    errors = []
    for path in REQUIRED:
        if not (ROOT / path).is_file():
            errors.append(f'Required file is missing: {path}')
    for module in MODULES:
        if not (ROOT / 'game' / module / 'README.md').exists():
            errors.append(f'Missing ownership declaration: game/{module}/README.md')
    config = (ROOT / 'project.godot').read_text(encoding='utf-8')
    if 'run/main_scene="res://game/app/main.tscn"' not in config:
        errors.append('The main scene must be centralized in game/app/main.tscn')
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
