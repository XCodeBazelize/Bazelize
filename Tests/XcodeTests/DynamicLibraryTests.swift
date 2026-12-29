import Foundation
import PathKit
import Testing
@testable import BazelizeKit

/// `com.apple.product-type.library.dynamic`, which rules_apple builds for macOS only.
struct DynamicLibraryTests {
    @Test
    func macOSDynamicLibraryBecomesADylib() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(sdk: "macosx")

        let kit = try await Kit(fixture.project, "Debug", outputPath: fixture.output)
        kit.runsBuildToolPlugins = false
        try await kit.run()

        let build: String = try fixture.build.read(.utf8)
        #expect(build.contains("macos_dylib("))
        #expect(build.contains(#"":Probe_library","#))
    }

    /// Xcode's install name rules: an explicit name wins and expands its
    /// references; otherwise the base, then `INSTALL_PATH`, then
    /// `/usr/local/lib`, followed by the file name.
    @Test(arguments: [
        ([:], "/usr/local/lib/libProbe.dylib"),
        (["DYLIB_INSTALL_NAME_BASE": "@rpath"], "@rpath/libProbe.dylib"),
        (["DYLIB_INSTALL_NAME_BASE": "/opt/probe/"], "/opt/probe/libProbe.dylib"),
        (["INSTALL_PATH": "/opt/lib"], "/opt/lib/libProbe.dylib"),
        (["LD_DYLIB_INSTALL_NAME": "@loader_path/../lib/$(EXECUTABLE_PATH)"], "@loader_path/../lib/libProbe.dylib"),
        (
            ["DYLIB_INSTALL_NAME_BASE": "@executable_path", "LD_DYLIB_INSTALL_NAME": "$(DYLIB_INSTALL_NAME_BASE)/Custom.dylib"],
            "@executable_path/Custom.dylib"),
    ] as [([String: String], String)])
    func installNameFollowsTheProjectSettings(settings: [String: String], installName: String) async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(sdk: "macosx", settings: settings)

        let kit = try await Kit(fixture.project, "Debug", outputPath: fixture.output)
        kit.runsBuildToolPlugins = false
        try await kit.run()

        let build: String = try fixture.build.read(.utf8)
        #expect(build.contains("""
                "-install_name",
                "\(installName)",
        """))
    }

    @Test
    func dynamicLibraryForAnotherPlatformNamesTheReason() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(sdk: "iphoneos")

        let kit = try await Kit(fixture.project, "Debug", outputPath: fixture.output)
        kit.runsBuildToolPlugins = false
        let error = await #expect(throws: UnsupportedTarget.self) { try await kit.run() }
        #expect(error?.description == """
        Probe: a dynamic library for iphoneos cannot be built: \
        rules_apple has a dynamic library rule for macOS only (macos_dylib).
        """)
    }

    private struct Fixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        var project: Path { root + "Probe.xcodeproj" }
        var projectFile: Path { project + "project.xcproj" }
        var source: Path { root + "Probe.swift" }
        var output: Path { root + "App" }
        var build: Path { output + "Targets/Probe/BUILD" }

        func prepare(sdk: String, settings: [String: String] = [:]) throws {
            try project.mkpath()
            try source.write("public let answer = 42\n")
            let json: [String: Any] = [
                "default-configuration": "Debug", "configurations": ["Debug"],
                "localizations": ["development": "en", "supported": ["en"]],
                "files": [
                    ["path": "Probe.swift", "target-membership": ["Probe/compile-sources"]],
                    ["kind": "group", "name": "Products", "children": [[
                        "path": "<PRODUCTS>/libProbe.dylib",
                        "type": "compiled.mach-o.dylib",
                        "id": String(format: "%024X", 200),
                    ]]],
                ],
                "targets": [[
                    "name": "Probe",
                    "id": String(format: "%024X", 100),
                    "product": "Products/libProbe.dylib",
                    "product-type": "library.dynamic",
                    "build-phases": ["compile-sources", "frameworks"],
                    "build-settings": settings,
                ]],
                "build-settings": [
                    "SDKROOT": sdk, "MACOSX_DEPLOYMENT_TARGET": "13.0", "IPHONEOS_DEPLOYMENT_TARGET": "16.0",
                    "PRODUCT_BUNDLE_IDENTIFIER": "com.bazelize.Probe", "SWIFT_VERSION": "6.0",
                ],
            ]
            try projectFile.write(JSONSerialization.data(withJSONObject: json, options: [.sortedKeys]))
        }
    }
}
