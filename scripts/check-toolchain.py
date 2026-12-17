#!/usr/bin/env python3
"""Refuse a build whose toolchain is not the qualified one of its CI leg (#175).

Reads the build record generated at configure time (mddlog-build-info-<config>.json.in) and compares it with
docs/qualified-toolchains.json. A new compiler or CMake version is accepted by a
reviewed change of that file, after the qualification procedure of the matrix.
"""

import argparse
import json
import sys
from pathlib import Path

FIELDS = ('system', 'processor', 'compilerId', 'cmakeVersion')


def check(expected, leg, info):
    """Return the differences between a build record and the qualified leg."""
    if leg not in expected['legs']:
        return [f'unknown leg {leg}']
    wanted = expected['legs'][leg]
    built = info.get('toolchain', {})
    errors = [f'{leg}: {field} is {built.get(field)}, qualified {wanted[field]}'
              for field in FIELDS if built.get(field) != wanted[field]]
    if built.get('compilerVersion') not in wanted['compilerVersions']:
        errors.append(f'{leg}: compilerVersion is {built.get("compilerVersion")}, '
                      f'qualified {", ".join(wanted["compilerVersions"])}')
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('leg')
    parser.add_argument('build_dir', type=Path)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    expected = json.loads((args.root / 'docs/qualified-toolchains.json').read_text(encoding='utf-8'))
    records = sorted(args.build_dir.glob('mddlog-build-info-*.json.in'))
    if not records:
        print(f'{args.build_dir}: no build record; configure mddlog first', file=sys.stderr)
        return 1
    errors = []
    for record in records:
        errors.extend(check(expected, args.leg, json.loads(record.read_text(encoding='utf-8'))))
    for error in errors:
        print(error, file=sys.stderr)
    if not errors:
        print(f'Toolchain: {args.leg} matches the qualified tuple.')
    return 1 if errors else 0


if __name__ == '__main__':
    sys.exit(main())
