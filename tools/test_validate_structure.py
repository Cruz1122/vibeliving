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
