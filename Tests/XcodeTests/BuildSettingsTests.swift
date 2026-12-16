import Foundation
import Testing
@testable import Xcode

struct BuildSettingsTests {
    @Test
    func buildSettingsHelpersExposeSemanticValues() {
        let settings = Xcode.BuildSettings(
            name: "Debug",
            setting: [
                "PRODUCT_BUNDLE_IDENTIFIER": "com.example.app",
                "TARGETED_DEVICE_FAMILY": "1 2",
            ])

        #expect(settings.metadata.bundleID == "com.example.app")
        #expect(settings.platform.deviceFamily.map(\.code) == ["iphone", "ipad"])
    }

    @Test
    func buildSettingsPlistHelpersReadExpectedKeys() {
        let settings = Xcode.BuildSettings(
            name: "Release",
            setting: [
                "GENERATE_INFOPLIST_FILE": "YES",
                "INFOPLIST_FILE": "App/Info.plist",
                "INFOPLIST_KEY_CFBundleDisplayName": "Example",
                "INFOPLIST_KEY_UILaunchStoryboardName": "LaunchScreen",
                "INFOPLIST_KEY_UIMainStoryboardFile": "Main",
                "CURRENT_PROJECT_VERSION": "42",
                "MARKETING_VERSION": "2.3",
            ])

        #expect(settings.generatedPlist.enabled)
        #expect(settings.plist.infoPlist == "App/Info.plist")
        #expect(settings.plist.launch == "LaunchScreen")
        #expect(settings.plist.storyboard == "Main")
        #expect(settings.generatedPlist.currentProjectVersion == "42")
        #expect(settings.generatedPlist.marketingVersion == "2.3")
    }

    @Test
    func buildSettingsPlatformHelpersReadDeploymentTargets() {
        let settings = Xcode.BuildSettings(
            name: "Release",
            setting: [
                "IPHONEOS_DEPLOYMENT_TARGET": "16.0",
                "MACOSX_DEPLOYMENT_TARGET": "14.0",
                "WATCHOS_DEPLOYMENT_TARGET": "10.0",
            ])

        #expect(settings.platform.iOS == "16.0")
        #expect(settings.platform.macOS == "14.0")
        #expect(settings.platform.tvOS == nil)
        #expect(
            settings.platform.deploymentTargets ==
                ["iOS": "16.0", "macOS": "14.0", "watchOS": "10.0"])
    }

    @Test
    func visionOSIsReadFromSDKRootAndDeploymentTarget() {
        let native = Xcode.BuildSettings(
            name: "Debug",
            setting: ["SDKROOT": "xros", "XROS_DEPLOYMENT_TARGET": "1.0"])
        #expect(native.platform.resolvedSDK == .visionOS)
        #expect(native.platform.visionOS == "1.0")
        #expect(native.platform.deploymentTargets == ["visionOS": "1.0"])

        let multiplatform = Xcode.BuildSettings(
            name: "Debug",
            setting: [
                "SDKROOT": "auto",
                "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator xros xrsimulator",
                "IPHONEOS_DEPLOYMENT_TARGET": "16.2",
                "XROS_DEPLOYMENT_TARGET": "1.0",
            ])
        #expect(multiplatform.platform.resolvedSDK == .iOS)
        #expect(multiplatform.platform.supportedPlatforms.contains(.visionOS))
    }

    @Test
    func buildSettingsPlatformHelpersReadAppleFamiliesLiteral() {
        let settings = Xcode.BuildSettings(
            name: "Release",
            setting: [
                "TARGETED_DEVICE_FAMILY": "1 2",
            ])

        #expect(settings.platform.deviceFamily.map(\.code) == ["iphone", "ipad"])
        #expect(settings.platform.appleFamiliesLiteral == #"["iphone", "ipad"]"#)
    }

    @Test
    func buildSettingsMetadataHelpersReadExpectedKeys() {
        let settings = Xcode.BuildSettings(
            name: "Release",
            setting: [
                "PRODUCT_BUNDLE_IDENTIFIER": "com.example.app",
                "PRODUCT_MODULE_NAME": "ExampleModule",
                "PRODUCT_NAME": "ExampleApp",
                "DEVELOPMENT_TEAM": "TEAM123",
                "CODE_SIGN_STYLE": "Automatic",
                "CODE_SIGN_IDENTITY": "Apple Development",
            ])

        #expect(settings.metadata.bundleID == "com.example.app")
        #expect(settings.metadata.moduleName == "ExampleModule")
        #expect(settings.metadata.productName == "ExampleApp")
        #expect(settings.metadata.developmentTeam == "TEAM123")
        #expect(settings.metadata.codeSignStyle == "Automatic")
        #expect(settings.metadata.codeSignIdentity == "Apple Development")
    }

    @Test
    func buildSettingsResolveNestedVariables() {
        let settings = Xcode.BuildSettings(
            name: "Release",
            setting: [
                "TARGET_NAME": "iina",
                "PRODUCT_BUNDLE_IDENTIFIER": "com.colliderli.$(TARGET_NAME)",
            ])

        #expect(settings.metadata.bundleID == "com.colliderli.iina")
    }

    @Test
    func assetCatalogReadsAlternateIconsAndIncludeAllFlag() {
        let settings = Xcode.BuildSettings(
            name: "Release",
            setting: [
                "EXTRA_ICON": "Dark Mode",
                "ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES":
                    #"$(inherited) Pride "$(EXTRA_ICON)" 'Tinted Icon' Plain"#,
                "ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS": "YES",
            ])

        #expect(settings.assetCatalog.alternateAppIconNames == ["Pride", "Dark Mode", "Tinted Icon", "Plain"])
        #expect(settings.assetCatalog.includeAllAppIconAssets == true)
    }

    @Test
    func assetCatalogDistinguishesAbsentFromExplicitlyDisabledIcons() {
        let absent = Xcode.BuildSettings(name: "Release", setting: [:])
        #expect(absent.assetCatalog.alternateAppIconNames == nil)
        #expect(absent.assetCatalog.includeAllAppIconAssets == nil)

        let disabled = Xcode.BuildSettings(
            name: "Release",
            setting: [
                "ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES": "",
                "ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS": "NO",
            ])
        #expect(disabled.assetCatalog.alternateAppIconNames == [])
        #expect(disabled.assetCatalog.includeAllAppIconAssets == false)
    }

    @Test
    func generatedPlistPreservesExtensionDisplayName() throws {
        let settings = Xcode.BuildSettings(
            name: "Release",
            setting: [
                "GENERATE_INFOPLIST_FILE": "YES",
                "INFOPLIST_KEY_CFBundleDisplayName": "Ice Cubes",
            ])
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict>
        \(settings.generatedPlist.entries.joined(separator: "\n"))
        </dict></plist>
        """
        let plist = try #require(
            PropertyListSerialization.propertyList(from: Data(xml.utf8), format: nil) as? [String: Any])

        #expect(plist["CFBundleDisplayName"] as? String == "Ice Cubes")
    }

    @Test
    func buildSettingsPlistEntriesRenderCommonInfoPlistKeys() {
        let settings = Xcode.BuildSettings(
            name: "Release",
            setting: [
                "GENERATE_INFOPLIST_FILE": "YES",
                "INFOPLIST_KEY_UILaunchStoryboardName": "LaunchScreen",
                "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft",
                "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents": "YES",
            ])

        let plist = settings.generatedPlist.entries.joined(separator: "\n")

        #expect(plist.contains("<key>UILaunchStoryboardName</key>"))
        #expect(plist.contains("<string>LaunchScreen</string>"))
        #expect(plist.contains("<key>UISupportedInterfaceOrientations</key>"))
        #expect(plist.contains("<string>UIInterfaceOrientationPortrait</string>"))
        #expect(plist.contains("<string>UIInterfaceOrientationLandscapeLeft</string>"))
        #expect(plist.contains("<key>UIApplicationSupportsIndirectInputEvents</key>"))
        #expect(plist.contains("<true/>"))
    }

    @Test(arguments: [
        (#"-ObjC $(inherited)  -lz"#, ["-ObjC", "-lz"]),
        (#""$(SRCROOT)/Vendor Dir" other"#, ["$(SRCROOT)/Vendor Dir", "other"]),
        (#"$(SRCROOT)/"Vendor Dir"/include"#, ["$(SRCROOT)/Vendor Dir/include"]),
        (#"MESSAGE='"two words"'"#, [#"MESSAGE="two words""#]),
        (#""-DQUOTE=\"a b\"""#, [#"-DQUOTE="a b""#]),
        (#""keep\n""#, [#"keep\n"#]),
        (#"Vendor\ Dir 'it''s'"#, ["Vendor Dir", "its"]),
        ("""
        "" '' x
        """, ["x"]),
    ])
    func listSettingsAreReadAsShellWords(value: String, words: [String]) {
        #expect(Xcode.BuildSettings.words(value) == words)
    }

    @Test
    func quotedListSettingsKeepTheirSpaces() {
        let settings = Xcode.BuildSettings(
            name: "Debug",
            setting: [
                "HEADER_SEARCH_PATHS": #"$(inherited) "Vendor Dir/include""#,
                "USER_HEADER_SEARCH_PATHS": #"'User Headers'"#,
                "GCC_PREPROCESSOR_DEFINITIONS": #"$(inherited) MESSAGE='"two words"' PLAIN=1"#,
                "OTHER_LDFLAGS": #"-Xlinker "-sectcreate" -Xlinker "Linker Input/data.bin""#,
            ])

        #expect(settings.headerSearchPaths == ["Vendor Dir/include", "User Headers"])
        #expect(settings.preprocessorDefinitions == [#"MESSAGE="two words""#, "PLAIN=1"])
        #expect(settings.otherLinkerFlags == ["-Xlinker", "-sectcreate", "-Xlinker", "Linker Input/data.bin"])
    }
}
