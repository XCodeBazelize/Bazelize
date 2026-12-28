#!/usr/bin/env python3
"""Verify Xcode dylib consumers link dynamically and honor Copy Files."""

import argparse
from pathlib import Path
import subprocess
import tempfile
import zipfile


PRODUCT = 'libRenamedMath.dylib'
INSTALL_NAME = f'@rpath/{PRODUCT}'
EXPECTED = 'direct=42 transitive=43'
MARKER = '_bazelize_dylib_marker'


def command(args, cwd=None):
    result = subprocess.run(args, cwd=cwd, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT)
    if result.returncode:
        raise RuntimeError(f'{args!r} failed:\n{result.stdout}')
    return result.stdout.strip()


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def extract_app(workspace, target, output):
    files = command(['bazel', 'cquery', f'//Targets/{target}', '--output=files'],
                    cwd=workspace).splitlines()
    archives = [workspace / line for line in files if line.endswith('.zip')]
    require(len(archives) == 1, f'{target}: expected one app archive, got {archives}')
    with zipfile.ZipFile(archives[0]) as archive:
        archive.extractall(output)
    app = output / f'{target}.app'
    executable = app / 'Contents/MacOS' / target
    executable.chmod(executable.stat().st_mode | 0o111)
    return app, executable


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('workspace', type=Path)
    parser.add_argument('--xcode-project', type=Path)
    args = parser.parse_args()
    workspace = args.workspace.resolve()
    targets = ['MacDylibApp', 'MacDylibLinkedOnly']
    command(['bazel', 'build', *(f'//Targets/{name}' for name in targets)], cwd=workspace)

    with tempfile.TemporaryDirectory(prefix='bazelize-dylib-consumers-') as temporary:
        root = Path(temporary)
        app, binary = extract_app(workspace, 'MacDylibApp', root / 'embedded')
        dylib = app / 'Contents/Frameworks' / PRODUCT
        require(dylib.is_file(), f'Missing copied dylib: {dylib}')
        require(INSTALL_NAME in command(['otool', '-D', str(dylib)]),
                'Dylib install name does not match its product file name')
        require(INSTALL_NAME in command(['otool', '-L', str(binary)]),
                'The app does not dynamically link its sibling dylib')
        require(MARKER in command(['nm', '-gU', str(dylib)]),
                'The dylib does not export its fixture marker')
        require(MARKER not in command(['nm', '-gU', str(binary)]),
                'The app statically contains the dylib implementation')
        output = command([str(binary)])
        require(output == EXPECTED, f'Unexpected direct/transitive output: {output!r}')

        linked_app, linked_binary = extract_app(workspace, 'MacDylibLinkedOnly', root / 'linked')
        require(INSTALL_NAME in command(['otool', '-L', str(linked_binary)]),
                'The linked-only app does not dynamically link the dylib')
        require(not list(linked_app.rglob(PRODUCT)),
                'The linked-only app embeds a dylib despite having no Copy Files phase')

        if args.xcode_project:
            project = args.xcode_project.resolve()
            derived = root / 'xcode'
            # The fixture generates no per-target schemes; a target build also
            # builds the targets it depends on.
            command(['xcodebuild', '-project', str(project), '-target', 'MacDylibApp',
                     '-configuration', 'Debug', f'SYMROOT={derived / "Products"}',
                     f'OBJROOT={derived / "Intermediates"}', 'CODE_SIGNING_ALLOWED=NO', 'build'])
            native = derived / 'Products/Debug/MacDylibApp.app/Contents/MacOS/MacDylibApp'
            require(command([str(native)]) == output,
                    'Xcode and Bazel apps produce different observable output')

    print(f'Dylib consumers passed: {PRODUCT}; {EXPECTED}; linked-only not embedded')


if __name__ == '__main__':
    main()
