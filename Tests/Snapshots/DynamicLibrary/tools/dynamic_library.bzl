"Compile against library modules while linking only their dynamic product."

load("@build_bazel_rules_apple//apple:providers.bzl", "AppleBinaryInfo")
load("@build_bazel_rules_swift//swift:providers.bzl", "SwiftInfo")
load("@rules_cc//cc/common:cc_common.bzl", "cc_common")
load("@rules_cc//cc/common:cc_info.bzl", "CcInfo")

def _dynamic_library_impl(ctx):
    modules = [dep[SwiftInfo] for dep in ctx.attr.deps if SwiftInfo in dep]
    product = ctx.attr.dylib
    if AppleBinaryInfo in product:
        binary = product[AppleBinaryInfo].binary
        # Xcode's Copy Files phase decides whether the bundle carries the dylib.
        # A LibraryToLink.dynamic_library would make rules_apple embed it even
        # when the project only links it.
        linking_context = cc_common.create_linking_context(linker_inputs = depset([
            cc_common.create_linker_input(
                owner = ctx.label,
                user_link_flags = [binary.path],
                additional_inputs = depset([binary]),
            ),
        ]))
        files = depset([binary])
    else:
        linking_context = product[CcInfo].linking_context
        files = product[DefaultInfo].files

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
            linking_context = linking_context,
        ),
        DefaultInfo(files = files),
    ]
    if modules:
        providers.append(SwiftInfo(swift_infos = modules))
    return providers

dynamic_library = rule(
    implementation = _dynamic_library_impl,
    attrs = {
        "deps": attr.label_list(providers = [[SwiftInfo], [CcInfo]]),
        "dylib": attr.label(mandatory = True, providers = [[CcInfo], [AppleBinaryInfo]]),
    },
)
