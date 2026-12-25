"Materializes SwiftPM executable resource bundles as Bazel runfiles."

def _swiftpm_resource_bundle_impl(ctx):
    archive = ctx.file.archive
    bundle = ctx.actions.declare_directory(ctx.attr.bundle_name + ".bundle")
    ctx.actions.run_shell(
        inputs = [archive],
        outputs = [bundle],
        arguments = [archive.path, bundle.path, ctx.attr.bundle_name],
        command = '''
set -euo pipefail
temporary="$2.extract"
rm -rf "$temporary"
mkdir -p "$temporary" "$2"
/usr/bin/unzip -q "$1" -d "$temporary"
cp -R "$temporary/$3.bundle/." "$2/"
rm -rf "$temporary" "$2/Contents/MacOS" "$2/Contents/_CodeSignature"
find "$2" -type f -exec chmod a-x {} +
/usr/libexec/PlistBuddy -c "Delete :CFBundleExecutable" "$2/Contents/Info.plist" >/dev/null
''',
    )
    return [DefaultInfo(
        files = depset([bundle]),
        runfiles = ctx.runfiles(files = [bundle]),
    )]

swiftpm_resource_bundle = rule(
    implementation = _swiftpm_resource_bundle_impl,
    attrs = {
        "archive": attr.label(allow_single_file = [".zip"], mandatory = True),
        "bundle_name": attr.string(mandatory = True),
    },
)

def _swiftpm_resource_runfiles_impl(ctx):
    # Apple resource aspects collect library data files. Keep the materialized
    # directory only in runfiles; ResourcesByPlatform owns the structured copy.
    return [DefaultInfo(
        files = depset(),
        runfiles = ctx.attr.bundle[DefaultInfo].default_runfiles,
    )]

swiftpm_resource_runfiles = rule(
    implementation = _swiftpm_resource_runfiles_impl,
    attrs = {
        "bundle": attr.label(mandatory = True),
    },
)
