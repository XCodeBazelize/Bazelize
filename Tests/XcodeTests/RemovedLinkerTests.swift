import Foundation
import PathKit
import Testing
@testable import BazelizeKit

/// `-ld_classic` and `-ld64` select ld64, which Xcode 27 removed (#287).
struct RemovedLinkerTests {
    @Test(arguments: [
        ("-Wl,-ld_classic", "-Wl,-ld_classic"),
        ("-Xlinker -ld_classic", "-Xlinker -ld_classic"),
        ("-ld_classic", "-ld_classic"),
        ("-Wl,-dead_strip,-ld64", "-Wl,-dead_strip,-ld64"),
        ("-Wl,-dead_strip", nil),
    ] as [(String, String?)])
    func projectLinkerFlagIsNamedAndKept(otherLinkerFlags: String, reported: String?) async throws {
        let fixture = ProjectFixture()
        defer { try? fixture.root.delete() }
        try fixture.write(otherLinkerFlags: otherLinkerFlags)
        let kit = try await Kit(fixture.project, "Debug", outputPath: fixture.output)
        kit.runsBuildToolPlugins = false
        try await kit.run()

        if let reported {
            #expect(kit.projectTips == [
                RemovedLinker.note("Probe", flag: reported, setting: "OTHER_LDFLAGS (Debug, Release)"),
            ])
            #expect(kit.projectTips[0].contains("Xcode 27"))
        } else {
            #expect(kit.projectTips.isEmpty)
        }
        let build: String = try fixture.build.read()
        for word in otherLinkerFlags.split(separator: " ") {
            #expect(build.contains("\"\(word)\""))
        }
    }

    @Test
    func packageUnsafeLinkerFlagIsNamedAndKept() async throws {
        let fixture = PackageFixture()
        defer { try? fixture.root.delete() }
        try fixture.write()
        let kit = try await Kit(fixture.package, nil, outputPath: fixture.output)
        kit.runsBuildToolPlugins = false
        try await kit.run()

        let notes = kit.packageTips.filter { $0.contains("ld64") }
        #expect(notes.count == 1)
        #expect(notes.first?.contains("/Probe sets -Xlinker -ld_classic in linkerSettings unsafeFlags") == true)
        #expect(notes.first?.contains("Xcode 27") == true)
        let build: String = try fixture.build.read()
        #expect(build.contains(#""-Xlinker""#) && build.contains(#""-ld_classic""#))
    }

    private struct ProjectFixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString

        var project: Path { root + "Probe.xcodeproj" }
        var projectFile: Path { project + "project.xcproj" }
        var source: Path { root + "Sources/main.swift" }
        var output: Path { root + "App" }
        var build: Path { output + "Targets/Probe/BUILD" }

        func write(otherLinkerFlags: String) throws {
            try project.mkpath()
            try source.parent().mkpath()
            try source.write("print(42)")
            let json: [String: Any] = [
                "default-configuration": "Debug", "configurations": ["Debug", "Release"],
                "localizations": ["development": "en", "supported": ["en"]],
                "packages": [],
                "files": [
                    ["kind": "folder", "path": "Sources", "target-membership": ["Probe"]],
                    ["kind": "group", "name": "Products", "children": [
                        ["path": "<PRODUCTS>/Probe.app", "type": "wrapper.application", "id": "000000000000000000000120"],
                    ]],
                ],
                "targets": [[
                    "name": "Probe",
                    "id": "000000000000000100000000",
                    "product": "Products/Probe.app",
                    "product-type": "application",
                    "build-phases": ["compile-sources"],
                    "build-settings": ["OTHER_LDFLAGS": otherLinkerFlags],
                ]],
                "build-settings": ["SDKROOT": "macosx", "MACOSX_DEPLOYMENT_TARGET": "13.0"],
            ]
            try projectFile.write(JSONSerialization.data(withJSONObject: json))
        }
    }

    private struct PackageFixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString

        var package: Path { root + "Probe" }
        var manifest: Path { package + "Package.swift" }
        var source: Path { package + "Sources/Probe/Probe.swift" }
        var output: Path { root + "App" }
        var build: Path { output + "Packages/Probe/BUILD" }

        func write() throws {
            try source.parent().mkpath()
            try source.write("public let value = 1\n")
            try manifest.write("""
            // swift-tools-version: 6.0
            import PackageDescription

            let package = Package(
                name: "Probe",
                products: [.library(name: "Probe", targets: ["Probe"])],
                targets: [
                    .target(name: "Probe", linkerSettings: [.unsafeFlags(["-Xlinker", "-ld_classic"])]),
                ])

            """)
        }
    }
}
