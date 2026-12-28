import Foundation
import PathKit
import Testing
@testable import BazelizeKit

/// `com.apple.product-type.extensionkit-extension`, which rules_apple builds as
/// an app extension rule with `extensionkit_extension` set.
struct ExtensionKitExtensionTests {
    @Test
    func macOSExtensionSetsTheExtensionKitAttribute() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(sdk: "macosx")

        let kit = try await Kit(fixture.project, "Debug", outputPath: fixture.output)
        kit.runsBuildToolPlugins = false
        try await kit.run()

        let build: String = try fixture.build.read(.utf8)
        #expect(build.contains("macos_extension("))
        #expect(build.contains("extensionkit_extension = True"))
    }

    @Test
    func watchOSExtensionNamesTheReason() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(sdk: "watchos")

        let kit = try await Kit(fixture.project, "Debug", outputPath: fixture.output)
        kit.runsBuildToolPlugins = false
        let error = await #expect(throws: UnsupportedTarget.self) { try await kit.run() }
        #expect(error?.description == """
        Probe: an ExtensionKit extension for watchos cannot be built: \
        rules_apple has an ExtensionKit rule for iOS, macOS, tvOS and visionOS only.
        """)
    }

    private struct Fixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        var project: Path { root + "Probe.xcodeproj" }
        var projectFile: Path { project + "project.xcproj" }
        var source: Path { root + "Probe.swift" }
        var output: Path { root + "App" }
        var build: Path { output + "Targets/Probe/BUILD" }

        func prepare(sdk: String) throws {
            try project.mkpath()
            try source.write("public let answer = 42\n")
            let json: [String: Any] = [
                "default-configuration": "Debug", "configurations": ["Debug"],
                "localizations": ["development": "en", "supported": ["en"]],
                "files": [
                    ["path": "Probe.swift", "target-membership": ["Probe/compile-sources"]],
                    ["kind": "group", "name": "Products", "children": [[
                        "path": "<PRODUCTS>/Probe.appex",
                        "type": "wrapper.app-extension",
                        "id": String(format: "%024X", 200),
                    ]]],
                ],
                "targets": [[
                    "name": "Probe",
                    "id": String(format: "%024X", 100),
                    "product": "Products/Probe.appex",
                    "product-type": "extensionkit-extension",
                    "build-phases": ["compile-sources", "frameworks"],
                ]],
                "build-settings": [
                    "SDKROOT": sdk, "MACOSX_DEPLOYMENT_TARGET": "13.0", "WATCHOS_DEPLOYMENT_TARGET": "9.0",
                    "PRODUCT_BUNDLE_IDENTIFIER": "com.bazelize.Probe", "SWIFT_VERSION": "6.0",
                ],
            ]
            try projectFile.write(JSONSerialization.data(withJSONObject: json, options: [.sortedKeys]))
        }
    }
}
