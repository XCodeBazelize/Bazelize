//
//  Rules+Config.swift
//
//
//  Created by Yume on 2022/8/5.
//

import Foundation
import Starlark

// MARK: - Rules.Config

/// https://github.com/bazelbuild/bazel-skylib/blob/main/docs/common_settings_doc.md
extension Rules {
    public enum Config: String, LoadableRule {
        public var bzl: Starlark.Label {
            "@bazel_skylib//rules:common_settings.bzl"
        }

        // MARK: - Bool

        /// A boolean build setting that can be set on the command line.
        case bool_flag
        /// A boolean build setting that cannot be set on the command line.
        case bool_setting

        // MARK: - Int

        /// An integer build setting that can be set on the command line.
        case int_flag
        /// An integer build setting that cannot be set on the command line.
        case int_setting

        // MARK: - String

        /// A string build setting that can be set on the command line.
        case string_flag
        /// A string build setting that cannot be set on the command line.
        case string_setting

        // MARK: - String List

        /// A string list build setting that can be set on the command line.
        case string_list_flag
        /// A string list build setting that cannot be set on the command line.
        case string_list_setting

        // MARK: - Provider

        /// The provider that exposes the value of a build setting.
        case BuildSettingInfo
    }
}

// MARK: - Rules.Config.Rule

extension Rules.Config {
    /// Factories for build-setting rules from `common_settings.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@bazel_skylib//rules:common_settings.bzl", "string_flag")
    ///
    /// string_flag(
    ///     name = "mode",
    ///     build_setting_default = "debug",
    /// )
    /// ```
    public enum Rule {
        /// Builds a `bool_flag` target.
        ///
        /// Reference: [bazel-skylib `bool_flag`](https://android.googlesource.com/platform/external/bazel-skylib/+/HEAD/docs/common_settings_doc.md#bool_flag)
        ///
        /// Parameters:
        /// - `name: String`
        ///   The Bazel target name.
        /// - `build_setting_default: Bool`
        ///   Required default value of the build setting.
        /// - `scope: String?`
        ///   Optional propagation scope, such as `"universal"`.
        /// - `visibility: Starlark.Statement.Argument.Visibility?`
        ///   Repo-local convenience for emitting a `visibility` attribute.
        public static func bool_flag(
            name: String,
            build_setting_default: Bool,
            scope: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Config.bool_flag.call {
                Attr.name(name)
                Attr.build_setting_default(build_setting_default)
                Attr.scope(scope)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `bool_setting` target.
        ///
        /// Reference: [bazel-skylib `bool_setting`](https://android.googlesource.com/platform/external/bazel-skylib/+/HEAD/docs/common_settings_doc.md#bool_setting)
        public static func bool_setting(
            name: String,
            build_setting_default: Bool,
            scope: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Config.bool_setting.call {
                Attr.name(name)
                Attr.build_setting_default(build_setting_default)
                Attr.scope(scope)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `int_flag` target.
        ///
        /// Reference: [bazel-skylib `int_flag`](https://android.googlesource.com/platform/external/bazel-skylib/+/HEAD/docs/common_settings_doc.md#int_flag)
        public static func int_flag(
            name: String,
            build_setting_default: Int,
            scope: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Config.int_flag.call {
                Attr.name(name)
                Attr.build_setting_default(build_setting_default)
                Attr.scope(scope)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `int_setting` target.
        ///
        /// Reference: [bazel-skylib `int_setting`](https://android.googlesource.com/platform/external/bazel-skylib/+/HEAD/docs/common_settings_doc.md#int_setting)
        public static func int_setting(
            name: String,
            build_setting_default: Int,
            scope: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Config.int_setting.call {
                Attr.name(name)
                Attr.build_setting_default(build_setting_default)
                Attr.scope(scope)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `string_flag` target.
        ///
        /// Reference: [bazel-skylib `string_flag`](https://android.googlesource.com/platform/external/bazel-skylib/+/HEAD/docs/common_settings_doc.md#string_flag)
        public static func string_flag(
            name: String,
            build_setting_default: String,
            make_variable: String? = nil,
            scope: String? = nil,
            values: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Config.string_flag.call {
                Attr.name(name)
                Attr.build_setting_default(build_setting_default)
                Attr.make_variable(make_variable)
                Attr.scope(scope)
                Attr.values(values)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `string_setting` target.
        ///
        /// Reference: [bazel-skylib `string_setting`](https://android.googlesource.com/platform/external/bazel-skylib/+/HEAD/docs/common_settings_doc.md#string_setting)
        public static func string_setting(
            name: String,
            build_setting_default: String,
            make_variable: String? = nil,
            scope: String? = nil,
            values: [String]? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Config.string_setting.call {
                Attr.name(name)
                Attr.build_setting_default(build_setting_default)
                Attr.make_variable(make_variable)
                Attr.scope(scope)
                Attr.values(values)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `string_list_flag` target.
        ///
        /// Reference: [bazel-skylib `string_list_flag`](https://android.googlesource.com/platform/external/bazel-skylib/+/HEAD/docs/common_settings_doc.md#string_list_flag)
        public static func string_list_flag(
            name: String,
            build_setting_default: [String],
            scope: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Config.string_list_flag.call {
                Attr.name(name)
                Attr.build_setting_default(build_setting_default)
                Attr.scope(scope)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `string_list_setting` target.
        ///
        /// Reference: [bazel-skylib `string_list_setting`](https://android.googlesource.com/platform/external/bazel-skylib/+/HEAD/docs/common_settings_doc.md#string_list_setting)
        public static func string_list_setting(
            name: String,
            build_setting_default: [String],
            scope: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Config.string_list_setting.call {
                Attr.name(name)
                Attr.build_setting_default(build_setting_default)
                Attr.scope(scope)
                Attr.visibility(visibility)
            }
        }
    }
}
