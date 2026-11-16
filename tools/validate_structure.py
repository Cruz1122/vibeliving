#!/usr/bin/env python3
"""Static validation for the project foundation; this does not replace Godot."""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
REQUIRED = [
    'project.godot', 'game/app/main.tscn', 'docs/architecture.md',
    'docs/roles_and_ownership.md', 'docs/contracts/module_contract_template.md',
    '.gitignore', '.gitattributes', '.editorconfig',
]
MODULES = ['app', 'core', 'gameplay', 'world', 'presentation', 'content']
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
if (ROOT / '.godot').exists():
    print('Notice: .godot/ exists locally; Git should ignore it.')
if errors:
    print('Structure errors:')
    for error in errors:
        print(f' - {error}')
    sys.exit(1)
print('OK: initial structure and conventions validated. This does not replace a Godot smoke test.')
