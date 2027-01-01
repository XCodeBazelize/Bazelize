//
//  Rules+Apple+WatchOS.swift
//
//
//  Created by Yume on 2022/7/1.
//

import Foundation
import Starlark

// MARK: - Rules.Apple.WatchOS.Rule

extension Rules.Apple.WatchOS {
    /// Factories for watchOS rules from `watchos.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@build_bazel_rules_apple//apple:watchos.bzl", "watchos_application")
    ///
    /// watchos_application(
    ///     name = "Watch",
    ///     bundle_id = "com.example.app.watchkitapp",
    ///     minimum_os_version = "11.0",
    /// )
    /// ```
    public enum Rule {
        /// Builds a `watchos_application` target.
        ///
        /// With `deps` it is a single-target watch app whose extensions go in
        /// `extensions`; without, it is a watchOS 2 app around the WatchKit
        /// extension in `extension`.
        public static func watchos_application(
            name: String,
            app_icons: Starlark.Value? = nil,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            extension: Starlark.Label? = nil,
            extensions: [Starlark.Label]? = nil,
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
            Rules.Apple.WatchOS.watchos_application.call {
                Attr.name(name)
                Attr.app_icons(app_icons)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                Attr.extension(`extension`)
                if let extensions, !extensions.isEmpty { Attr.extensions(extensions) }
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

        /// Builds a `watchos_extension` target: a WatchKit extension, or with
        /// `application_extension` an app extension a watch app carries.
        public static func watchos_extension(
            name: String,
            application_extension: Bool? = nil,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            extensions: [Starlark.Label]? = nil,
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
            Rules.Apple.WatchOS.watchos_extension.call {
                Attr.name(name)
                Attr.application_extension(application_extension)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                if let extensions, !extensions.isEmpty { Attr.extensions(extensions) }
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

        public static func watchos_static_framework(
            name: String,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.WatchOS.watchos_static_framework.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.visibility(visibility)
            }
        }

        /// A framework linked by a watchOS app or extension, including C and ObjC.
        public static func watchos_framework(
            name: String,
            bundle_id: String? = nil,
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
            Rules.Apple.WatchOS.watchos_framework.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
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

        public static func watchos_dynamic_framework(
            name: String,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.WatchOS.watchos_dynamic_framework.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `watchos_unit_test` target.
        public static func watchos_unit_test(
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
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.WatchOS.watchos_unit_test.call {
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
                Attr.visibility(visibility)
            }
        }

        /// Builds a `watchos_ui_test` target.
        public static func watchos_ui_test(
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
            Rules.Apple.WatchOS.watchos_ui_test.call {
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

        public static func watchos_build_test(
            name: String,
            minimum_os_version: String? = nil,
            targets: [Starlark.Label],
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.WatchOS.watchos_build_test.call {
                Attr.name(name)
                Attr.minimum_os_version(minimum_os_version)
                Attr.targets(targets)
                Attr.visibility(visibility)
            }
        }
    }
}
