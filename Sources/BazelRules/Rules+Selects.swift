//
//  Rules+Selects.swift
//
//
//  The skylib helper for a condition that several settings satisfy.
//

import Foundation
import Starlark

// MARK: - Rules.Selects

/// https://github.com/bazelbuild/bazel-skylib/blob/main/docs/selects_doc.md
extension Rules {
    public enum Selects: String, LoadableRule {
        public var bzl: Starlark.Label {
            "@bazel_skylib//lib:selects.bzl"
        }

        /// The symbol the module exports; the rule below is a member of it.
        case selects
    }
}

// MARK: - Rules.Selects.Rule

extension Rules.Selects {
    /// Factories for `selects` helpers from `@bazel_skylib//lib:selects.bzl`.
    ///
    /// The function returns a `Starlark.Statement.Call` that carries the
    /// `load` of the `selects` struct, so the rendered file loads it once and
    /// calls a member of it:
    ///
    /// ```starlark
    /// load("@bazel_skylib//lib:selects.bzl", "selects")
    ///
    /// selects.config_setting_group(
    ///     name = "debug_ios",
    ///     match_all = [":debug", ":ios"],
    /// )
    /// ```
    public enum Rule {
        /// A `config_setting` that holds when any or all of the given settings do.
        public static func config_setting_group(
            name: String,
            match_any: [String]? = nil,
            match_all: [String]? = nil)
            -> Starlark.Statement.Call
        {
            .init("selects.config_setting_group", load: Rules.Selects.selects.load) {
                Attr.name(name)
                Attr.match_any(match_any?.map { Starlark.Label.named($0) })
                Attr.match_all(match_all?.map { Starlark.Label.named($0) })
            }
        }
    }
}
