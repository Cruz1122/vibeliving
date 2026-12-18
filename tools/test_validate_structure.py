"""Unit tests for tools/validate_structure.py.

Run from the repository root: python3 -m unittest discover -s tools
"""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

import validate_structure as vs

LFS_POINTER = (
    'version https://git-lfs.github.com/spec/v1\n'
    'oid sha256:' + '0' * 64 + '\n'
    'size 20971520\n'
).encode()

# Isolate from the developer's global/system config so no LFS filter is active,
# matching a machine or CI runner without git-lfs installed.
ISOLATED_GIT_ENV = {'GIT_CONFIG_GLOBAL': os.devnull, 'GIT_CONFIG_NOSYSTEM': '1'}


@mock.patch.dict(os.environ, ISOLATED_GIT_ENV)
class FindLargeNonLfsFilesTest(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)
        self._git('init', '-q')

    def _git(self, *args):
        subprocess.run(['git', *args], cwd=self.root, check=True, capture_output=True)

    def _stage(self, name, data):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        self._git('add', '--', name)

    def test_empty_index_passes(self):
        self.assertEqual(vs.find_large_non_lfs_files(self.root, threshold=100), [])

    def test_file_below_threshold_passes(self):
        self._stage('game/world/small.blend', b'x' * 99)
        self.assertEqual(vs.find_large_non_lfs_files(self.root, threshold=100), [])

    def test_file_at_threshold_fails(self):
        self._stage('game/world/edge.blend', b'x' * 100)
        self.assertEqual(
            vs.find_large_non_lfs_files(self.root, threshold=100),
            [('game/world/edge.blend', 100)],
        )

    def test_lfs_attribute_without_git_lfs_still_fails(self):
        # The attribute alone does not convert content when git-lfs is absent.
        self._stage('.gitattributes', b'game/world/big.blend filter=lfs diff=lfs merge=lfs -text\n')
        self._stage('game/world/big.blend', b'x' * 500)
        self.assertEqual(
            vs.find_large_non_lfs_files(self.root, threshold=100),
            [('game/world/big.blend', 500)],
        )

    def test_lfs_pointer_passes(self):
        self._stage('game/world/big.blend', LFS_POINTER)
        self.assertEqual(
            vs.find_large_non_lfs_files(self.root, threshold=len(LFS_POINTER) + 1), [],
        )

    def test_path_with_spaces_and_unicode_is_reported(self):
        self._stage('game/world/música grande.ogg', b'x' * 200)
        self.assertEqual(
            vs.find_large_non_lfs_files(self.root, threshold=100),
            [('game/world/música grande.ogg', 200)],
        )

    def test_default_threshold_is_10_mib(self):
        self.assertEqual(vs.LFS_THRESHOLD_BYTES, 10_485_760)


@mock.patch.dict(os.environ, ISOLATED_GIT_ENV)
class CheckLfsThresholdTest(unittest.TestCase):
    def test_reports_offender_with_adr_reference(self):
        with mock.patch.object(vs, 'find_large_non_lfs_files', return_value=[('a.wav', 10_485_760)]):
            errors = []
            vs.check_lfs_threshold(Path('.'), errors)
        self.assertEqual(len(errors), 1)
        self.assertIn('a.wav is 10,485,760 bytes', errors[0])
        self.assertIn('0004_git_lfs_and_blender_asset_policy.md', errors[0])

    def test_outside_git_repository_is_an_error_not_a_pass(self):
        with tempfile.TemporaryDirectory() as other:
            with mock.patch.dict(os.environ, {'GIT_CEILING_DIRECTORIES': str(Path(other).parent)}):
                errors = []
                vs.check_lfs_threshold(Path(other), errors)
        self.assertEqual(len(errors), 1)
        self.assertIn('could not run', errors[0])


class CheckEntrySceneTest(unittest.TestCase):
    BOOT_CONFIG = 'run/main_scene="res://game/app/boot.tscn"\n'

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)

    def _write(self, relative, text):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding='utf-8')

    def _check(self, config):
        errors = []
        vs.check_entry_scene(self.root, config, errors)
        return errors

    def test_boot_that_loads_main_passes(self):
        self._write('game/app/boot.gd', 'var target_scene: String = "res://game/app/main.tscn"\n')
        self.assertEqual(self._check(self.BOOT_CONFIG), [])

    def test_target_set_in_the_scene_passes(self):
        self._write('game/app/boot.tscn', 'target_scene = "res://game/app/main.tscn"\n')
        self.assertEqual(self._check(self.BOOT_CONFIG), [])

    def test_main_scene_straight_from_the_engine_fails(self):
        self._write('game/app/boot.gd', 'var target_scene: String = "res://game/app/main.tscn"\n')
        errors = self._check('run/main_scene="res://game/app/main.tscn"\n')
        self.assertEqual(len(errors), 1)
        self.assertIn('boot scene', errors[0])

    def test_boot_that_does_not_load_main_fails(self):
        self._write('game/app/boot.gd', 'var target_scene: String = "res://game/app/office_playtest.tscn"\n')
        errors = self._check(self.BOOT_CONFIG)
        self.assertEqual(len(errors), 1)
        self.assertIn('main.tscn', errors[0])


class CheckItchPageTest(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)

    def _write_itch(self, text):
        page = self.root / 'docs' / 'release' / 'itch_page.md'
        page.parent.mkdir(parents=True, exist_ok=True)
        page.write_text(text, encoding='utf-8')

    def test_missing_itch_page_is_an_error(self):
        errors = []
        vs.check_itch_page(self.root, errors)
        self.assertEqual(len(errors), 1)
        self.assertIn('itch_page.md', errors[0])

    def test_forbidden_words_fail(self):
        for text, needle in [
            ('El final de Admiria llega.', 'Admiria'),
            ('Quedan 14 días.', '14-day interval'),
            ('El epílogo en D2.', 'D2'),
        ]:
            with self.subTest(text=text):
                self._write_itch(text)
                errors = []
                vs.check_itch_page(self.root, errors)
                self.assertTrue(errors, 'expected a forbidden word for: %s' % text)
                self.assertIn(needle, errors[0])

    def test_clean_page_passes(self):
        self._write_itch('Estudiaste cinco años para terminar escribiendo prompts.')
        errors = []
        vs.check_itch_page(self.root, errors)
        self.assertEqual(errors, [])


@mock.patch.dict(os.environ, ISOLATED_GIT_ENV)
class GitRepoTestCase(unittest.TestCase):
    """Base class: a throwaway Git repository whose index is the tracked set."""

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)
        subprocess.run(['git', 'init', '-q'], cwd=self.root, check=True, capture_output=True)

    def track(self, name, data=b'x'):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data if isinstance(data, bytes) else data.encode('utf-8'))
        subprocess.run(['git', 'add', '--', name], cwd=self.root, check=True, capture_output=True)


class CheckAssetLicensesTest(GitRepoTestCase):
    def run_check(self):
        errors = []
        vs.check_asset_licenses(self.root, errors)
        return errors

    def test_asset_folder_without_licenses_entry_fails(self):
        self.track('game/world/props/chair.glb')
        errors = self.run_check()
        self.assertEqual(len(errors), 1)
        self.assertIn('game/world/props', errors[0])
        self.assertIn('LICENSES.md', errors[0])

    def test_every_asset_extension_is_checked(self):
        for ext in ('glb', 'blend', 'png', 'ogg', 'wav'):
            with self.subTest(ext=ext):
                self.setUp()
                self.track(f'game/world/props/a.{ext}')
                self.assertEqual(len(self.run_check()), 1)

    def test_licenses_file_in_the_same_folder_covers_it(self):
        self.track('game/world/props/chair.glb')
        self.track('game/world/props/LICENSES.md', '# own folder')
        self.assertEqual(self.run_check(), [])

    def test_ancestor_licenses_naming_the_repo_path_covers_it(self):
        self.track('game/world/props/chair.glb')
        self.track('game/world/LICENSES.md', '| `game/world/props/` | Blender | no | ok |')
        self.assertEqual(self.run_check(), [])

    def test_ancestor_licenses_naming_the_relative_path_covers_it(self):
        self.track('game/world/props/chair.glb')
        self.track('game/world/LICENSES.md', '| `props/` | Blender |')
        self.assertEqual(self.run_check(), [])

    def test_ancestor_licenses_naming_a_file_in_the_folder_covers_it(self):
        self.track('game/world/props/chair.glb')
        self.track('game/world/LICENSES.md', '`props/chair.glb` was made in Blender')
        self.assertEqual(self.run_check(), [])

    def test_ancestor_licenses_that_does_not_name_the_folder_fails(self):
        self.track('game/world/props/chair.glb')
        self.track('game/world/LICENSES.md', 'Generic text with no folder paths.')
        self.assertEqual(len(self.run_check()), 1)

    def test_naming_the_parent_does_not_cover_the_child(self):
        self.track('game/world/chars/skinned/wardrobe/shirt.glb')
        self.track('game/world/LICENSES.md', '`chars/` and `chars/skinned/` only')
        self.assertEqual(len(self.run_check()), 1)

    def test_naming_a_deeper_folder_does_not_cover_the_shallower_one(self):
        self.track('game/world/chars/shirt.glb')
        self.track('game/world/LICENSES.md', '`chars/skinned/wardrobe/` only')
        self.assertEqual(len(self.run_check()), 1)

    def test_a_similar_folder_name_does_not_cover(self):
        self.track('game/world/props/chair.glb')
        self.track('game/world/LICENSES.md', '`props_old/` and `my_props/`')
        self.assertEqual(len(self.run_check()), 1)

    def test_folders_without_assets_and_paths_outside_game_are_ignored(self):
        self.track('game/world/props/chair.gd')
        self.track('tools/data/sample.png')
        self.track('game/world/props/notes.md')
        self.assertEqual(self.run_check(), [])

    def test_each_uncovered_folder_is_reported_once(self):
        self.track('game/world/a/one.png')
        self.track('game/world/a/two.png')
        self.track('game/world/b/one.wav')
        self.assertEqual(len(self.run_check()), 2)

    def test_folder_names_with_spaces_and_unicode_are_handled(self):
        self.track('game/world/música grande/a.ogg')
        errors = self.run_check()
        self.assertEqual(len(errors), 1)
        self.assertIn('música grande', errors[0])


class CheckOrphanUidFilesTest(GitRepoTestCase):
    def run_check(self):
        errors = []
        vs.check_orphan_uid_files(self.root, errors)
        return errors

    def test_uid_without_its_script_fails(self):
        self.track('game/core/gone.gd.uid', 'uid://abc')
        errors = self.run_check()
        self.assertEqual(len(errors), 1)
        self.assertIn('game/core/gone.gd.uid', errors[0])

    def test_uid_next_to_its_script_passes(self):
        self.track('game/core/there.gd')
        self.track('game/core/there.gd.uid', 'uid://abc')
        self.assertEqual(self.run_check(), [])

    def test_uid_of_a_shader_or_resource_follows_the_same_rule(self):
        self.track('game/core/a.gdshader.uid', 'uid://abc')
        self.track('game/core/b.tres', '')
        self.track('game/core/b.tres.uid', 'uid://def')
        errors = self.run_check()
        self.assertEqual(len(errors), 1)
        self.assertIn('a.gdshader.uid', errors[0])

    def test_untracked_sibling_does_not_count(self):
        self.track('game/core/ghost.gd.uid', 'uid://abc')
        (self.root / 'game/core/ghost.gd').write_text('extends Node\n')
        self.assertEqual(len(self.run_check()), 1)

    def test_uid_name_with_spaces_is_handled(self):
        self.track('game/core/un archivo.gd.uid', 'uid://abc')
        self.assertEqual(len(self.run_check()), 1)


class CheckGameFilenamesTest(GitRepoTestCase):
    def run_check(self):
        errors = []
        vs.check_game_filenames(self.root, errors)
        return errors

    def test_space_in_a_file_name_fails(self):
        self.track('game/world/characters/shirt Lona y cordones.png')
        errors = self.run_check()
        self.assertEqual(len(errors), 1)
        self.assertIn('shirt Lona y cordones.png', errors[0])

    def test_non_ascii_in_a_file_name_fails(self):
        self.track('game/world/characters/skirt_Tela \u00b7 a.png')
        self.track('game/presentation/menus/m\u00fasica.ogg')
        self.assertEqual(len(self.run_check()), 2)

    def test_space_in_a_folder_name_fails(self):
        self.track('game/world/my props/chair.glb')
        self.assertEqual(len(self.run_check()), 1)

    def test_plain_ascii_names_pass(self):
        self.track('game/world/props/chair_01-a.v2.glb')
        self.assertEqual(self.run_check(), [])

    def test_names_outside_game_are_ignored(self):
        self.track('docs/sources/Mi documento.docx')
        self.track('docs/qa/m\u00fasica.md')
        self.assertEqual(self.run_check(), [])


class CheckLineBudgetTest(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)

    def _write_script(self, relative, lines):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text('pass\n' * lines, encoding='utf-8')

    def test_app_script_over_budget_warns(self):
        self._write_script('game/app/session/big.gd', vs.APP_SCRIPT_LINE_BUDGET + 1)
        warnings = []
        vs.check_line_budget(self.root, warnings)
        self.assertEqual(len(warnings), 1)
        self.assertIn('game/app/session/big.gd', warnings[0])
        self.assertIn(str(vs.APP_SCRIPT_LINE_BUDGET + 1), warnings[0])

    def test_scripts_within_budget_or_outside_app_pass(self):
        self._write_script('game/app/session/small.gd', vs.APP_SCRIPT_LINE_BUDGET)
        self._write_script('game/world/big.gd', vs.APP_SCRIPT_LINE_BUDGET + 10)
        warnings = []
        vs.check_line_budget(self.root, warnings)
        self.assertEqual(warnings, [])

    def test_over_budget_does_not_fail_main(self):
        with mock.patch.object(vs, 'find_app_scripts_over_budget',
                               return_value=[('game/app/session/big.gd', 9000)]), \
                mock.patch.object(vs, 'check_lfs_threshold'), \
                mock.patch('builtins.print') as printed:
            vs.main()  # sys.exit(1) would raise SystemExit here
        output = ' '.join(str(call.args[0]) for call in printed.call_args_list)
        self.assertIn('Warning: game/app/session/big.gd has 9000 lines', output)


if __name__ == '__main__':
    unittest.main()
