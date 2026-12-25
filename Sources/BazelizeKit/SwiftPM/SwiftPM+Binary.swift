//
//  SwiftPM+Binary.swift
//
//
//  Rules for a package target that ships a built binary.
//

import BazelRules
import Foundation
import NewCodable
@preconcurrency import PathKit
import Starlark
import Util

extension SwiftPM {
    /// What a binary target ships.
    struct BinaryArtifact {
        enum Kind {
            /// A framework to link against.
            case xcframework
            /// A program to run, one build per platform.
            case artifactBundle

            init?(extension: String?) {
                switch `extension` {
                case "xcframework":
                    self = .xcframework
                case "artifactbundle":
                    self = .artifactBundle
                default:
                    return nil
                }
            }
        }

        let path: Path
        let kind: Kind
    }

    /// `info.json`: what an artifact bundle says it holds.
    @CommonDecodable
    struct ArtifactBundleInfo {
        @CommonDecodable
        struct Artifact {
            @CommonDecodable
            struct Variant {
                /// Where the program is, inside the bundle.
                let path: String
                /// The triples it was built for; absent means anywhere.
                let supportedTriples: [String]?
            }

            /// `executable`, the only kind a bundle can hold today.
            let type: String
            let variants: [Variant]
        }

        let artifacts: [String: Artifact]
    }
}

extension SwiftPM.Generator {
    /// A binary target is what SwiftPM already fetched: an `.xcframework`,
    /// imported the way a project-owned one is, or an `.artifactbundle`, whose
    /// executable is run rather than linked.
    ///
    /// Whether an XCFramework links statically or dynamically is not in the
    /// manifest, so the binary itself is read: an archive is static, a Mach-O
    /// dylib is not.
    func buildBinary(
        _ target: SwiftPM.PackageTarget,
        in package: SwiftPM.Package,
        root: Path,
        builder: CodeBuilder) throws
        -> Bool
    {
        guard let artifact = artifact(of: target, in: package) else {
            Log.codeGenerate.warning("""
            Skip \(package.directory, privacy: .public)/\(target.name, privacy: .public): \
            no artifact for the binary target
            """)
            return false
        }

        /// The link keeps the artifact's name: the import rule reads the bundle
        /// name out of the path, and an artifact bundle names its executable
        /// relative to its own root.
        let directory = root + Self.artifactsRoot + target.name
        let link = directory + artifact.path.lastComponent
        try directory.mkpath()
        try link.removeIfPresent()
        try link.symlink(artifact.path)

        let contents = "\(Self.artifactsRoot)/\(target.name)/**"
        let rule = ruleName(of: target.name, in: package)

        switch artifact.kind {
        case .artifactBundle:
            guard let executable = Self.executable(inArtifactBundle: artifact.path) else {
                Log.codeGenerate.warning("""
                Skip \(package.directory, privacy: .public)/\(target.name, privacy: .public): \
                the artifact bundle has no executable this machine can run
                """)
                return false
            }

            builder.call(
                Rules.Native.Rule.native_binary(
                    name: rule,
                    src: "\(Self.artifactsRoot)/\(target.name)/\(artifact.path.lastComponent)/\(executable)",
                    out: rule,
                    data: Starlark.glob([contents]),
                    tags: Self.manual,
                    visibility: .public))

        case .xcframework:
            if try BinaryLinkage.isStatic(xcframework: artifact.path) {
                builder.call(
                    Rules.Apple.General.Rule.apple_static_xcframework_import(
                        name: rule,
                        xcframework_imports: Starlark.glob([contents]),
                        tags: Self.manual,
                        visibility: .public))
            } else {
                builder.call(
                    Rules.Apple.General.Rule.apple_dynamic_xcframework_import(
                        name: rule,
                        xcframework_imports: Starlark.glob([contents]),
                        tags: Self.manual,
                        visibility: .public))
            }
        }

        return true
    }

    static let artifactsRoot = "Artifacts"

    /// What a binary target ships, and where it ended up: a remote artifact was
    /// downloaded and unpacked into the workspace's artifact directory, a local
    /// one is a path in the package.
    func artifact(of target: SwiftPM.PackageTarget, in package: SwiftPM.Package) -> SwiftPM.BinaryArtifact? {
        var roots: [Path] = [workspace.artifacts + package.identity + target.name]

        if let path = target.path {
            roots.append(package.root + path)
        }

        for root in roots {
            if let kind = SwiftPM.BinaryArtifact.Kind(extension: root.extension), root.exists {
                return .init(path: root, kind: kind)
            }
            guard root.isDirectory else { continue }

            let children = (try? root.children()) ?? []
            for child in children.sorted(by: { $0.lastComponent < $1.lastComponent }) {
                guard let kind = SwiftPM.BinaryArtifact.Kind(extension: child.extension) else { continue }
                return .init(path: child, kind: kind)
            }
        }

        return nil
    }

    /// The executable of an artifact bundle, as a path inside the bundle.
    ///
    /// A bundle ships one variant per platform and names the triples each was
    /// built for, so the one this machine can run is the one whose triples name
    /// its architecture; a bundle that names none is taken at its word.
    static func executable(inArtifactBundle bundle: Path) -> String? {
        guard
            let data = try? Data(contentsOf: (bundle + "info.json").url),
            let info = try? NewJSONDecoder().decode(SwiftPM.ArtifactBundleInfo.self, from: data.bytes)
        else {
            return nil
        }

        var variants: [SwiftPM.ArtifactBundleInfo.Artifact.Variant] = []
        for name in info.artifacts.keys.sorted() {
            guard let artifact = info.artifacts[name], artifact.type == "executable" else { continue }
            variants += artifact.variants
        }

        let host = Self.hostTriple
        return variants.first { variant in
            guard let triples = variant.supportedTriples else { return true }
            return triples.contains { $0.hasPrefix(host) }
        }?.path
    }

    /// `<arch>-apple-macos`, which is how an artifact bundle spells the machine
    /// this runs on — `macosx` and a version both start with it.
    private static var hostTriple: String {
        #if arch(arm64)
        "arm64-apple-macos"
        #else
        "x86_64-apple-macos"
        #endif
    }
}

