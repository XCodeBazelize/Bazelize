# Generated using Bazelize 0.2.0 - https://github.com/XCodeBazelize/Bazelize

"""The Mac Catalyst build of an application."""

load("//tools:maccatalyst.bzl", "maccatalyst_transition")

def _maccatalyst_application_impl(ctx):
    # A target reached through a transition is a one element list.
    app = ctx.attr.app[0]
    providers = [DefaultInfo(files = app[DefaultInfo].files)]

    # The application's link map, which `--output_groups=linkmaps` asks
    # this target for.
    if OutputGroupInfo in app and hasattr(app[OutputGroupInfo], "linkmaps"):
        providers.append(OutputGroupInfo(linkmaps = app[OutputGroupInfo].linkmaps))
    return providers

maccatalyst_application = rule(
    implementation = _maccatalyst_application_impl,
    attrs = {
        "app": attr.label(
            cfg = maccatalyst_transition,
            mandatory = True,
        ),
        "ios_version": attr.string(mandatory = True),
    },
)
