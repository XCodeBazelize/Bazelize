#!/usr/bin/env python3
"""Compare Xcode's watch-only container with the one Bazelize generates.

Xcode copies the platform's `MessagesApplicationStub` in as the container's
executable and nests the watch app in `Watch/`. The generated container must
carry the same entries and the same stub code. The differences listed here are
the ones known and accepted; any other entry on either side fails.
"""

import argparse
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile


# Entries Xcode writes that the generated container does not: the stub's icon
# catalog (compiled from the platform's `MessagesApplicationStub.xcassets`) and
# `PkgInfo`, which rules_apple omits for an iMessage-kind application.
REFERENCE_ONLY = {
    'Assets.car',
    'MessagesApplicationStub60x60@2x.png',
    'MessagesApplicationStub76x76@2x~ipad.png',
    'PkgInfo',
}

CONTAINER_KEYS = ['CFBundleExecutable', 'CFBundlePackageType', 'ITSWatchOnlyContainer', 'LSApplicationLaunchProhibited']


def entries(root):
    return {
        str(path.relative_to(root))
        for path in root.rglob('*')
        if '_CodeSignature' not in path.parts
    }


def plist(path):
    return plistlib.loads(path.read_bytes())


def stub_code(binary, scratch):
    """The arm64 code of a container executable, whatever its signature or fat wrapper."""
    thin = binary
    if len(subprocess.run(['lipo', '-archs', str(binary)], check=True, capture_output=True, text=True).stdout.split()) > 1:
        thin = scratch / binary.name
        subprocess.run(['lipo', str(binary), '-thin', 'arm64', '-output', str(thin)], check=True)
    listing = subprocess.run(['otool', '-tv', str(thin)], check=True, capture_output=True, text=True).stdout
    return '\n'.join(listing.splitlines()[1:])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--reference', type=Path, required=True, help="Xcode's WatchContainer.app")
    parser.add_argument('--generated', type=Path, required=True, help="Bazel's Payload/WatchContainer.app")
    args = parser.parse_args()
    reference, generated = args.reference, args.generated
    failures = []

    expected = entries(reference) - REFERENCE_ONLY
    actual = entries(generated)
    for entry in sorted(expected - actual):
        failures.append(f'missing:{entry}')
    for entry in sorted(actual - expected):
        failures.append(f'extra:{entry}')
    if not any(entry.startswith('Watch/') for entry in actual):
        failures.append('missing:Watch/')

    for key in CONTAINER_KEYS:
        want, got = plist(reference / 'Info.plist').get(key), plist(generated / 'Info.plist').get(key)
        if want != got:
            failures.append(f'plist:Info.plist:/{key}: {want!r} != {got!r}')
    watch = 'Watch/WatchContainerWatch.app/Info.plist'
    for key in ['CFBundleIdentifier', 'CFBundlePackageType', 'WKCompanionAppBundleIdentifier']:
        want, got = plist(reference / watch).get(key), plist(generated / watch).get(key)
        if want != got:
            failures.append(f'plist:{watch}:/{key}: {want!r} != {got!r}')

    with tempfile.TemporaryDirectory(prefix='bazelize-watch-container-') as scratch:
        scratch = Path(scratch)
        (scratch / 'reference').mkdir()
        (scratch / 'generated').mkdir()
        if stub_code(reference / 'WatchContainer', scratch / 'reference') != stub_code(generated / 'WatchContainer', scratch / 'generated'):
            failures.append('stub:WatchContainer: the executable is not the platform stub Xcode copies')

    for failure in failures:
        print(f'::error::{failure}')
    if failures:
        sys.exit(1)
    print(f'PASS: {len(actual)} entries match; only {sorted(REFERENCE_ONLY)} are Xcode-only')


if __name__ == '__main__':
    main()
