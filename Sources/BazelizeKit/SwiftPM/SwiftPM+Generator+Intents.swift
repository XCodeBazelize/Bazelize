//
//  SwiftPM+Generator+Intents.swift
//
//
//  The package libraries App Intents detection reads, and the hints they carry.
//

import BazelRules
import Foundation
@preconcurrency import PathKit
import Starlark

extension SwiftPM.Generator {
    /// The package side of the App Intents graph: the Swift sources of every
    /// library, and what each library and library product links, by label.
    struct IntentLibraries {
        var sources: [String: [Path]] = [:]
        var dependencies: [String: Set<String>] = [:]
    }

    func intentLibraries() throws -> IntentLibraries {
        var libraries = IntentLibraries()

        for package in workspace.packages {
            let directory = "//\(PluginSwiftPM.packagesDirectory)/\(package.directory)"
            let kinds = try supportedTargets(of: package)
            let isLinked = { (name: String) in kinds[name].map(Self.isLinkedLibrary) == true }

            for product in package.manifest.products where product.kind == .library {
                let label = "\(directory):\(product.name)"
                let targets = product.targets
                    .filter(isLinked)
                    .map { "\(directory):\(ruleName(of: $0, in: package))" }
                    .filter { $0 != label }
                libraries.dependencies[label, default: []].formUnion(targets)
            }

            for target in package.manifest.targets where isLinked(target.name) {
                let label = "\(directory):\(ruleName(of: target.name, in: package))"
                let linked = target.dependencies
                    .flatMap { dependencyLabels($0, in: package) }
                    .map { $0.hasPrefix(":") ? directory + $0 : $0 }
                    .filter { $0 != label }
                libraries.dependencies[label, default: []].formUnion(linked)

                guard case .swift = kinds[target.name], let root = sourceDirectory(of: target, in: package) else {
                    continue
                }
                libraries.sources[label] = try swiftFiles(of: target, under: root)
            }
        }
        return libraries
    }

    /// The hint and the link to AppIntents a hinted package library carries.
    func intentHint(of target: SwiftPM.PackageTarget, in package: SwiftPM.Package) -> IntentDetection.Hint? {
        appIntentHints.hint(
            for: "//\(PluginSwiftPM.packagesDirectory)/\(package.directory):\(ruleName(of: target.name, in: package))")
    }

    // MARK: Private

    /// What a consumer links: a library, whatever its language, as opposed to
    /// a program, a test, a macro or a plugin.
    private static func isLinkedLibrary(_ kind: TargetKind) -> Bool {
        switch kind {
        case .swift, .clang, .mixed, .binary, .system: true
        case .macro, .executable, .test, .unsupported: false
        }
    }

    private func swiftFiles(of target: SwiftPM.PackageTarget, under root: Path) throws -> [Path] {
        let roots = (target.sources ?? []).isEmpty ? [root] : (target.sources ?? []).map { root + $0 }
        let excluded = target.exclude.map { (root + $0).normalize().string }

        return try roots.flatMap { entry -> [Path] in
            guard entry.isDirectory else { return entry.extension == "swift" ? [entry] : [] }
            return try entry.recursiveChildren().filter { $0.extension == "swift" }
        }
        .filter { path in
            let normalized = path.normalize().string
            return !excluded.contains { normalized == $0 || normalized.hasPrefix($0 + "/") }
                && !path.components.contains { component in
                    Self.ignoredExtensions.contains { component.hasSuffix(".\($0)") }
                }
        }
    }
}
