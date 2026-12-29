import Testing
@testable import Xcode

/// Expected arguments are what Xcode 27.2's `MetalCompiler.xcspec` produces
/// for the same settings.
struct MetalSettingsTests {
    private static let fast = ["-fmetal-math-mode=fast", "-fmetal-math-fp32-functions=fast"]

    @Test(arguments: [
        ([:], fast),
        (["MTL_FAST_MATH": "YES"], fast),
        (["MTL_FAST_MATH": "NO"], ["-fmetal-math-mode=safe", "-fmetal-math-fp32-functions=precise"]),
        (
            ["MTL_FAST_MATH": "NO", "MTL_MATH_MODE": "RELAXED"],
            ["-fmetal-math-mode=relaxed", "-fmetal-math-fp32-functions=precise"]),
        (["MTL_MATH_MODE": "UseLanguageDefault", "MTL_MATH_FP32_FUNCTIONS": "UseLanguageDefault"], []),
    ])
    func mathModeFollowsFastMathUnlessStated(setting: [String: String], expected: [String]) {
        let settings = Xcode.BuildSettings(name: "Debug", setting: setting)
        #expect(settings.metal.compilerFlags(includes: []) == expected)
        #expect(settings.metal.unsupported.isEmpty)
    }

    @Test(arguments: [
        ("macosx", "Metal24", ["-std=macos-metal2.4"]),
        ("iphoneos", "Metal24", ["-std=ios-metal2.4"]),
        ("iphoneos", "iOSMetal10", ["-std=ios-metal1.0"]),
        ("macosx", "Metal41", ["-std=metal4.1"]),
        ("macosx", "UseDeploymentTarget", []),
    ])
    func languageRevisionNamesTheDialectBeforeMetal3(sdk: String, revision: String, expected: [String]) {
        let settings = Xcode.BuildSettings(
            name: "Debug",
            setting: [
                "SDKROOT": sdk,
                "MTL_LANGUAGE_REVISION": revision,
                "MTL_MATH_MODE": "UseLanguageDefault",
                "MTL_MATH_FP32_FUNCTIONS": "UseLanguageDefault",
            ])
        #expect(settings.metal.compilerFlags(includes: []) == expected)
    }

    @Test
    func everySettingTakesXcodesPlaceInTheCommandLine() {
        let settings = Xcode.BuildSettings(
            name: "Debug",
            setting: [
                "MTL_ENABLE_DEBUG_INFO": "INCLUDE_SOURCE",
                "MTL_PREPROCESSOR_DEFINITIONS": #"$(inherited) NAME="two words" FLAG"#,
                "MTL_TREAT_WARNINGS_AS_ERRORS": "YES",
                "MTL_IGNORE_WARNINGS": "YES",
                "MTL_ENABLE_MODULES": "NO",
                "MTL_LANGUAGE_REVISION": "Metal32",
                "MTL_COMPILER_FLAGS": "-Wno-unused -include Prefix.h",
                "MTL_OPTIMIZATION_LEVEL": "s",
            ])

        #expect(settings.metal.compilerFlags(includes: ["Targets/App/Sources/Shared"]) == [
            "-gline-tables-only", "-frecord-sources",
            "-ITargets/App/Sources/Shared",
            "-DNAME=two words", "-DFLAG",
            "-Werror", "-w",
        ] + Self.fast + [
            "-fmodules=none",
            "-std=metal3.2",
            "-Wno-unused", "-include", "Prefix.h",
            "-Os",
        ])
    }

    @Test
    func valuesNoXcodeFlagStandsForAreReported() {
        let settings = Xcode.BuildSettings(
            name: "Debug",
            setting: [
                "MTL_ENABLE_DEBUG_INFO": "MAYBE",
                "MTL_LANGUAGE_REVISION": "MetalNext",
                "MTLLINKER_FLAGS": "-L/tmp",
            ])

        #expect(settings.metal.unsupported == [
            "MTL_ENABLE_DEBUG_INFO = MAYBE is not a value Xcode 27.2 defines",
            "MTL_LANGUAGE_REVISION = MetalNext is not a value Xcode 27.2 defines",
            "MTLLINKER_FLAGS (-L/tmp) is left out: apple_metal_library compiles and links in one call and passes no flag to the link step alone",
        ])
        #expect(settings.metal.compilerFlags(includes: []) == Self.fast)
    }
}
