#!/usr/bin/env python3
"""Run the Swift tests that do not need an Apple toolchain (#299).

The tests `.github/linux/skipped-swift-tests.tsv` lists need xcrun, an Apple
SDK or the Tuist fixture project; every other test runs. A listed test that no
longer exists fails the run, so the list cannot hide anything by going stale.

A test that skips itself at runtime is reported with its reason and never
counts as run. The run fails when no test actually ran, and keeps the exit
status of `swift test` when that is not zero.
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


def skipped_tests(path):
    entries = {}
    for line in path.read_text().splitlines():
        if not line or line.startswith('#'):
            continue
        test, reason = line.split('\t', 1)
        entries[test] = reason
    return entries


def swift(*args):
    return subprocess.run(['swift', *args], cwd=ROOT, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT)


def outcomes(reports):
    """Passed and failed counts, and each runtime skip with its reason, from xUnit reports."""
    passed, failed, skips = 0, 0, []
    for report in reports:
        for case in ElementTree.parse(report).iter('testcase'):
            skipped = case.find('skipped')
            if case.find('failure') is not None or case.find('error') is not None:
                failed += 1
            elif skipped is not None:
                reason = (skipped.text or skipped.get('message') or '').strip()
                skips.append((f"{case.get('classname')}/{case.get('name')}", reason or 'no reason given'))
            else:
                passed += 1
    return passed, failed, skips


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scratch-path')
    parser.add_argument('--skip-list', type=Path, default=SKIPPED)
    args = parser.parse_args()
    scratch = ['--scratch-path', args.scratch_path] if args.scratch_path else []

    skipped = skipped_tests(args.skip_list)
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

    # XCTest writes the named report; Swift Testing writes its own next to it.
    reports = [path for path in (report, report.with_name(report.stem + '-swift-testing.xml'))
               if path.exists()]
    passed, failed, skips = outcomes(reports)
    ran = passed + failed
    unreported = len(existing) - len(skipped) - ran - len(skips)
    counts = [
        f'- Ran: {ran} of {len(existing)} listed ({passed} passed, {failed} failed)',
        f'- Skipped at runtime: {len(skips)}',
        f'- Excluded by the skip list: {len(skipped)}',
        *([f'- Not in any report: {unreported}'] if unreported else []),
    ]
    tables = [
        *(['| Skipped at runtime | Reason |', '|---|---|',
           *(f'| `{test}` | {reason} |' for test, reason in sorted(skips)), ''] if skips else []),
        '| Excluded test | Needs |',
        '|---|---|',
        *(f'| `{test}` | {reason} |' for test, reason in sorted(skipped.items())),
    ]
    if 'GITHUB_STEP_SUMMARY' in os.environ:
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a') as output:
            output.write('\n'.join(['## Linux Swift tests', '', *counts, '', *tables]) + '\n')
    print('\n'.join(counts))
    for test, reason in sorted(skips):
        print(f'Skipped at runtime: {test}: {reason}')

    if run.returncode:
        sys.exit(run.returncode)
    if failed:
        sys.exit(f'{failed} tests failed although swift test exited 0')
    if not ran:
        sys.exit('No Swift test ran')


if __name__ == '__main__':
    main()
