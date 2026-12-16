//
//  PluginApple.swift
//
//
//  Created by Yume on 2023/2/3.
//

import BazelRules
import Foundation
import Starlark

// MARK: - PluginApple

/// https://github.com/bazelbuild/rules_apple
final class PluginApple: PluginBuiltin {
    let dep: BazelDep.Apple = .latest

    override func module(_ builder: CodeBuilder) {
        builder.bazel_dep(
            name: "rules_apple",
            version: dep.rawValue,
            repo_name: "build_bazel_rules_apple")
        if dep == .v5_5_0 {
            builder.call(
                Rules.Builtin.Rule.single_version_override(
                    module_name: "rules_apple",
                    version: dep.rawValue,
                    patches: [
                        "//\(Self.mixedAppIconsPatchDirectory):mixed_app_icons.patch",
                        "//\(Self.mixedAppIconsPatchDirectory):watch_app_container.patch",
                    ],
                    patch_strip: 1))
        }
        builder.custom("""
        register_toolchains(
            "//:tvos_simulator_test_toolchain",
            "//:visionos_simulator_test_toolchain",
            "//:watchos_simulator_test_toolchain",
        )
        """)
    }

    override var custom: [PluginBuiltin.Custom]? {
        guard dep == .v5_5_0 else { return nil }
        return [
            .init(
                path: "\(Self.mixedAppIconsPatchDirectory)/BUILD",
                content: #"exports_files(["mixed_app_icons.patch", "watch_app_container.patch"])"# + "\n"),
            .init(
                path: "\(Self.mixedAppIconsPatchDirectory)/mixed_app_icons.patch",
                content: Self.mixedAppIconsPatch),
            .init(
                path: "\(Self.mixedAppIconsPatchDirectory)/watch_app_container.patch",
                content: Self.watchAppContainerPatch),
        ]
    }

    /// Simulator tests compile for an Apple target platform but execute
    /// `xcodebuild` on the macOS host. Bazel's default test toolchain otherwise
    /// requires the target platform itself to be an execution platform.
    override func build(_ builder: CodeBuilder) {
        builder.custom("""
        toolchain(
            name = "tvos_simulator_test_toolchain",
            exec_compatible_with = ["@platforms//os:macos"],
            target_compatible_with = [
                "@platforms//os:tvos",
                "@apple_support//constraints:simulator",
            ],
            toolchain = "@bazel_tools//tools/test:empty_toolchain",
            toolchain_type = "@bazel_tools//tools/test:default_test_toolchain_type",
        )

        toolchain(
            name = "visionos_simulator_test_toolchain",
            exec_compatible_with = ["@platforms//os:macos"],
            target_compatible_with = [
                "@platforms//os:visionos",
                "@apple_support//constraints:simulator",
            ],
            toolchain = "@bazel_tools//tools/test:empty_toolchain",
            toolchain_type = "@bazel_tools//tools/test:default_test_toolchain_type",
        )

        toolchain(
            name = "watchos_simulator_test_toolchain",
            exec_compatible_with = ["@platforms//os:macos"],
            target_compatible_with = [
                "@platforms//os:watchos",
                "@apple_support//constraints:simulator",
            ],
            toolchain = "@bazel_tools//tools/test:empty_toolchain",
            toolchain_type = "@bazel_tools//tools/test:default_test_toolchain_type",
        )
        """)
    }
}
