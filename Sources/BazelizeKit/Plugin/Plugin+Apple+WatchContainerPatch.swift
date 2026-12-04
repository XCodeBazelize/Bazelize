//
//  Plugin+Apple+WatchContainerPatch.swift
//

import Foundation

extension PluginApple {
    /// rules_apple 5.4.0 has no rule for Xcode's watch-only container
    /// (`watchapp2-container`): `ios_application` links an executable of its own,
    /// and `ios_imessage_application` ships the platform's
    /// `MessagesApplicationStub` — the executable Xcode copies into the
    /// container — but only around an iMessage extension. The patch lets that rule
    /// take a `watch_application` instead, so the container is bundled from the
    /// same stub rather than from a fabricated `main`.
    static let watchAppContainerPatch = #"""
    --- a/apple/internal/ios_rules.bzl
    +++ b/apple/internal/ios_rules.bzl
    @@ -2010,8 +2010,21 @@
             requested_features = ctx.features,
             unsupported_features = ctx.disabled_features,
         )
    -    bundle_verification_targets = [struct(target = ctx.attr.extension)]
    -    embeddable_targets = [ctx.attr.extension]
    +    # A watch-only container (`ITSWatchOnlyContainer`) carries a watch app and no
    +    # iMessage extension: Xcode packages the same stub executable for it.
    +    extensions = [ctx.attr.extension] if ctx.attr.extension else []
    +    if bool(extensions) == bool(ctx.attr.watch_application):
    +        fail("ios_imessage_application takes either `extension` or `watch_application`.")
    +    bundle_verification_targets = [struct(target = ext) for ext in extensions]
    +    embeddable_targets = list(extensions)
    +    if ctx.attr.watch_application:
    +        embeddable_targets.append(ctx.attr.watch_application)
    +        bundle_verification_targets.append(
    +            struct(
    +                target = ctx.attr.watch_application,
    +                parent_bundle_id_reference = ["WKCompanionAppBundleIdentifier"],
    +            ),
    +        )
         label = ctx.label
         platform_prerequisites = platform_support.platform_prerequisites(
             apple_fragment = ctx.fragments.apple,
    @@ -2118,14 +2131,14 @@
                 platform_prerequisites = platform_prerequisites,
                 provisioning_profile = provisioning_profile,
                 rule_descriptor = rule_descriptor,
    -            targets = [ctx.attr.extension],
    +            targets = extensions,
             ),
             partials.messages_stub_partial(
                 actions = actions,
                 binary_artifact = binary_artifact,
    -            extensions = [ctx.attr.extension],
    +            extensions = extensions,
                 label_name = label.name,
    -            package_messages_support = True,
    +            package_messages_support = bool(extensions),
             ),
             partials.resources_partial(
                 actions = actions,
    @@ -2152,7 +2165,7 @@
                 apple_mac_toolchain_info = apple_mac_toolchain_info,
                 binary_artifact = None,
                 bundle_dylibs = True,
    -            dependency_targets = [ctx.attr.extension],
    +            dependency_targets = embeddable_targets,
                 label_name = label.name,
                 mac_exec_group = apple_toolchain_utils.get_mac_exec_group(ctx),
                 package_swift_support_if_needed = True,
    @@ -2160,6 +2173,17 @@
             ),
         ]
     
    +    if ctx.attr.watch_application:
    +        watch_bundle_info = ctx.attr.watch_application[AppleBundleInfo]
    +        if watch_bundle_info.product_type == apple_product_type.watch2_application:
    +            processor_partials.append(
    +                partials.watchos_stub_partial(
    +                    actions = actions,
    +                    label_name = label.name,
    +                    watch_application = ctx.attr.watch_application,
    +                ),
    +            )
    +
         if platform_prerequisites.platform.is_device:
             processor_partials.append(
                 partials.provisioning_profile_partial(
    @@ -3436,16 +3460,23 @@
             rule_attrs.signing_attrs(),
             {
                 "extension": attr.label(
    -                mandatory = True,
                     providers = [
                         [AppleBundleInfo, IosImessageExtensionBundleInfo],
                         [AppleBundleInfo, IosStickerPackExtensionBundleInfo],
                     ],
                     doc = """
     Single label referencing either an ios_imessage_extension or ios_sticker_pack_extension target.
    -Required.
    +Required unless `watch_application` is set.
     """,
                 ),
    +            "watch_application": attr.label(
    +                providers = [[AppleBundleInfo, WatchosApplicationBundleInfo]],
    +                doc = """
    +A `watchos_application` target that makes this a watch-only container: the application carries
    +the watch application and the platform's stub executable, as Xcode's
    +`watchapp2-container` product does. Exclusive with `extension`.
    +""",
    +            ),
             },
         ],
     )
    """# + "\n"
}
