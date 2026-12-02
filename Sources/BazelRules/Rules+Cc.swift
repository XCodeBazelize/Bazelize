import Foundation
import Starlark

// MARK: - Rules.Cc

extension Rules {
    public enum Cc: String, LoadableRule {
        /// Imports prebuilt C/C++ libraries.
        case cc_import
        /// Compiles C/C++ sources into a library.
        case cc_library

        public var bzl: Starlark.Label {
            "@rules_cc//cc:defs.bzl"
        }
    }
}

// MARK: - Rules.Cc.Rule

extension Rules.Cc {
    /// Factories for rules from `@rules_cc//cc:defs.bzl`.
    ///
    /// Each function returns a `Starlark.Statement.Call` that carries the
    /// `load` of its rule, so the rendered file loads the rule once and calls it:
    ///
    /// ```starlark
    /// load("@rules_cc//cc:defs.bzl", "cc_library")
    ///
    /// cc_library(
    ///     name = "Foo",
    ///     srcs = ["Foo.c"],
    ///     hdrs = ["Foo.h"],
    /// )
    /// ```
    public enum Rule {
        public static func cc_import(
            name: String,
            shared_library: Starlark.Label? = nil,
            static_library: Starlark.Label? = nil,
            interface_library: Starlark.Label? = nil,
            hdrs: Starlark.Value? = nil,
            system_provided: Bool? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Cc.cc_import.call {
                Attr.name(name)
                Attr.shared_library(shared_library)
                Attr.static_library(static_library)
                Attr.interface_library(interface_library)
                Attr.hdrs(hdrs)
                Attr.system_provided(system_provided)
                Attr.visibility(visibility)
            }
        }

        /// Builds a `cc_library` target.
        ///
        /// Reference: [Bazel `cc_library`](https://bazel.build/reference/be/c-cpp#cc_library)
        public static func cc_library(
            name: String,
            aspect_hints: Starlark.Value? = nil,
            srcs: Starlark.Value? = nil,
            hdrs: Starlark.Value? = nil,
            deps: Starlark.Value? = nil,
            copts: Starlark.Value? = nil,
            defines: [String]? = nil,
            includes: [String]? = nil,
            linkopts: Starlark.Value? = nil,
            tags: [String]? = nil,
            textual_hdrs: Starlark.Value? = nil,
            visibility: Starlark.Statement.Argument.Visibility? = nil)
            -> Starlark.Statement.Call
        {
            Rules.Cc.cc_library.call {
                Attr.name(name)
                Attr.aspect_hints(aspect_hints)
                Attr.srcs(srcs)
                Attr.hdrs(hdrs)
                Attr.deps(deps)
                Attr.copts(copts)
                Attr.defines(defines)
                Attr.includes(includes)
                Attr.linkopts(linkopts)
                Attr.tags(tags)
                Attr.textual_hdrs(textual_hdrs)
                Attr.visibility(visibility)
            }
        }
    }
}
