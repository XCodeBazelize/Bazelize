import Foundation
import PathKit
import Testing
@testable import BazelizeKit

/// `LD_GENERATE_MAP_FILE` becomes rules_apple's `generate_linkmap` on every rule
/// that links a binary with it (#311).
struct LinkMapTests {
    /// Every rule the generator writes for a linked product, each with the
    /// attribute when the selected configuration asks for a link map.
    @Test(arguments: [
        ("iphoneos", "application", "ios_application"),
        ("iphoneos", "application.on-demand-install-capable", "ios_app_clip"),
        ("iphoneos", "framework", "ios_framework"),
        ("iphoneos", "app-extension", "ios_extension"),
        ("iphoneos", "app-extension.messages", "ios_imessage_extension"),
        ("macosx", "application", "macos_application"),
        ("macosx", "tool", "macos_command_line_application"),
        ("macosx", "library.dynamic", "macos_dylib"),
        ("macosx", "framework", "macos_framework"),
        ("macosx", "bundle", "macos_bundle"),
        ("macosx", "app-extension", "macos_extension"),
        ("macosx", "xpc-service", "macos_xpc_service"),
        ("appletvos", "application", "tvos_application"),
        ("appletvos", "framework", "tvos_framework"),
        ("appletvos", "tv-app-extension", "tvos_extension"),
        ("watchos", "application", "watchos_application"),
        ("watchos", "framework", "watchos_framework"),
        ("watchos", "app-extension", "watchos_extension"),
        ("watchos", "watchkit2-extension", "watchos_extension"),
        ("xros", "application", "visionos_application"),
    ] as [(String, String, String)])
    func linkedProductsCarryTheRequest(sdk: String, product: String, rule: String) async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(sdk: sdk, product: product, settings: ["LD_GENERATE_MAP_FILE": "YES"])
        let kit = try await fixture.run()

        let build: String = try fixture.build().read(.utf8)
        let calls = fixture.calls(rule, in: build)
        #expect(calls.count == 1, "\(rule) in\n\(build)")
        #expect(calls.first?.contains("generate_linkmap = True") == true, "\(rule) in\n\(build)")
        #expect(build.components(separatedBy: "generate_linkmap").count == 2)
        #expect(kit.projectTips.isEmpty)
    }

    /// A multiplatform iOS application is also a Mac Catalyst
    /// `macos_application` and a `visionos_application`: each links the same
    /// library into a binary of its own.
    @Test
    func applicationVariantsCarryTheRequest() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(sdk: "iphoneos", product: "application", settings: [
            "LD_GENERATE_MAP_FILE": "YES",
            "SUPPORTS_MACCATALYST": "YES",
            "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator xros xrsimulator",
        ])
        _ = try await fixture.run()

        let build: String = try fixture.build().read(.utf8)
        for rule in ["ios_application", "macos_application", "visionos_application"] {
            let calls = fixture.calls(rule, in: build)
            #expect(calls.count == 1, "\(rule) in\n\(build)")
            #expect(calls.allSatisfy { $0.contains("generate_linkmap = True") }, "\(rule) in\n\(build)")
        }
    }

    /// `NO` and no setting leave the attribute out, so the rule's default and
    /// `--objc_generate_linkmap` decide.
    @Test(arguments: [["LD_GENERATE_MAP_FILE": "NO"], [:]])
    func noRequestWritesNoAttribute(settings: [String: String]) async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(sdk: "macosx", product: "application", settings: settings)
        let kit = try await fixture.run()

        let build: String = try fixture.build().read(.utf8)
        #expect(fixture.calls("macos_application", in: build).count == 1)
        #expect(!build.contains("generate_linkmap"))
        #expect(kit.projectTips.isEmpty)
    }

    /// Each target carries its own request.
    @Test
    func targetsDoNotShareTheirRequest() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(
            sdk: "macosx",
            product: "tool",
            settings: ["LD_GENERATE_MAP_FILE": "YES"],
            sibling: ["LD_GENERATE_MAP_FILE": "NO"])
        _ = try await fixture.run()

        let probe: String = try fixture.build().read(.utf8)
        let sibling: String = try fixture.build("Sibling").read(.utf8)
        #expect(probe.contains("generate_linkmap = True"))
        #expect(fixture.calls("macos_command_line_application", in: sibling).count == 1)
        #expect(!sibling.contains("generate_linkmap"))
    }

    /// The configuration a run generates from is the one whose value is read.
    @Test(arguments: [("Debug", true), ("Release", false)])
    func selectedConfigurationDecides(configuration: String, requested: Bool) async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(sdk: "macosx", product: "tool", settings: [
            "LD_GENERATE_MAP_FILE[config=Debug]": "YES",
            "LD_GENERATE_MAP_FILE[config=Release]": "NO",
        ])
        _ = try await fixture.run(configuration: configuration)

        let build: String = try fixture.build().read(.utf8)
        #expect(build.contains("generate_linkmap = True") == requested)
    }

    /// A product whose rule takes no `generate_linkmap` is named at the end of
    /// the run with the reason, and its rule gets no attribute it rejects.
    @Test(arguments: [
        ("macosx", "bundle.unit-test", "rules_apple's test rules do not forward generate_linkmap"),
        ("iphoneos", "bundle.ui-testing", "rules_apple's test rules do not forward generate_linkmap"),
        ("macosx", "library.static", "an archive is not linked on its own"),
        ("iphoneos", "framework.static", "an archive is not linked on its own"),
    ])
    func unsupportedRequestIsNamed(sdk: String, product: String, reason: String) async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(sdk: sdk, product: product, settings: ["LD_GENERATE_MAP_FILE": "YES"])
        let kit = try await fixture.run()

        let build: String = try fixture.build().read(.utf8)
        #expect(!build.contains("generate_linkmap"))
        let notes = kit.projectTips.filter { $0.contains("LD_GENERATE_MAP_FILE") }
        #expect(notes.count == 1)
        #expect(notes.first?.hasPrefix("Probe sets LD_GENERATE_MAP_FILE = YES, which is not translated: ") == true)
        #expect(notes.first?.contains(reason) == true)
    }

    @Test
    func unsupportedProductWithoutRequestIsQuiet() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(sdk: "macosx", product: "bundle.unit-test", settings: ["LD_GENERATE_MAP_FILE": "NO"])
        let kit = try await fixture.run()

        #expect(kit.projectTips.isEmpty)
    }

    /// Bazel writes the link map where its outputs go. A project that moved
    /// Xcode's is told where to find Bazel's; one that only spells out
    /// Xcode's default, or asks for no map, is not.
    @Test(arguments: [
        ("YES", "$(SRCROOT)/Maps/$(PRODUCT_NAME).txt", true),
        ("YES", "$(TARGET_TEMP_DIR)/$(PRODUCT_NAME)-LinkMap-$(CURRENT_VARIANT)-$(CURRENT_ARCH).txt", false),
        ("NO", "$(SRCROOT)/Maps/$(PRODUCT_NAME).txt", false),
    ])
    func customMapPathIsNamed(generate: String, path: String, named: Bool) async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(sdk: "macosx", product: "application", settings: [
            "LD_GENERATE_MAP_FILE": generate,
            "LD_MAP_FILE_PATH": path,
        ])
        let kit = try await fixture.run()

        if named {
            #expect(kit.projectTips == [
                """
                Probe sets LD_MAP_FILE_PATH = \(path); Bazel writes the link map under bazel-bin instead. \
                Build it with `bazel build //Targets/Probe:all --output_groups=linkmaps`.
                """,
            ])
        } else {
            #expect(kit.projectTips.isEmpty)
        }
    }

    private struct Fixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        var project: Path { root + "Probe.xcodeproj" }
        var projectFile: Path { project + "project.xcproj" }
        var source: Path { root + "main.c" }
        var output: Path { root + "Output" }

        func build(_ target: String = "Probe") -> Path {
            output + "Targets/\(target)/BUILD"
        }

        func run(configuration: String = "Debug") async throws -> Kit {
            let kit = try await Kit(project, configuration, outputPath: output)
            kit.runsBuildToolPlugins = false
            try await kit.run()
            return kit
        }

        /// The calls of `rule` in a generated file, one statement each.
        func calls(_ rule: String, in build: String) -> [String] {
            build.components(separatedBy: "\n\n").filter { $0.hasPrefix("\(rule)(") }
        }

        /// What Xcode names a product of the type, and the file type of it.
        private func productFile(_ name: String, _ product: String) -> (path: String, type: String) {
            switch product {
            case "application", "application.on-demand-install-capable": ("\(name).app", "wrapper.application")
            case "framework", "framework.static": ("\(name).framework", "wrapper.framework")
            case "tool": (name, "compiled.mach-o.executable")
            case "library.dynamic": ("lib\(name).dylib", "compiled.mach-o.dylib")
            case "library.static": ("lib\(name).a", "archive.ar")
            case "bundle": ("\(name).bundle", "wrapper.cfbundle")
            case "bundle.unit-test", "bundle.ui-testing": ("\(name).xctest", "wrapper.cfbundle")
            case "xpc-service": ("\(name).xpc", "wrapper.xpc-service")
            default: ("\(name).appex", "wrapper.app-extension")
            }
        }

        private func target(_ name: String, product: String, index: Int, settings: [String: String]) -> (
            target: [String: Any], product: [String: Any])
        {
            let file = productFile(name, product)
            return (
                [
                    "name": name, "id": String(format: "%024X", 100 + index),
                    "product": "Products/\(file.path)", "product-type": product,
                    "build-phases": ["compile-sources", "frameworks"],
                    "build-settings": settings.merging(["PRODUCT_BUNDLE_IDENTIFIER": "com.bazelize.\(name)"]) { value, _ in
                        value
                    },
                ],
                ["path": "<PRODUCTS>/\(file.path)", "type": file.type, "id": String(format: "%024X", 200 + index)])
        }

        func write(sdk: String, product: String, settings: [String: String], sibling: [String: String]? = nil) throws {
            try project.mkpath()
            try source.write("int main(void) { return 0; }")
            var members = ["Probe/compile-sources"]
            var entries = [target("Probe", product: product, index: 0, settings: settings)]
            if let sibling {
                members.append("Sibling/compile-sources")
                entries.append(target("Sibling", product: product, index: 1, settings: sibling))
            }
            let json: [String: Any] = [
                "default-configuration": "Debug", "configurations": ["Debug", "Release"],
                "localizations": ["development": "en", "supported": ["en"]],
                "files": [
                    ["path": "main.c", "target-membership": members],
                    ["kind": "group", "name": "Products", "children": entries.map(\.product)],
                ],
                "targets": entries.map(\.target),
                "build-settings": [
                    "SDKROOT": sdk, "TARGETED_DEVICE_FAMILY": Self.families[sdk] ?? "1,2",
                    "IPHONEOS_DEPLOYMENT_TARGET": "18.0", "MACOSX_DEPLOYMENT_TARGET": "13.0",
                    "TVOS_DEPLOYMENT_TARGET": "18.0", "WATCHOS_DEPLOYMENT_TARGET": "11.0",
                    "XROS_DEPLOYMENT_TARGET": "2.0",
                ],
            ]
            try projectFile.write(JSONSerialization.data(withJSONObject: json, options: [.sortedKeys]))
        }

        private static let families = ["macosx": "6", "appletvos": "3", "watchos": "4", "xros": "7"]
    }
}
