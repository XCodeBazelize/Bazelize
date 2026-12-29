//
//  Kit.swift
//
//
//  Created by Yume on 2022/4/29.
//

import Commands
import SwiftPMLoader
import Util
import XcodeLoader

// MARK: - Kit

public final class Kit {
    let project: Project
    let outputRoot: Path
    let configuration: BazelizeConfiguration
    let deployment: SwiftPM.Deployment
    private let sdkFrameworkNames: [String: Set<String>]
    private let cacheRCPath: Path

    private lazy var layout = Bazel.Layout(output: outputRoot)
    lazy var version = Bazel.Version(outputRoot)
    lazy var module = Bazel.Module(outputRoot, hasConfigurations: project.config?.isEmpty == false)
    lazy var build = Bazel.RootBuild(outputRoot)
    lazy var config = Bazel.BazelRC(outputRoot)
    lazy var rootRC = Bazel.RootRC(outputRoot)
    lazy var prebuilt = Bazel.PrebuiltBuild(outputRoot)
    lazy var assetSymbols = Bazel.AssetSymbols(outputRoot)
    lazy var appleSimulatorTest = Bazel.AppleSimulatorTest(outputRoot)
    lazy var dynamicLibrary = Bazel.DynamicLibrary(outputRoot)
    lazy var macCatalystTransition = Bazel.MacCatalystTransition(outputRoot)
    lazy var macCatalystUnitTest = Bazel.MacCatalystUnitTest(outputRoot)
    lazy var macCatalystApplication = Bazel.MacCatalystApplication(outputRoot)
    lazy var targetsBuild = project.targets.indices.map { index in
        Bazel.TargetBuild(outputRoot, project.targets[index], at: index)
    }

    private lazy var pluginSPM = PluginSwiftPM(self)

    lazy var builtinPlugins: [PluginBuiltin] = [
        PluginBuildifier(self),
        PluginGitRepository(self),
        pluginSPM,
        PluginApple(self),
        PluginSwift(self),
        PluginXcodeProj(self),
        PluginSubprocess(self),
        PluginPlistFragment(self),
        PluginLinker(self),
    ]

    // MARK: Lifecycle

    public init(
        _ projPath: Path,
        _ preferConfig: String?,
        outputPath: Path? = nil,
        configuration: BazelizeConfiguration = .default) async throws
    {
        self.configuration = configuration
        project = try await Project.load(path: projPath, preferConfig: preferConfig)
        outputRoot = outputPath ?? Path(project.workspacePath)
        cacheRCPath = outputRoot + "cache.bazelrc"
        sdkFrameworkNames = try await SDKFrameworks.load(project: project)
        deployment = try await SwiftPM.Deployment.of(project)

        try await pluginSPM.loadPackageNames(projPath: projPath)
    }

    func availableFrameworks(for target: borrowing Target) -> Set<String> {
        sdkFrameworkNames[SDKFrameworks.sdkName(for: target.platformSDK)] ?? []
    }

    func minimumOS(for target: borrowing Target, platform: SwiftPM.ApplePlatform) -> String? {
        deployment.minimumOS(for: target, platform: platform)
    }

    // MARK: Public

    /// Notes the run has for the user, collected while the package rules were
    /// generated.
    public private(set) var packageTips: [String] = []

    /// Notes about reading the package graph itself, kept apart so the notes
    /// the rules produced can be replaced without losing them.
    private var workspaceTips: [String] = []

    /// Notes about the project's own targets, collected while their rules were
    /// written.
    public private(set) var projectTips: [String] = []

    /// Something a caller has to be told: where the generated build differs
    /// from what the project asked for, and why. It is logged where a run is
    /// watched, and printed at the end of one — a target that is not generated
    /// is found here rather than in whatever fails to link it.
    final func note(_ message: String) {
        Log.codeGenerate.warning("\(message, privacy: .public)")
        projectTips.append(message)
    }

    /// The generator that wrote the package rules, kept for the step that runs
    /// their build tool plugins once the workspace is complete.
    private var packageGenerator: SwiftPM.Generator?

    /// Which libraries carry an App Intents hint, decided once the package
    /// graph is known and read by the rules of both packages and targets.
    private(set) var appIntentHints = IntentDetection.Hints.none

    /// Whether a run ends by running the workspace's build tool plugins, which
    /// is what every real run does.
    ///
    /// The generated workspace snapshots turn it off. They record the rules a
    /// run writes, and running the plugins would have them start a Bazel build
    /// in a throwaway directory — a fresh output base, a download of every
    /// module and a server left behind, per test. What the plugins produce is
    /// covered where it belongs, by the fixture lanes that build and test the
    /// generated workspaces.
    var runsBuildToolPlugins = true

    public final func run() async throws {
        defer { tips() }

        for index in project.targets.indices {
            for phase in project.targets[index].buildPhases where phase.type == "Run Script" {
                let name = phase.name ?? phase.type
                note("""
                \(project.targets[index].name) has Run Script phase "\(name)", which is not translated.
                See https://github.com/XCodeBazelize/Bazelize#run-script-build-phases.
                """)
            }
        }
        noteRemovedLinkerFlags()

        try generate()
        /// Which package a product belongs to is the resolved graph's answer,
        /// so the rules that name one are written once the packages have been
        /// resolved — everything those rules need besides that is already in
        /// the project.
        try await generateSwiftPackages()
        try generateTargetBuild()
        /// The workspace is complete here, which is what `//:plugins` needs to
        /// build the host, the plugins and their tools.
        try await runBuildToolPlugins()
    }
}

extension Kit {
    private final func tips() {
        builtinPlugins.compactMap(\.tip).forEach { tip in
            print(tip)
        }

        if !projectTips.isEmpty {
            print("# Targets")
            projectTips.forEach { tip in
                print(tip)
            }
        }

        if !packageTips.isEmpty {
            print("# Swift packages")
            packageTips.forEach { tip in
                print(tip)
            }
        }
    }

    /// Every configuration whose `OTHER_LDFLAGS` selects ld64, one note per
    /// target and flag.
    private final func noteRemovedLinkerFlags() {
        for index in project.targets.indices {
            let configs = project.targets[index].configs
            var configurations: [String: [String]] = [:]
            for name in configs.keys.sorted() {
                for flag in RemovedLinker.flags(in: configs[name]?.otherLinkerFlags ?? []) {
                    configurations[flag, default: []].append(name)
                }
            }
            for (flag, names) in configurations.sorted(by: { $0.key < $1.key }) {
                note(RemovedLinker.note(
                    project.targets[index].name,
                    flag: flag,
                    setting: "OTHER_LDFLAGS (\(names.joined(separator: ", ")))"))
            }
        }
    }
}

// MARK: - Swift packages
extension Kit {
    /// Rules for the packages the project depends on, generated from their
    /// manifests instead of by `rules_swift_package_manager`.
    private final func generateSwiftPackages() async throws {
        let locals = project.packages.local.map { local in
            project.workspaceRoot + local.relativePath
        }
        let workspace = try await SwiftPM.loadWorkspace(
            output: outputRoot,
            root: project.packageRoot,
            locals: locals)

        let generator = SwiftPM.Generator(
            output: outputRoot,
            workspace: workspace,
            deployment: deployment)
        pluginSPM.packageDirectoryByProduct = generator.workspace.packageDirectoryByProduct
        /// Which packages this run writes rules for: a product traced to
        /// anything else is a label nothing declares. Known before any rule
        /// is written, which is when App Intents hints follow the products a
        /// target links.
        pluginSPM.generatedPackageDirectories = Set(generator.workspace.packages.map(\.directory))
        appIntentHints = try await resolveAppIntentHints(packages: generator)
        generator.appIntentHints = appIntentHints
        appIntentHints.notes.forEach(note)
        try await generator.generate(locals: locals)
        packageGenerator = generator
        workspaceTips = generator.workspace.notes
        packageTips = workspaceTips + generator.notes
        /// A project decides its own deployment target, and a package that asks
        /// for more than it provides is reported rather than allowed to raise
        /// everything else. A package handed in directly has no project targets
        /// to read, and then the graph's own floor is the only answer there is.
        let packageFloors = generator.deployment.sdk.merging(generator.workspace.deploymentFloors) { _, declared in declared }
        try generateConfig(packages: project.targets.isEmpty ? packageFloors : [:])

        let count = generator.workspace.packages.count
        Log.codeGenerate.info("Generate \(count, privacy: .public) Swift packages")
    }

    /// Runs the build tool plugins of the packages this project owns, the way
    /// the workspace runs them: `bazel run //:plugins`.
    ///
    /// A target compiles what its plugin generates, so a workspace whose
    /// plugins have never run is a workspace that does not build. Bazel builds
    /// the host, the plugins and their tools from the rules just written, so
    /// nothing here is a second implementation of running one — it is the
    /// first use of the only one.
    ///
    /// What landed decides how the rules name it, so the packages that have a
    /// plugin are written once more afterwards.
    private final func runBuildToolPlugins() async throws {
        guard
            runsBuildToolPlugins,
            let generator = packageGenerator,
            generator.hasBuildToolPlugins
        else {
            return
        }

        do {
            try await Commands.bazel.runBuildToolPlugins(in: outputRoot)
            try await generator.refreshPluginPackages()
        } catch {
            generator.note("""
            The build tool plugins did not run: \(error). \
            Whatever they generate is missing from the targets that use them.
            """)
        }

        packageTips = workspaceTips + generator.notes
    }
}

// MARK: - Generate
extension Kit {
    private final func generate() throws {
        try generateLayout()
        try generateVersion()
        try generateModule()
        try generateBuild()
        try cacheRCPath.write(configuration.cache.rc)
        try generatePrebuiltBuild()
        try generateWorkspaceRules()
        try generatePluginExtraFile()
    }

    /// {WORKSPACE}/tools/*.bzl: the rules the generated targets load and no
    /// ruleset provides.
    private final func generateWorkspaceRules() throws {
        try assetSymbols.path.parent().mkpath()
        try appleSimulatorTest.write()
        try assetSymbols.write()
        try dynamicLibrary.write()
        try macCatalystTransition.write()
        try macCatalystUnitTest.write()
        try macCatalystApplication.write()
    }

    private func generateLayout() throws {
        try layout.prepare(project: project).forEach(note)
    }

    private func generateVersion() throws {
        try version.path.write(version.code)
    }

    /// {WORKSPACE}/MODULE.bazel
    private func generateModule() throws {
        for plugin in builtinPlugins {
            plugin.module(module.builder)
        }
        try module.write()

        let path = module.path
        Log.codeGenerate.info("Create `Workspace` at \(path, privacy: .public)")
    }

    /// {WORKSPACE}/BUILD
    private final func generateBuild() throws {
        build.setup(config: project.config)
        for plugin in builtinPlugins {
            plugin.build(build.builder)
        }
        try build.write()

        let path = build.path
        Log.codeGenerate.info("Create `BUILD` at \(path, privacy: .public)")
    }

    /// {WORKSPACE}/config.bazelrc and {WORKSPACE}/.bazelrc
    ///
    /// Written once the package graph is resolved: a workspace generated from a
    /// package has no project targets to read a deployment floor from, and the
    /// graph's own is what SwiftPM compiles it at.
    private final func generateConfig(packages: SwiftPM.Deployment.Floors) throws {
        config.setup(project: project, packages: packages, deployment: deployment)
        try config.write()
        try rootRC.ensureImport()

        let path = config.path
        Log.codeGenerate.info("Create `config.bazelrc` at \(path, privacy: .public)")
    }

    private final func generatePrebuiltBuild() throws {
        try prebuilt.setup(self)
        try prebuilt.path.parent().mkpath()
        try prebuilt.write()

        let path = prebuilt.path
        Log.codeGenerate.info("Create `Prebuilt/BUILD` at \(path, privacy: .public)")
    }


    /// {WORKSPACE}/Target/BUILD
    private final func generateTargetBuild() throws {
        for build in targetsBuild {
            var build = build

            try build.mkpath()
            try build.setup(self)
            try build.write()

            let path = build.path
            Log.codeGenerate.info("Create BUILD at \(path, privacy: .public)")
        }
    }

    private final func generatePluginExtraFile() throws {
        try builtinPlugins.compactMap(\.custom).flatMap { $0 }.forEach { custom in
            let path = resolvedOutputPath(custom.path)
            try path.parent().mkpath()
            try path.write(custom.content)

            /// A script is written to be run: `sh_binary` refuses one that is
            /// not executable.
            if path.extension == "sh" {
                try FileManager.default.setAttributes(
                    [.posixPermissions: 0o755],
                    ofItemAtPath: path.string)
            }
        }
        try pluginSPM.ensureBuildIgnored()
    }

    private func resolvedOutputPath(_ path: String) -> Path {
        let custom = Path(path)
        return custom.isAbsolute ? custom : outputRoot + custom
    }
}

