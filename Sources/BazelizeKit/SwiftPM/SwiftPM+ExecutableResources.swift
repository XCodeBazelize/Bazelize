import BazelRules
import PathKit
import Starlark

extension SwiftPM.Generator {
    /// The attributes shared by the Apple resource rule and the standalone
    /// executable's materialized bundle.
    struct ResourceRule {
        let name: String
        let bundle: String
        let plist: String
        let resources: Starlark.Value?
    }

    /// What a target carries as `data`, and the materialized copy a program's
    /// runfiles hold when a program links the target.
    struct Emitted {
        let label: String
        let runfiles: String?
    }

    /// Everything needed to write the language accessor after the resource rule.
    struct ResourceResult {
        let target: String
        let package: String
        let bundle: String
        let label: String
        /// The materialized bundle a program carries, when this target is one a
        /// program links.
        let runfilesLabel: String?
        let root: Path
        let kind: TargetKind
        /// The target holds C-family code beside its Swift, so each half needs
        /// its own accessor.
        let mixed: Bool
        let embeddedSource: String?
    }

    /// Emits the rule a target's resources become.
    ///
    /// An Apple bundler collects `apple_resource_bundle` through providers and
    /// embeds it. A plain executable has no bundler, so its own resources — and
    /// those of every library it links — are built into a directory that can
    /// travel in runfiles instead.
    func emit(
        _ rule: ResourceRule,
        kind: TargetKind,
        macOSMinimum: String?,
        runfiles: Bool,
        builder: CodeBuilder)
        -> Emitted
    {
        guard case .executable = kind else {
            builder.call(
                Rules.Apple.Resources.Rule.apple_resource_bundle(
                    name: rule.name,
                    bundle_name: rule.bundle,
                    infoplists: .build { [Starlark.Label.named(rule.plist)] },
                    resources: rule.resources,
                    tags: Self.manual))

            guard let macOSMinimum else { return Emitted(label: ":\(rule.name)", runfiles: nil) }

            /// SwiftPM and Xcode build a macOS resource bundle as
            /// `Name.bundle/Contents/{Info.plist,Resources}`, which only
            /// `macos_bundle` produces; `apple_resource_bundle` is flat on every
            /// platform. The wrapped copy is built only in a macOS configuration,
            /// and every other platform keeps the flat bundle.
            let name = "\(rule.name)Runfiles"
            materialize(
                ResourceRule(
                    name: name,
                    bundle: rule.bundle,
                    plist: rule.plist,
                    resources: rule.resources),
                macOSMinimum: macOSMinimum,
                builder: builder)

            let wrapped = "\(rule.name)MacOS"
            builder.call(
                Rules.Apple.Resources.Rule.apple_resource_group(
                    name: wrapped,
                    structured_resources: .build { [Starlark.Label.named(":\(name)")] }))

            let selected = "\(rule.name)ByPlatform"
            builder.call(
                Rules.Builtin.Rule.alias(
                    name: selected,
                    selecting: [
                        "@platforms//os:macos": .named(":\(wrapped)"),
                    ],
                    fallback: .named(":\(rule.name)"),
                    tags: Self.manual))

            /// A library a program links also needs the materialized copy in its
            /// runfiles. Keep that view out of Apple resource collection while
            /// the structured group above keeps the directory as a resource.
            guard runfiles else { return Emitted(label: ":\(selected)", runfiles: nil) }
            let runfilesName = "\(name)Only"
            builder.call(
                Rules.Workspace.Rule.swiftpm_resource_runfiles(
                    name: runfilesName,
                    bundle: .named(":\(name)"),
                    tags: Self.manual))
            return Emitted(label: ":\(selected)", runfiles: ":\(runfilesName)")
        }

        guard let macOSMinimum else { return Emitted(label: ":\(rule.name)", runfiles: nil) }
        materialize(rule, macOSMinimum: macOSMinimum, builder: builder)
        return Emitted(label: ":\(rule.name)", runfiles: nil)
    }

    /// `apple_resource_bundle` only propagates resources to another Apple
    /// bundler and has no output of its own. A standalone program has no such
    /// parent, so build an archive and expose its extracted directory.
    private func materialize(
        _ rule: ResourceRule,
        macOSMinimum: String,
        builder: CodeBuilder)
    {
        let archive = "\(rule.name)Archive"
        builder.call(
            Rules.Apple.MacOS.Rule.macos_bundle(
                name: archive,
                bundle_extension: "bundle",
                bundle_id: "org.swift.\(rule.bundle)",
                bundle_name: rule.bundle,
                infoplists: .build { [Starlark.Label.named(rule.plist)] },
                minimum_os_version: macOSMinimum,
                resources: rule.resources,
                tags: Self.manual))

        builder.call(
            Rules.Workspace.Rule.swiftpm_resource_bundle(
                name: rule.name,
                archive: Starlark.Label.named(":\(archive)"),
                bundle_name: rule.bundle,
                tags: Self.manual))
    }

    /// `Bundle.module`, the name a package's Swift code uses.
    ///
    /// An Apple bundle embeds the resource bundle beside its own resources. A
    /// standalone Bazel executable instead carries it in its runfiles tree, whose
    /// package-relative path is supplied for that target only.
    static func swiftAccessor(bundle: String, runfilesPath: String? = nil) -> String {
        let runfilesCandidates = runfilesPath.map {
            """

                    let environment = ProcessInfo.processInfo.environment
                    let workspace = environment["TEST_WORKSPACE"] ?? "_main"
                    let roots = [
                        environment["RUNFILES_DIR"],
                        environment["TEST_SRCDIR"],
                        Bundle.main.executableURL.map { $0.path + ".runfiles" },
                    ].compactMap { $0 }
                    candidates += roots.map {
                        URL(fileURLWithPath: $0)
                            .appendingPathComponent(workspace)
                            .appendingPathComponent("\($0)")
                    }
            """
        } ?? ""

        return """
        import Foundation

        private final class BundleFinder {}

        extension Foundation.Bundle {
            static let module: Bundle = {
                var candidates = [
                    Bundle.main.resourceURL,
                    Bundle(for: BundleFinder.self).resourceURL,
                    Bundle.main.bundleURL,
                ].compactMap { $0 }.map { $0.appendingPathComponent("\(bundle).bundle") }
        \(runfilesCandidates)

                for url in candidates {
                    if let bundle = Bundle(url: url) {
                        return bundle
                    }
                }

                fatalError("unable to find bundle named \(bundle)")
            }()
        }

        """
    }
}
