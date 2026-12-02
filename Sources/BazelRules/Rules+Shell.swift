//
//  Rules+Shell.swift
//
//
//  The rule a workspace's own scripts are run with.
//

import Foundation
import Starlark

// MARK: - Rules.Shell

extension Rules {
    /// https://github.com/bazelbuild/rules_shell
    public enum Shell: String, LoadableRule {
        public var bzl: Starlark.Label {
            "@rules_shell//shell:sh_binary.bzl"
        }

        /// Wraps shell scripts as an executable target.
        case sh_binary
    }
}

// MARK: - Rules.Shell.Rule

extension Rules.Shell {
    /// Factories for rules from `@rules_shell//shell:sh_binary.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@rules_shell//shell:sh_binary.bzl", "sh_binary")
    ///
    /// sh_binary(
    ///     name = "run",
    ///     srcs = ["run.sh"],
    /// )
    /// ```
    public enum Rule {
        public static func sh_binary(
            name: String,
            srcs: [String],
            data: [String] = [],
            tags: [String] = [])
            -> Starlark.Statement.Call
        {
            Rules.Shell.sh_binary.call {
                Attr.name(name)
                Attr.srcs(srcs)
                if !data.isEmpty { Attr.data(data.map { Starlark.Label.named($0) }) }
                if !tags.isEmpty { Attr.tags(tags) }
            }
        }
    }
}
