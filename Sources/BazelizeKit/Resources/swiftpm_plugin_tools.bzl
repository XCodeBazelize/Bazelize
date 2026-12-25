"The build tool plugins and the tools they run, built for the machine that runs them."

def _swiftpm_plugin_tools_impl(ctx):
    # A plugin and the tools it runs execute only on the machine that runs
    # `//:plugins`. SwiftPM builds a plugin at the deployment target of the
    # toolchain's PackagePlugin library, above the package's floor. The exec
    # configuration is Bazel's host build: `--macos_minimum_os` does not reach
    # it. A runfiles path does not name its configuration, so the plugin plan
    # finds every program where it did before.
    files = depset(transitive = [tool[DefaultInfo].files for tool in ctx.attr.srcs])
    runfiles = ctx.runfiles(transitive_files = files).merge_all([
        tool[DefaultInfo].default_runfiles
        for tool in ctx.attr.srcs
    ])
    return [DefaultInfo(files = files, runfiles = runfiles)]

swiftpm_plugin_tools = rule(
    implementation = _swiftpm_plugin_tools_impl,
    attrs = {
        "srcs": attr.label_list(cfg = "exec"),
    },
)
