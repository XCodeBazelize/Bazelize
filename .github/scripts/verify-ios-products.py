#!/usr/bin/env python3
"""Compare actual iOS products and reject damaged copies."""

import argparse
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile


COMPARER = Path(__file__).with_name('compare-bundles.py')


def compare(reference, generated, baseline):
    return subprocess.run([sys.executable, str(COMPARER), '--reference', str(reference),
                           '--generated', str(generated), '--baseline', str(baseline),
                           '--entitlements'], capture_output=True, text=True)


def negative_checks(reference, generated, baseline):
    for damaged, diagnostic in [
        ('extension', 'missing:PlugIns/ProductProbeExtension.appex'),
        ('resource', 'missing:Probe.txt'),
        ('plist', 'plist:Info.plist:/CFBundleIdentifier'),
        ('alternate-icon', 'plist:Info.plist:/CFBundleIcons/CFBundleAlternateIcons/AlternateIcon/CFBundleIconName'),
    ]:
        with tempfile.TemporaryDirectory(prefix='bazelize-ios-negative-') as scratch:
            copy = Path(scratch) / generated.name
            shutil.copytree(generated, copy, symlinks=True)
            if damaged == 'extension':
                shutil.rmtree(copy / 'PlugIns/ProductProbeExtension.appex')
            elif damaged == 'resource':
                (copy / 'Probe.txt').unlink()
            else:
                path = copy / 'Info.plist'
                values = plistlib.loads(path.read_bytes())
                if damaged == 'alternate-icon':
                    values['CFBundleIcons']['CFBundleAlternateIcons']['AlternateIcon']['CFBundleIconName'] = 'WrongIcon'
                else:
                    values['CFBundleIdentifier'] = 'com.bazel.incorrect'
                path.write_bytes(plistlib.dumps(values))
            result = compare(reference, copy, baseline)
            if result.returncode == 0 or f'::error::{diagnostic}' not in result.stdout:
                raise RuntimeError(f'Damaged {damaged} was not rejected correctly:\n{result.stdout}\n{result.stderr}')
            print(f'PASS: damaged {damaged} rejected', flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--reference', type=Path, required=True)
    parser.add_argument('--generated', type=Path, required=True)
    parser.add_argument('--baseline', type=Path, required=True)
    args = parser.parse_args()
    result = compare(args.reference, args.generated, args.baseline)
    print(result.stdout, end='', flush=True)
    if result.returncode:
        raise RuntimeError(result.stderr or 'iOS product comparison failed')
    negative_checks(args.reference, args.generated, args.baseline)


if __name__ == '__main__':
    main()
