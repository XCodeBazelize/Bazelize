//
//  Codegen+MetalLibrary.swift
//
//
//  Metal shaders: a `com.apple.product-type.metal-library` product, and the
//  `default.metallib` a bundle compiles from shaders of its own.
//

import BazelRules
import Foundation
import PathKit
import Starlark

extension Target {
    /// The `.metallib` Xcode names after the product, compiled from the target's
    /// Metal sources. The rule compiles for the configuration that builds it, so
    /// an application bundling the library compiles it for its own platform.
    func generateMetalLibrary(_ builder: CodeBuilder, _ kit: Kit) {
        guard !srcs_metal.isEmpty else {
            kit.note("\(name) is not generated: a metal library with no Metal sources has nothing to compile.")
            return
        }
        generateMetalRule(builder, kit, name: name, out: metalLibraryFileName, visibility: .public)
    }

    /// Shaders a bundle compiles itself: Xcode links them into
    /// `default.metallib` in the bundle's resources.
    func generateOwnMetalLibrary(_ builder: CodeBuilder, _ kit: Kit) {
        guard productType != .metalLibrary, !srcs_metal.isEmpty else { return }
        guard carriesOwnMetalLibrary else {
            kit.note("""
            Target(\(name)) has Metal sources that are not compiled: \
            the rule for a \(productType?.rawValue ?? "target") carries no default.metallib.
            """)
            return
        }
        generateMetalRule(builder, kit, name: ownMetalLibraryName, out: "default.metallib", visibility: .private)
    }

    /// The bundle's own `default.metallib`, for its `resources`.
    var ownMetalLibraries: [Starlark.Label] {
        productType != .metalLibrary && !srcs_metal.isEmpty && carriesOwnMetalLibrary
            ? [.named(":\(ownMetalLibraryName)")]
            : []
    }

    /// `MTL_HEADER_SEARCH_PATHS` directories of every configuration, which the
    /// layout materializes into the target's `Sources/` tree.
    func metalHeaderSearchDirectories(project: borrowing Project) -> [String] {
        guard !srcs_metal.isEmpty else { return [] }

        let workspace = Path(project.workspacePath)
        let directories = configs.values.flatMap { settings in
            settings.metal.headerSearchPaths.compactMap { path in
                Self.workspaceRelativeSearchPath(path, workspace: workspace)
            }
        }
        return Array(Set(directories)).sorted()
    }

    // MARK: Private

    private var ownMetalLibraryName: String {
        "\(name)_metal"
    }

    /// Whether the target's rule takes `resources`: a test bundle, a library and
    /// a tool do not.
    private var carriesOwnMetalLibrary: Bool {
        switch productType {
        case .commandLineTool, .dynamicLibrary, .staticLibrary, .unitTestBundle, .uiTestBundle, nil:
            false
        default:
            true
        }
    }

    private func generateMetalRule(
        _ builder: CodeBuilder,
        _ kit: Kit,
        name ruleName: String,
        out: String,
        visibility: Starlark.Statement.Argument.Visibility)
    {
        let workspace = Path(kit.project.workspacePath)
        for problem in metalProblems(workspace: workspace) {
            kit.note("Target(\(name)) \(problem)")
        }

        builder.call(
            Rules.Apple.Resources.Rule.apple_metal_library(
                name: ruleName,
                srcs: srcs_metal,
                /// Xcode's Metal compiler finds a header beside the shader that
                /// includes it whether or not the header belongs to the target;
                /// usually it does not, since a metal library has no Headers
                /// phase. The sandbox sees only declared files, so every header
                /// of the target's tree is declared, including the directories
                /// `MTL_HEADER_SEARCH_PATHS` names.
                hdrs: Starlark.glob(["Sources/**/*.h"], allowEmpty: true),
                copts: metalCopts(workspace: workspace).starlark,
                out: out,
                visibility: visibility))
    }

    /// The compiler arguments of each configuration. A search path is the
    /// directory the layout materialized, addressed from the execution root.
    private func metalCopts(workspace: Path) -> Starlark.Select<[String]> {
        let name = name
        return configs.select { settings in
            let includes = settings.metal.headerSearchPaths.compactMap { path in
                Self.workspaceRelativeSearchPath(path, workspace: workspace)
            }
            return settings.metal.compilerFlags(includes: includes.map { "Targets/\(name)/Sources/\($0)" })
        }
    }

    /// What the generated compile leaves out of what Xcode would compile with.
    private func metalProblems(workspace: Path) -> [String] {
        var problems = Set(configs.values.flatMap { settings in
            settings.metal.unsupported + settings.metal.headerSearchPaths
                .filter { Self.workspaceRelativeSearchPath($0, workspace: workspace) == nil }
                .map { path in
                    "MTL_HEADER_SEARCH_PATHS entry \(path) is left out: it is not a directory of the workspace"
                }
        })

        /// One `metal` call compiles every source, so a flag Xcode passes to
        /// one file alone has nowhere to go.
        for file in files.sources where file.path?.hasSuffix(FileExtension.metal.suffix) == true {
            guard let flags = file.compilerFlags, !flags.isEmpty else { continue }
            problems
                .insert(
                    "compiles \(file.path ?? "") with \(flags) in Xcode, which is left out: the Metal sources compile in one call")
        }
        return problems.sorted()
    }

    /// What Xcode names the product: `PRODUCT_NAME` plus `.metallib`. A JSON
    /// project (`project.xcproj`) states the name only as that setting.
    var metalLibraryFileName: String {
        "\(prefer(\.metadata.productName) ?? productName ?? name).metallib"
    }

    /// The metal libraries the target's Copy Bundle Resources phase lists.
    ///
    /// Xcode lists another target's product there under `BUILT_PRODUCTS_DIR` and
    /// copies it to the bundle's resource directory. A target dependency alone
    /// orders the build and copies nothing.
    func bundledMetalLibraries(project: borrowing Project) -> [Starlark.Label] {
        let products = Set(files.resources.compactMap { file -> String? in
            guard file.sourceTree == .buildProductsDir, let path = file.path ?? file.name else { return nil }
            return Path(path).lastComponent
        })
        guard !products.isEmpty else { return [] }

        return project.targets.indices.compactMap { index -> Starlark.Label? in
            guard
                project.targets[index].productType == .metalLibrary,
                !project.targets[index].srcs_metal.isEmpty,
                products.contains(project.targets[index].metalLibraryFileName)
            else {
                return nil
            }
            let name = project.targets[index].name
            return .named("//Targets/\(name):\(name)")
        }
    }
}
