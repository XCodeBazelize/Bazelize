//
//  SwiftPM+Generator.swift
//
//
//  Bazel rules for the Swift packages a project depends on.
//

import BazelRules
import Foundation
@preconcurrency import PathKit
import Starlark
import SwiftPMLoader
import Util

// MARK: - SwiftPM.Generator

extension SwiftPM {
    /// Writes one `BUILD` per package under `Packages/`, plus the source tree it
    /// points at.
    ///
    /// The layout matches what `Targets/` already does: a symlink tree of the
    /// sources and a generated `BUILD` beside it. Nothing outside `Packages/`
    /// changes — a target reaches a product through the facade either way.
    final class Generator {
        let output: Path
        let workspace: Workspace

        /// What the packages are compiled at. It grows as rules ask for a
        /// platform nothing else answered: the SDK is read when a rule needs
        /// the version, not for every package.
        private(set) var deployment: Deployment

        let packagesDirectory: Bazel.PackageDirectory
        let toolsDirectory: Bazel.PackageDirectory
        let resourceBundleRulePath: Path
        let dynamicLibraryRulePath: Path
        let pluginToolsRulePath: Path
        let packageManifestPath: Path
        let pluginHostPath: Path
        let pluginScriptPath: Path
        let pluginPlanPath: Path
        let bazelWrapperPath: Path
        let traitsRCPath: Path
        let languagesRCPath: Path

        /// The packages whose targets use a build tool plugin, which are written
        /// again once `bazel run //:plugins` has produced what those plugins
        /// generate.
        private var pluginPackages: [String] = []

        var kinds: [String: [String: TargetKind]] = [:]

        /// The library targets some program links directly. Their resource
        /// bundles travel in runfiles, not through an Apple bundler.
        var executableReach: Set<TargetKey> = []

        /// The `config_setting_group` a condition on several traits asked for,
        /// by name, written with the flags once every rule is generated.
        var traitGroups: [String: [String]] = [:]

        /// Platform alternatives a condition names, emitted as one group so a
        /// setting or dependency applies when any named platform is built.
        var platformGroups: [String: [String]] = [:]

        /// Platform names with no Bazel constraint. Their conditions use a
        /// generated constraint no real target platform carries, so they stay
        /// false rather than becoming unconditional.
        var unsupportedPlatforms: Set<String> = []

        /// Conditions that require both a trait expression and a build
        /// configuration, emitted after every package has registered its use.
        var conditionGroups: [String: [String]] = [:]

        /// SwiftPM build configurations used by conditional settings.
        var configurationConditions: Set<String> = []

        /// What a consumer calls another package's module: the aliases asked
        /// for, by the package that owns the module and the target inside it.
        /// Collected before anything is written, because the rule that carries
        /// an alias belongs to the package being aliased.
        var moduleAliases: [String: [String: Set<String>]] = [:]

        /// The App Intents hints of the whole workspace, decided before any
        /// package is written: whether a library is hinted depends on the
        /// project's bundles as much as on the package.
        var appIntentHints = IntentDetection.Hints.none

        /// What a caller tells the user about: where the build differs from what
        /// the package asked for, and why.
        private(set) var notes: [String] = []

        /// Something a caller has to be told: it is logged where a run is
        /// watched, and carried back for the report at the end of one.
        func note(_ message: String) {
            Log.codeGenerate.warning("\(message, privacy: .public)")
            notes.append(message)
        }

        init(output: Path, workspace: consuming Workspace, deployment: Deployment) {
            self.output = output
            self.workspace = workspace
            self.deployment = deployment
            packagesDirectory = Bazel.PackageDirectory(output + PluginSwiftPM.packagesDirectory)
            toolsDirectory = Bazel.PackageDirectory(output + "tools")
            resourceBundleRulePath = packagesDirectory.root + "swiftpm_resource_bundle.bzl"
            dynamicLibraryRulePath = toolsDirectory.root + "dynamic_library.bzl"
            pluginToolsRulePath = packagesDirectory.root + "swiftpm_plugin_tools.bzl"
            packageManifestPath = output + "Package.swift"
            pluginHostPath = output + "plugin-host.swift"
            pluginScriptPath = output + "plugins.sh"
            pluginPlanPath = output + "plugin-plan.json"
            bazelWrapperPath = toolsDirectory.root + "bazel"
            traitsRCPath = output + "traits.bazelrc"
            languagesRCPath = output + "languages.bazelrc"
        }

        func generate(locals _: [Path] = []) async throws {
            for package in workspace.packages {
                kinds[package.directory] = try supportedTargets(of: package)
                report(deploymentOf: package)
                report(pluginsOf: package)
                report(removedLinkerOf: package)
            }

            executableReach = targetsReachedByExecutables()

            collectModuleAliases()

            pluginPackages = workspace.packages
                .filter { package in
                    (package.isRoot || package.isLocal)
                        && package.manifest.targets.contains { !$0.pluginUsages.isEmpty }
                }
                .map(\.directory)

            /// The package under the tool is built for the host whatever it
            /// declares, so macOS always has a version.
            for package in workspace.packages where package.isRoot {
                try await resolveSDKDefaults(for: [.macOS], in: package)
            }

            try preparePackagesRoot()

            for package in workspace.packages {
                try await generate(package)
            }

            try writePluginRunner()
            /// Written whether or not there is a trait to switch: the root
            /// `.bazelrc` imports it, and an import of a file that is not
            /// there is a workspace that does not load.
            try writeTraitConfigs()
            try writeLanguageConfigs()
            try writeListingCommands()
        }

        /// Whether anything is there for `bazel run //:plugins` to run.
        var hasBuildToolPlugins: Bool {
            !pluginPackages.isEmpty
        }

        /// Writes the rules of the packages whose plugins have now run.
        ///
        /// What a plugin writes is the plugin's business: the rules name the
        /// directory and the kinds of file in it, and a kind that is neither a
        /// source nor a header of the target — a resource, or a file with no
        /// extension at all — is only known from what landed there. The rules
        /// are written once more with that in hand, so the first run of a
        /// workspace says the same thing every later one does.
        func refreshPluginPackages() async throws {
            for package in workspace.packages where pluginPackages.contains(package.directory) {
                try await generate(package)
            }
        }

        /// A package that declares a platform version the project does not reach is
        /// compiled at the project's version anyway, and fails in whichever newer
        /// API it uses. The reason is in the manifest, not in that error, so it is
        /// said out loud.
        private func report(deploymentOf package: Package) {
            for unmet in deployment.unmet(package) {
                let message = """
                \(package.directory) declares \(unmet.platform.rawValue) \(unmet.required), \
                and the project builds \(unmet.platform.rawValue) \(unmet.project): \
                the package is compiled at \(unmet.project) and may not support it.
                """

                Log.codeGenerate.warning("\(message, privacy: .public)")
                notes.append(message)
            }
        }

        /// A dependency's build tool plugin is not run.
        ///
        /// `//:plugins` runs the plugins of the packages in the project's own
        /// repository; a dependency's are left alone, because a dependency is
        /// built as it was resolved. Every plugin in the corpus is a linter,
        /// which produces no source: a build without it is the same build. One
        /// that generates source would leave a target missing the files it
        /// expects, and that compile error says nothing about a plugin, so the
        /// plugin is named here instead.
        private func report(pluginsOf package: Package) {
            guard !package.isRoot, !package.isLocal else {
                reportForeignPlugins(of: package)
                return
            }

            let used = package.manifest.targets
                .filter { $0.type != .test }
                .flatMap(\.pluginUsages)
                .map(\.name)

            for plugin in Set(used).sorted() {
                let message = """
                \(package.directory) asks for the \(plugin) plugin, which is not run: \
                a linter changes nothing, a plugin that generates source does.
                """

                Log.codeGenerate.warning("\(message, privacy: .public)")
                notes.append(message)
            }
        }

        /// Linker `unsafeFlags` that select ld64, one note per target and flag.
        private func report(removedLinkerOf package: Package) {
            for target in package.manifest.targets {
                let flags = target.settings
                    .filter { $0.tool == "linker" && $0.name == .unsafeFlags }
                    .flatMap(\.values)
                for flag in Set(RemovedLinker.flags(in: flags)).sorted() {
                    note(RemovedLinker.note(
                        "\(package.directory)/\(target.name)",
                        flag: flag,
                        setting: "linkerSettings unsafeFlags"))
                }
            }
        }

        /// A plugin a generated package asks for and another package owns.
        ///
        /// Rules are written for the packages of the project's own repository,
        /// so a plugin living anywhere else has no target to build and is not
        /// run — naming it in `//:plugins` would leave that target unloadable
        /// and stop every other plugin with it.
        private func reportForeignPlugins(of package: Package) {
            let foreign = package.manifest.targets
                .filter { $0.type != .test }
                .flatMap(\.pluginUsages)
                .filter { usage in
                    guard let owner = pluginOwner(of: usage, from: package) else { return false }
                    return !owner.isRoot && !owner.isLocal
                }
                .map(\.name)

            for plugin in Set(foreign).sorted() {
                let message = """
                \(package.directory) asks for the \(plugin) plugin, which another \
                package owns and this workspace does not build: it is not run.
                """

                Log.codeGenerate.warning("\(message, privacy: .public)")
                notes.append(message)
            }
        }

        // MARK: Private

        /// `Packages/` is generated output. Rebuilding it removes rules for a
        /// dependency or target that left the graph; a stale `BUILD` would
        /// otherwise remain part of `//...`. The output root itself stays:
        /// SwiftPM and Bazel keep their resolved state beside this directory.
        private func preparePackagesRoot() throws {
            try packagesDirectory.root.removeIfPresent()
            try packagesDirectory.root.mkpath()
            try toolsDirectory.root.mkpath()
            try resourceBundleRulePath.write(Bundle.swiftpmResourceBundle)
            try dynamicLibraryRulePath.write(Bundle.dynamicLibrary)
            try pluginToolsRulePath.write(Bundle.swiftpmPluginTools)
        }

        private func generate(_ package: Package) async throws {
            let packageOutput = Bazel.PackageDirectory(packagesDirectory.root + package.directory)
            let root = packageOutput.root
            try root.mkpath()

            let builder = CodeBuilder()
            var emitted = kinds[package.directory] ?? [:]

            /// A plugin of a package this project owns is built by Bazel, so
            /// `//:plugins` can run it without SwiftPM having to load — let
            /// alone build — the package it lives in. A command plugin is built
            /// too, with the target that runs it: nothing builds it, someone
            /// asks for it.
            if package.isRoot || package.isLocal {
                let used = usedPluginNames(in: package)
                for target in package.manifest.targets where target.type == .plugin {
                    guard let prefix = try materialize(target, in: package, at: root) else { continue }

                    if target.pluginCapability?.isCommand == true {
                        try buildCommandPlugin(target, in: package, prefix: prefix, root: root, builder: builder)
                    } else if used.contains(target.name) {
                        buildPlugin(target, in: package, prefix: prefix, builder: builder)
                    }
                }
            }

            for target in package.manifest.targets {
                guard let kind = emitted[target.name] else { continue }

                if case .binary = kind {
                    if try !buildBinary(target, in: package, root: root, builder: builder) {
                        emitted[target.name] = nil
                    }
                    continue
                }

                guard let prefix = try materialize(target, in: package, at: root) else { continue }

                if case .system = kind {
                    if
                        await !buildSystemLibrary(
                            target,
                            in: package,
                            prefix: prefix,
                            root: root,
                            builder: builder)
                    {
                        emitted[target.name] = nil
                    }
                    continue
                }

                let generated = try materialize(
                    pluginOutputsOf: target,
                    in: package,
                    at: root,
                    kind: kind)

                let resources = try await buildResources(
                    target,
                    in: package,
                    prefix: prefix,
                    root: root,
                    kind: kind,
                    generated: generated.resources,
                    builder: builder)

                switch kind {
                case .macro:
                    buildMacro(
                        target,
                        in: package,
                        prefix: prefix,
                        generated: generated.sources,
                        builder: builder)
                case .executable:
                    buildExecutable(
                        target,
                        in: package,
                        prefix: prefix,
                        generated: generated.sources,
                        resources: resources,
                        builder: builder)
                case .test:
                    try await buildTest(
                        target,
                        in: package,
                        prefix: prefix,
                        root: root,
                        generated: generated,
                        resources: resources,
                        builder: builder)
                case .swift:
                    build(
                        target,
                        in: package,
                        prefix: prefix,
                        generated: generated.sources,
                        resources: resources,
                        builder: builder)
                case .clang:
                    try buildClang(
                        target,
                        in: package,
                        prefix: prefix,
                        root: root,
                        generated: generated,
                        resources: resources,
                        builder: builder)
                case .mixed:
                    try buildMixed(
                        target,
                        in: package,
                        prefix: prefix,
                        root: root,
                        generated: generated,
                        resources: resources,
                        builder: builder)
                case .binary, .system, .unsupported:
                    continue
                }
            }
            try buildSnippets(
                in: package,
                root: root,
                emitted: emitted,
                builder: builder)


            for product in package.manifest.products {
                build(product, emitted: Set(emitted.keys), package: package, builder: builder)
            }

            try packageOutput.build.write(builder.build())
        }
    }
}

extension SwiftPM.Generator {
    /// Reads the SDK for the platforms no declaration, project target or earlier
    /// read has a version for. Nothing is read when everything is known.
    func resolveSDKDefaults(
        for platforms: [SwiftPM.ApplePlatform],
        in package: SwiftPM.Package)
        async throws
    {
        let missing = Set(platforms.filter { deployment.required(package, platform: $0) == nil })
        guard !missing.isEmpty else { return }

        deployment = try await deployment.resolvingSDKDefaults(for: missing)
    }

    /// A version a rule needs, after `resolveSDKDefaults` made sure there is one.
    func requiredDeployment(
        _ platform: SwiftPM.ApplePlatform,
        in package: SwiftPM.Package)
        throws -> String
    {
        guard let version = deployment.required(package, platform: platform) else {
            throw SDKMetadataError.missing(sdk: "\(package.directory) \(platform.rawValue)", key: "deployment target")
        }
        return version
    }
}
