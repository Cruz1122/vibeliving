#!/usr/bin/env python3
"""Backward-compatible Windows Desktop export entry point (#60).

Thin wrapper around ``tools/export_demo.py`` with ``--platform windows`` as the
default, so existing docs, CI, and ``python3 tools/export_windows.py`` keep working.
All logic lives in ``export_demo``; prefer ``tools/export_demo.py --platform windows``.
"""
from __future__ import annotations

import sys
from typing import Sequence

if __package__:
    from tools import export_demo as _impl
else:  # Executed as a script: tools/ is on sys.path.
    import export_demo as _impl

# Re-exported public API (the export logic defaults to the Windows target).
ROOT = _impl.ROOT
EXPECTED_GODOT_VERSION_PREFIX = _impl.EXPECTED_GODOT_VERSION_PREFIX
EXPECTED_TEMPLATE_VERSION = _impl.EXPECTED_TEMPLATE_VERSION
OFFICIAL_TEMPLATES_URL = _impl.OFFICIAL_TEMPLATES_URL
SAFE_REPO_OUTPUT_DIRS = _impl.SAFE_REPO_OUTPUT_DIRS
ExportConfigError = _impl.ExportConfigError
resolve_godot_binary = _impl.resolve_godot_binary
verify_godot_version = _impl.verify_godot_version
validate_output_path = _impl.validate_output_path
validate_export_preset = _impl.validate_export_preset
godot_templates_dir = _impl.godot_templates_dir
xdg_data_home_for_templates_override = _impl.xdg_data_home_for_templates_override
build_godot_environment = _impl.build_godot_environment
verify_export_templates = _impl.verify_export_templates
export_output_paths = _impl.export_output_paths
remove_stale_outputs = _impl.remove_stale_outputs
check_blender_project_requirement = _impl.check_blender_project_requirement
verify_exported_artifacts = _impl.verify_exported_artifacts
package_zip_archive = _impl.package_zip_archive

_WINDOWS = _impl.TARGETS["windows"]
DEFAULT_PRESET_NAME = _WINDOWS.preset_name
DEFAULT_OUTPUT_REL = _WINDOWS.default_output
DEFAULT_PACKAGE_ZIP_REL = _WINDOWS.default_package_zip
REQUIRED_TEMPLATES = _WINDOWS.templates


def run_export(argv: Sequence[str] | None = None) -> int:
    return _impl.run_export(argv, default_platform="windows")


if __name__ == "__main__":
    sys.exit(run_export())
