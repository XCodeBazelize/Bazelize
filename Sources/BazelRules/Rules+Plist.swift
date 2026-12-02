//
//  Rules+Plist.swift
//
//
//  Created by Yume on 2022/8/26.
//

import Foundation
import Starlark

// MARK: - Rules.Plist

/// Local plist fragment helper rules.
extension Rules {
    public enum Plist: String, LoadableRule {
        public var bzl: Starlark.Label {
            "@Plist//build-system/ios-utils:plist_fragment.bzl"
        }

        /// Generates a plist fragment from a template.
        case plist_fragment
    }
}

// MARK: - Rules.Plist.Rule

extension Rules.Plist {
    /// Factories for rules from `plist_fragment.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@Plist//build-system/ios-utils:plist_fragment.bzl", "plist_fragment")
    ///
    /// plist_fragment(
    ///     name = "Info",
    ///     extension = "plist",
    ///     template = "...",
    /// )
    /// ```
    public enum Rule {
        public static func plist_fragment(
            name: String,
            ext: String,
            template: Starlark.Value,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Plist.plist_fragment.call {
                Attr.name(name)
                Attr.extension(ext)
                Attr.template(template)
                Attr.visibility(visibility)
            }
        }
    }
}
