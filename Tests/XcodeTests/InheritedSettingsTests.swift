import Foundation
import PathKit
import Testing
import Xcode
import XcodeLoader
@testable import BazelizeKit

/// `fixture/Inherited` writes a setting at each level Xcode stacks: the
/// project's base `.xcconfig`, the project, the `Inherits` target's base
/// `.xcconfig`, and the target. Each `PROBE_` setting is one case of how a
/// level is placed over the one below it.
///
/// The expected values are what `xcodebuild -showBuildSettings` prints for the
/// fixture under Xcode 27.2, and the fixture's sources do not compile, in Xcode
/// or in the generated workspace, unless the definitions and search paths
/// below reach the compiler.
struct InheritedSettingsTests {
    private static var fixture: Path {
        Path(#filePath).parent().parent().parent() + "fixture/Inherited"
    }

    @Test(arguments: [
        /// Every level, from the project's `.xcconfig` up.
        ("PROBE_CHAIN", "PROJECT_XCCONFIG PROJECT TARGET_XCCONFIG TARGET"),
        /// The target's `.xcconfig` silent: the target is over the project.
        ("PROBE_TARGET_SKIPS_XCCONFIG", "PROJECT TARGET"),
        /// The target silent: its `.xcconfig` is over the project.
        ("PROBE_TARGET_XCCONFIG_ONLY", "PROJECT TARGET_XCCONFIG"),
        /// Nothing at the project: the target is over its `.xcconfig`.
        ("PROBE_TARGET_LEVEL", "TARGET_XCCONFIG TARGET"),
        /// Every marker, wherever it is.
        ("PROBE_ORDER", "A PROJECT B PROJECT"),
        ("PROBE_BRACE", "PROJECT TARGET"),
        /// No marker, an empty value, or no value at all.
        ("PROBE_REPLACE", "TARGET"),
        ("PROBE_PROJECT_REPLACE", "PROJECT"),
        ("PROBE_EMPTY", ""),
        ("PROBE_EMPTY_SEEN", "[]"),
        ("PROBE_UNSET", "PROJECT"),
        ("PROBE_NOTHING_BELOW", " TARGET"),
        /// Within an `.xcconfig`: an include, a reassignment, and an include
        /// after the assignments it overrides.
        ("PROBE_INCLUDED", "BASE PROJECT_XCCONFIG"),
        ("PROBE_REASSIGNED", "ONE TWO"),
        ("PROBE_LATE_INCLUDE", "LATE"),
        ("PROBE_INCLUDE_INHERITS", "FIRST LATE"),
    ])
    func eachLevelIsPlacedOverTheOneBelowAsXcodeDoes(key: String, xcode: String) async throws {
        let settings = try await settings(of: "Inherits")
        #expect(settings[key] == xcode)
    }

    @Test
    func listSettingsKeepEveryLevelInXcodesOrder() async throws {
        let settings = try await settings(of: "Inherits")
        #expect(settings.preprocessorDefinitions == [
            "PROJECT_XCCONFIG=1", "PROJECT=1", "TARGET_XCCONFIG=1", "TARGET=1", #"QUOTED="two words""#,
        ])
        #expect(settings.headerSearchPaths.map { Path($0).lastComponent } == ["Project Headers", "Target Headers"])
        #expect(settings.metal.headerSearchPaths.map { Path($0).lastComponent } == ["Metal Headers"])
    }

    @Test
    func aTargetValueWithoutInheritedReplacesTheProjects() async throws {
        let settings = try await settings(of: "Replaces")
        #expect(settings.preprocessorDefinitions == ["TARGET_ONLY=1"])
    }

    @Test
    func generatedRulesCompileWithWhatEveryLevelSays() async throws {
        let output = Path(NSTemporaryDirectory()) + UUID().uuidString
        defer { try? output.delete() }
        let kit = try await Kit(Self.fixture + "Inherited.xcodeproj", "Release", outputPath: output)
        try await kit.run()

        let inherits: String = try (output + "Targets/Inherits/BUILD").read()
        for line in [
            #""-DPROJECT_XCCONFIG=1","#, #""-DPROJECT=1","#, #""-DTARGET_XCCONFIG=1","#, #""-DTARGET=1","#,
            #""Sources/Inherits/Project Headers","#, #""Sources/Inherits/Target Headers","#,
            #""-ITargets/Inherits/Sources/Inherits/Metal Headers","#,
        ] {
            #expect(inherits.contains(line), "\(line) is missing from Targets/Inherits/BUILD")
        }
        let defines: String = try (output + "Targets/Inherits/Generated/BazelizeDefines.h").read()
        #expect(defines.contains(#"#define QUOTED "two words""#))

        let replaces: String = try (output + "Targets/Replaces/BUILD").read()
        #expect(replaces.contains(#""-DTARGET_ONLY=1","#))
        #expect(!replaces.contains("-DPROJECT"))
    }

    private func settings(of target: String) async throws -> Xcode.BuildSettings {
        let project = try await Xcode.Project.load(path: Self.fixture + "Inherited.xcodeproj", preferConfig: "Release")
        let index = try #require(project.targets.indices.first { project.targets[$0].name == target })
        return project.targets[index].selectedSettings
    }
}
