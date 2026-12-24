#!/usr/bin/env python3
"""Build the macOS fixture's static framework and static XCFramework."""

from pathlib import Path
import platform
import plistlib
import shutil
import subprocess
import tempfile

FIXTURE = Path(__file__).resolve().parents[2] / 'fixture/iOS'
SOURCES = FIXTURE / 'StaticPrebuiltSources'
OUTPUT = FIXTURE / 'StaticPrebuilt'


def run(*arguments):
    subprocess.run(arguments, check=True)


def framework(name, root, scratch, minimum):
    result = root / f'{name}.framework'
    (result / 'Headers').mkdir(parents=True)
    (result / 'Modules').mkdir()
    shutil.copyfile(SOURCES / f'{name}.h', result / 'Headers' / f'{name}.h')
    (result / 'Modules/module.modulemap').write_text(
        f'framework module {name} {{\n'
        f'    umbrella header "{name}.h"\n'
        '    export *\n'
        '}\n')
    (result / 'Info.plist').write_bytes(plistlib.dumps({
        'CFBundleExecutable': name,
        'CFBundleIdentifier': f'com.bazel.{name}',
        'CFBundleName': name,
        'CFBundlePackageType': 'FMWK',
        'CFBundleShortVersionString': '1.0',
        'CFBundleVersion': '1',
        'CFBundleSupportedPlatforms': ['MacOSX'],
    }))
    obj = scratch / f'{name}.o'
    run('/usr/bin/xcrun', '--sdk', 'macosx', 'clang', '-arch', platform.machine(),
        f'-mmacosx-version-min={minimum}', '-c', str(SOURCES / f'{name}.c'), '-o', str(obj))
    run('/usr/bin/xcrun', '--sdk', 'macosx', 'libtool', '-static', '-o', str(result / name), str(obj))
    return result


def main():
    sdk = Path(subprocess.check_output(
        ['/usr/bin/xcrun', '--sdk', 'macosx', '--show-sdk-path'], text=True).strip())
    settings = plistlib.loads((sdk / 'SDKSettings.plist').read_bytes())
    minimum = settings['SupportedTargets']['macosx']['MinimumDeploymentTarget']
    if OUTPUT.exists():
        shutil.rmtree(OUTPUT)
    OUTPUT.mkdir()
    with tempfile.TemporaryDirectory(prefix='bazelize-static-prebuilt-') as temporary:
        scratch = Path(temporary)
        framework('StaticPlain', OUTPUT, scratch, minimum)
        packed = framework('StaticPacked', scratch, scratch, minimum)
        run('/usr/bin/xcodebuild', '-create-xcframework', '-framework', str(packed),
            '-output', str(OUTPUT / 'StaticPacked.xcframework'))
    print('Prepared static .framework and .xcframework fixtures')


if __name__ == '__main__':
    main()
