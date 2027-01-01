import Foundation
import PathKit
import Testing
@testable import BazelizeKit
@testable import Xcode

/// What a run writes, kept verbatim.
///
/// The other tests say what a generated file has to contain; these say what it
/// is. A rule that changes shape — an attribute that appears, a `select` that
/// collapses, a label that moves — shows up here as a diff in review rather
/// than as nothing at all, which is the only way a change to the output is
/// looked at before it ships.
///
/// Recording is deliberate: run the suite with `BAZELIZE_RECORD_SNAPSHOTS=1`,
/// read the diff, commit it with the change that caused it.
struct GeneratedWorkspaceSnapshotTests {
    @Test
    func xcodeProjectWorkspace() async throws {
        try await verify(
            input: "fixture/iOS/Example.xcodeproj",
            snapshot: "iOS",
            files: [
                "config.bazelrc",
                "Prebuilt/BUILD",
                "Targets/Example/BUILD",
                "Targets/CatalystApp/BUILD",
                "Targets/LinkMapApp/BUILD",
                "tools/maccatalyst_application.bzl",
                "Targets/MacBundle/BUILD",
                "Targets/MacDylib/BUILD",
                "Targets/MacDylibApp/BUILD",
                "Targets/MacDylibBridge/BUILD",
                "Targets/MacDylibLinkedOnly/BUILD",
                "Targets/MetalApp/BUILD",
                "Targets/MetalConsumer/BUILD",
                "Targets/MetalOrderOnly/BUILD",
                "Targets/MetalSettings/BUILD",
                "Targets/MetalShaders/BUILD",
                "Targets/Framework1/BUILD",
                "Targets/StaticFramework1/BUILD",
                "Packages/Local1/BUILD",
            ])
    }

    @Test
    func swiftPackageResources() async throws {
        try await verify(
            input: "spm/TargetResource",
            snapshot: "TargetResource",
            files: [
                "Packages/TargetResource/BUILD",
            ])
    }

    @Test
    func swiftPackagePlatformConditions() async throws {
        try await verify(
            input: "spm/Platform",
            snapshot: "Platform",
            files: [
                "Packages/BUILD",
                "Packages/Platform/BUILD",
                "tools/apple_simulator_test.bzl",
            ])
    }

    /// A plugin's rules name the toolchain by the placeholders Bazel resolves,
    /// so what a run writes here is the same file on every machine and under
    /// every Xcode — which is what makes recording it possible at all.
    @Test
    func swiftPackageBuildToolPlugin() async throws {
        try await verify(
            input: "spm/BuildToolPlugin",
            snapshot: "BuildToolPlugin",
            files: [
                "Packages/BUILD",
            ])
    }

    /// A prebuild command: the plugin runs before the build and names a
    /// directory rather than files, so the target's rule globs what landed.
    @Test
    func swiftPackagePrebuildPlugin() async throws {
        try await verify(
            input: "spm/PrebuildPlugin",
            snapshot: "PrebuildPlugin",
            files: [
                "Packages/BUILD",
                "Packages/PrebuildPlugin/BUILD",
            ])
    }

    /// A command plugin, which is a program to run rather than a step of a
    /// build: the wrapper that runs it, and the name it got because the
    /// package already ships an executable spelled the way its verb is.
    @Test
    func swiftPackageCommandPlugin() async throws {
        try await verify(
            input: "spm/CommandPlugin",
            snapshot: "CommandPlugin",
            files: [
                "Packages/BUILD",
                "Packages/CommandPlugin/BUILD",
            ])
    }

    /// A dynamic library product: the dylib a `cc_binary` links, the import of
    /// it, and the facade a consumer names — which carries the targets' modules
    /// and only the dylib — plus the test bundle that has to carry the dylib.
    @Test
    func swiftPackageDynamicLibrary() async throws {
        try await verify(
            input: "spm/DynamicLibrary",
            snapshot: "DynamicLibrary",
            files: [
                "tools/dynamic_library.bzl",
                "Packages/Dynamic/BUILD",
                "Packages/DynamicLibrary/BUILD",
            ])
    }

    @Test
    func configuredBuildifierReleaseIsWrittenToLintCommand() async throws {
        let scratch = Path(NSTemporaryDirectory()) + UUID().uuidString
        defer { try? scratch.delete() }
        try scratch.mkpath()
        let configPath = scratch + "custom.yaml"
        try configPath.write("""
        schema: 1
        buildifier:
          version: "8.2.1"
        """)
        let input = root + "fixture/iOS/Example.xcodeproj"
        let configuration = try BazelizeConfiguration.load(
            explicitPath: configPath,
            inputPath: input)
        let output = scratch + "output"

        let kit = try await Kit(
            input,
            nil,
            outputPath: output,
            configuration: configuration)
        try await kit.run()

        let script = try String(
            contentsOfFile: (output + "lint.sh").string,
            encoding: .utf8)
        #expect(script.contains(#"version="8.2.1""#))
        /// The host a workspace is linted on is whatever runs it, so every host
        /// the catalog pins is an arm of the same script.
        #expect(script.contains("""
            darwin/arm64)
                asset="buildifier-darwin-arm64"
                sha256="cfab310ae22379e69a3b1810b433c4cd2fc2c8f4a324586dfe4cc199943b8d5a"
                ;;
        """))
        #expect(script.contains("""
            linux/x86_64)
                asset="buildifier-linux-amd64"
                sha256="6ceb7b0ab7cf66fceccc56a027d21d9cc557a7f34af37d2101edb56b92fcfa1a"
                ;;
        """))
    }

    // MARK: Private

    private var root: Path {
        Path(#filePath).parent().parent().parent()
    }

    /// Generates the input into a directory of its own and compares what landed
    /// with what was recorded.
    private func verify(input: String, snapshot name: String, files: [String]) async throws {
        let output = Path(NSTemporaryDirectory()) + UUID().uuidString
        defer { try? output.delete() }

        let kit = try await Kit(root + input, nil, outputPath: output)
        kit.runsBuildToolPlugins = false
        try await kit.run()

        let recorded = root + "Tests/Snapshots" + name
        for file in files {
            let generated = try String(contentsOfFile: (output + file).string, encoding: .utf8)
            let path = recorded + file

            guard ProcessInfo.processInfo.environment["BAZELIZE_RECORD_SNAPSHOTS"] == nil else {
                try path.parent().mkpath()
                try path.write(generated)
                continue
            }

            guard path.exists else {
                Issue.record("""
                \(name)/\(file) has no snapshot. \
                Record it with BAZELIZE_RECORD_SNAPSHOTS=1 swift test.
                """)
                continue
            }

            let expected = try String(contentsOfFile: path.string, encoding: .utf8)
            guard generated != expected else { continue }

            Issue.record("""
            \(name)/\(file) is not what was recorded:
            \(Self.diff(expected: expected, generated: generated))
            Record the new output with BAZELIZE_RECORD_SNAPSHOTS=1 swift test.
            """)
        }
    }

    /// The lines that differ, with the line numbers to find them by: a whole
    /// generated file in a failure message is unreadable, and the first
    /// difference is usually the only one that matters.
    private static func diff(expected: String, generated: String) -> String {
        let left = expected.components(separatedBy: "\n")
        let right = generated.components(separatedBy: "\n")

        var lines: [String] = []
        for index in 0 ..< max(left.count, right.count) {
            let before = index < left.count ? left[index] : nil
            let after = index < right.count ? right[index] : nil
            guard before != after else { continue }

            if let before { lines.append("\(index + 1)- \(before)") }
            if let after { lines.append("\(index + 1)+ \(after)") }
            guard lines.count < 40 else {
                lines.append("…")
                break
            }
        }
        return lines.joined(separator: "\n")
    }
}
