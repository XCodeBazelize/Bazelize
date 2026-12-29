#!/usr/bin/env python3
"""Prepare Tuist's copy destinations and the product types it has no product for."""

import json
from pathlib import Path
import re
import subprocess


PROJECT = Path(__file__).resolve().parents[2] / 'fixture/iOS/Example.xcodeproj/project.pbxproj'

# Tuist has no product for these. Retype the fixture target so both Xcode and
# Bazel exercise the actual product, not a generic extension or application.
RETYPED = {
    'WatchCompanionIntents': ('com.apple.product-type.app-extension',
                              'com.apple.product-type.app-extension.intents-service'),
    'IMessageProbe': ('com.apple.product-type.application',
                      'com.apple.product-type.application.messages'),
    'WatchContainer': ('com.apple.product-type.application',
                       'com.apple.product-type.application.watchapp2-container'),
    'MetalShaders': ('com.apple.product-type.bundle',
                     'com.apple.product-type.metal-library'),
    'MetalSettings': ('com.apple.product-type.bundle',
                      'com.apple.product-type.metal-library'),
    'MetalDefaults': ('com.apple.product-type.bundle',
                      'com.apple.product-type.metal-library'),
}


def main():
    model = json.loads(subprocess.check_output(
        ['plutil', '-convert', 'json', '-o', '-', str(PROJECT)], text=True))
    contents = PROJECT.read_text()
    changed = 0
    # Tuist embeds dylibs automatically. This target deliberately models an Xcode
    # app whose Frameworks phase links a dylib but whose Copy Files does not.
    objects = model['objects']
    for identifier, target in objects.items():
        if target.get('isa') != 'PBXNativeTarget' or target.get('name') != 'MacDylibLinkedOnly':
            continue
        copied = {
            phase for phase in target.get('buildPhases', [])
            if objects[phase].get('isa') == 'PBXCopyFilesBuildPhase'
        }
        if copied:
            block = re.compile(rf'(?ms)^([ \t]*){re.escape(identifier)}(?: /\* [^\n]* \*/)? = \{{\n.*?^\1\}};')
            def unlink_copy_phases(match):
                text = match.group(0)
                for phase in copied:
                    text = re.sub(rf'(?m)^[ \t]*{re.escape(phase)}(?: /\* [^\n]* \*/)?,\n', '', text)
                return text
            contents, count = block.subn(unlink_copy_phases, contents)
            if count != 1:
                raise RuntimeError('Expected exactly one MacDylibLinkedOnly target')
            changed += 1
    for identifier, value in model['objects'].items():
        if value.get('isa') == 'PBXNativeTarget' and value.get('name') in RETYPED:
            name = value['name']
            before, after = RETYPED[name]
            old = f'productType = "{before}";'
            new = f'productType = "{after}";'
            block = re.compile(rf'(?ms)^([ \t]*){re.escape(identifier)}(?: /\* [^\n]* \*/)? = \{{\n.*?^\1\}};')
            def retype(match, old=old, new=new, name=name):
                target = match.group(0)
                if old not in target and new not in target:
                    raise RuntimeError(f'Unexpected product type for {name}')
                return target.replace(old, new)
            contents, count = block.subn(retype, contents)
            if count != 1:
                raise RuntimeError(f'Expected exactly one {name} target')
            changed += value.get('productType') != after
        if value.get('isa') != 'PBXCopyFilesBuildPhase' or 'dstPath' in value:
            continue
        # The decoded object identifies the one generated OpenStep block to edit;
        # retain the traditional project format and every other property verbatim.
        block = re.compile(rf'(?m)^([ \t]*){re.escape(identifier)}(?: /\* [^\n]* \*/)? = \{{\n')
        contents, count = block.subn(lambda match: match.group(0) + match.group(1) + '\tdstPath = "";\n', contents)
        if count != 1:
            raise RuntimeError(f'Expected exactly one copy phase block for {identifier}')
        changed += 1
    if changed:
        PROJECT.write_text(contents)
    print(f'Prepared {changed} fixture object(s)')


if __name__ == '__main__':
    main()
