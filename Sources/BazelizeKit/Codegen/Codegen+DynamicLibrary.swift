//
//  Codegen+DynamicLibrary.swift
//
//
//  A dynamic library product: `com.apple.product-type.library.dynamic`.
//

import BazelRules
import Foundation
import Starlark

extension Target {
    /// A `.dylib` built from the target's library. rules_apple has a dynamic
    /// library rule for macOS only, so a dynamic library for another platform
    /// stops generation with the reason.
    func generateDynamicLibrary(_ builder: CodeBuilder, _ kit: Kit) throws {
        guard platformSDK == .macOS else {
            throw UnsupportedTarget.dynamicLibraryPlatform(target: name, sdk: platformSDK?.rawValue)
        }

        builder.call(
            Rules.Apple.MacOS.Rule.macos_dylib(
                name: name,
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .macOS),
                visibility: .public))
    }
}
