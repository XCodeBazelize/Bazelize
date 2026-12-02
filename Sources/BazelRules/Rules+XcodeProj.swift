//
//  Rules+XcodeProj.swift
//
//
//  https://github.com/MobileNativeFoundation/rules_xcodeproj
//

import Foundation
import Starlark

// MARK: - Rules.XcodeProj

extension Rules {
    public enum XcodeProj: String, LoadableRule {
        public var bzl: Starlark.Label {
            "@rules_xcodeproj//xcodeproj:defs.bzl"
        }

        /// Generates an Xcode project from Bazel targets.
        case xcodeproj
    }
}

// MARK: - Rules.XcodeProj.Rule

extension Rules.XcodeProj {
    /// Factories for rules from `@rules_xcodeproj//xcodeproj:defs.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@rules_xcodeproj//xcodeproj:defs.bzl", "xcodeproj")
    ///
    /// xcodeproj(
    ///     name = "App",
    ///     top_level_targets = [":App"],
    /// )
    /// ```
    public enum Rule {
        /// Builds an `xcodeproj` target.
        public static func xcodeproj(
            name: String,
            project_name: String? = nil,
            tags: [String]? = nil,
            top_level_targets: [Starlark.Label])
            -> Starlark.Statement.Call
        {
            Rules.XcodeProj.xcodeproj.call {
                Attr.name(name)
                Attr.project_name(project_name)
                Attr.tags(tags)
                Attr.top_level_targets(top_level_targets)
            }
        }
    }
}
