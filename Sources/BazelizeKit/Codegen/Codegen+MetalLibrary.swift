//
//  Codegen+MetalLibrary.swift
//
//
//  A Metal library product: `com.apple.product-type.metal-library`.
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
        let sources = srcs_metal
        guard !sources.isEmpty else {
            kit.note("\(name) is not generated: a metal library with no Metal sources has nothing to compile.")
            return
        }

        builder.call(
            Rules.Apple.Resources.Rule.apple_metal_library(
                name: name,
                srcs: sources,
                /// Xcode's Metal compiler finds a header beside the shader that
                /// includes it whether or not the header belongs to the target;
                /// usually it does not, since a metal library has no Headers
                /// phase. The sandbox sees only declared files, so every header
                /// of the target's tree is declared.
                hdrs: Starlark.glob(["Sources/**/*.h"], allowEmpty: true),
                out: metalLibraryFileName,
                visibility: .public))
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
