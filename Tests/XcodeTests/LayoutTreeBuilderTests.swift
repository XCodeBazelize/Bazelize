import BazelizeKit
import Foundation
import PathKit
import Testing
@testable import Xcode
@testable import XcodeLoader

struct LayoutTreeBuilderTests {
    @Test(arguments: [false, true])
    func missingInputsAreSeparatedUnderRealAndSymlinkRoots(linked: Bool) async throws {
        let scratch = Path(NSTemporaryDirectory()).realPath + UUID().uuidString
        defer { try? scratch.delete() }
        let real = scratch + "real"
        try (real + "Probe.xcodeproj").mkpath()
        try (real + "Sources").mkpath()
        try (real + "Sources/Present.swift").write("print(42)")
        let json: [String: Any] = [
            "default-configuration": "Debug", "configurations": ["Debug"],
            "localizations": ["development": "en", "supported": ["en"]],
            "packages": [],
            "files": [
                ["kind": "group", "path": "Sources", "children": [
                    ["path": "Present.swift", "target-membership": ["Probe/compile-sources"]],
                    ["path": "Missing.swift", "target-membership": ["Probe/compile-sources"]],
                    ["path": "Missing.h", "target-membership": ["Probe/headers"]],
                    ["path": "Missing.txt", "target-membership": ["Probe/resources"]],
                ]],
                ["kind": "group", "name": "Products", "children": [
                    ["path": "<PRODUCTS>/Probe.app", "type": "wrapper.application", "id": "000000000000000000000120"],
                ]],
            ],
            "targets": [[
                "name": "Probe",
                "id": "000000000000000100000000",
                "product": "Products/Probe.app",
                "product-type": "application",
                "build-phases": ["compile-sources", "headers", "resources"],
            ]],
            "build-settings": ["SDKROOT": "macosx", "MACOSX_DEPLOYMENT_TARGET": "13.0"],
        ]
        try (real + "Probe.xcodeproj/project.xcproj").write(JSONSerialization.data(withJSONObject: json))
        let root: Path
        if linked {
            root = scratch + "linked"
            try FileManager.default.createSymbolicLink(atPath: root.string, withDestinationPath: real.string)
        } else {
            root = real
        }
        let project = try await Xcode.Project.load(path: root + "Probe.xcodeproj", preferConfig: "Debug")
        let index = try #require(project.targets.indices.first)
        #expect(project.targets[index].srcs == ["Sources/Sources/Present.swift"])
        #expect(project.targets[index].headers.isEmpty)
        #expect(project.targets[index].resources.isEmpty)
        #expect(Set(project.targets[index].files.missing.compactMap(\.path)) == [
            "Sources/Missing.swift", "Sources/Missing.h", "Sources/Missing.txt",
        ])
    }

    @Test
    func buildCreatesTargetTreeAndSymlinks() async throws {
        let current = Path(#filePath)
            .parent()
            .parent()
            .parent()
        let projectPath = current + "fixture/iOS/Example.xcodeproj"

        let output = Path(NSTemporaryDirectory()) + UUID().uuidString
        defer { try? output.delete() }

        let kit = try await Kit(projectPath, nil, outputPath: output)
        try await kit.run()

        #expect((output + "BUILD").exists)
        #expect((output + "MODULE.bazel").exists)
        #expect((output + "Package.swift").exists)
        #expect((output + "Prebuilt").exists)
        #expect((output + "Prebuilt/BUILD").exists)
        #expect((output + "Prebuilt/SVProgressHUD.xcframework").exists)
        #expect((output + "Targets/Example/Sources").exists)
        #expect((output + "Targets/Example/Generated").exists)
        #expect((output + "Targets/Example/BUILD").exists)
        #expect((output + "Targets/Framework1/BUILD").exists)
        #expect((output + "Targets/Static2/BUILD").exists)

        let exampleDir = output + "Targets/Example/Sources/Example"
        #expect(exampleDir.isDirectory)
        #expect(!exampleDir.isSymlink)
        #expect(!(exampleDir + "BUILD").exists)

        let exampleApp = output + "Targets/Example/Sources/Example/ExampleApp.swift"
        #expect(exampleApp.isSymlink)
        #expect(
            try exampleApp.symlinkDestination().absolute().string ==
                (projectPath.parent() + "Example/ExampleApp.swift").absolute().string)

        let previewAsset = output + "Targets/Example/Sources/Example/Preview Content/Preview Assets.xcassets/Contents.json"
        #expect(previewAsset.isSymlink)
        #expect(
            try previewAsset.symlinkDestination().absolute().string ==
                (projectPath.parent() + "Example/Preview Content/Preview Assets.xcassets/Contents.json").absolute().string)

        let exampleBuild = try String(contentsOfFile: (output + "Targets/Example/BUILD").string, encoding: .utf8)
        #expect(exampleBuild.contains("ios_application("))
        #expect(exampleBuild.contains(#"name = "Example""#))
        #expect(exampleBuild.contains("swift_library("))
        #expect(exampleBuild.contains(#"name = "Example_swift""#))
        #expect(exampleBuild.contains("alias("))
        #expect(exampleBuild.contains(#"name = "Example_library""#))
        #expect(exampleBuild.contains("//Targets/Framework1:Framework1_library"))
        #expect(exampleBuild.contains("//Prebuilt:SVProgressHUD"))
        /// A target depends on the package product, never on the repository that
        /// happens to implement it.
        #expect(exampleBuild.contains(#""//Packages/AnyCodable","#))
        #expect(!exampleBuild.contains("//Packages/AnyCodable:AnyCodable"))
        #expect(exampleBuild.contains("//Packages/Local1:LocalLib1"))
        #expect(exampleBuild.contains("//Packages/Local1:LocalLib2"))
        #expect(!exampleBuild.contains("@swiftpkg_"))
        #expect(exampleBuild.contains("plist_fragment("))

        let frameworkBuild = try String(contentsOfFile: (output + "Targets/Framework1/BUILD").string, encoding: .utf8)
        #expect(frameworkBuild.contains("ios_framework("))
        #expect(frameworkBuild.contains(#"name = "Framework1""#))
        #expect(frameworkBuild.contains("plist_fragment("))
        #expect(frameworkBuild.contains(#"name = "plist_default""#))
        #expect(frameworkBuild.contains("infoplists = ["))
        #expect(frameworkBuild.contains(#"":plist_default""#))

        let static2Build = try String(contentsOfFile: (output + "Targets/Static2/BUILD").string, encoding: .utf8)
        #expect(static2Build.contains("objc_library("))
        #expect(static2Build.contains(#"name = "Static2_objc""#))

        /// A static framework has no bundle to load: its label is the library, and
        /// whatever links it gets the objects.
        let staticFrameworkBuild = try String(contentsOfFile: (output + "Targets/StaticFramework1/BUILD").string, encoding: .utf8)
        #expect(staticFrameworkBuild.contains("swift_library("))
        #expect(staticFrameworkBuild.contains("alias("))
        #expect(staticFrameworkBuild.contains(#"name = "StaticFramework1""#))
        #expect(staticFrameworkBuild.contains(#"actual = "StaticFramework1_library""#))
        #expect(!staticFrameworkBuild.contains("ios_framework("))
        #expect(exampleBuild.contains("//Targets/StaticFramework1:StaticFramework1_library"))

        /// Every label `xcodeproj` names has to exist, and the project it writes is
        /// the one that was read.
        let rootBuild = try String(contentsOfFile: (output + "BUILD").string, encoding: .utf8)
        #expect(rootBuild.contains("xcodeproj("))
        #expect(rootBuild.contains(#"project_name = "Example""#))
        #expect(rootBuild.contains("//Targets/Example:Example"))
        #expect(!rootBuild.contains("top_level_target("))

        let prebuiltBuild = try String(contentsOfFile: (output + "Prebuilt/BUILD").string, encoding: .utf8)
        #expect(prebuiltBuild.contains("apple_dynamic_xcframework_import("))
        #expect(prebuiltBuild.contains(#"name = "SVProgressHUD""#))
        #expect(prebuiltBuild.contains("apple_static_framework_import("))
        #expect(prebuiltBuild.contains(#"name = "StaticPlain""#))
        #expect(prebuiltBuild.contains("apple_static_xcframework_import("))
        #expect(prebuiltBuild.contains(#"name = "StaticPacked""#))

        let module = try String(contentsOfFile: (output + "MODULE.bazel").string, encoding: .utf8)
        #expect(module.contains("rules_apple"))
        #expect(module.contains("rules_swift"))
        #expect(module.contains("flag_alias("))
        #expect(module.contains(#"starlark_flag = "//:mode""#))
        /// The packages are targets of this workspace, so nothing declares a
        /// generator for them.
        #expect(!module.contains("rules_swift_package_manager"))
        #expect(!module.contains("use_repo("))

        /// A product of a local package is the rules of its targets.
        let localBuild = try String(contentsOfFile: (output + "Packages/Local1/BUILD").string, encoding: .utf8)
        #expect(localBuild.contains("swift_library("))
        #expect(localBuild.contains(#"name = "LocalTarget1""#))
        #expect(localBuild.contains(#"module_name = "LocalTarget1""#))
        /// A product of several targets is a group over them.
        #expect(localBuild.contains("swift_library_group("))
        #expect(localBuild.contains(#"name = "LocalLib1""#))
        #expect(localBuild.contains(#"":LocalTarget1""#))
        #expect(localBuild.contains("tags = ["))
        #expect(localBuild.contains(#""manual""#))
        #expect(!localBuild.contains("@swiftpkg_"))

        /// A remote package's sources are linked per target, next to its rules.
        let remoteBuild = try String(contentsOfFile: (output + "Packages/AnyCodable/BUILD").string, encoding: .utf8)
        #expect(remoteBuild.contains(#"name = "AnyCodable""#))
        #expect(remoteBuild.contains("Sources/AnyCodable/**/*.swift"))
        #expect(!remoteBuild.contains("@swiftpkg_"))
        #expect((output + "Packages/AnyCodable/Sources/AnyCodable").isSymlink)

        /// SwiftPM's working directory is not part of the Bazel workspace.
        let ignore = try String(contentsOfFile: (output + ".bazelignore").string, encoding: .utf8)
        #expect(ignore.contains(".build"))
    }

    @Test(.corpus("IceCubesApp/IceCubesApp.xcodeproj"))
    func applicationEmbedsExtensionsInsteadOfLinkingThemAsRegularDeps() async throws {
        let current = Path(#filePath)
            .parent()
            .parent()
            .parent()
        let projectPath = current + "app/IceCubesApp/IceCubesApp.xcodeproj"

        let output = Path(NSTemporaryDirectory()) + UUID().uuidString
        defer { try? output.delete() }

        let kit = try await Kit(projectPath, nil, outputPath: output)
        try await kit.run()

        let appBuild = try String(contentsOfFile: (output + "Targets/IceCubesApp/BUILD").string, encoding: .utf8)
        #expect(appBuild.contains("ios_application("))
        #expect(appBuild.contains("extensions = ["))
        #expect(appBuild.contains("//Targets/IceCubesActionExtension:IceCubesActionExtension"))
        #expect(appBuild.contains("//Targets/IceCubesAppWidgetsExtensionExtension:IceCubesAppWidgetsExtensionExtension"))
        #expect(appBuild.contains("//Targets/IceCubesNotifications:IceCubesNotifications"))
        #expect(appBuild.contains("//Targets/IceCubesShareExtension:IceCubesShareExtension"))
        #expect(!appBuild.contains("//Targets/IceCubesActionExtension:IceCubesActionExtension_library"))
        #expect(!appBuild.contains("//Targets/IceCubesAppWidgetsExtensionExtension:IceCubesAppWidgetsExtensionExtension_library"))
        #expect(!appBuild.contains("//Targets/IceCubesNotifications:IceCubesNotifications_library"))
        #expect(!appBuild.contains("//Targets/IceCubesShareExtension:IceCubesShareExtension_library"))
    }

    @Test(.corpus("iina/IINA.xcodeproj"))
    func iinaTargetsGenerateSanitizedModuleNamesAndMacAppRules() async throws {
        let current = Path(#filePath)
            .parent()
            .parent()
            .parent()
        let projectPath = current + "app/iina/IINA.xcodeproj"

        let output = Path(NSTemporaryDirectory()) + UUID().uuidString
        defer { try? output.delete() }

        let kit = try await Kit(projectPath, "Release", outputPath: output)
        try await kit.run()

        let cliBuild = try String(contentsOfFile: (output + "Targets/iina-cli/BUILD").string, encoding: .utf8)
        #expect(cliBuild.contains(#"module_name = "iina_cli""#))
        #expect(cliBuild.contains(#"minimum_os_version = "10.15""#))

        let pluginBuild = try String(contentsOfFile: (output + "Targets/iina-plugin/BUILD").string, encoding: .utf8)
        #expect(pluginBuild.contains(#"module_name = "iina_plugin""#))

        let appBuild = try String(contentsOfFile: (output + "Targets/iina/BUILD").string, encoding: .utf8)
        #expect(appBuild.contains("mixed_language_library("))
        #expect(appBuild.contains(#"name = "iina_mixed""#))
        /// `PRODUCT_NAME` comes from the target's xcconfig, and it is the module a
        /// target's own sources import: iina's Objective-C includes `IINA-Swift.h`.
        #expect(appBuild.contains(#"module_name = "IINA""#))
        #expect(appBuild.contains("app_icons = glob(["))
        #expect(appBuild.contains("Sources/iina/Assets.xcassets/AppIcon.appiconset/**"))
        #expect(appBuild.contains("sdk_frameworks = ["))
        #expect(appBuild.contains(#""CoreDisplay""#))
        #expect(appBuild.contains(#""PIP""#))
        #expect(!appBuild.contains(#""CoreDisplay.framework""#))
        #expect(!appBuild.contains(#""PIP.framework""#))
        /// iina links its own dylibs out of `deps/lib`, which the SDK knows nothing
        /// about: they are imported by path when the checkout has them, never linked
        /// by name.
        #expect(!appBuild.contains(#""libX11.6""#))
        #expect(!appBuild.contains(#""libXau.6""#))
        #expect(!appBuild.contains(#""libXdmcp.6""#))
        #expect(!appBuild.contains("cc_import("))
        /// The two command line tools Xcode copies into `Contents/MacOS`.
        #expect(appBuild.contains(#""//Targets/iina-cli:iina-cli": "MacOS""#))
        #expect(appBuild.contains(#""//Targets/iina-plugin:iina-plugin": "MacOS""#))
        #expect(appBuild.contains("//Packages/GRMustache.swift:Mustache"))
        #expect(!appBuild.contains("@swiftpkg_"))
        #expect(appBuild.contains("macos_application("))
        #expect(appBuild.contains(#"minimum_os_version = "10.15""#))

        let nightlyOutput = Path(NSTemporaryDirectory()) + UUID().uuidString
        defer { try? nightlyOutput.delete() }

        let nightlyKit = try await Kit(projectPath, "Nightly", outputPath: nightlyOutput)
        try await nightlyKit.run()

        let nightlyBuild = try String(contentsOfFile: (nightlyOutput + "Targets/iina/BUILD").string, encoding: .utf8)
        #expect(nightlyBuild.contains("Sources/iina/Assets.xcassets/AppIconNightly.appiconset/**"))

        let prebuiltBuild = try String(contentsOfFile: (output + "Prebuilt/BUILD").string, encoding: .utf8)
        /// The dylibs iina downloads into `deps/lib` are imported from there when the
        /// checkout has them, and left out entirely when it does not.
        let hasDylibs = (current + "app/iina/deps/lib/libX11.6.dylib").exists
        #expect(prebuiltBuild.contains("libX11.6") == hasDylibs)
        #expect(prebuiltBuild.contains("libXau.6") == hasDylibs)
        #expect(prebuiltBuild.contains("libXdmcp.6") == hasDylibs)
        #expect(!prebuiltBuild.contains(#"name = "PIP""#))
        #expect(!prebuiltBuild.contains(#"name = "CoreDisplay""#))

        /// A package whose name carries a dot keeps it: the directory is the name a
        /// human refers to the package by.
        let mustacheBuild = try String(contentsOfFile: (output + "Packages/GRMustache.swift/BUILD").string, encoding: .utf8)
        #expect(mustacheBuild.contains(#"name = "Mustache""#))
        #expect(mustacheBuild.contains(#"name = "GRMustacheKeyAccess""#))
        #expect(mustacheBuild.contains("objc_library("))
    }
}
