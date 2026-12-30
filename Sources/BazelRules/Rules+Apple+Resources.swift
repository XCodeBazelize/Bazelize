//
//  Rules+Apple+Resources.swift
//
//
//  Created by Yume on 2022/7/1.
//

import Foundation
import Starlark

// MARK: - Rules.Apple.Resources.Rule

extension Rules.Apple.Resources {
    /// Factories for Apple resource rules from `resources.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@build_bazel_rules_apple//apple:resources.bzl", "apple_bundle_import")
    ///
    /// apple_bundle_import(
    ///     name = "Foo",
    ///     bundle_imports = glob(["Foo.bundle/**"]),
    /// )
    /// ```
    public enum Rule {
        /// Builds an `apple_bundle_import` target.
        public static func apple_bundle_import(
            name: String,
            bundle_imports: [Starlark.Label],
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Resources.apple_bundle_import.call {
                Attr.name(name)
                Attr.bundle_imports(bundle_imports)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_core_data_model` target.
        public static func apple_core_data_model(
            name: String,
            srcs: [Starlark.Label],
            minimum_deployment_os_version: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Resources.apple_core_data_model.call {
                Attr.name(name)
                Attr.srcs(srcs)
                Attr.minimum_deployment_os_version(minimum_deployment_os_version)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_core_ml_library` target.
        public static func apple_core_ml_library(
            name: String,
            srcs: [Starlark.Label],
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Resources.apple_core_ml_library.call {
                Attr.name(name)
                Attr.srcs(srcs)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_resource_bundle` target.
        public static func apple_resource_bundle(
            name: String,
            bundle_name: String? = nil,
            infoplists: Starlark.Value? = nil,
            resources: Starlark.Value? = nil,
            structured_resources: Starlark.Value? = nil,
            tags: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Resources.apple_resource_bundle.call {
                Attr.name(name)
                Attr.bundle_name(bundle_name)
                Attr.infoplists(infoplists)
                Attr.resources(resources)
                Attr.structured_resources(structured_resources)
                Attr.tags(tags)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_resource_group` target.
        public static func apple_resource_group(
            name: String,
            resources: Starlark.Value? = nil,
            strip_structured_resources_prefixes: [String]? = nil,
            structured_resources: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Resources.apple_resource_group.call {
                Attr.name(name)
                Attr.resources(resources)
                if
                    let strip_structured_resources_prefixes,
                    !strip_structured_resources_prefixes
                        .isEmpty { Attr.strip_structured_resources_prefixes(strip_structured_resources_prefixes) }
                Attr.structured_resources(structured_resources)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_metal_library` target: a `.metallib` compiled for the
        /// platform of the configuration that builds it.
        public static func apple_metal_library(
            name: String,
            srcs: [String],
            hdrs: Starlark.Value? = nil,
            copts: Starlark.Value? = nil,
            out: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Resources.apple_metal_library.call {
                Attr.name(name)
                Attr.srcs(srcs)
                Attr.hdrs(hdrs)
                Attr.copts(copts)
                Attr.out(out)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `swift_apple_core_ml_library` target.
        public static func swift_apple_core_ml_library(
            name: String,
            srcs: [Starlark.Label],
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Resources.swift_apple_core_ml_library.call {
                Attr.name(name)
                Attr.srcs(srcs)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `swift_intent_library` target.
        ///
        /// Parameters:
        /// - `name: String`
        ///   The Bazel target name.
        /// - `src: Starlark.Label`
        ///   The `.intentdefinition` file to generate classes from.
        /// - `class_prefix: String?`
        ///   Class prefix for the generated classes.
        /// - `class_visibility: String?`
        ///   Swift visibility of the generated classes: `public`, `private` or `project`.
        /// - `swift_version: String?`
        ///   Swift language version used for the generated classes.
        /// - `testonly: Bool?`
        ///   Repo-local convenience for emitting Bazel's `testonly` attribute.
        /// - `visibility: Starlark.Statement.Argument.Visibility?`
        ///   Repo-local convenience for emitting a `visibility` attribute.
        public static func swift_intent_library(
            name: String,
            src: Starlark.Label,
            class_prefix: String? = nil,
            class_visibility: String? = nil,
            swift_version: String? = nil,
            testonly: Bool? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Resources.swift_intent_library.call {
                Attr.name(name)
                Attr.src(src)
                Attr.class_prefix(class_prefix)
                Attr.class_visibility(class_visibility)
                Attr.swift_version(swift_version)
                Attr.testonly(testonly)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `apple_intent_library` target.
        ///
        /// Unlike `swift_intent_library` this exposes the generated sources directly,
        /// so they can be compiled into the module that uses them — which is how
        /// Xcode treats an `.intentdefinition` belonging to a target.
        ///
        /// Parameters:
        /// - `name: String`
        ///   The Bazel target name.
        /// - `src: Starlark.Label`
        ///   The `.intentdefinition` file to generate classes from.
        /// - `language: String`
        ///   `Swift` or `Objective-C`.
        /// - `class_prefix: String?`
        ///   Class prefix for the generated classes.
        /// - `class_visibility: String?`
        ///   Swift visibility of the generated classes: `public`, `private` or `project`.
        /// - `header_name: String?`
        ///   Generated header name, required for Objective-C.
        /// - `swift_version: String?`
        ///   Swift language version used for the generated classes.
        /// - `tags: [String]?`
        ///   Bazel tags; the rule is meant to be built only through its consumer.
        /// - `testonly: Bool?`
        ///   Repo-local convenience for emitting Bazel's `testonly` attribute.
        /// - `visibility: Starlark.Statement.Argument.Visibility?`
        ///   Repo-local convenience for emitting a `visibility` attribute.
        public static func apple_intent_library(
            name: String,
            src: Starlark.Label,
            language: String,
            class_prefix: String? = nil,
            class_visibility: String? = nil,
            header_name: String? = nil,
            swift_version: String? = nil,
            tags: [String]? = nil,
            testonly: Bool? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Resources.apple_intent_library.call {
                Attr.name(name)
                Attr.src(src)
                Attr.language(language)
                Attr.class_prefix(class_prefix)
                Attr.class_visibility(class_visibility)
                Attr.header_name(header_name)
                Attr.swift_version(swift_version)
                Attr.tags(tags)
                Attr.testonly(testonly)
                Attr.visibility(visibility)
            }
        }
    }
}
