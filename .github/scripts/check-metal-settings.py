#!/usr/bin/env python3
"""Verify Bazel compiles the fixture's Metal shaders with Xcode's MTL_* settings.

Each probe kernel is named after what the compiler was given: math mode,
`__METAL_VERSION__`, a header only `MTL_HEADER_SEARCH_PATHS` reaches, and a
definition. Xcode's library is the expectation; the names and whether the
library records its sources have to match in every configuration.
"""

import argparse
from pathlib import Path
import subprocess
import tempfile
import zipfile


CONFIGURATIONS = ['Debug', 'Release']
LIBRARIES = ['MetalSettings', 'MetalDefaults']
APP = 'MetalApp'
SHARED_HEADER = Path('MetalShared/include/MetalShared.h')


def command(args, cwd=None):
    result = subprocess.run(args, cwd=cwd, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT)
    if result.returncode:
        raise RuntimeError(f'{args!r} failed:\n{result.stdout}')
    return result.stdout.strip()


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def describe(library):
    """The kernel names and whether the library records its sources."""
    functions = sorted(line.split()[-1] for line in command(['xcrun', 'metal-nm', str(library)]).splitlines())
    sections = command(['xcrun', 'metal-objdump', '--section-headers', str(library)])
    return functions, ' SOURCES ' in sections


def bazel_output(workspace, configuration, target, suffix):
    files = command(['bazel', 'cquery', f'--config={configuration}', f'//Targets/{target}', '--output=files'],
                    cwd=workspace).splitlines()
    outputs = [workspace / line for line in files if line.endswith(suffix)]
    require(len(outputs) == 1, f'{target}: expected one {suffix}, got {outputs}')
    return outputs[0]


def bazel_libraries(workspace, configuration, root):
    command(['bazel', 'build', f'--config={configuration}',
             *(f'//Targets/{name}' for name in LIBRARIES + [APP])], cwd=workspace)
    libraries = {name: bazel_output(workspace, configuration, name, '.metallib') for name in LIBRARIES}
    with zipfile.ZipFile(bazel_output(workspace, configuration, APP, '.zip')) as archive:
        archive.extractall(root / configuration)
    libraries[APP] = root / configuration / f'{APP}.app/Contents/Resources/default.metallib'
    return libraries


def xcode_libraries(project, configuration, root):
    for target in LIBRARIES + [APP]:
        command(['xcodebuild', '-project', str(project), '-target', target, '-configuration', configuration,
                 f'SYMROOT={root / "Products"}', f'OBJROOT={root / "Intermediates"}',
                 'CODE_SIGNING_ALLOWED=NO', 'build'])
    products = root / 'Products' / configuration
    libraries = {name: products / f'{name}.metallib' for name in LIBRARIES}
    libraries[APP] = products / f'{APP}.app/Contents/Resources/default.metallib'
    return libraries


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('workspace', type=Path)
    parser.add_argument('--xcode-project', type=Path, required=True)
    args = parser.parse_args()
    workspace = args.workspace.resolve()
    project = args.xcode_project.resolve()

    with tempfile.TemporaryDirectory(prefix='bazelize-metal-settings-') as temporary:
        root = Path(temporary)
        for configuration in CONFIGURATIONS:
            expected = xcode_libraries(project, configuration, root / 'xcode')
            actual = bazel_libraries(workspace, configuration, root / 'bazel')
            for name in LIBRARIES + [APP]:
                require(actual[name].is_file(), f'{configuration} {name}: Bazel built no {actual[name].name}')
                xcode, bazel = describe(expected[name]), describe(actual[name])
                require(xcode == bazel, f'{configuration} {name}: Xcode {xcode}, Bazel {bazel}')
                print(f'{configuration} {name}: {", ".join(bazel[0])}; sources recorded: {bazel[1]}')

        # The header is a declared input of the compile: changing it changes
        # the rebuilt library.
        header = project.parent / SHARED_HEADER
        original = header.read_text()
        try:
            header.write_text(original.replace('SHARED_TAG v1', 'SHARED_TAG v2'))
            command(['bazel', 'build', '--config=Debug', '//Targets/MetalSettings'], cwd=workspace)
            functions, _ = describe(bazel_output(workspace, 'Debug', 'MetalSettings', '.metallib'))
            require(functions == ['probe_safe_310_v2_Debug'], f'Rebuilt after a header change: {functions}')
        finally:
            header.write_text(original)

    print('Metal settings passed: Bazel matches Xcode in every configuration; header changes rebuild')


if __name__ == '__main__':
    main()
