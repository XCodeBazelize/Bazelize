//
//  SwiftPM+WorkspaceLoader.swift
//
//
//  Resolving the packages a project depends on and reading their manifests.
//

import Commands
import Foundation
import NewCodable
@preconcurrency import PathKit
import SwiftPM
import Util

extension SwiftPM {
    /// Resolves the workspace `Package.swift` and reads every checkout's manifest.
    ///
    /// SwiftPM owns resolution: it already wrote `Package.resolved`, and its
    /// checkouts are the sources the rules will point at. `dump-package` is read
    /// per checkout because it is the manifest SwiftPM itself evaluated — cheap,
    /// offline, and it spans every tools version in the graph.
    ///
    /// `locals` are the packages of the project's own repository, the same ones the
    /// generated manifest declares as `path:` dependencies. They are handed in
    /// rather than read back out of that manifest: the caller that wrote it knows
    /// them.
    package static func loadWorkspace(
        output: Path,
        root input: Path?,
        locals: [Path]) async throws
        -> Workspace
    {
        /// A project with no packages has no manifest written for it, and asking
        /// SwiftPM to resolve one is an error rather than an empty graph.
        guard (output + "Package.swift").exists else {
            return .init(
                packages: [],
                artifacts: output + ".build/artifacts",
                directoryByIdentity: [:],
                traits: [:],
                notes: [])
        }

        /// Resolution is what fetches a package nothing has fetched yet. A
        /// package handed directly to bazelize must be resolved in its own
        /// directory: resolving the generated manifest sees it as a dependency
        /// and intentionally omits dependencies used only by its tests.
        var notes: [String] = []
        let packageScratch: Path?
        if let input, (input + "Package.swift").exists {
            packageScratch = input + ".build"
            do {
                try await Commands.swiftpm.resolvePackage(in: input)
            } catch {
                notes.append("""
                swift package resolve failed (\(error)): the packages it had not \
                already fetched are not generated.
                """)
            }
        } else {
            packageScratch = nil
            do {
                try await Commands.swiftpm.resolvePackage(in: output)
            } catch {
                notes.append("""
                swift package resolve failed (\(error)): the packages it had not \
                already fetched are not generated.
                """)
            }
        }

        /// Resolution unpacked every binary artifact into the scratch it ran in,
        /// so that is the directory the generated rules read them from.
        let scratch = packageScratch ?? (output + ".build")
        var pending = try roots(scratch: scratch, locals: locals)
        if packageScratch != nil {
            let directories = Set(pending.map(\.directory))
            pending += try roots(scratch: output + ".build", locals: [])
                .filter { !directories.contains($0.directory) }
        }

        var manifests: [(root: Root, manifest: Manifest)] = []
        var directoryByIdentity: [String: String] = [:]
        var seen: Set<String> = []

        while !pending.isEmpty {
            let root = pending.removeFirst()
            guard seen.insert(root.path.string).inserted else { continue }
            guard let manifest = try await manifest(at: root.path) else { continue }
            manifests.append((root, manifest))

            for identity in [manifest.name] + root.identities {
                directoryByIdentity[identity.lowercased()] = root.directory
            }

            for dependency in manifest.dependencies {
                guard let path = dependency.path else { continue }
                let local = Path(path).absolute().normalize()
                guard local.isDirectory else { continue }
                pending.append(.init(directory: local.lastComponent, path: local, isLocal: true))
            }
        }
        manifests.sort { $0.root.directory < $1.root.directory }

        /// Which traits are on is a property of the graph, not of one manifest,
        /// so it is answered once every manifest is read. It is what the flag
        /// of each trait defaults to, not something resolved away here.
        let traits = enabledTraits(
            of: manifests.map { (identity: $0.root.directory.lowercased(), manifest: $0.manifest) },
            directoryByIdentity: directoryByIdentity)
        let packages = manifests.map { entry in
            Package(
                directory: entry.root.directory,
                root: entry.root.path,
                manifest: entry.manifest,
                isLocal: entry.root.isLocal,
                /// Both sides are made absolute: the output can be a relative path,
                /// and the package handed in is named however the caller named it.
                isRoot: input.map { $0.absolute().normalize() == entry.root.path.absolute().normalize() } ?? false)
        }

        return .init(
            packages: packages,
            artifacts: scratch + "artifacts",
            directoryByIdentity: directoryByIdentity,
            traits: traits,
            notes: notes)
    }

    // MARK: Internal

    package struct Root {
        package let directory: String
        package let path: Path
        package let isLocal: Bool
        /// What a dependency can call this package, beside its manifest's own
        /// name: the directory it is filed under, and — for one downloaded from
        /// a registry — the name inside its scope.
        package let identities: [String]

        package init(directory: String, path: Path, isLocal: Bool, identities: [String]? = nil) {
            self.directory = directory
            self.path = path
            self.isLocal = isLocal
            self.identities = identities ?? [directory, path.lastComponent]
        }
    }

    /// Where the packages of a resolved workspace are.
    ///
    /// A package from source control is a checkout, a local one is read in
    /// place, and one from a registry is an archive SwiftPM unpacked under
    /// `registry/downloads/<scope>/<name>/<version>` — the version is the
    /// directory, so what names the package is the two above it.
    package static func roots(scratch: Path, locals: [Path]) throws -> [Root] {
        var roots: [Root] = []

        let checkouts = scratch + "checkouts"
        if checkouts.exists {
            for child in try checkouts.children() where child.isDirectory {
                roots.append(.init(directory: child.lastComponent, path: child, isLocal: false))
            }
        }

        let downloads = scratch + "registry/downloads"
        if downloads.exists {
            for scope in try downloads.children() where scope.isDirectory {
                for package in try scope.children() where package.isDirectory {
                    /// One version is resolved, and a stale one is left behind:
                    /// the one with a manifest is the one that was unpacked.
                    let versions = try package.children()
                        .filter { ($0 + "Package.swift").exists }
                        .sorted { $0.lastComponent < $1.lastComponent }
                    guard let version = versions.last else { continue }

                    let identity = "\(scope.lastComponent).\(package.lastComponent)"
                    roots.append(.init(
                        directory: identity,
                        path: version,
                        isLocal: false,
                        identities: [identity, package.lastComponent]))
                }
            }
        }

        for path in locals {
            let root = path.absolute().normalize()
            guard root.exists else { continue }
            roots.append(.init(directory: root.lastComponent, path: root, isLocal: true))
        }

        return roots.sorted { $0.directory < $1.directory }
    }

    // MARK: Private


    private static func manifest(at root: Path) async throws -> Manifest? {
        let data: Data
        do {
            data = try await Commands.swiftpm.packageManifest(at: root)
        } catch is Commands.Failure {
            Log.codeGenerate.warning("""
            No manifest for \(root.lastComponent, privacy: .public): dump-package failed
            """)
            return nil
        }

        do {
            return try NewJSONDecoder().decode(Manifest.self, from: data.bytes)
        } catch {
            Log.codeGenerate.warning("""
            Cannot read the manifest of \(root.lastComponent, privacy: .public): \
            \(String(describing: error), privacy: .public)
            """)
            return nil
        }
    }
}
