//
//  Codegen+MetalLibrary.swift
//
//
//  A Metal library product: `com.apple.product-type.metal-library`.
//

import BazelRules
import Foundation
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
                out: "\(productName ?? name).metallib",
                visibility: .public))
    }
}
