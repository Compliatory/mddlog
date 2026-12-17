#!/usr/bin/env python3
"""Fails when a public example has no test, or a documented snippet drifts from its code (#176)."""

import argparse
import pathlib
import re
import sys

EXAMPLES = 'examples'
# Every C++ or CMake block of these guides quotes compiled code or says that it is illustrative.
GUIDES = ('README.md', 'docs/consumer-requirements.md')
BLOCK = re.compile(r'^(?P<marker><!-- [^\n]*-->\n)?```(?P<language>cpp|cmake)\n(?P<body>.*?)\n```$', re.MULTILINE | re.DOTALL)
SNIPPET = re.compile(r'<!-- snippet: (?P<path>[^#\s]+)#(?P<name>[a-z0-9-]+) -->')
ILLUSTRATIVE = re.compile(r'<!-- illustrative: \S.* -->')
REGION_MARKER = re.compile(r'\s*(//|#) \[/?example:[a-z0-9-]+\]')


def region(text, name):
    """The lines between the markers of one region, without any marker line; None when absent."""
    found = re.search(rf'^(?://|#) \[example:{name}\]\n(.*?)\n(?://|#) \[/example:{name}\]$', text, re.MULTILINE | re.DOTALL)
    if not found:
        return None
    return '\n'.join(line for line in found.group(1).split('\n') if not REGION_MARKER.fullmatch(line))


def check_snippets(root):
    errors = []
    for guide in GUIDES:
        text = (root / guide).read_text(encoding='utf-8')
        for block in BLOCK.finditer(text):
            line = text.count('\n', 0, block.start('body'))
            marker = (block['marker'] or '').strip()
            if ILLUSTRATIVE.fullmatch(marker):
                continue
            quoted = SNIPPET.fullmatch(marker)
            if not quoted:
                errors.append(f'{guide}:{line}: block neither compiled (snippet:) nor marked illustrative:')
                continue
            source = root / quoted['path']
            body = region(source.read_text(encoding='utf-8'), quoted['name']) if source.is_file() else None
            if body is None:
                errors.append(f'{guide}:{line}: no region {quoted["name"]} in {quoted["path"]}')
            elif body != block['body']:
                errors.append(f'{guide}:{line}: differs from {quoted["path"]}#{quoted["name"]}')
    return errors


def without_comments(text):
    return '\n'.join(line.split('#', 1)[0] for line in text.split('\n'))


def check_examples(root):
    """Each source belongs to an example target, and each target is run by a CTest test."""
    build = without_comments((root / EXAMPLES / 'CMakeLists.txt').read_text(encoding='utf-8'))
    tests = without_comments((root / 'tests/CMakeLists.txt').read_text(encoding='utf-8'))
    targets = dict(re.findall(r'add_executable\((\w+)\s+([^)]*)\)', build))
    errors = []
    built = {name for sources in targets.values() for name in sources.split()}
    for source in sorted((root / EXAMPLES).glob('*.cpp')):
        if source.name not in built:
            errors.append(f'{EXAMPLES}/{source.name}: not built by {EXAMPLES}/CMakeLists.txt')
    # A test runs a target through add_test(COMMAND target), $<TARGET_FILE:target> or the helper.
    run = set()
    for command in re.findall(r'add_test\((?:[^()]|\([^()]*\))*\)', tests):
        run.update(re.findall(r'COMMAND\s+(\w+)', command))
        run.update(re.findall(r'\$<TARGET_FILE:(\w+)>', command))
    run.update(re.findall(r'mddlog_run_example\(\w+\s+(mddlog_\w+)', tests))
    errors.extend(f'{EXAMPLES}: no CTest test runs {target}' for target in sorted(set(targets) - run))
    return errors


def check(root):
    return check_examples(root) + check_snippets(root)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=pathlib.Path, default=pathlib.Path(__file__).resolve().parent.parent)
    errors = check(parser.parse_args().root)
    for error in errors:
        print(f'error: {error}', file=sys.stderr)
    if not errors:
        print('Examples: every example has a test and every guide block is compiled or marked illustrative.')
    return 1 if errors else 0


if __name__ == '__main__':
    sys.exit(main())
