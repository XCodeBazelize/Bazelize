import Commands
import Foundation
import PathKit
import Testing
@testable import BazelizeKit

struct DeploymentResolutionTests {
    @Test(arguments: ["macosx", "iphoneos", "appletvos", "watchos", "xros"])
    func missingAndExplicitTargetVersionsReachBundlesAndAssets(sdk: String) async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(sdk: sdk, package: false)
        let minimum = try await sdkMinimum(sdk)
        let kit = try await Kit(fixture.project, "Debug", outputPath: fixture.output)
        try await kit.run()

        let missing: String = try fixture.missingBuild.read(.utf8)
        let explicit: String = try fixture.explicitBuild.read(.utf8)
        let resolved = #"minimum_os_version = "\#(minimum)""#
        #expect(missing.contains("asset_symbols("))
        #expect(missing.components(separatedBy: resolved).count >= 3)
        #expect(explicit.components(separatedBy: #"minimum_os_version = "27.0""#).count >= 3)
        let rc: String = try fixture.rc.read(.utf8)
        #expect(rc.contains("build --\(flag(sdk))=27.0"))
    }

    @Test(arguments: [
        ("macosx", "macos_framework"),
        ("iphoneos", "ios_framework"),
        ("appletvos", "tvos_framework"),
        ("watchos", "watchos_framework"),
    ])
    func missingAndExplicitTargetVersionsReachFrameworks(sdk: String, rule: String) async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(sdk: sdk, package: false, product: .framework)
        let minimum = try await sdkMinimum(sdk)
        let kit = try await Kit(fixture.project, "Debug", outputPath: fixture.output)
        try await kit.run()

        let missing: String = try fixture.missingBuild.read(.utf8)
        let explicit: String = try fixture.explicitBuild.read(.utf8)
        #expect(missing.contains("\(rule)("))
        #expect(missing.contains(#"minimum_os_version = "\#(minimum)""#))
        #expect(explicit.contains(#"minimum_os_version = "27.0""#))
    }

    @Test
    func sdkDefaultParticipatesInLowestPackageAndHighestRCSelection() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(sdk: "macosx", package: true)
        let minimum = try await sdkMinimum("macosx")
        let kit = try await Kit(fixture.project, "Debug", outputPath: fixture.output)
        try await kit.run()

        #expect(kit.deployment.project[.macOS] == minimum)
        let package: String = try fixture.packageBuild.read(.utf8)
        #expect(package.contains(#"minimum_os_version = "\#(minimum)""#))
        let rc: String = try fixture.rc.read(.utf8)
        #expect(rc.contains("build --macos_minimum_os=27.0"))
    }

    private func sdkMinimum(_ sdk: String) async throws -> String {
        let root = try await Commands.xcrun.showSDK(sdk: sdk)
        let data = try Data(contentsOf: URL(filePath: (root + "SDKSettings.plist").string))
        let plist = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let targets = try #require(plist["SupportedTargets"] as? [String: Any])
        let platform = try #require(targets[sdk] as? [String: Any])
        return try #require(platform["MinimumDeploymentTarget"] as? String)
    }

    private func flag(_ sdk: String) -> String {
        switch sdk {
        case "iphoneos": "ios_minimum_os"
        case "appletvos": "tvos_minimum_os"
        case "watchos": "watchos_minimum_os"
        case "xros": "minimum_os_version"
        default: "macos_minimum_os"
        }
    }

    private enum Product: String {
        case application
        case framework

        var type: String { "wrapper.\(rawValue)" }
        var fileExtension: String { rawValue == "application" ? "app" : rawValue }
    }

    private struct Fixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        var project: Path { root + "Probe.xcodeproj" }
        var projectFile: Path { project + "project.xcproj" }
        var output: Path { root + "App" }
        var source: Path { root + "Main.swift" }
        var catalog: Path { root + "Assets.xcassets/Contents.json" }
        var dependency: Path { root + "FloorDependency" }
        var manifest: Path { dependency + "Package.swift" }
        var dependencySource: Path { dependency + "Sources/FloorDependency/Library.swift" }
        var dependencyResource: Path { dependency + "Sources/FloorDependency/message.txt" }
        var missingBuild: Path { output + "Targets/Missing/BUILD" }
        var explicitBuild: Path { output + "Targets/Explicit/BUILD" }
        var packageBuild: Path { output + "Packages/FloorDependency/BUILD" }
        var rc: Path { output + "config.bazelrc" }

        func prepare(sdk: String, package: Bool, product: Product = .application) throws {
            try project.mkpath()
            try catalog.parent().mkpath()
            try source.write("""
            @main
            struct Main {
                static func main() { print("deployment probe") }
            }
            """)
            try catalog.write(#"{"info":{"version":1,"author":"xcode"}}"#)
            let deploymentKey: String
            switch sdk {
            case "iphoneos": deploymentKey = "IPHONEOS_DEPLOYMENT_TARGET"
            case "appletvos": deploymentKey = "TVOS_DEPLOYMENT_TARGET"
            case "watchos": deploymentKey = "WATCHOS_DEPLOYMENT_TARGET"
            case "xros": deploymentKey = "XROS_DEPLOYMENT_TARGET"
            default: deploymentKey = "MACOSX_DEPLOYMENT_TARGET"
            }
            let names = ["Missing", "Explicit"]
            let targets = names.enumerated().map { index, name -> [String: Any] in
                var target: [String: Any] = [
                    "name": name,
                    "id": String(format: "%024X", index + 100),
                    "product": "Products/\(name).\(product.fileExtension)",
                    "product-type": product.rawValue,
                    "build-phases": ["compile-sources", "frameworks", "resources"],
                    "build-settings": index == 1 ? [deploymentKey: "27.0"] : [:],
                ]
                if package {
                    target["package-product-members"] = [[
                        "product-name": "FloorDependency",
                        "build-phase": ["build-phase": "frameworks"],
                    ]]
                }
                return target
            }
            let json: [String: Any] = [
                "default-configuration": "Debug", "configurations": ["Debug"],
                "localizations": ["development": "en", "supported": ["en"]],
                "packages": package ? [["kind": "local", "path": "FloorDependency"]] : [],
                "files": [
                    ["path": "Main.swift", "target-membership": names.map { "\($0)/compile-sources" }],
                    ["path": "Assets.xcassets", "target-membership": names.map { "\($0)/resources" }],
                    ["kind": "group", "name": "Products", "children": names.enumerated().map { index, name in
                        [
                            "path": "<PRODUCTS>/\(name).\(product.fileExtension)",
                            "type": product.type,
                            "id": String(format: "%024X", index + 200),
                        ]
                    }],
                ],
                "targets": targets,
                "build-settings": [
                    "SDKROOT": sdk, "PRODUCT_BUNDLE_IDENTIFIER": "com.bazelize.$(TARGET_NAME)",
                    "SWIFT_VERSION": "6.0", "TARGETED_DEVICE_FAMILY": "1,2",
                    "ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS": "YES",
                    "CODE_SIGNING_ALLOWED": "NO",
                ],
            ]
            try projectFile.write(JSONSerialization.data(withJSONObject: json, options: [.sortedKeys]))
            if package {
                try dependencySource.parent().mkpath()
                try dependencySource.write("public let value = 1" + "\n")
                try dependencyResource.write("deployment resource" + "\n")
                try manifest.write("""
                // swift-tools-version: 6.0
                import PackageDescription
                let package = Package(
                    name: "FloorDependency",
                    products: [.library(name: "FloorDependency", targets: ["FloorDependency"])],
                    targets: [.target(name: "FloorDependency", resources: [.process("message.txt")])])
                """)
            }
        }
    }
}
