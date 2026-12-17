"""Inventory, format, history and snippet controls of scripts/check-compatibility.py (#121)."""
import importlib.util
from pathlib import Path
import hashlib
import json
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location('compatibility', ROOT / 'scripts/check-compatibility.py')
COMPATIBILITY = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(COMPATIBILITY)

# The repository subset the checker reads, copied so negative controls never touch the checkout.
SUBSET = ('CMakeLists.txt', 'cmake/mddlogConfig.cmake.in', 'cmake/MddlogBuildInfo.cmake', 'include',
          'tools/AuditTool.cpp', 'scripts/package-source.py', 'docs/api/public-surface.json',
          'docs/adr/ADR-007-compatibility-and-distribution.md', 'docs/migration',
          'tests/consumer/package/MigrationExamples.cpp', 'tests/archives/audit-export',
          'tests/consumer/previous-release', 'tests/archives/state', 'CHANGELOG.md',
          'docs/api/reference.md', 'tests/consumer/package/ReferenceExamples.cpp')


def git(root, *arguments):
    subprocess.run(['git', '-C', str(root), *arguments], check=True, capture_output=True,
                   env={'GIT_AUTHOR_NAME': 'test', 'GIT_AUTHOR_EMAIL': 'test@example.invalid',
                        'GIT_COMMITTER_NAME': 'test', 'GIT_COMMITTER_EMAIL': 'test@example.invalid',
                        'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_SYSTEM': '/dev/null',
                        'PATH': '/usr/bin:/bin:/usr/local/bin'})


class CompatibilityTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.root = Path(self.directory.name)
        for item in SUBSET:
            source, target = ROOT / item, self.root / item
            target.parent.mkdir(parents=True, exist_ok=True)
            if source.is_dir():
                shutil.copytree(source, target)
            else:
                shutil.copy2(source, target)

    def tearDown(self):
        self.directory.cleanup()

    def edit(self, path, old, new):
        file = self.root / path
        text = file.read_text(encoding='utf-8')
        self.assertIn(old, text, f'fixture drift in {path}')
        file.write_text(text.replace(old, new, 1), encoding='utf-8')

    def surface(self, mutate):
        file = self.root / 'docs/api/public-surface.json'
        data = json.loads(file.read_text(encoding='utf-8'))
        mutate(data)
        file.write_text(json.dumps(data, indent=2), encoding='utf-8')

    def assertRefused(self, fragment, use_git=False):
        errors = COMPATIBILITY.check(self.root, use_git)
        self.assertTrue(any(fragment in error for error in errors), errors)

    def test_repository_is_consistent(self):
        self.assertEqual(COMPATIBILITY.check(ROOT), [])
        self.assertEqual(COMPATIBILITY.check(self.root), [])

    def test_unregistered_or_uninventoried_module_is_refused(self):
        (self.root / 'include/mddlog/adapter/Extra.cppm').write_text('export module mddlog.adapter.extra;\n')
        self.assertRefused('module interface not registered')
        self.edit('CMakeLists.txt', 'include/mddlog/Log.cppm\n', 'include/mddlog/Log.cppm\n        include/mddlog/adapter/Extra.cppm\n')
        self.assertRefused('module mddlog.adapter.extra: not inventoried')

    def test_component_move_is_refused(self):
        self.surface(lambda data: data['modules']['mddlog.adapter.filestoragemedium'].update(component='full'))
        self.assertRefused('component is full, CMake says file_storage')

    def test_deprecated_tier_matches_the_umbrella_attributes(self):
        self.surface(lambda data: data['umbrella']['names']['crc32c'].update(tier='stable-candidate'))
        self.assertRefused('crc32c: [[deprecated]] in the umbrella but not in the deprecated tier')
        self.surface(lambda data: data['umbrella']['names']['crc32c'].update(tier='deprecated'))
        self.surface(lambda data: data['umbrella']['names']['AuditChain'].update(tier='deprecated'))
        self.assertRefused('AuditChain: deprecated tier without [[deprecated]] in the umbrella')

    def declare_break(self, migration='docs/migration/v0.2-to-1.0.md'):
        def mutate(data):
            data['breaks'].append({'file': 'tests/consumer/package/FullConsumer.cpp', 'reason': 'renamed', 'migration': migration})
        file = self.root / 'tests/consumer/previous-release/manifest.json'
        data = json.loads(file.read_text(encoding='utf-8'))
        mutate(data)
        file.write_text(json.dumps(data), encoding='utf-8')

    def test_declared_break_needs_guide_changelog_and_a_version_that_allows_it(self):
        self.declare_break('docs/migration/absent.md')
        self.assertRefused('missing migration guide')
        self.setUp()
        self.declare_break()
        (self.root / 'CHANGELOG.md').write_text('# Changelog\n', encoding='utf-8')
        self.assertRefused('CHANGELOG.md does not point to')
        self.setUp()
        self.declare_break()
        self.assertEqual(COMPATIBILITY.check(self.root), [])
        manifest = self.root / 'tests/consumer/previous-release/manifest.json'
        manifest.write_text(manifest.read_text(encoding='utf-8').replace('v0.4.0', 'v1.0.0'), encoding='utf-8')
        text = (self.root / 'CMakeLists.txt').read_text(encoding='utf-8')
        (self.root / 'CMakeLists.txt').write_text(re.sub(r'(project\(\s*mddlog\s+VERSION\s+)[0-9.]+', r'\g<1>1.1.0', text),
                                                 encoding='utf-8')
        self.assertRefused('a source break needs a new major version from 1.0')

    def test_umbrella_change_is_refused(self):
        self.edit('include/mddlog/mddlog.cppm', 'using adapter::AuditChain;\n', '')
        self.assertRefused('umbrella name AuditChain: inventoried but not exported')
        self.edit('include/mddlog/mddlog.cppm', 'using core::WriteResult;\n', 'using core::WriteResult;\nusing core::Unlisted;\n')
        self.assertRefused('umbrella name Unlisted: exported but not inventoried')

    def test_silent_format_version_change_is_refused(self):
        self.edit('include/mddlog/adapter/AuditLayout.cppm', 'storageLayoutVersion = 1;', 'storageLayoutVersion = 2;')
        self.assertRefused('format segment-layout')

    def test_installed_warnings_and_missing_component_are_refused(self):
        self.edit('CMakeLists.txt', 'set(_mddlog_installed_targets mddlog mddlog-core mddlog_options)',
                  'set(_mddlog_installed_targets mddlog mddlog-core mddlog_options mddlog_warnings)')
        self.assertRefused('mddlog_warnings must stay build-only')
        self.edit('cmake/mddlogConfig.cmake.in', 'set(mddlog_audit_tool_FOUND', 'set(mddlog_audit_tool_PRESENT')
        self.assertRefused('component audit_tool never reports FOUND')

    def test_migration_snippet_drift_is_refused(self):
        self.edit('tests/consumer/package/MigrationExamples.cpp', 'logger.info("Primed");', 'logger.info("Ready");')
        self.assertRefused('snippet diagnostic-after differs')

    def test_duplicate_json_key_is_refused(self):
        file = self.root / 'docs/api/public-surface.json'
        file.write_text(file.read_text(encoding='utf-8').replace('{', '{"status": "candidate", ', 1), encoding='utf-8')
        self.assertRefused('duplicate JSON key')

    def without_previous_consumer_check(self):
        """The history fixtures tag invented releases; the frozen consumer has its own test."""
        original = COMPATIBILITY.check_previous_consumer
        COMPATIBILITY.check_previous_consumer = lambda root, use_git: []
        self.addCleanup(setattr, COMPATIBILITY, 'check_previous_consumer', original)
        states = COMPATIBILITY.check_state_archives
        COMPATIBILITY.check_state_archives = lambda root, surface, use_git: []
        self.addCleanup(setattr, COMPATIBILITY, 'check_state_archives', states)

    @unittest.skipUnless(shutil.which('git'), 'git is required')
    def test_frozen_consumer_must_match_the_latest_release(self):
        frozen = 'tests/consumer/previous-release/tests/consumer/package/FullConsumer.cpp'
        base = self.root / 'tests/consumer/previous-release'
        manifest = json.loads((base / 'manifest.json').read_text(encoding='utf-8'))
        git(self.root, 'init', '-q')
        # The fixture release holds every file the manifest does not list as added, and no other
        # consumer file of the current tree.
        for path in sorted((self.root / 'tests/consumer/package').glob('*')):
            if not (base / path.relative_to(self.root)).is_file():
                path.unlink()
        for path in sorted(base.rglob('*')):
            name = path.relative_to(base).as_posix()
            if path.is_file() and name not in {'manifest.json', 'README.md', *manifest['added']}:
                target = self.root / name
                target.parent.mkdir(parents=True, exist_ok=True)
                if not target.exists():
                    shutil.copy2(path, target)
                else:
                    target.write_bytes(path.read_bytes())
        git(self.root, 'add', '-A')
        git(self.root, 'commit', '-q', '-m', 'release')
        git(self.root, 'tag', manifest['release'])
        self.assertEqual(COMPATIBILITY.check_previous_consumer(self.root, True), [])
        self.edit(frozen, 'return 1;', 'return 11;')
        self.assertTrue(any('without a declared break' in error
                            for error in COMPATIBILITY.check_previous_consumer(self.root, True)))
        self.edit(frozen, 'return 11;', 'return 1;')
        removed = base / 'tests/consumer/package/FullConsumer.cpp'
        kept = removed.read_bytes()
        removed.unlink()
        self.assertTrue(any('removed without a declared break' in error
                            for error in COMPATIBILITY.check_previous_consumer(self.root, True)))
        removed.write_bytes(kept)
        git(self.root, 'tag', 'v9.0.0')
        self.assertTrue(any('the latest release is v9.0.0' in error
                            for error in COMPATIBILITY.check_previous_consumer(self.root, True)))

    @unittest.skipUnless(shutil.which('git'), 'git is required')
    def test_release_history_controls(self):
        self.without_previous_consumer_check()
        git(self.root, 'init', '-q')
        git(self.root, 'add', '-A')
        git(self.root, 'commit', '-q', '-m', 'fixture')
        # A synthetic release: every current name is "released" in 0.2.0 by this tag.
        git(self.root, 'tag', 'v0.2.0')
        self.assertRefused('since 0.1.0, first released in 0.2.0', use_git=True)
        self.surface(lambda data: [entry.update(since='0.2.0')
                                   for section in (data['modules'], data['umbrella']['names'])
                                   for entry in section.values()])
        self.assertEqual(COMPATIBILITY.check(self.root, True), [])

        # A removal after release needs a removed[] record; an archive fixture is required.
        self.edit('include/mddlog/mddlog.cppm', 'using adapter::AuditChain;\n', '')
        self.surface(lambda data: data['umbrella']['names'].pop('AuditChain'))
        self.assertRefused('umbrella name AuditChain: released in 0.2.0, now absent', use_git=True)
        self.surface(lambda data: data['removed'].append(
            {'name': 'AuditChain', 'kind': 'umbrella name', 'deprecatedIn': '0.3.0', 'removedIn': '1.0.0',
             'migration': 'docs/migration/v0.2-to-1.0.md'}))
        self.assertEqual(COMPATIBILITY.check(self.root, True), [])
        (self.root / 'tests/archives/audit-export/v0.2.0.json').unlink()
        self.assertRefused('release v0.2.0: no audit archive fixture', use_git=True)

    @unittest.skipUnless(shutil.which('git'), 'git is required')
    def test_version_in_preparation_is_accepted_only_once_declared(self):
        self.without_previous_consumer_check()
        git(self.root, 'init', '-q')
        git(self.root, 'add', '-A')
        git(self.root, 'commit', '-q', '-m', 'fixture')
        git(self.root, 'tag', 'v0.2.0')
        self.surface(lambda data: [entry.update(since='0.2.0')
                                   for section in (data['modules'], data['umbrella']['names'])
                                   for entry in section.values()])
        self.edit('include/mddlog/mddlog.cppm', 'using core::WriteResult;\n', 'using core::WriteResult;\nusing core::Prepared;\n')
        self.surface(lambda data: data['umbrella']['names'].update(
            Prepared={'tier': 'stable-candidate', 'since': '9.9.0'}))
        self.edit('docs/api/reference.md', '## Extensions', '| `Prepared` | fixture |\n\n## Extensions')
        # Step 3a before step 3: 9.9.0 is neither tagged nor declared.
        self.assertRefused('umbrella name Prepared: since 9.9.0, but absent from every release tag', use_git=True)
        cmake = (self.root / 'CMakeLists.txt').read_text(encoding='utf-8')
        version = re.search(r'project\(mddlog VERSION (\S+)', cmake).group(1)
        self.edit('CMakeLists.txt', f'project(mddlog VERSION {version}', 'project(mddlog VERSION 9.9.0')
        self.assertEqual(COMPATIBILITY.check(self.root, True), [])
        # A published name cannot be relabelled with the prepared version.
        self.surface(lambda data: data['umbrella']['names']['AuditChain'].update(since='9.9.0'))
        self.assertRefused('umbrella name AuditChain: since 9.9.0, first released in 0.2.0', use_git=True)
        # A declared version not newer than the tags is not "in preparation".
        self.surface(lambda data: data['umbrella']['names']['AuditChain'].update(since='0.2.0'))
        self.edit('CMakeLists.txt', 'project(mddlog VERSION 9.9.0', 'project(mddlog VERSION 0.1.0')
        self.assertRefused('umbrella name Prepared: since 9.9.0', use_git=True)

    @unittest.skipUnless(shutil.which('git'), 'git is required')
    def test_release_without_umbrella_is_reported_not_raised(self):
        self.without_previous_consumer_check()
        git(self.root, 'init', '-q')
        (self.root / 'README').write_text('pre-module release\n')
        git(self.root, 'add', 'README')
        git(self.root, 'commit', '-q', '-m', 'no modules')
        git(self.root, 'tag', 'v0.0.1')
        # Both git show (no umbrella) and git grep (no module) fail for this tag: one checker error.
        self.assertRefused('release v0.0.1: git show', use_git=True)
        self.assertEqual(COMPATIBILITY.git_lines(self.root, 'grep', '-h', 'no-such-text', 'v0.0.1'), '')

    def test_state_archive_bytes_are_immutable(self):
        archive = self.root / 'tests/archives/state/v0.4.0'
        (archive / 'retained.bin').write_bytes((archive / 'retained.bin').read_bytes()[:-1])
        self.assertRefused('retained.bin: SHA-256 differs from the manifest')
        (archive / 'witness.bin').unlink()
        self.assertRefused('expected exactly')

    @unittest.skipUnless(shutil.which('git'), 'git is required')
    def test_release_without_state_archive_is_refused(self):
        surface = json.loads((self.root / 'docs/api/public-surface.json').read_text(encoding='utf-8'))
        git(self.root, 'init', '-q')
        git(self.root, 'add', '-A')
        git(self.root, 'commit', '-q', '-m', 'fixture')
        git(self.root, 'tag', 'v0.5.0')
        self.assertTrue(any('release v0.5.0: no durable state archive' in error
                            for error in COMPATIBILITY.check_state_archives(self.root, surface, True)))

    @unittest.skipUnless(shutil.which('git'), 'git is required')
    def test_rewritten_archive_is_refused_even_with_its_manifest(self):
        surface = json.loads((self.root / 'docs/api/public-surface.json').read_text(encoding='utf-8'))
        git(self.root, 'init', '-q')
        git(self.root, 'add', '-A')
        git(self.root, 'commit', '-q', '-m', 'fixture')
        archive = self.root / 'tests/archives/state/v0.4.0'
        original = hashlib.sha256((archive / 'retained.bin').read_bytes()).hexdigest()
        (archive / 'retained.bin').write_bytes(b'replaced')
        manifest = archive / 'manifest.json'
        manifest.write_text(manifest.read_text(encoding='utf-8').replace(
            original, hashlib.sha256(b'replaced').hexdigest()), encoding='utf-8')
        self.assertTrue(any('never replaced' in error
                            for error in COMPATIBILITY.check_state_archives(self.root, surface, True)))

    def test_promised_type_or_module_without_reference_entry_is_refused(self):
        reference = self.root / 'docs/api/reference.md'
        text = reference.read_text(encoding='utf-8')
        reference.write_text(text.replace('| `SinkRegistry` |', '| `Registry` |'), encoding='utf-8')
        self.assertRefused('no entry for SinkRegistry')
        reference.write_text(text.replace('### `mddlog.adapter.textlogger`', '### Text logger'), encoding='utf-8')
        self.assertRefused('no section for module mddlog.adapter.textlogger')

    def test_snippet_regions_require_matching_markers(self):
        regions = COMPATIBILITY.snippet_regions('// [migration:a]\nx\n// [/migration:b]\n// [migration:c]\ny\n// [/migration:c]\n')
        self.assertEqual(regions, {'c': 'y'})


if __name__ == '__main__':
    unittest.main()
