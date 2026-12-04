"The facade of a SwiftPM library product that is linked as a dylib."

load("@build_bazel_rules_swift//swift:providers.bzl", "SwiftInfo")
load("@rules_cc//cc/common:cc_common.bzl", "cc_common")
load("@rules_cc//cc/common:cc_info.bzl", "CcInfo")

def _swiftpm_dynamic_library_impl(ctx):
    modules = [dep[SwiftInfo] for dep in ctx.attr.deps if SwiftInfo in dep]

    # What a consumer compiles against comes from the targets; what it links
    # comes from the dylib alone. The targets' objects are inside the dylib, so
    # passing their linking context on would link every one of them a second
    # time, into the consumer: a static library under another name.
    providers = [
        CcInfo(
            compilation_context = cc_common.merge_compilation_contexts(
                compilation_contexts = [
                    dep[CcInfo].compilation_context
                    for dep in ctx.attr.deps
                    if CcInfo in dep
                ],
            ),
            linking_context = ctx.attr.dylib[CcInfo].linking_context,
        ),
        DefaultInfo(files = ctx.attr.dylib[DefaultInfo].files),
    ]
    if modules:
        providers.append(SwiftInfo(swift_infos = modules))
    return providers

swiftpm_dynamic_library = rule(
    implementation = _swiftpm_dynamic_library_impl,
    attrs = {
        "deps": attr.label_list(providers = [[SwiftInfo], [CcInfo]]),
        "dylib": attr.label(mandatory = True, providers = [CcInfo]),
    },
)
