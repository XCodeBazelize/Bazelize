//
//  Rules+Apple+General.swift
//
//
//  Created by Yume on 2022/7/1.
//

import Foundation
import Starlark

// MARK: - Rules.Apple.General.Rule

extension Rules.Apple.General {
    /// Factories for platform-independent Apple rules from `apple.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@build_bazel_rules_apple//apple:apple.bzl", "apple_dynamic_framework_import")
    ///
    /// apple_dynamic_framework_import(
    ///     name = "Foo",
    ///     framework_imports = glob(["Foo.framework/**"]),
    /// )
    /// ```
    public enum Rule {
        /// Builds an `apple_dynamic_framework_import` target.
        public static func apple_dynamic_framework_import(
            name: String,
            framework_imports: Starlark.Value,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.General.apple_dynamic_framework_import.call {
                Attr.name(name)
                Attr.framework_imports(framework_imports)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_static_framework_import` target.
        public static func apple_static_framework_import(
            name: String,
            framework_imports: Starlark.Value,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.General.apple_static_framework_import.call {
                Attr.name(name)
                Attr.framework_imports(framework_imports)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_dynamic_xcframework_import` target.
        public static func apple_dynamic_xcframework_import(
            name: String,
            xcframework_imports: Starlark.Value,
            tags: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.General.apple_dynamic_xcframework_import.call {
                Attr.name(name)
                Attr.xcframework_imports(xcframework_imports)
                Attr.tags(tags)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_static_xcframework_import` target.
        public static func apple_static_xcframework_import(
            name: String,
            xcframework_imports: Starlark.Value,
            tags: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.General.apple_static_xcframework_import.call {
                Attr.name(name)
                Attr.xcframework_imports(xcframework_imports)
                Attr.tags(tags)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_static_library` target.
        public static func apple_static_library(
            name: String,
            deps: [Starlark.Label],
            avoid_deps: Starlark.Value? = nil,
            data: Starlark.Value? = nil,
            linkopts: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            platform_type: String? = nil,
            sdk_dylibs: [String]? = nil,
            sdk_frameworks: [String]? = nil,
            testonly: Bool? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil,
            weak_sdk_frameworks: [String]? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.General.apple_static_library.call {
                Attr.name(name)
                Attr.deps(deps)
                Attr.avoid_deps(avoid_deps)
                Attr.data(data)
                Attr.linkopts(linkopts)
                Attr.minimum_os_version(minimum_os_version)
                Attr.platform_type(platform_type)
                Attr.sdk_dylibs(sdk_dylibs)
                Attr.sdk_frameworks(sdk_frameworks)
                Attr.testonly(testonly)
                Attr.visibility(visibility)
                Attr.weak_sdk_frameworks(weak_sdk_frameworks)
            }
        }

        /// Builds an `apple_universal_binary` target.
        public static func apple_universal_binary(
            name: String,
            binary: Starlark.Label,
            minimum_os_version: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.General.apple_universal_binary.call {
                Attr.name(name)
                Attr.binary(binary)
                Attr.minimum_os_version(minimum_os_version)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_xcframework` target.
        public static func apple_xcframework(
            name: String,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.General.apple_xcframework.call {
                Attr.name(name)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_static_xcframework` target.
        ///
        /// The static half of `apple_xcframework`: one archive per platform,
        /// linked by whoever imports it, with the headers it publishes.
        public static func apple_static_xcframework(
            name: String,
            avoid_deps: Starlark.Value? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            minimum_os_versions: [String: String]? = nil,
            public_hdrs: Starlark.Value? = nil,
            umbrella_header: Starlark.Label? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.General.apple_static_xcframework.call {
                Attr.name(name)
                Attr.avoid_deps(avoid_deps)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                if let minimum_os_versions, !minimum_os_versions.isEmpty { Attr.minimum_os_versions(minimum_os_versions) }
                Attr.public_hdrs(public_hdrs)
                Attr.umbrella_header(umbrella_header)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `local_provisioning_profile` target.
        ///
        /// The profile a device build has to be signed with, taken from the
        /// machine that runs the build rather than from the workspace: a
        /// profile is issued to a developer, so it is never a source file.
        public static func local_provisioning_profile(
            name: String,
            profile_name: String? = nil,
            teamid: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.General.local_provisioning_profile.call {
                Attr.name(name)
                Attr.profile_name(profile_name)
                Attr.teamid(teamid)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `provisioning_profile_repository` target.
        ///
        /// Where `local_provisioning_profile` looks: the profiles Xcode
        /// downloaded, with the ones a machine without them falls back to.
        public static func provisioning_profile_repository(
            name: String,
            fallback_profiles: Starlark.Label? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.General.provisioning_profile_repository.call {
                Attr.name(name)
                Attr.fallback_profiles(fallback_profiles)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `provisioning_profile_repository_extension` call.
        ///
        /// The same repository, declared the way a `MODULE.bazel` declares one:
        /// a module extension rather than a target.
        public static func provisioning_profile_repository_extension(
            name: String,
            fallback_profiles: Starlark.Label? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.General.provisioning_profile_repository_extension.call {
                Attr.name(name)
                Attr.fallback_profiles(fallback_profiles)
            }
        }
    }
}
