//
//  Rules+Apple+VisionOS.swift
//
//
//  Created by Yume on 2022/7/1.
//

import Foundation
import Starlark

// MARK: - Rules.Apple.VisionOS.Rule

extension Rules.Apple.VisionOS {
    /// Factories for visionOS rules from `visionos.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@build_bazel_rules_apple//apple:visionos.bzl", "visionos_unit_test")
    ///
    /// visionos_unit_test(
    ///     name = "Tests",
    ///     minimum_os_version = "2.0",
    /// )
    /// ```
    public enum Rule {
        /// Builds a `visionos_application` target.
        public static func visionos_application(
            name: String,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            extensions: [Starlark.Label]? = nil,
            frameworks: [Starlark.Label]? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            tags: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.VisionOS.visionos_application.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                if let extensions, !extensions.isEmpty { Attr.extensions(extensions) }
                if let frameworks, !frameworks.isEmpty { Attr.frameworks(frameworks) }
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.tags(tags)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `visionos_framework` target.
        public static func visionos_framework(
            name: String,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.VisionOS.visionos_framework.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `visionos_ui_test` target.
        public static func visionos_ui_test(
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
            Rules.Apple.VisionOS.visionos_ui_test.call {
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

        /// Builds a `visionos_unit_test` target.
        public static func visionos_unit_test(
            name: String,
            data: Starlark.Value? = nil,
            deps: Starlark.Value? = nil,
            env: [String: String]? = nil,
            minimum_os_version: String? = nil,
            runner: Starlark.Label? = nil,
            tags: [String]? = nil,
            target_compatible_with: [String]? = nil,
            test_filter: String? = nil,
            test_host: Starlark.Label? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.VisionOS.visionos_unit_test.call {
                Attr.name(name)
                Attr.data(data)
                Attr.deps(deps)
                Attr.env(env)
                Attr.minimum_os_version(minimum_os_version)
                Attr.runner(runner)
                Attr.tags(tags)
                Attr.target_compatible_with(target_compatible_with?.map { Starlark.Label.named($0) })
                Attr.test_filter(test_filter)
                Attr.test_host(test_host)
                Attr.visibility(visibility)
            }
        }
    }
}
