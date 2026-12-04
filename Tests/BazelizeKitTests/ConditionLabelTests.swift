import Testing
@testable import BazelizeKit

/// The labels a generated `select` keys on, and the groups that have to be
/// written beside them for a condition naming several platforms or traits.
struct ConditionLabelTests {
    private let packages = PluginSwiftPM.packagesDirectory

    @Test(arguments: [
        ("Pkg", "Trait", "trait_Pkg_Trait"),
        ("my-pkg", "Fast.Mode", "trait_my_pkg_Fast_Mode"),
        ("a b", "c/d", "trait_a_b_c_d"),
        ("Pkg_1", "T2", "trait_Pkg_1_T2"),
    ])
    func aFlagNameKeepsOnlyWhatALabelAllows(package: String, trait: String, expected: String) {
        #expect(SwiftPM.Generator.flagName(package: package, trait: trait) == expected)
    }

    @Test
    func noPlatformMeansNoCondition() {
        #expect(SwiftPMFixture.generator().platformCondition([]) == nil)
    }

    @Test(arguments: ["linux", "Linux", "LINUX"])
    func aStandardPlatformIsAnOSConstraint(name: String) {
        let generator = SwiftPMFixture.generator()

        #expect(generator.platformCondition([name]) == "@platforms//os:linux")
        #expect(generator.platformGroups.isEmpty)
    }

    @Test
    func severalPlatformsAreAlternativesInOneGroup() {
        let generator = SwiftPMFixture.generator()

        let label = generator.platformCondition(["macos", "linux"])

        #expect(label == "//\(packages):swiftpm_platform_linux_or_macos")
        #expect(
            generator.platformGroups["swiftpm_platform_linux_or_macos"]
                == ["//\(packages):swiftpm_platform_macos", "@platforms//os:linux"])
    }

    @Test
    func aPlatformNamedTwiceIsOneAlternative() {
        let generator = SwiftPMFixture.generator()

        #expect(generator.platformCondition(["linux", "LINUX"]) == "@platforms//os:linux")
    }

    @Test
    func iOSIsADeviceOrASimulatorNotCatalyst() {
        let generator = SwiftPMFixture.generator()

        let label = generator.platformCondition(["ios"])

        #expect(label == "//\(packages):swiftpm_platform_ios")
        #expect(
            generator.platformGroups["swiftpm_platform_ios"]
                == ["//\(packages):swiftpm_platform_ios_device", "//\(packages):swiftpm_platform_ios_simulator"])
        #expect(
            generator.conditionGroups["swiftpm_platform_ios_device"]
                == ["@platforms//os:ios", "@apple_support//constraints:device"])
        #expect(
            generator.conditionGroups["swiftpm_platform_ios_simulator"]
                == ["@platforms//os:ios", "@apple_support//constraints:simulator"])
    }

    /// Bazel builds Catalyst with the macOS toolchain, so the OS constraint holds
    /// in both and the Catalyst flag is what tells them apart.
    @Test
    func catalystIsMacOSWithTheCatalystFlagOn() {
        let generator = SwiftPMFixture.generator()

        let label = generator.platformCondition(["macCatalyst"])

        #expect(label == "//\(packages):swiftpm_platform_maccatalyst")
        #expect(
            generator.conditionGroups["swiftpm_platform_maccatalyst"]
                == ["@platforms//os:macos", "//tools:catalyst_on"])
    }

    @Test
    func macOSIsMacOSWithTheCatalystFlagOff() {
        let generator = SwiftPMFixture.generator()

        let label = generator.platformCondition(["macos"])

        #expect(label == "//\(packages):swiftpm_platform_macos")
        #expect(
            generator.conditionGroups["swiftpm_platform_macos"]
                == ["@platforms//os:macos", "//tools:catalyst_off"])
    }

    @Test(arguments: [
        ("13.0", "10.15"),
        ("13.1", "10.15"),
        ("14.0", "11.0"),
        ("16.2", "13.2"),
        ("18.4", "15.4"),
        ("26.0", "26.0"),
    ])
    func aCatalystDeploymentTargetIsTheMacOSReleaseItShips(iOS: String, macOS: String) {
        #expect(Target.catalystMacOSVersion(iOS: iOS) == macOS)
    }

    @Test
    func aPlatformWithNoConstraintStaysFalseAndIsReportedOnce() {
        let generator = SwiftPMFixture.generator()

        let first = generator.platformCondition(["plan9"])
        let second = generator.platformCondition(["plan9"])

        #expect(first == "//\(packages):swiftpm_unsupported_platform")
        #expect(second == first)
        #expect(generator.unsupportedPlatforms == ["plan9"])
        #expect(generator.notes.count == 1)
        #expect(generator.notes.first?.contains("plan9") == true)
    }

    @Test
    func noTraitMeansNoCondition() throws {
        let generator = SwiftPMFixture.generator()

        #expect(try generator.traitCondition([], in: SwiftPMFixture.package()) == nil)
    }

    @Test
    func oneTraitIsItsOwnSetting() throws {
        let generator = SwiftPMFixture.generator()

        let label = try generator.traitCondition(["Fast"], in: SwiftPMFixture.package())

        #expect(label == "//\(packages):trait_Example_Fast_on")
        #expect(generator.traitGroups.isEmpty)
    }

    @Test
    func severalTraitsAreAlternativesWhateverOrderTheyComeIn() throws {
        let package = try SwiftPMFixture.package()
        let generator = SwiftPMFixture.generator()

        let label = generator.traitCondition(["Slow", "Fast", "Mid"], in: package)

        #expect(label == "//\(packages):trait_Example_Fast_or_2_more")
        #expect(
            generator.traitGroups["trait_Example_Fast_or_2_more"]
                == ["trait_Example_Fast_on", "trait_Example_Mid_on", "trait_Example_Slow_on"])
        #expect(generator.traitCondition(["Mid", "Fast", "Slow"], in: package) == label)
    }

    @Test
    func aConditionOnNothingIsNoCondition() throws {
        let generator = SwiftPMFixture.generator()

        #expect(try generator.settingCondition(nil, in: SwiftPMFixture.package()) == nil)

        let empty = try SwiftPMFixture.decode(
            SwiftPM.SettingCondition.self,
            #"{"platformNames": [], "traits": [], "config": null}"#)
        #expect(try generator.settingCondition(empty, in: SwiftPMFixture.package()) == nil)
    }

    @Test
    func aConditionOnOneThingIsThatThing() throws {
        let generator = SwiftPMFixture.generator()
        let condition = try SwiftPMFixture.decode(
            SwiftPM.SettingCondition.self,
            #"{"platformNames": ["linux"]}"#)

        #expect(try generator.settingCondition(condition, in: SwiftPMFixture.package()) == "@platforms//os:linux")
    }

    @Test
    func aPlatformAndATraitHaveToMatchTogether() throws {
        let package = try SwiftPMFixture.package()
        let generator = SwiftPMFixture.generator()
        let condition = try SwiftPMFixture.decode(
            SwiftPM.SettingCondition.self,
            #"{"platformNames": ["linux"], "traits": ["Fast"]}"#)

        let label = generator.settingCondition(condition, in: package)

        #expect(label == "//\(packages):condition_Example_platform_linux_and_trait_Fast")
        #expect(
            generator.conditionGroups["condition_Example_platform_linux_and_trait_Fast"]
                == ["@platforms//os:linux", "//\(packages):trait_Example_Fast_on"])
    }
}
