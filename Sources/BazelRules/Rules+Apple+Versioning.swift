//
//  Rules+Apple+Versioning.swift
//
//
//  Created by Yume on 2022/7/1.
//

import Foundation
import Starlark

// MARK: - Rules.Apple.Versioning.Rule

extension Rules.Apple.Versioning {
    /// Factories for Apple versioning rules from `versioning.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@build_bazel_rules_apple//apple:versioning.bzl", "apple_bundle_version")
    ///
    /// apple_bundle_version(
    ///     name = "Version",
    ///     build_version = "1.0",
    /// )
    /// ```
    public enum Rule {
        /// Builds an `apple_bundle_version` target.
        public static func apple_bundle_version(
            name: String,
            build_version: String? = nil,
            short_version_string: String? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Versioning.apple_bundle_version.call {
                Attr.name(name)
                Attr.build_version(build_version)
                Attr.short_version_string(short_version_string)
                Attr.visibility(visibility)
            }
        }
    }
}
