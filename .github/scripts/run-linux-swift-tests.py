#!/usr/bin/env python3
"""Run the Swift tests that do not need an Apple toolchain (#299).

The tests `.github/linux/skipped-swift-tests.tsv` lists need xcrun, an Apple
SDK or the Tuist fixture project; every other test runs. A listed test that no
longer exists fails the run, so the list cannot hide anything by going stale.
"""

import argparse
import os
from pathlib import Path
import re
import subprocess
import sys
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[2]
SKIPPED = ROOT / '.github/linux/skipped-swift-tests.tsv'


def skipped_tests():
    entries = {}
    for line in SKIPPED.read_text().splitlines():
        if not line or line.startswith('#'):
            continue
        test, reason = line.split('\t', 1)
        entries[test] = reason
    return entries


def swift(*args):
    return subprocess.run(['swift', *args], cwd=ROOT, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scratch-path')
    args = parser.parse_args()
    scratch = ['--scratch-path', args.scratch_path] if args.scratch_path else []

    skipped = skipped_tests()
    listed = swift('test', 'list', *scratch, '--skip-build')
    if listed.returncode:
        sys.exit(listed.stdout)
    existing = set(listed.stdout.split())
    stale = sorted(set(skipped) - existing)
    if stale:
        sys.exit('Skipped tests that no longer exist:\n' + '\n'.join(stale))

    # Swift Testing matches a pattern against more than the identifier, so `$`
    # never matches; the identifier ends at its argument list, so a prefix match
    # on the whole identifier selects that one test.
    filters = [flag for test in skipped for flag in ('--skip', '^' + re.escape(test))]
    report = Path(args.scratch_path or ROOT / '.build') / 'linux-tests.xml'
    run = swift('test', *scratch, '--skip-build', '--xunit-output', str(report), *filters)
    print(run.stdout)

    # Swift Testing writes its own report next to the XCTest one.
    cases = ElementTree.parse(report.with_name('linux-tests-swift-testing.xml')).iter('testcase')
    outcomes = [('failed' if case.find('failure') is not None else 'passed') for case in cases]
    passed, failed = outcomes.count('passed'), outcomes.count('failed')
    summary = [
        '## Linux Swift tests',
        '',
        f'- Ran: {passed + failed} tests of {len(existing)} listed ({passed} passed, {failed} failed)',
        f'- Skipped: {len(skipped)}, each needing an Apple toolchain',
        '',
        '| Skipped test | Needs |',
        '|---|---|',
        *(f'| `{test}` | {reason} |' for test, reason in sorted(skipped.items())),
    ]
    if 'GITHUB_STEP_SUMMARY' in os.environ:
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a') as output:
            output.write('\n'.join(summary) + '\n')
    print('\n'.join(summary[:4]))
    sys.exit(run.returncode)


if __name__ == '__main__':
    main()
