//
//  Rules+Apple+Packaging.swift
//
//
//  Created by Yume on 2022/7/1.
//

import Foundation
import Starlark

// MARK: - Rules.Apple.Packaging.Rule

extension Rules.Apple.Packaging {
    /// Factories for Apple packaging rules from `packaging.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@build_bazel_rules_apple//apple:packaging.bzl", "xcarchive")
    ///
    /// xcarchive(
    ///     name = "Archive",
    ///     target = ":App",
    /// )
    /// ```
    public enum Rule {
        /// Builds an `xcarchive` target.
        public static func xcarchive(
            name: String,
            bundle_name: String? = nil,
            infoplists: Starlark.Value? = nil,
            provisioning_profile: Starlark.Label? = nil,
            target: Starlark.Label,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Packaging.xcarchive.call {
                Attr.name(name)
                Attr.bundle_name(bundle_name)
                Attr.infoplists(infoplists)
                Attr.provisioning_profile(provisioning_profile)
                Attr.target(target)
                Attr.visibility(visibility)
            }
        }

        /// Builds an `xctrunner` target.
        public static func xctrunner(
            name: String,
            device_type: String? = nil,
            os_version: String? = nil,
            test_bundle: Starlark.Label,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Apple.Packaging.xctrunner.call {
                Attr.name(name)
                Attr.device_type(device_type)
                Attr.os_version(os_version)
                Attr.test_bundle(test_bundle)
                Attr.visibility(visibility)
            }
        }
    }
}
