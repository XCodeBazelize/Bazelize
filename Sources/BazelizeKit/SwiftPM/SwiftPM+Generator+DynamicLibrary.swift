//
//  SwiftPM+Generator+DynamicLibrary.swift
//
//
//  Which dylibs a bundle has to carry.
//

import Foundation

extension SwiftPM.Generator {
    /// The `lib<product>.dylib` of every dynamic library product a target
    /// reaches, which the bundle holding that target has to carry.
    ///
    /// A dylib is linked by `@rpath`, and a bundle's binary only finds what the
    /// bundle holds. SwiftPM puts the dylib beside the products it built; the
    /// bundle rules know nothing of a dylib a dependency links, so it is named
    /// to them.
    func dynamicLibraries(
        reachedBy target: SwiftPM.PackageTarget,
        in package: SwiftPM.Package)
        -> [String]
    {
        var visited: Set<TargetKey> = [TargetKey(package: package.directory, target: target.name)]
        var pending: [(package: SwiftPM.Package, target: SwiftPM.PackageTarget)] = [(package, target)]
        var libraries: Set<String> = []

        func enqueue(_ name: String, in owner: SwiftPM.Package) {
            guard
                visited.insert(TargetKey(package: owner.directory, target: name)).inserted,
                let target = owner.manifest.targets.first(where: { $0.name == name })
            else {
                return
            }
            pending.append((owner, target))
        }

        func enqueue(product name: String, package owner: String?, from consumer: SwiftPM.Package) {
            guard
                let source = self.package(ofProduct: name, package: owner, from: consumer),
                let product = source.manifest.products.first(where: { $0.name == name && $0.kind == .library })
            else {
                return
            }

            if product.isDynamicLibrary {
                libraries.insert("//\(PluginSwiftPM.packagesDirectory)/\(source.directory):lib\(name).dylib")
            }
            for target in product.targets {
                enqueue(target, in: source)
            }
        }

        while let (owner, target) = pending.popLast() {
            for dependency in target.dependencies {
                switch dependency.kind {
                case .target(let name):
                    enqueue(name, in: owner)
                case .byName(let name):
                    if owner.manifest.targets.contains(where: { $0.name == name }) {
                        enqueue(name, in: owner)
                    } else {
                        enqueue(product: name, package: nil, from: owner)
                    }
                case .product(let name, let from):
                    enqueue(product: name, package: from, from: owner)
                }
            }
        }

        return libraries.sorted()
    }
}
