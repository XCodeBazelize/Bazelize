//
//  SwiftPM+Macro.swift
//
//
//  Rules for a package target the compiler loads instead of linking.
//

import BazelRules
import Foundation
@preconcurrency import PathKit
import Starlark
import Util
import Xcode

extension SwiftPM.Generator {
    /// A macro target becomes a `swift_compiler_plugin`: a program the compiler
    /// runs while it compiles whatever declares the macro.
    ///
    /// It is built for the machine doing the building rather than the platform the
    /// project targets, which is why it cannot be an ordinary library — and why a
    /// target that uses the macro lists it in `plugins`, never in `deps`.
    ///
    /// A test of the macro's expansion imports it as a module instead, which
    /// SwiftPM allows a test target of the same package. For that test the same
    /// sources are also a test-only library, with the plugin's `@main` renamed
    /// the way SwiftPM renames it so that it is not the bundle's entry point.
    func buildMacro(
        _ target: SwiftPM.PackageTarget,
        in package: SwiftPM.Package,
        prefix: String,
        generated: [String],
        builder: CodeBuilder)
    {
        let name = ruleName(of: target.name, in: package)
        let module = Self.moduleName(target.name)
        let srcs = files(
            matching: matching(
                sources(of: target, prefix: prefix, extensions: [.swift]),
                relativeFiles(of: target, in: package, prefix: prefix))
                + generated,
            excluding: excluded(target, prefix: prefix),
            allowEmpty: true)

        builder.call(
            Rules.Swift.Rule.swift_compiler_plugin(
                name: name,
                srcs: srcs,
                copts: copts(of: target, in: package),
                deps: deps(of: target, in: package),
                module_name: module,
                tags: Self.manual,
                visibility: .public))

        guard isTestedMacro(target.name, in: package) else { return }
        builder.call(
            Rules.Swift.Rule.swift_library(
                name: Self.macroLibraryName(name),
                copts: copts(
                    of: target,
                    in: package,
                    extra: ["-Xfrontend", "-entry-point-function-name", "-Xfrontend", "\(module)_main"]),
                module_name: module,
                package_name: package.manifest.name,
                srcs: srcs,
                deps: deps(of: target, in: package),
                tags: Self.manual,
                testonly: true,
                visibility: .private))
    }
}
