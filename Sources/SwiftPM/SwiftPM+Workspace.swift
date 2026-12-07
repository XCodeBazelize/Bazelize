//
//  SwiftPM+Workspace.swift
//
//
//  The packages a project depends on, and what they declare.
//

import Foundation
@preconcurrency import PathKit

extension SwiftPM {
    /// A package as the generator sees it: where its sources are, what it declares,
    /// and the directory its products are exposed under.
    package struct Package {
        /// The directory under `Packages/`, named the way a human refers to the
        /// package.
        package let directory: String
        /// The checkout the sources come from.
        package let root: Path
        package let manifest: Manifest
        /// `true` for a package in the project's own repository.
        package let isLocal: Bool
        /// `true` for the package that was handed to bazelize, as opposed to one
        /// something else depends on.
        package let isRoot: Bool

        package init(directory: String, root: Path, manifest: Manifest, isLocal: Bool, isRoot: Bool) {
            self.directory = directory
            self.root = root
            self.manifest = manifest
            self.isLocal = isLocal
            self.isRoot = isRoot
        }

        /// The name SwiftPM files the package's artifacts under.
        package var identity: String {
            directory.lowercased()
        }
    }

    /// Everything the generator needs about one project's package graph.
    package struct Workspace: ~Copyable {
        package let packages: [Package]

        /// Where SwiftPM unpacked the binary targets it fetched.
        package let artifacts: Path

        /// Which directory a package identity or manifest name resolves to, so a
        /// product dependency can be turned into a label.
        package let directoryByIdentity: [String: String]

        /// Which traits each package is built with unless the build says
        /// otherwise, by identity.
        package let traits: [String: Set<String>]

        /// What the run has to say about reading this graph, if anything.
        package let notes: [String]

        package init(
            packages: [Package],
            artifacts: Path,
            directoryByIdentity: [String: String],
            traits: [String: Set<String>],
            notes: [String])
        {
            self.packages = packages
            self.artifacts = artifacts
            self.directoryByIdentity = directoryByIdentity
            self.traits = traits
            self.notes = notes
        }
    }
}

extension SwiftPM {
    /// The traits each package is built with, by identity.
    ///
    /// A package gets its own default traits unless something that depends on it
    /// names a selection instead. An explicit empty selection disables defaults;
    /// `.defaults` is encoded as the trait named `default`. A trait can enable
    /// further traits, so the set is closed over that.
    package static func enabledTraits(
        of manifests: [(identity: String, manifest: Manifest)],
        directoryByIdentity: [String: String])
        -> [String: Set<String>]
    {
        /// A dependency names the package by SwiftPM's identity for it, which is
        /// not always the directory the package is filed under.
        func identity(of dependency: Dependency) -> String {
            directoryByIdentity[dependency.identity]?.lowercased() ?? dependency.identity
        }

        var requested: [String: Set<String>] = [:]
        for entry in manifests {
            for dependency in entry.manifest.dependencies {
                let dependencyIdentity = identity(of: dependency)
                requested[dependencyIdentity, default: []].formUnion(dependency.traits)
            }
        }

        var enabled: [String: Set<String>] = [:]
        for entry in manifests {
            /// Nothing asked for anything in particular, so the defaults are what
            /// is on — as they are for the package the tool was pointed at.
            let names = requested[entry.identity] ?? ["default"]
            enabled[entry.identity] = close(names, in: entry.manifest)
        }
        return enabled
    }

    /// A trait can enable other traits, and `default` is the trait a build that
    /// asks for nothing gets. Neither is a define, so `default` is not part of
    /// the answer.
    private static func close(_ names: Set<String>, in manifest: Manifest) -> Set<String> {
        let byName = Dictionary(manifest.traits.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })

        var enabled: Set<String> = []
        var pending = Array(names)
        while let name = pending.popLast() {
            guard enabled.insert(name).inserted else { continue }
            pending += byName[name]?.enabledTraits ?? []
        }

        enabled.remove("default")
        return enabled
    }
}

extension SwiftPM.Workspace {
    /// The deployment floor of the resolved graph, per platform.
    ///
    /// SwiftPM compiles every package of a graph at the highest version any of
    /// them declares: a package that asks for more raises the floor for all of
    /// them, which is why a graph it is part of is built against that.
    package var deploymentFloors: SwiftPM.Deployment.Floors {
        SwiftPM.Deployment.newest(packages.flatMap { package in
            package.manifest.platforms.compactMap { declared in
                declared.apple.map { ($0, declared.version) }
            }
        })
    }

    /// Which package directory declares each product, for the target rules
    /// that have to name one.
    ///
    /// A product name is the package's own, so two packages can ship one of
    /// the same name; such a name answers for neither, because nothing in an
    /// Xcode target says which package it meant.
    package var packageDirectoryByProduct: [String: String] {
        var directories: [String: String] = [:]
        var ambiguous: Set<String> = []

        for package in packages {
            for product in package.manifest.products {
                if let existing = directories[product.name], existing != package.directory {
                    ambiguous.insert(product.name)
                    continue
                }
                directories[product.name] = package.directory
            }
        }

        for name in ambiguous {
            directories[name] = nil
        }

        return directories
    }
}
