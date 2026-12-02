//
//  Rules+Native.swift
//
//
//  The rule a prebuilt program is run through.
//

import Foundation
import Starlark

// MARK: - Rules.Native

extension Rules {
    /// https://github.com/bazelbuild/bazel-skylib/blob/main/docs/native_binary_doc.md
    public enum Native: String, LoadableRule {
        public var bzl: Starlark.Label {
            "@bazel_skylib//rules:native_binary.bzl"
        }

        /// Wraps an already-built executable as a runnable target.
        case native_binary
    }
}

// MARK: - Rules.Native.Rule

extension Rules.Native {
    /// Factories for rules from `native_binary.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@bazel_skylib//rules:native_binary.bzl", "native_binary")
    ///
    /// native_binary(
    ///     name = "tool",
    ///     src = "tool.sh",
    ///     out = "tool",
    /// )
    /// ```
    public enum Rule {
        /// Wraps an already-built executable as a runnable target.
        ///
        /// Parameters:
        /// - `name: String`
        ///   The Bazel target name.
        /// - `src: String`
        ///   The prebuilt executable.
        /// - `out: String`
        ///   What the executable is called in the output tree.
        /// - `data: Starlark.Value?`
        ///   What the program needs beside it at run time.
        public static func native_binary(
            name: String,
            src: String,
            out: String,
            data: Starlark.Value? = nil,
            tags: [String] = [],
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Native.native_binary.call {
                Attr.name(name)
                Attr.src(Starlark.Label.named(src))
                Attr.out(out)
                Attr.data(data)
                if !tags.isEmpty { Attr.tags(tags) }
                Attr.visibility(visibility)
            }
        }
    }
}
