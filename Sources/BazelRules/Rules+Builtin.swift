import Foundation
import Starlark

// MARK: - Rules.Builtin

extension Rules {
    public enum Builtin {
        /// Factories for rules Bazel defines itself, so there is no `load`.
        ///
        /// Each function returns a `Starlark.Statement.Call` whose `load` is
        /// `nil`; the rendered file calls the rule directly:
        ///
        /// ```starlark
        /// alias(
        ///     name = "Foo",
        ///     actual = ":Bar",
        /// )
        /// ```
        public enum Rule { }
    }
}

extension Rules.Builtin.Rule {
    public static func config_setting(
        name: String,
        values: [String: String]? = nil,
        flag_values: [String: String]? = nil,
        visibility: Starlark.Statement.Argument.Visibility? = nil)
        -> Starlark.Statement.Call
    {
        .init("config_setting") {
            Attr.name(name)
            Attr.values(values)
            Attr.flag_values(flag_values)
            Attr.visibility(visibility)
        }
    }

    public static func constraint_setting(
        name: String,
        visibility: Starlark.Statement.Argument.Visibility? = nil)
        -> Starlark.Statement.Call
    {
        .init("constraint_setting") {
            Attr.name(name)
            Attr.visibility(visibility)
        }
    }

    public static func constraint_value(
        name: String,
        constraint_setting: String,
        visibility: Starlark.Statement.Argument.Visibility? = nil)
        -> Starlark.Statement.Call
    {
        .init("constraint_value") {
            Attr.name(name)
            Attr.constraint_setting(Starlark.Label.named(constraint_setting))
            Attr.visibility(visibility)
        }
    }

    /// The `module(...)` directive every `MODULE.bazel` opens with.
    public static func module(
        name: String,
        version: String)
        -> Starlark.Statement.Call
    {
        .init("module") {
            Attr.name(name)
            Attr.version(version)
        }
    }

    /// A root module's command-line alias for a Starlark build setting.
    public static func flag_alias(
        name: String,
        starlark_flag: String)
        -> Starlark.Statement.Call
    {
        .init("flag_alias") {
            Attr.name(name)
            Attr.starlark_flag(starlark_flag)
        }
    }

    public static func bazel_dep(
        name: String,
        version: String,
        repo_name: String? = nil)
        -> Starlark.Statement.Call
    {
        .init("bazel_dep") {
            Attr.name(name)
            Attr.version(version)
            Attr.repo_name(repo_name)
        }
    }

    /// Pins `module_name` to `version`, optionally patched.
    public static func single_version_override(
        module_name: String,
        version: String,
        patches: [String]? = nil,
        patch_strip: Int? = nil)
        -> Starlark.Statement.Call
    {
        .init("single_version_override") {
            Attr.module_name(module_name)
            Attr.version(version)
            Attr.patches(patches)
            Attr.patch_strip(patch_strip)
        }
    }

    public static func filegroup(
        name: String,
        srcs: Starlark.Value,
        visibility: Starlark.Statement.Argument.Visibility? = nil)
        -> Starlark.Statement.Call
    {
        .init("filegroup") {
            Attr.name(name)
            Attr.srcs(srcs)
            Attr.visibility(visibility)
        }
    }

    public static func genrule(
        name: String,
        srcs: Starlark.Value,
        outs: [String],
        cmd: String,
        visibility: Starlark.Statement.Argument.Visibility? = nil)
        -> Starlark.Statement.Call
    {
        .init("genrule") {
            Attr.name(name)
            Attr.srcs(srcs)
            Attr.outs(outs)
            Attr.cmd(Starlark.custom(#"""
            """\#(cmd)"""
            """#))
            Attr.visibility(visibility)
        }
    }

    public static func alias(
        name: String,
        actual: Starlark.Label,
        tags: [String]? = nil,
        visibility: Starlark.Statement.Argument.Visibility? = nil)
        -> Starlark.Statement.Call
    {
        .init("alias") {
            Attr.name(name)
            Attr.actual(actual)
            Attr.tags(tags)
            Attr.visibility(visibility)
        }
    }

    /// An alias whose target depends on the configuration: `branches` by
    /// condition, `fallback` for every other.
    public static func alias(
        name: String,
        selecting branches: [Starlark.Label: Starlark.Label],
        fallback: Starlark.Label,
        tags: [String]? = nil,
        visibility: Starlark.Statement.Argument.Visibility? = nil)
        -> Starlark.Statement.Call
    {
        .init("alias") {
            Attr.name(name)
            Attr.actual(Starlark.Value.select(.conditional(
                branches.mapValues { Starlark.Value.string($0.value) },
                fallback: .string(fallback.value))))
            Attr.tags(tags)
            Attr.visibility(visibility)
        }
    }
}
