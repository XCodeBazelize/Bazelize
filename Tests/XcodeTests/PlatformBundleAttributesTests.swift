import Foundation
import PathKit
import Testing
@testable import BazelizeKit

struct PlatformBundleAttributesTests {
    @Test(arguments: [
        ("iphoneos", "application", "1,2", "ios_application"),
        ("macosx", "application", "6", "macos_application"),
        ("appletvos", "application", "3", "tvos_application"),
        ("watchos", "application", "4", "watchos_application"),
        ("xros", "application", "7", "visionos_application"),
        ("iphoneos", "app-extension", "1,2", "ios_extension"),
        ("macosx", "app-extension", "6", "macos_extension"),
        ("appletvos", "app-extension", "3", "tvos_extension"),
        ("watchos", "app-extension", "4", "watchos_extension"),
        ("watchos", "watchkit2-extension", "4", "watchos_extension"),
    ])
    func bundlesKeepEntitlementsFamiliesAndEmbeddedFrameworks(
        sdk: String, product: String, families: String, rule: String) async throws
    {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(sdk: sdk, product: product, families: families)
        let kit = try await Kit(fixture.project, "Release", outputPath: fixture.output)
        try await kit.run()
        let build = try String(contentsOfFile: fixture.build.string, encoding: .utf8)
        let bundle = try #require(build.components(separatedBy: "\(rule)(").last)
        #expect(build.contains("\(rule)("))
        #expect(bundle.contains(#"entitlements = "Generated/Probe.entitlements""#))
        #expect(bundle.contains("families = ["))
        #expect(bundle.contains(sdk == "iphoneos" ? #""iphone""# : #""\#(fixture.familyName(sdk))""#))
        if sdk != "xros" {
            #expect(bundle.contains("frameworks = ["))
            #expect(bundle.contains(#""//Targets/Embedded:Embedded""#))
        }
        if product == "application" {
            #expect(bundle.contains("app_icons = glob("))
            #expect(bundle.contains("Sources/Assets.xcassets/AppIcon.\(fixture.iconKind(sdk))/**"))
            if sdk != "macosx", sdk != "watchos" {
                #expect(bundle.contains(#"primary_app_icon = "AppIcon""#))
            }
        }
    }

    @Test(arguments: [
        ("iphoneos", "1,2", "ios_framework"),
        ("macosx", "6", "macos_framework"),
        ("appletvos", "3", "tvos_framework"),
        ("watchos", "4", "watchos_framework"),
    ])
    func frameworksKeepLocalizedStringsOnTheirOwnPlatform(sdk: String, families: String, rule: String) async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(sdk: sdk, product: "framework", families: families)
        let kit = try await Kit(fixture.project, "Release", outputPath: fixture.output)
        try await kit.run()
        let build = try String(contentsOfFile: fixture.build.string, encoding: .utf8)
        #expect(build.contains("\(rule)("))
        if sdk != "iphoneos" { #expect(!build.contains("ios_framework(")) }
        let bundle = try #require(build.components(separatedBy: "\(rule)(").last)
        #expect(bundle.contains("families = ["))
        #expect(bundle.contains("hdrs = ["))
        #expect(bundle.contains(#""Sources/Public.h""#))
        #expect(bundle.contains("resources = ["))
        #expect(bundle.contains(#"":Strings""#))
        #expect(build.contains("Sources/en.lproj/Localizable.strings"))
        if sdk == "watchos" { #expect(bundle.contains("extension_safe = True")) }
    }

    @Test(arguments: ["YES", "NO"])
    func frameworkExtensionSafetyFollowsItsBuildSetting(setting: String) async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(sdk: "iphoneos", product: "framework", families: "1,2", extensionSafety: setting)
        let kit = try await Kit(fixture.project, "Release", outputPath: fixture.output)
        try await kit.run()
        let build = try String(contentsOfFile: fixture.build.string, encoding: .utf8)
        let expected = setting == "YES" ? "True" : "False"
        #expect(build.contains("extension_safe = \(expected)"))
    }

    private struct Fixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        var project: Path { root + "Probe.xcodeproj" }
        var output: Path { root + "Output" }
        var build: Path { output + "Targets/Probe/BUILD" }
        var source: Path { root + "main.c" }
        var frameworkSource: Path { root + "Embedded.c" }
        var publicHeader: Path { root + "Public.h" }
        var strings: Path { root + "en.lproj/Localizable.strings" }
        var entitlements: Path { root + "Probe.entitlements" }
        var assets: Path { root + "Assets.xcassets" }

        func familyName(_ sdk: String) -> String {
            switch sdk {
            case "macosx": "mac"
            case "appletvos": "tv"
            case "watchos": "watch"
            case "xros": "vision"
            default: "iphone"
            }
        }

        func iconKind(_ sdk: String) -> String {
            switch sdk {
            case "appletvos": "brandassets"
            case "xros": "solidimagestack"
            default: "appiconset"
            }
        }

        func write(sdk: String, product: String, families: String, extensionSafety: String = "YES") throws {
            try project.mkpath()
            try source.write("int main(void) { return 0; }")
            try frameworkSource.write("int embedded(void) { return 42; }")
            try publicHeader.write("int exported(void);")
            try strings.parent().mkpath()
            try strings.write(#""greeting" = "Hello";"#)
            try entitlements.write(#"<plist version="1.0"><dict/></plist>"#)
            for icon in ["AppIcon", "Alternate"] {
                try (assets + "\(icon).\(iconKind(sdk))").mkpath()
                try (assets + "\(icon).\(iconKind(sdk))/Contents.json").write("{}")
            }
            let embeds = sdk != "xros" && product != "framework"
            let suffix = product == "framework" ? "framework" : product == "application" ? "app" : "appex"
            var products: [[String: Any]] = [[
                "path": "<PRODUCTS>/Probe.\(suffix)",
                "type": product == "framework"
                    ? "wrapper.framework"
                    : product == "application" ? "wrapper.application" : "wrapper.app-extension",
                "id": "000000000000000000000120",
            ]]
            var targets: [[String: Any]] = [[
                "name": "Probe", "id": "000000000000000100000000",
                "product": "Products/Probe.\(suffix)", "product-type": product,
                "build-phases": ["compile-sources", "headers", "resources", "frameworks"] as [Any] + (embeds
                    ? [["kind": "copy", "bundle-base-path": "frameworks-directory"]]
                    : []),
                "build-settings": [
                    "PRODUCT_BUNDLE_IDENTIFIER": "com.example.Probe",
                    "CODE_SIGN_ENTITLEMENTS": "Probe.entitlements",
                ],
            ]]
            if embeds {
                products.append([
                    "path": "<PRODUCTS>/Embedded.framework", "type": "wrapper.framework", "id": "000000000000000000000121",
                    "target-membership": ["Probe/frameworks", "Probe/copy"],
                ])
                targets.append([
                    "name": "Embedded", "id": "000000000000000100000001",
                    "product": "Products/Embedded.framework", "product-type": "framework",
                    "build-phases": ["compile-sources"],
                    "build-settings": ["PRODUCT_BUNDLE_IDENTIFIER": "com.example.Probe.Embedded"],
                ])
            }
            let json: [String: Any] = [
                "default-configuration": "Release", "configurations": ["Release"],
                "localizations": ["development": "en", "supported": ["en"]], "packages": [],
                "files": [
                    ["path": "main.c", "target-membership": ["Probe/compile-sources"]],
                    ["path": "Embedded.c", "target-membership": embeds ? ["Embedded/compile-sources"] : []],
                    ["path": "Public.h", "target-membership": [["build-phase": "Probe/headers", "header-role": "public"]]],
                    ["path": "en.lproj/Localizable.strings", "target-membership": ["Probe/resources"]],
                    ["path": "Probe.entitlements"],
                    [
                        "path": "Assets.xcassets",
                        "type": "folder.assetcatalog",
                        "target-membership": product == "application"
                            ? ["Probe/resources"]
                            : [],
                    ],
                    ["kind": "group", "name": "Products", "children": products],
                ],
                "targets": targets,
                "build-settings": [
                    "SDKROOT": sdk, "TARGETED_DEVICE_FAMILY": families,
                    "APPLICATION_EXTENSION_API_ONLY": extensionSafety,
                    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                    "ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS": "YES",
                    "IPHONEOS_DEPLOYMENT_TARGET": "18.0", "MACOSX_DEPLOYMENT_TARGET": "13.0",
                    "TVOS_DEPLOYMENT_TARGET": "18.0", "WATCHOS_DEPLOYMENT_TARGET": "11.0", "XROS_DEPLOYMENT_TARGET": "2.0",
                ],
            ]
            try (project + "project.xcproj").write(JSONSerialization.data(withJSONObject: json))
        }
    }
}
