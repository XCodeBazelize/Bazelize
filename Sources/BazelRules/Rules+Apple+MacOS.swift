//
//  Rules+Apple+MacOS.swift
//
//
//  Created by Yume on 2022/7/1.
//

import Foundation
import Starlark

// MARK: - Rules.Apple.MacOS.Rule

extension Rules.Apple.MacOS {
    /// Factories for macOS rules from `macos.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@build_bazel_rules_apple//apple:macos.bzl", "macos_application")
    ///
    /// macos_application(
    ///     name = "App",
    ///     bundle_id = "com.example.app",
    ///     minimum_os_version = "15.0",
    /// )
    /// ```
    public enum Rule {
        /// Builds a `macos_application` target.
        public static func macos_application(
            name: String,
            additional_contents: [String: String]? = nil,
            app_icons: Starlark.Value? = nil,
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
            strings: Starlark.Value? = nil,
            tags: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_application.call {
                Attr.name(name)
                if let additional_contents, !additional_contents.isEmpty { Attr.additional_contents(additional_contents) }
                Attr.app_icons(app_icons)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                if let extensions, !extensions.isEmpty { Attr.extensions(extensions) }
                if let frameworks, !frameworks.isEmpty { Attr.frameworks(frameworks) }
                Attr.families(families)
                Attr.generate_linkmap(generate_linkmap)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.tags(tags)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_framework` target.
        public static func macos_framework(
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
            Rules.Apple.MacOS.macos_framework.call {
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

        public static func macos_extension(
            name: String,
            additional_contents: [String: String]? = nil,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            frameworks: [Starlark.Label]? = nil,
            families: [String]? = nil,
            generate_linkmap: Bool? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_extension.call {
                Attr.name(name)
                if let additional_contents, !additional_contents.isEmpty { Attr.additional_contents(additional_contents) }
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                if let frameworks, !frameworks.isEmpty { Attr.frameworks(frameworks) }
                Attr.families(families)
                Attr.generate_linkmap(generate_linkmap)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_xpc_service` target.
        public static func macos_xpc_service(
            name: String,
            additional_contents: [String: String]? = nil,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            generate_linkmap: Bool? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_xpc_service.call {
                Attr.name(name)
                if let additional_contents, !additional_contents.isEmpty { Attr.additional_contents(additional_contents) }
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                Attr.generate_linkmap(generate_linkmap)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_bundle` target.
        ///
        /// The loadable bundle every other macOS plug-in shape is a special
        /// case of: what it is a plug-in for decides the extension it carries.
        public static func macos_bundle(
            name: String,
            additional_contents: [String: String]? = nil,
            app_icons: Starlark.Value? = nil,
            bundle_extension: String? = nil,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            generate_linkmap: Bool? = nil,
            infoplists: Starlark.Value? = nil,
            linkopts: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            tags: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_bundle.call {
                Attr.name(name)
                if let additional_contents, !additional_contents.isEmpty { Attr.additional_contents(additional_contents) }
                Attr.app_icons(app_icons)
                Attr.bundle_extension(bundle_extension)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                Attr.generate_linkmap(generate_linkmap)
                Attr.infoplists(infoplists)
                Attr.linkopts(linkopts)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.tags(tags)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_kernel_extension` target.
        public static func macos_kernel_extension(
            name: String,
            additional_contents: [String: String]? = nil,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_kernel_extension.call {
                Attr.name(name)
                if let additional_contents, !additional_contents.isEmpty { Attr.additional_contents(additional_contents) }
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_quick_look_plugin` target.
        public static func macos_quick_look_plugin(
            name: String,
            additional_contents: [String: String]? = nil,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_quick_look_plugin.call {
                Attr.name(name)
                if let additional_contents, !additional_contents.isEmpty { Attr.additional_contents(additional_contents) }
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_spotlight_importer` target.
        public static func macos_spotlight_importer(
            name: String,
            additional_contents: [String: String]? = nil,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            entitlements: Starlark.Label? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_spotlight_importer.call {
                Attr.name(name)
                if let additional_contents, !additional_contents.isEmpty { Attr.additional_contents(additional_contents) }
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.entitlements(entitlements)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_dylib` target.
        ///
        /// A dynamic library with no bundle around it: whatever loads it says
        /// where it is, so there is nothing to place resources in.
        public static func macos_dylib(
            name: String,
            bundle_id: String? = nil,
            deps: Starlark.Value? = nil,
            generate_linkmap: Bool? = nil,
            infoplists: Starlark.Value? = nil,
            linkopts: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_dylib.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.deps(deps)
                Attr.generate_linkmap(generate_linkmap)
                Attr.infoplists(infoplists)
                Attr.linkopts(linkopts)
                Attr.minimum_os_version(minimum_os_version)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_dynamic_framework` target.
        public static func macos_dynamic_framework(
            name: String,
            bundle_id: String? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            hdrs: Starlark.Value? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            strings: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_dynamic_framework.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.hdrs(hdrs)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.strings(strings)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_static_framework` target.
        ///
        /// A framework that is linked rather than loaded: the objects end up in
        /// whatever links it, which is why `avoid_deps` is how a dependency is
        /// kept out of it.
        public static func macos_static_framework(
            name: String,
            avoid_deps: Starlark.Value? = nil,
            bundle_name: String? = nil,
            deps: Starlark.Value? = nil,
            hdrs: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            resources: Starlark.Value? = nil,
            umbrella_header: Starlark.Label? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_static_framework.call {
                Attr.name(name)
                Attr.avoid_deps(avoid_deps)
                Attr.bundle_name(bundle_name)
                Attr.deps(deps)
                Attr.hdrs(hdrs)
                Attr.minimum_os_version(minimum_os_version)
                Attr.resources(resources)
                Attr.umbrella_header(umbrella_header)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_command_line_application` target.
        public static func macos_command_line_application(
            name: String,
            bundle_id: String? = nil,
            deps: Starlark.Value? = nil,
            generate_linkmap: Bool? = nil,
            infoplists: Starlark.Value? = nil,
            minimum_os_version: String? = nil,
            tags: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_command_line_application.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.deps(deps)
                Attr.generate_linkmap(generate_linkmap)
                Attr.infoplists(infoplists)
                Attr.minimum_os_version(minimum_os_version)
                Attr.tags(tags)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_unit_test` target.
        public static func macos_unit_test(
            name: String,
            additional_contents: [String: String]? = nil,
            data: Starlark.Value? = nil,
            deps: Starlark.Value? = nil,
            env: [String: String]? = nil,
            minimum_os_version: String? = nil,
            target_compatible_with: [String]? = nil,
            runner: Starlark.Label? = nil,
            test_filter: String? = nil,
            test_host: Starlark.Label? = nil,
            tags: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_unit_test.call {
                Attr.name(name)
                if let additional_contents, !additional_contents.isEmpty { Attr.additional_contents(additional_contents) }
                Attr.data(data)
                Attr.deps(deps)
                Attr.env(env)
                Attr.minimum_os_version(minimum_os_version)
                Attr.target_compatible_with(target_compatible_with?.map { Starlark.Label.named($0) })
                Attr.runner(runner)
                Attr.test_filter(test_filter)
                Attr.test_host(test_host)
                Attr.tags(tags)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `macos_ui_test` target.
        public static func macos_ui_test(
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
            Rules.Apple.MacOS.macos_ui_test.call {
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

        public static func macos_build_test(
            name: String,
            minimum_os_version: String? = nil,
            targets: [Starlark.Label],
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.MacOS.macos_build_test.call {
                Attr.name(name)
                Attr.minimum_os_version(minimum_os_version)
                Attr.targets(targets)
                Attr.visibility(visibility)
            }
        }
    }
}
