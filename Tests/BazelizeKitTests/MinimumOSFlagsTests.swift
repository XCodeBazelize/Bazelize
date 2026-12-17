import BasicContainers
import PathKit
import Testing
import Xcode
@testable import BazelizeKit

/// The deployment target Bazel builds everything outside a bundle rule at, and the
/// `--config` a project's build configurations become.
struct MinimumOSFlagsTests {
    private static let defaultFlag = "build --define=apple.incompatible.objc_framework_propagate_modulemap=true"

    /// A target is noncopyable, so it is built where it is put into the project.
    private func target(_ name: String, _ settings: [String: String]) -> Xcode.Target {
        .init(
            name: name,
            productName: name,
            productType: .framework,
            preferConfig: nil,
            configs: ["Debug": .init(name: "Debug", setting: settings)],
            metadata: .init(
                bundleID: nil,
                moduleName: nil,
                infoPlist: nil,
                entitlements: nil,
                deploymentTargets: [:],
                codeSign: .init(developmentTeam: nil, codeSignStyle: nil, codeSignIdentity: nil)),
            buildPhases: [],
            files: .init(sources: [], headers: [], resources: [], frameworks: [], copyFiles: [], others: []),
            dependencies: .init(
                targets: [],
                packageProducts: [],
                frameworks: [],
                sdkDylibs: [],
                sdkFrameworks: [],
                sdkFrameworkSearchPaths: [],
                weakSDKFrameworks: []))
    }

    /// What `config.bazelrc` says for a project whose targets have these build settings.
    private func lines(
        _ targets: [[String: String]],
        configs: [String] = [],
        packages: SwiftPM.Deployment.Floors = [:])
        -> [String]
    {
        var array = UniqueArray<Xcode.Target>()
        for (index, settings) in targets.enumerated() {
            array.append(target("T\(index)", settings))
        }
        let project = Xcode.Project(
            name: "Example",
            workspacePath: "/tmp",
            projectPath: "/tmp/Example.xcodeproj",
            preferConfig: nil,
            configs: Dictionary(uniqueKeysWithValues: configs.map { ($0, Xcode.BuildSettings(name: $0, setting: [:])) }),
            packages: .init(remote: [], local: []),
            targets: array)

        var bazelrc = Bazel.BazelRC(Path("/tmp"))
        bazelrc.setup(project: project, packages: packages, deployment: .init(project: [:]))
        return bazelrc.code.components(separatedBy: "\n")
    }

    private func minimumOS(_ lines: [String]) -> [String] {
        lines.filter { $0.contains("_minimum_os=") || $0.contains("--minimum_os_version=") }
    }

    @Test
    func theHighestVersionAnyTargetDeclaresWins() {
        let flags = minimumOS(lines([
            ["IPHONEOS_DEPLOYMENT_TARGET": "15.0"],
            ["IPHONEOS_DEPLOYMENT_TARGET": "16.2"],
            ["IPHONEOS_DEPLOYMENT_TARGET": "13.0"],
        ]))

        #expect(flags == ["build --ios_minimum_os=16.2"])
    }

    @Test(arguments: [
        (["9.0", "16.2"], "16.2"),
        (["16.2", "9.0"], "16.2"),
        (["16.9", "16.10"], "16.10"),
        (["16.10", "16.9"], "16.10"),
        (["15.0", "15.0.1"], "15.0.1"),
        (["8", "15"], "15"),
    ])
    func versionsAreComparedByNumberNotByText(declared: [String], highest: String) {
        let targets = declared.map { ["MACOSX_DEPLOYMENT_TARGET": $0] }

        #expect(minimumOS(lines(targets)) == ["build --macos_minimum_os=\(highest)"])
    }

    @Test
    func eachPlatformGetsItsOwnFlagInAFixedOrder() {
        let flags = minimumOS(lines([
            [
                "XROS_DEPLOYMENT_TARGET": "2.0",
                "WATCHOS_DEPLOYMENT_TARGET": "9.0",
                "TVOS_DEPLOYMENT_TARGET": "17.0",
                "MACOSX_DEPLOYMENT_TARGET": "13.0",
                "IPHONEOS_DEPLOYMENT_TARGET": "16.2",
            ],
        ]))

        #expect(flags == [
            "build --ios_minimum_os=16.2",
            "build --macos_minimum_os=13.0",
            "build --tvos_minimum_os=17.0",
            "build --watchos_minimum_os=9.0",
            "build --minimum_os_version=2.0",
        ])
    }

    @Test
    func visionOSUsesTheGenericFlagOnlyWhenAProjectTargetsIt() {
        #expect(minimumOS(lines([["XROS_DEPLOYMENT_TARGET": "1.0"], ["XROS_DEPLOYMENT_TARGET": "2.1"]]))
            == ["build --minimum_os_version=2.1"])
        #expect(minimumOS(lines([["IPHONEOS_DEPLOYMENT_TARGET": "16.0"]])) == ["build --ios_minimum_os=16.0"])
    }

    @Test
    func aPlatformNoTargetDeclaresHasNoFlag() {
        #expect(minimumOS(lines([["IPHONEOS_DEPLOYMENT_TARGET": "16.0"]])) == ["build --ios_minimum_os=16.0"])
        #expect(minimumOS(lines([[:]])).isEmpty)
        #expect(minimumOS(lines([])).isEmpty)
    }

    @Test
    func thePackageGraphsFloorFillsInWhereNoTargetDeclares() {
        let flags = minimumOS(lines(
            [["IPHONEOS_DEPLOYMENT_TARGET": "16.0"]],
            packages: [.iOS: "17.0", .macOS: "14.0"]))

        /// The project decides where it has an answer; the graph only fills the gaps.
        #expect(flags == ["build --ios_minimum_os=16.0", "build --macos_minimum_os=14.0"])
    }

    @Test
    func aGraphHandedInDirectlyHasNoTargetsAndUsesItsOwnFloor() {
        let flags = minimumOS(lines([], packages: [.iOS: "15.0", .watchOS: "9.0"]))

        #expect(flags == ["build --ios_minimum_os=15.0", "build --watchos_minimum_os=9.0"])
    }

    @Test
    func theDefaultsComeFirstThenTheFlagsThenTheModes() {
        let all = lines([["IPHONEOS_DEPLOYMENT_TARGET": "16.0"]], configs: ["Release", "Debug"])

        #expect(all == [
            Self.defaultFlag,
            "build --ios_minimum_os=16.0",
            "build:Debug --//:mode=Debug",
            "build:Release --//:mode=Release",
        ])
    }

    @Test
    func aProjectWithNothingToSayStillCarriesTheDefault() {
        #expect(lines([]) == [Self.defaultFlag])
    }
}
