//
//  Rules+Apple+IOS.swift
//
//
//  Created by Yume on 2022/7/1.
//

import Foundation
import Starlark

// MARK: - Rules.Apple.IOS.Rule

extension Rules.Apple.IOS {
    /// Factories for iOS rules from `ios.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@build_bazel_rules_apple//apple:ios.bzl", "ios_application")
    ///
    /// ios_application(
    ///     name = "App",
    ///     bundle_id = "com.example.app",
    ///     minimum_os_version = "18.0",
    /// )
    /// ```
    public enum Rule {
        /// Builds an `ios_application` target.
        public static func ios_application(
            name: String,
            app_icons: Starlark.Value? = nil,
            primary_app_icon: Starlark.Value? = nil,
            app_clips: [Starlark.Label]? = nil,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            extensions: [Starlark.Label]? = nil,
            frameworks: [Starlark.Label]? = nil,
            families: [String]? = nil,
            generate_linkmap: Bool? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            sdk_frameworks: [String]? = nil,
            strings: Starlark.Value? = nil,
            testonly: Bool? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil,
            watch_application: Starlark.Label? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_application.call {
                Attr.name(name)
                Attr.app_icons(app_icons)
                Attr.primary_app_icon(primary_app_icon)
                if let app_clips, !app_clips.isEmpty { Attr.app_clips(app_clips) }
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                Attr.extensions(extensions)
                if let frameworks, !frameworks.isEmpty { Attr.frameworks(frameworks) }
                Attr.families(families)
                Attr.generate_linkmap(generate_linkmap)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.sdk_frameworks(sdk_frameworks)
                Attr.strings(strings)
                Attr.testonly(testonly)
                Attr.visibility(visibility)
                Attr.watch_application(watch_application)
            }
        }

        /// Builds an `ios_framework` target.
        public static func ios_framework(
            name: String,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            extension_safe: Bool? = nil,
            families: [String]? = nil,
            hdrs: Starlark.Value? = nil,
            generate_linkmap: Bool? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_framework.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                if let extension_safe { Attr.extension_safe(extension_safe) }
                Attr.families(families)
                Attr.hdrs(hdrs)
                Attr.generate_linkmap(generate_linkmap)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.visibility(visibility)
            }
        }

        public static func ios_static_framework(
            name: String,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            families: [String]? = nil,
            hdrs: Starlark.Value? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_static_framework.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.families(families)
                Attr.hdrs(hdrs)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        public static func ios_dynamic_framework(
            name: String,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            families: [String]? = nil,
            hdrs: Starlark.Value? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_dynamic_framework.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.families(families)
                Attr.hdrs(hdrs)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        public static func ios_extension(
            name: String,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            families: [String]? = nil,
            frameworks: [Starlark.Label]? = nil,
            generate_linkmap: Bool? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_extension.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                Attr.families(families)
                if let frameworks, !frameworks.isEmpty { Attr.frameworks(frameworks) }
                Attr.generate_linkmap(generate_linkmap)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        public static func ios_app_clip(
            name: String,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            families: [String]? = nil,
            frameworks: [Starlark.Label]? = nil,
            generate_linkmap: Bool? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_app_clip.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                Attr.families(families)
                if let frameworks, !frameworks.isEmpty { Attr.frameworks(frameworks) }
                Attr.generate_linkmap(generate_linkmap)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `ios_imessage_application` target.
        ///
        /// An iMessage app has no code of its own: what it ships is the one
        /// extension it carries — an iMessage extension or a sticker pack —
        /// which is why `extension` is what it takes instead of `deps`. With the
        /// patched rules_apple it takes `watch_application` instead, and is the
        /// watch-only container Xcode builds around the platform's stub.
        public static func ios_imessage_application(
            name: String,
            app_icons: Starlark.Value? = nil,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            entitlements: Starlark.Label? = nil,
            extension: Starlark.Label? = nil,
            families: [String]? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil,
            watch_application: Starlark.Label? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_imessage_application.call {
                Attr.name(name)
                Attr.app_icons(app_icons)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.entitlements(entitlements)
                Attr.extension(`extension`)
                Attr.families(families)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
                Attr.watch_application(watch_application)
            }
        }

        /// Builds an `ios_imessage_extension` target.
        public static func ios_imessage_extension(
            name: String,
            app_icons: Starlark.Value? = nil,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            families: [String]? = nil,
            generate_linkmap: Bool? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_imessage_extension.call {
                Attr.name(name)
                Attr.app_icons(app_icons)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                Attr.families(families)
                Attr.generate_linkmap(generate_linkmap)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `ios_sticker_pack_extension` target.
        ///
        /// Stickers are art, not code: the rule takes the asset catalog that
        /// holds them and nothing to compile.
        public static func ios_sticker_pack_extension(
            name: String,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            entitlements: Starlark.Label? = nil,
            families: [String]? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            sticker_assets: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_sticker_pack_extension.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.entitlements(entitlements)
                Attr.families(families)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.sticker_assets(sticker_assets)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `ios_unit_test` target.
        public static func ios_unit_test(
            name: String,
            data: Starlark.Value? = nil,
            deps: Starlark.Value? = nil,
            env: [String: String]? = nil,
            minimum_os_version: String? = nil,
            tags: [String]? = nil,
            target_compatible_with: [String]? = nil,
            runner: Starlark.Label? = nil,
            test_filter: String? = nil,
            test_host: Starlark.Label? = nil,
            timeout: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_unit_test.call {
                Attr.name(name)
                Attr.data(data)
                Attr.deps(deps)
                Attr.env(env)
                Attr.minimum_os_version(minimum_os_version)
                Attr.tags(tags)
                Attr.target_compatible_with(target_compatible_with?.map { Starlark.Label.named($0) })
                Attr.runner(runner)
                Attr.test_filter(test_filter)
                Attr.test_host(test_host)
                Attr.timeout(timeout)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `ios_ui_test` target.
        public static func ios_ui_test(
            name: String,
            data: Starlark.Value? = nil,
            deps: Starlark.Value? = nil,
            env: [String: String]? = nil,
            minimum_os_version: String? = nil,
            runner: Starlark.Label? = nil,
            test_filter: String? = nil,
            test_host: Starlark.Label? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_ui_test.call {
                Attr.name(name)
                Attr.data(data)
                Attr.deps(deps)
                Attr.env(env)
                Attr.minimum_os_version(minimum_os_version)
                Attr.runner(runner)
                Attr.test_filter(test_filter)
                Attr.test_host(test_host)
                Attr.visibility(visibility)
            }
        }

        public static func ios_unit_test_suite(
            name: String,
            minimum_os_version: String? = nil,
            runners: Starlark.Value? = nil,
            tags: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_unit_test_suite.call {
                Attr.name(name)
                Attr.minimum_os_version(minimum_os_version)
                Attr.runners(runners)
                Attr.tags(tags)
                Attr.visibility(visibility)
            }
        }

        public static func ios_ui_test_suite(
            name: String,
            minimum_os_version: String? = nil,
            runners: Starlark.Value? = nil,
            tags: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_ui_test_suite.call {
                Attr.name(name)
                Attr.minimum_os_version(minimum_os_version)
                Attr.runners(runners)
                Attr.tags(tags)
                Attr.visibility(visibility)
            }
        }

        public static func ios_build_test(
            name: String,
            minimum_os_version: String? = nil,
            targets: [Starlark.Label],
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.IOS.ios_build_test.call {
                Attr.name(name)
                Attr.minimum_os_version(minimum_os_version)
                Attr.targets(targets)
                Attr.visibility(visibility)
            }
        }
    }
}
