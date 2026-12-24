//
//  Rules+Workspace.swift
//
//
//  The rules a generated workspace carries itself.
//

import Foundation
import Starlark

// MARK: - Rules.Workspace

extension Rules {
    /// Rules no ruleset provides, written into the workspace beside the rules
    /// that use them.
    public enum Workspace: String, LoadableRule {
        public var bzl: Starlark.Label {
            switch self {
            case .apple_simulator_test, .asset_symbols, .maccatalyst_application, .maccatalyst_unit_test:
                .init("//tools:\(rawValue).bzl")
            case .swiftpm_resource_bundle, .swiftpm_resource_runfiles:
                .init("//Packages:swiftpm_resource_bundle.bzl")
            case .swiftpm_dynamic_library, .swiftpm_plugin_tools:
                .init("//Packages:\(rawValue).bzl")
            }
        }

        /// Runs a rules_apple test bundle in a non-iOS Apple Simulator.
        case apple_simulator_test
        /// Builds an application the way Mac Catalyst builds an iOS one.
        case maccatalyst_application
        /// Runs the Mac Catalyst build of a macOS test bundle.
        case maccatalyst_unit_test
        /// Generates Swift symbols for an asset catalog.
        case asset_symbols
        /// Materializes the resource bundle a standalone executable carries.
        case swiftpm_resource_bundle
        /// Propagates a materialized resource bundle only through runfiles.
        case swiftpm_resource_runfiles
        /// The facade of a dynamic library product: the modules of its targets for
        /// whoever compiles against it, and the dylib for whoever links it.
        case swiftpm_dynamic_library
        /// The build tool plugins and their tools, built for the machine that
        /// runs them.
        case swiftpm_plugin_tools
    }
}

// MARK: - Rules.Workspace.Rule

extension Rules.Workspace {
    /// Factories for generated workspace rules, loaded from the workspace itself.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("//tools:asset_symbols.bzl", "asset_symbols")
    ///
    /// asset_symbols(
    ///     name = "Assets",
    ///     catalogs = ["Assets.xcassets"],
    ///     bundle_id = "com.example.app",
    /// )
    /// ```
    public enum Rule {
        /// Builds an `asset_symbols` target.
        ///
        /// `platform` is what the target was read as, and is only reached when the
        /// configuration carries no Apple platform constraint — a build of the
        /// rule on its own, outside the bundle that transitions to its platform.
        public static func asset_symbols(
            name: String,
            catalogs: Starlark.Value,
            bundle_id: String,
            minimum_os_version: String,
            platform: String,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Workspace.asset_symbols.call {
                Attr.name(name)
                Attr.bundle_id(bundle_id)
                Attr.catalogs(catalogs)
                Attr.minimum_os_version(minimum_os_version)
                Attr.platform(platform)
                Attr.visibility(visibility)
            }
        }

        /// Runs a rules_apple test bundle in a non-iOS Apple Simulator.
        public static func apple_simulator_test(
            name: String,
            bundle: Starlark.Label,
            destination_platform: String,
            developer_platform: String,
            product_family: String,
            runtime_platform: String,
            target_compatible_with: [String],
            timeout: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Workspace.apple_simulator_test.call {
                Attr.name(name)
                Attr.bundle(bundle)
                Attr.destination_platform(destination_platform)
                Attr.developer_platform(developer_platform)
                Attr.product_family(product_family)
                Attr.runtime_platform(runtime_platform)
                Attr.target_compatible_with(target_compatible_with.map { Starlark.Label.named($0) })
                Attr.timeout(timeout)
                Attr.visibility(visibility)
            }
        }

        /// Builds an application for Mac Catalyst: `app`, a `macos_application`,
        /// in the configuration Catalyst builds an iOS application with.
        public static func maccatalyst_application(
            name: String,
            app: Starlark.Label,
            ios_version: String,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Workspace.maccatalyst_application.call {
                Attr.name(name)
                Attr.app(app)
                Attr.ios_version(ios_version)
                Attr.visibility(visibility)
            }
        }

        /// Runs the Mac Catalyst build of a macOS test bundle.
        public static func maccatalyst_unit_test(
            name: String,
            bundle: Starlark.Label,
            ios_version: String,
            tags: [String]? = nil,
            timeout: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Workspace.maccatalyst_unit_test.call {
                Attr.name(name)
                Attr.bundle(bundle)
                Attr.ios_version(ios_version)
                Attr.tags(tags)
                Attr.timeout(timeout)
                Attr.visibility(visibility)
            }
        }

        /// Materializes the resource bundle a standalone executable carries.
        public static func swiftpm_resource_bundle(
            name: String,
            archive: Starlark.Label,
            bundle_name: String,
            tags: [String]? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Workspace.swiftpm_resource_bundle.call {
                Attr.name(name)
                Attr.archive(archive)
                Attr.bundle_name(bundle_name)
                Attr.tags(tags)
            }
        }

        /// Keeps executable resource runfiles out of Apple resource collection.
        public static func swiftpm_resource_runfiles(
            name: String,
            bundle: Starlark.Label,
            tags: [String]? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Workspace.swiftpm_resource_runfiles.call {
                Attr.name(name)
                Attr.bundle(bundle)
                Attr.tags(tags)
            }
        }

        /// The product a consumer names when SwiftPM links a library as a dylib.
        public static func swiftpm_dynamic_library(
            name: String,
            deps: Starlark.Value,
            dylib: Starlark.Label,
            tags: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Workspace.swiftpm_dynamic_library.call {
                Attr.name(name)
                Attr.deps(deps)
                Attr.dylib(dylib)
                Attr.tags(tags)
                Attr.visibility(visibility)
            }
        }

        /// The plugins `//:plugins` runs and the tools they run.
        public static func swiftpm_plugin_tools(
            name: String,
            srcs: Starlark.Value,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Workspace.swiftpm_plugin_tools.call {
                Attr.name(name)
                Attr.srcs(srcs)
                Attr.visibility(visibility)
            }
        }
    }
}
