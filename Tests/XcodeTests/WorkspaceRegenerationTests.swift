import BazelizeKit
import Foundation
import PathKit
import Testing

/// What a second run replaces and what it keeps.
///
/// The workspace root carries project configuration and resolved state, while
/// `Packages/` is wholly generated. Rebuilding that subtree removes rules for
/// dependencies and targets that left the graph; otherwise a stale `BUILD`
/// remains part of `//...`.
struct WorkspaceRegenerationTests {
    @Test
    func aDependencyThatLeavesTheGraphTakesItsRulesWithIt() async throws {
        let workspace = Path(NSTemporaryDirectory()) + UUID().uuidString
        defer { try? workspace.delete() }
        let package = workspace + "Root"
        let output = workspace + "App"

        try write(library: "A", in: package)
        try write(library: "B", in: package)
        try (package + "Sources/Root").mkpath()
        try (package + "Sources/Root/Root.swift").write("public let root = 1" + "\n")
        try write(manifest: ["A", "B"], in: package)

        try await Kit(package, nil, outputPath: output).run()
        #expect((output + "Packages/A/BUILD").exists)
        #expect((output + "Packages/B/BUILD").exists)
        try (output + "Packages/A/Generated/Stale").mkpath()
        try (output + "Packages/A/Generated/Stale/output.swift").write("stale" + "\n")

        try write(manifest: ["A"], in: package)
        try await Kit(package, nil, outputPath: output).run()

        #expect((output + "Packages/A/BUILD").exists)
        #expect(!(output + "Packages/B").exists)
        #expect(!(output + "Packages/A/Generated/Stale").exists)
        /// The package handed in keeps its own rules, and the root `BUILD` of
        /// `Packages/` — the flags and conditions every package selects on — is
        /// not a package directory and stays.
        #expect((output + "Packages/Root/BUILD").exists)
        #expect((output + "Packages/BUILD").exists)
    }

    @Test
    func projectBazelrcSurvivesAndGeneratedImportsRemainSingular() async throws {
        let workspace = Path(NSTemporaryDirectory()) + UUID().uuidString
        defer { try? workspace.delete() }
        let package = workspace + "Root"
        let output = workspace + "App"

        try (package + "Sources/Root").mkpath()
        try (package + "Sources/Root/Root.swift").write("public let root = 1" + "\n")
        try write(manifest: [], in: package)
        try output.mkpath()
        try (output + ".bazelrc").write(
            """
            build --color=no
            import %workspace%/cache.bazelrc
            import %workspace%/cache.bazelrc

            """)
        try (output + "user.bazelrc").write("build --remote_cache=https://user.example.test" + "\n")
        let cached = try BazelizeConfiguration.default.overridingCache(
            disk: "cache with spaces", repository: nil, remote: nil, uploadLocalResults: false)

        try await Kit(package, nil, outputPath: output, configuration: cached).run()
        #expect(try (output + "cache.bazelrc").read() == """
        common --disk_cache="\((Path.current + "cache with spaces").absolute().string)"
        common --remote_upload_local_results=false

        """)
        try await Kit(package, nil, outputPath: output).run()
        #expect(try (output + "cache.bazelrc").read() == "")
        #expect(try (output + "user.bazelrc").read() == "build --remote_cache=https://user.example.test" + "\n")

        let contents: String = try (output + ".bazelrc").read()
        #expect(contents.contains("build --color=no"))
        for line in [
            "import %workspace%/config.bazelrc",
            "import %workspace%/traits.bazelrc",
            "import %workspace%/languages.bazelrc",
            "import %workspace%/cache.bazelrc",
            "try-import %workspace%/user.bazelrc",
        ] {
            #expect(contents.components(separatedBy: line).count == 2)
        }
    }

    @Test(arguments: [
        (nil, ".build" + "\n"),
        ("", ".build" + "\n"),
        (
            """
            node_modules
            Carthage
            """ + "\n",
            """
            node_modules
            Carthage
            .build
            """ + "\n"),
        ("node_modules", """
        node_modules
        .build
        """ + "\n"),
        ("node_modules" + "\r\n", "node_modules" + "\r\n" + ".build" + "\n"),
        (
            """
            # mine
            .build
            node_modules
            .build
            Carthage
            """ + "\n",
            """
            # mine
            .build
            node_modules
            Carthage
            """ + "\n"),
        (
            ["# mine", ".build", "Carthage", ".build"].joined(separator: "\r\n") + "\r\n",
            ["# mine", ".build", "Carthage"].joined(separator: "\r\n") + "\r\n"),
    ] as [(String?, String)])
    func projectBazelignoreSurvivesRepeatedGeneration(existing: String?, expected: String) async throws {
        let fixture = IgnoreFixture()
        defer { try? fixture.root.delete() }
        try fixture.source.parent().mkpath()
        try fixture.source.write("public let root = 1" + "\n")
        try write(manifest: [], in: fixture.package)
        try fixture.output.mkpath()
        if let existing { try fixture.ignore.write(existing) }

        for _ in 0..<2 {
            try await Kit(fixture.package, nil, outputPath: fixture.output).run()
            #expect(try fixture.ignore.read(.utf8) == expected)
        }
    }

    @Test
    func unreadableBazelignoreFailsWithoutReplacingProjectContent() async throws {
        let fixture = IgnoreFixture()
        defer { try? fixture.root.delete() }
        try fixture.source.parent().mkpath()
        try fixture.source.write("public let root = 1" + "\n")
        try write(manifest: [], in: fixture.package)
        try fixture.output.mkpath()
        let bytes = Data([0xFF])
        try bytes.write(to: URL(filePath: fixture.ignore.string))

        await #expect(throws: (any Error).self) {
            try await Kit(fixture.package, nil, outputPath: fixture.output).run()
        }
        #expect(try Data(contentsOf: URL(filePath: fixture.ignore.string)) == bytes)
    }

    private struct IgnoreFixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        var package: Path { root + "Root" }
        var output: Path { root + "App" }
        var source: Path { package + "Sources/Root/Root.swift" }
        var ignore: Path { output + ".bazelignore" }
    }

    private func write(library name: String, in package: Path) throws {
        let root = package + name
        try (root + "Sources/\(name)").mkpath()
        try (root + "Sources/\(name)/\(name).swift").write("public let value = 1" + "\n")
        try (root + "Package.swift").write("""
        // swift-tools-version: 6.0
        import PackageDescription

        let package = Package(
            name: "\(name)",
            products: [.library(name: "\(name)", targets: ["\(name)"])],
            targets: [.target(name: "\(name)")])

        """)
    }

    private func write(manifest dependencies: [String], in package: Path) throws {
        let paths = dependencies.map { #".package(path: "\#($0)")"# }.joined(separator: ", ")
        let products = dependencies
            .map { #".product(name: "\#($0)", package: "\#($0)")"# }
            .joined(separator: ", ")

        try (package + "Package.swift").write("""
        // swift-tools-version: 6.0
        import PackageDescription

        let package = Package(
            name: "Root",
            products: [.library(name: "Root", targets: ["Root"])],
            dependencies: [\(paths)],
            targets: [.target(name: "Root", dependencies: [\(products)])])

        """)
    }
}
