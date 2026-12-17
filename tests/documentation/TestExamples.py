"""An example without a test, or a guide block without its code, must fail scripts/check-examples.py."""

import importlib.util
import pathlib
import shutil
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location('check_examples', ROOT / 'scripts/check-examples.py')
CHECKER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CHECKER)
COPIED = ('README.md', 'docs/consumer-requirements.md', 'examples', 'tests/CMakeLists.txt',
          'tests/consumer/documented', 'tests/consumer/package/ReadmeExamples.cpp',
          'tests/consumer/package/ReadmeQuickstart.cpp')


class ExamplesTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = pathlib.Path(directory.name)
        for name in COPIED:
            source, target = ROOT / name, self.root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            if source.is_dir():
                shutil.copytree(source, target)
            else:
                shutil.copyfile(source, target)

    def edit(self, name, old, new):
        path = self.root / name
        text = path.read_text(encoding='utf-8')
        self.assertIn(old, text)
        path.write_text(text.replace(old, new, 1), encoding='utf-8')

    def assertRefused(self, message):
        self.assertIn(message, '\n'.join(CHECKER.check(self.root)))

    def test_repository_passes(self):
        self.assertEqual(CHECKER.check(ROOT), [])

    def test_example_without_test_is_refused(self):
        (self.root / 'examples/New.cpp').write_text('int main() {}\n', encoding='utf-8')
        self.assertRefused('examples/New.cpp: not built')
        with (self.root / 'examples/CMakeLists.txt').open('a', encoding='utf-8') as build:
            build.write('\nadd_executable(mddlog_new New.cpp)\n')
        self.assertRefused('no CTest test runs mddlog_new')

    def test_snippet_changed_without_its_code_is_refused(self):
        self.edit('README.md', '"EMERGENCY_SHUTDOWN"', '"SHUTDOWN"')
        self.assertRefused('differs from tests/consumer/package/ReadmeExamples.cpp#admit')

    def test_code_changed_without_its_snippet_is_refused(self):
        self.edit('tests/consumer/documented/subdirectory/CMakeLists.txt', 'add_subdirectory(mddlog)', 'add_subdirectory(mdd)')
        self.assertRefused('#subdirectory')

    def test_unmarked_block_is_refused(self):
        with (self.root / 'README.md').open('a', encoding='utf-8') as readme:
            readme.write('\n```cpp\nint x;\n```\n')
        self.assertRefused('neither compiled')


if __name__ == '__main__':
    unittest.main()
