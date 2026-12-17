"""The qualified tuples: an unexpected version is refused, and the matrix names each one (#175)."""

import importlib.util
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location('check_toolchain', ROOT / 'scripts/check-toolchain.py')
TOOLCHAIN = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(TOOLCHAIN)
EXPECTED = json.loads((ROOT / 'docs/qualified-toolchains.json').read_text(encoding='utf-8'))


def record(leg):
    wanted = EXPECTED['legs'][leg]
    built = {field: wanted[field] for field in TOOLCHAIN.FIELDS}
    built['compilerVersion'] = wanted['compilerVersions'][0]
    return {'toolchain': built}


class Toolchains(unittest.TestCase):
    def test_each_leg_accepts_its_tuple_and_refuses_another_version(self):
        for leg in EXPECTED['legs']:
            self.assertEqual(TOOLCHAIN.check(EXPECTED, leg, record(leg)), [])
            for field in (*TOOLCHAIN.FIELDS, 'compilerVersion'):
                changed = record(leg)
                changed['toolchain'][field] = 'unexpected'
                self.assertEqual(len(TOOLCHAIN.check(EXPECTED, leg, changed)), 1, (leg, field))
        self.assertEqual(TOOLCHAIN.check(EXPECTED, 'absent', {}), ['unknown leg absent'])

    def test_the_matrix_names_every_qualified_version_and_the_workflows_check_each_leg(self):
        matrix = (ROOT / 'docs/compatibility-matrix.md').read_text(encoding='utf-8')
        workflows = ''.join(path.read_text(encoding='utf-8') for path in (ROOT / '.github/workflows').glob('*.yml'))
        for leg, wanted in EXPECTED['legs'].items():
            for version in (*wanted['compilerVersions'], wanted['cmakeVersion']):
                self.assertIn(version.removesuffix('.0') if wanted['compilerId'] == 'MSVC' else version, matrix, leg)
            self.assertIn(f'scripts/check-toolchain.py {leg} ', workflows, leg)


if __name__ == '__main__':
    unittest.main()
