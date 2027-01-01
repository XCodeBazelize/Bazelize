//
//  Codegen+DynamicLibrary.swift
//
//
//  A dynamic library product: `com.apple.product-type.library.dynamic`.
//

import BazelRules
import Foundation
import PathKit
import Starlark

extension Target {
    /// A `.dylib` built from the target's library. rules_apple has a dynamic
    /// library rule for macOS only, so a dynamic library for another platform
    /// stops generation with the reason.
    func generateDynamicLibrary(_ builder: CodeBuilder, _ kit: Kit) throws {
        guard platformSDK == .macOS else {
            throw UnsupportedTarget.dynamicLibraryPlatform(target: name, sdk: platformSDK?.rawValue)
        }

        let binary = Path(dynamicLibraryFileName).lastComponentWithoutExtension
        builder.call(
            Rules.Apple.MacOS.Rule.macos_dylib(
                name: binary,
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build {
                    ":\(name)_library"
                },
                /// rules_apple prefixes every `linkopts` token with `-Wl,`, so these
                /// are the linker's own arguments.
                generate_linkmap: generateLinkmap,
                linkopts: ["-install_name", dynamicLibraryInstallName].starlark,
                minimum_os_version: kit.minimumOS(for: self, platform: .macOS),
                visibility: .public))

        if binary != name {
            builder.call(Rules.Builtin.Rule.alias(
                name: name,
                actual: .named(":\(binary)"),
                visibility: .public))
        }

        builder.call(Rules.Workspace.Rule.dynamic_library(
            name: "\(name)_dynamic",
            deps: .build { ":\(name)_library" },
            dylib: .named(":\(name)"),
            tags: manual,
            visibility: .public))
    }

    /// Xcode prefixes a dynamic library product with `lib` by default. An
    /// explicit executable name is the project's last word on its file name.
    var dynamicLibraryFileName: String {
        let product = prefer(\.metadata.productName) ?? productName ?? name
        let executable = selectedSettings[.executableName] ?? "lib\(product).dylib"
        return executable.resolvingBuildSettingReferences(with: selectedSettings, reserved: [])
    }

    /// The name a consumer records to load the dylib, derived the way Xcode
    /// derives it: `LD_DYLIB_INSTALL_NAME` when the project states one, else
    /// `DYLIB_INSTALL_NAME_BASE` and the file name. The base defaults to
    /// `INSTALL_PATH`, which for a dynamic library is `/usr/local/lib`. A
    /// project that embeds the dylib says `@rpath`; one that does not gets the
    /// same name Xcode gives it, loadable or not.
    var dynamicLibraryInstallName: String {
        let file = dynamicLibraryFileName
        let settings = selectedSettings.with(defaults: [
            .executablePath: file,
            .installPath: "/usr/local/lib",
            .dylibInstallNameBase: Xcode.BuildSettings.Key.installPath.reference,
        ])
        if let explicit = settings[.dylibInstallName], !explicit.isEmpty {
            return explicit
        }

        var base = settings[.dylibInstallNameBase] ?? ""
        if base.isEmpty {
            base = settings[.installPath] ?? ""
        }
        while base.count > 1, base.hasSuffix("/") {
            base.removeLast()
        }
        return base.isEmpty ? file : "\(base)/\(file)"
    }
}
