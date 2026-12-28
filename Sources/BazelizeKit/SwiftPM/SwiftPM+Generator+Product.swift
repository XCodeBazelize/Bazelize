//
//  SwiftPM+Generator+Product.swift
//
//
//  The rule a Swift target becomes, and the rule that stands for a product.
//

import BazelRules
import Foundation
@preconcurrency import PathKit
import Starlark
import Util
import Xcode

extension SwiftPM.Generator {
    func build(
        _ target: SwiftPM.PackageTarget,
        in package: SwiftPM.Package,
        prefix: String,
        generated: [String],
        resources: ResourceBundle?,
        builder: CodeBuilder)
    {
        /// The module under its own name, and once more under each name a
        /// consumer aliased it to: aliasing is that consumer's view of the
        /// module, and a module is named when it is compiled.
        for module in [target.name] + aliases(of: target.name, in: package) {
            let isAlias = module != target.name

            builder.call(
                Rules.Swift.Rule.swift_library(
                    name: isAlias
                        ? Self.aliasRuleName(of: target.name, as: module)
                        : ruleName(of: target.name, in: package),
                    /// SwiftPM compiles every package target with the developer
                    /// search paths, which is how a test-support library finds
                    /// XCTest.
                    always_include_developer_search_paths: true,
                    /// The module under an alias is the same sources once more:
                    /// one rule per module carries the hint.
                    aspect_hints: isAlias ? nil : intentHint(of: target, in: package)?.aspectHints,
                    copts: copts(of: target, in: package),
                    module_name: Self.moduleName(module),
                    /// Which targets `package` visibility reaches: every target of
                    /// the same package, which is what the name identifies.
                    package_name: package.manifest.name,
                    plugins: plugins(of: target, in: package),
                    srcs: sources(
                        naming: resources?.accessors ?? [],
                        globbing: matching(
                            sources(of: target, prefix: prefix, extensions: [.swift]),
                            relativeFiles(of: target, in: package, prefix: prefix))
                            + generated,
                        excluding: excluded(target, prefix: prefix)),
                    deps: deps(of: target, in: package),
                    data: resources?.labels.nonEmpty.map { labels in
                        .build { labels.map { Starlark.Label.named($0) } }
                    },
                    linkopts: linkopts(of: target, in: package),
                    tags: Self.manual,
                    visibility: .public))
        }
    }

    func build(
        _ product: SwiftPM.PackageProduct,
        emitted: Set<String>,
        package: SwiftPM.Package,
        builder: CodeBuilder)
    {
        switch product.kind {
        case .library:
            break
        case .executable:
            buildExecutable(product, emitted: emitted, package: package, builder: builder)
            return
        case .plugin:
            return
        }

        /// A macro is not part of a product a consumer links: it is loaded by
        /// the compiler of whatever declares the macro, inside its own package.
        let targets = product.targets.filter { target in
            emitted.contains(target) && !isMacro(target, in: package)
        }
        guard !targets.isEmpty else { return }

        if product.isDynamicLibrary {
            buildDynamicLibrary(product, targets: targets, package: package, builder: builder)
            return
        }

        /// A product of one target is that target under another name; several
        /// targets are a group that exports all of them.
        if targets.count == 1, let target = targets.first {
            guard target != product.name else { return }

            builder.call(
                Rules.Builtin.Rule.alias(
                    name: product.name,
                    actual: .named(":\(ruleName(of: target, in: package))"),
                    tags: Self.manual,
                    visibility: .public))
            return
        }

        builder.call(
            Rules.Swift.Rule.swift_library_group(
                name: product.name,
                deps: .build {
                    targets.sorted().map { target in
                        Starlark.Label.named(":\(ruleName(of: target, in: package))")
                    }
                },
                tags: Self.manual,
                visibility: .public))
    }

    /// A library SwiftPM links as a dylib, `lib<product>.dylib`.
    ///
    /// Bazel has no rule that turns a `swift_library` into one, so the dylib is
    /// the `cc_binary` a `cc_import` can take, linked from the product's targets.
    /// The product a consumer names is the facade over that: it carries the
    /// targets' modules to compile against and only the dylib to link, so what
    /// is linked is the shared copy rather than the objects once more.
    func buildDynamicLibrary(
        _ product: SwiftPM.PackageProduct,
        targets: [String],
        package: SwiftPM.Package,
        builder: CodeBuilder)
    {
        let labels = targets.sorted().map { target in
            Starlark.Label.named(":\(ruleName(of: target, in: package))")
        }
        let library = "lib\(product.name).dylib"
        let imported = "\(product.name)_dylib"

        builder.call(
            Rules.Cc.Rule.cc_binary(
                name: library,
                deps: .build { labels },
                linkshared: true,
                tags: Self.manual,
                visibility: .public))

        builder.call(
            Rules.Cc.Rule.cc_import(
                name: imported,
                shared_library: .named(":\(library)"),
                tags: Self.manual,
                visibility: .public))

        builder.call(
            Rules.Workspace.Rule.swiftpm_dynamic_library(
                name: product.name,
                deps: .build { labels },
                dylib: .named(":\(imported)"),
                tags: Self.manual,
                visibility: .public))
    }
}
