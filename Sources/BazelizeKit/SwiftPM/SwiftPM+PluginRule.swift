//
//  SwiftPM+PluginRule.swift
//
//
//  Building a build tool plugin, and the command that runs it.
//

import BazelRules
import Foundation
import NewCodable
@preconcurrency import PathKit
import Starlark
import Util
import Xcode

extension SwiftPM.Generator {
    /// Where the toolchain keeps `PackagePlugin`, spelled the way the tools
    /// that run the build spell it rather than as a path off this machine.
    ///
    /// `rules_swift` runs every `swiftc` through its worker, which replaces
    /// `__BAZEL_SWIFT_TOOLCHAIN_PATH__` in each argument with the toolchain it
    /// resolved for that action — the same one every `swift_library` of the
    /// workspace compiles against.
    static let pluginAPIInclude = "__BAZEL_SWIFT_TOOLCHAIN_PATH__/usr/lib/swift/pm/PluginAPI"

    /// The same directory for the linker, which is `apple_support`'s
    /// `wrapped_clang` and knows only `__BAZEL_XCODE_DEVELOPER_DIR__`
    /// (`DEVELOPER_DIR`). The toolchain under it is named the way `rules_swift`
    /// names it when it points the linker at the Swift runtime.
    static let pluginAPILink =
        "__BAZEL_XCODE_DEVELOPER_DIR__/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/pm/PluginAPI"

    /// Where a built plugin looks for `libPackagePlugin.dylib` when it runs.
    ///
    /// An rpath is written into the program, so a path resolved while linking
    /// would name the Xcode of that moment. `xcode-select` keeps these two
    /// symlinks pointed at the selected `Developer` directory on macOS — the
    /// same pair `rules_swift` gives the binaries it links, for the same
    /// reason — so a plugin still finds its library after Xcode is switched.
    static let pluginAPIRunPaths = [
        "/private/var/select/developer_dir",
        "/var/db/xcode_select_link",
    ].map { "\($0)/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/pm/PluginAPI" }

    /// A build tool plugin as a program Bazel builds.
    ///
    /// A plugin links nothing but the toolchain's `PackagePlugin`, so this is an
    /// ordinary `swift_binary` with the module on its search path. Building it
    /// here rather than with SwiftPM is what keeps the plugin path independent
    /// of whether the package it lives in builds at all — some toolchains
    /// cannot even load a package whose plugin names its tool by target.
    ///
    /// Nothing here asks this machine where that module is: the placeholders
    /// are resolved by whichever Xcode runs the build, so a workspace is not
    /// specific to the installation that generated it.
    func buildPlugin(
        _ target: SwiftPM.PackageTarget,
        in package: SwiftPM.Package,
        prefix: String,
        named name: String? = nil,
        builder: CodeBuilder)
    {
        builder.call(
            Rules.Swift.Rule.swift_binary(
                name: name ?? ruleName(of: target.name, in: package),
                copts: [
                    "-I", Self.pluginAPIInclude,
                    /// Which `PackagePlugin` the plugin was written against; its
                    /// availability is stated in terms of the tools version.
                    "-package-description-version", package.manifest.toolsVersion,
                ].starlark,
                linkopts: ([
                    "-L", Self.pluginAPILink,
                    "-lPackagePlugin",
                ] + Self.pluginAPIRunPaths.map { "-Wl,-rpath,\($0)" }).starlark,
                module_name: Self.moduleName(target.name),
                srcs: Starlark.glob(["\(prefix)/**/*.swift"]),
                tags: Self.manual,
                visibility: .public))
    }

    /// A command plugin as something to run: `bazel run //Packages/X:verb`,
    /// which is `swift package verb` with a different prefix.
    ///
    /// Everything after `--` is handed to the plugin the way SwiftPM hands over
    /// everything after the verb. What the plugin asked to be allowed to do is
    /// printed rather than enforced: `bazel run` has no sandbox to widen, and a
    /// flag that stops nothing would say otherwise.
    func buildCommandPlugin(
        _ target: SwiftPM.PackageTarget,
        in package: SwiftPM.Package,
        prefix: String,
        root: Path,
        builder: CodeBuilder) throws
    {
        guard
            let capability = target.pluginCapability,
            let verb = capability.verb
        else {
            return
        }

        /// A package can expose an executable under the same spelling as its
        /// command verb (`swift run swiftformat` and `swift package swiftformat`).
        /// Bazel labels share one namespace, so keep the product's public name
        /// and give only the command wrapper a deterministic suffix.
        let occupied = Set(package.manifest.products.map(\.name))
        var commandName = verb
        while occupied.contains(commandName) {
            commandName += "_command"
        }

        /// The verb is the name a user types, and on a case-insensitive file
        /// system `hello` and `Hello` are one file: the program the wrapper
        /// runs is named apart from the target that runs it.
        let rule = "\(ruleName(of: target.name, in: package))_plugin"
        buildPlugin(target, in: package, prefix: prefix, named: rule, builder: builder)

        let request = "Generated/\(target.name)Command.json"
        try (root + "Generated").mkpath()
        try (root + request).write(try commandRequest(for: target, in: package, executable: rule))

        let script = "Generated/\(verb).sh"
        let announcements = capability.permissions.map { permission in
            let reason = permission.reason.map { " \($0)" } ?? ""
            return """
            echo '\(verb) asks for \(permission.name), and nothing here refuses it:\(reason)' >&2
            """
        }

        let path = root + script
        try path.write(#"""
        #!/bin/bash
        # Bazel supplies the host, the plugin and this request.
        set -euo pipefail
        runfiles="${RUNFILES_DIR:-$0.runfiles}/_main"
        \#(announcements.joined(separator: "\n"))
        # Where the user ran `bazel run`, which is what the package directory
        # means to a plugin that writes to it.
        cd "${BUILD_WORKSPACE_DIRECTORY:-$PWD}"
        exec "$runfiles/_plugin_host" --command \
            "$runfiles/\#(PluginSwiftPM.packagesDirectory)/\#(package.directory)/\#(request)" \
            "$runfiles" "$@"

        """#)
        /// `sh_binary` refuses a script that is not executable.
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path.string)

        builder.call(
            Rules.Shell.Rule.sh_binary(
                name: commandName,
                srcs: [script],
                data: [
                    ":\(rule)",
                    request,
                    "//:_plugin_host",
                ],
                tags: Self.manual))
    }

    /// The `performCommand` request, with the package the command is run on.
    private func commandRequest(
        for target: SwiftPM.PackageTarget,
        in package: SwiftPM.Package,
        executable rule: String) throws
        -> String
    {
        var builder = SwiftPM.PluginContextBuilder(package: package, generator: self)
        try builder.add(package: package, asking: nil)
        let workDirectoryId = builder.add(path: pluginWorkDirectory(of: target, in: package).absolute().string)

        let request = SwiftPM.PluginWire.CommandRequest(
            context: builder.context(workDirectoryId: workDirectoryId, tools: [:]),
            rootPackageId: 0)

        return try planJSON(CommandPlan(
            executable: "\(PluginSwiftPM.packagesDirectory)/\(package.directory)/\(rule)",
            plugin: target.name,
            request: SwiftPM.PluginWire.encode(request).base64EncodedString()))
    }

    /// Where a target's plugins write: beside the rules of the package that
    /// declares it, which is where every other generated file of that package
    /// already is.
    func pluginWorkDirectory(of target: SwiftPM.PackageTarget, in package: SwiftPM.Package) -> Path {
        output + PluginSwiftPM.packagesDirectory + package.directory + "Generated/\(target.name)Plugin"
    }

    /// `bazel run //:plugins`, and everything it needs built first.
    ///
    /// Bazel builds the host, plugins and tools. The generated plan contains
    /// each SwiftPM plugin request, so running this target never needs an
    /// installed `bazelize` executable.
    func writePluginRunner() throws {
        /// The root `BUILD` declares `//:plugins` for any project with packages,
        /// because whether one of them has a plugin is not known when that file
        /// is written. So all of its inputs exist even when the plan is empty.
        guard packageManifestPath.exists else { return }

        let executions = pluginExecutions
        let binaries = executions
            .flatMap(binaries)
            .reduce(into: [String: PluginBinary]()) { result, binary in
                result[binary.label] = binary
            }
            .values
            .sorted { $0.label < $1.label }

        try packagesDirectory.root.mkpath()
        let group = CodeBuilder()
        group.call(
            Rules.Workspace.Rule.swiftpm_plugin_tools(
                name: "plugins",
                srcs: .build { binaries.map { Starlark.Label.named($0.label) } },
                visibility: .public))
        /// The flags every trait is switched with, in the package the
        /// generator owns.
        buildTraitRules(group)
        try packagesDirectory.build.write(group.build())

        try writePluginPlan(executions)
        try pluginHostPath.write(Bundle.pluginHost)
        try pluginScriptPath.write("""
        #!/bin/bash
        # Bazel supplies this host, its plan, every plugin and every tool.
        set -euo pipefail
        runfiles="${RUNFILES_DIR:-$0.runfiles}/_main"
        exec "$runfiles/_plugin_host" "$runfiles/plugin-plan.json" "$runfiles"

        """)

        /// `sh_binary` refuses a script that is not executable.
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: pluginScriptPath.string)
    }

    private func writePluginPlan(_ executions: [PluginExecution]) throws {
        let plan = try executions.enumerated().map { index, execution in
            let workDirectory = pluginWorkDirectory(of: execution.target, in: execution.package)
            let request = try pluginRequest(for: execution, workDirectory: workDirectory)
            let payload = try SwiftPM.PluginWire.encode(request)
            let firstForTarget = index == 0
                || executions[index - 1].package.directory != execution.package.directory
                || executions[index - 1].target.name != execution.target.name

            return PluginPlan(
                executable: binary(
                    of: execution.plugin,
                    in: execution.pluginPackage).path,
                output: workDirectory.absolute().string,
                package: execution.package.directory,
                plugin: execution.usage.name,
                request: payload.base64EncodedString(),
                resetOutput: firstForTarget,
                target: execution.target.name)
        }
        try pluginPlanPath.write(planJSON(plan))
    }

    /// Bazel-native commands that describe the generated workspace.
    ///
    /// The answers are embedded in executable targets, so using them never
    /// depends on whichever `bazelize` executable happens to be on `PATH`.
    /// Bazel itself has no extension point for custom commands; `tools/bazel`
    /// keeps `bazel list config|trait|language` as aliases for the `bazel run`
    /// targets and forwards every other command unchanged.
    func writeListingCommands() throws {
        try toolsDirectory.root.mkpath()

        let listings = [
            ("config", try Listing.config(output: output)),
            ("trait", Listing.traits(workspace: workspace)),
            ("language", Listing.languages(localizations)),
        ]
        let builder = CodeBuilder()

        for (topic, contents) in listings {
            let name = "list-\(topic)"
            let script = toolsDirectory.root + "\(name).sh"
            try script.write("""
            #!/bin/bash
            cat <<'BAZELIZE_LIST'
            \(contents)
            BAZELIZE_LIST

            """)
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: script.string)
            builder.call(
                Rules.Shell.Rule.sh_binary(
                    name: name,
                    srcs: ["\(name).sh"]))
        }

        /// Whether a build is a Mac Catalyst one. Bazel builds Catalyst with the
        /// macOS toolchain, so the OS constraint cannot say; `tools/maccatalyst.bzl`
        /// sets this flag in the configuration it builds for.
        builder.call(
            Rules.Config.Rule.bool_flag(
                name: "catalyst",
                build_setting_default: false,
                visibility: .public))
        for (name, value) in [("catalyst_on", "true"), ("catalyst_off", "false")] {
            builder.call(
                Rules.Builtin.Rule.config_setting(
                    name: name,
                    flag_values: [":catalyst": value],
                    visibility: .public))
        }

        try toolsDirectory.build.write(builder.build())

        try writeBazelWrapper(to: bazelWrapperPath)
    }

    private func writeBazelWrapper(to wrapper: Path) throws {
        try wrapper.write("""
        #!/bin/bash
        # Bazelisk runs this workspace wrapper and exposes Bazel as BAZEL_REAL.
        set -euo pipefail

        if [[ -z "${BAZEL_REAL:-}" ]]; then
            echo "tools/bazel ran without BAZEL_REAL: run Bazel through Bazelisk." >&2
            exit 1
        fi

        if [[ "${1:-}" == "list" ]]; then
            case "${2:-}" in
                config|trait|language)
                    exec "$BAZEL_REAL" run "//tools:list-${2}"
                    ;;
                *)
                    echo "Usage: bazel list config|trait|language" >&2
                    exit 2
                    ;;
            esac
        fi

        exec "$BAZEL_REAL" "$@"

        """)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: wrapper.string)
    }

    /// One plugin attached to one target.
    private struct PluginExecution {
        let package: SwiftPM.Package
        let target: SwiftPM.PackageTarget
        let usage: SwiftPM.PluginUsage
        let plugin: SwiftPM.PackageTarget
        let pluginPackage: SwiftPM.Package
    }

    /// Plugins of this package that a project-owned target actually uses.
    func usedPluginNames(in package: SwiftPM.Package) -> Set<String> {
        Set(pluginExecutions.lazy
            .filter { $0.pluginPackage.directory == package.directory }
            .map(\.plugin.name))
    }

    /// The plugin runs this workspace has rules for.
    ///
    /// A plugin another package owns is not built here, so naming its binary
    /// in `//:plugins` would leave that target unloadable and stop every
    /// plugin that does exist. The run says which one went unrun.
    private var pluginExecutions: [PluginExecution] {
        workspace.packages
            .filter { $0.isRoot || $0.isLocal }
            .flatMap { package in
                package.manifest.targets.flatMap { target in
                    target.pluginUsages.compactMap { usage in
                        guard let (plugin, pluginPackage) = resolvedPlugin(usage, from: package) else {
                            return nil
                        }
                        guard pluginPackage.isRoot || pluginPackage.isLocal else { return nil }
                        return .init(
                            package: package,
                            target: target,
                            usage: usage,
                            plugin: plugin,
                            pluginPackage: pluginPackage)
                    }
                }
            }
    }

    /// Which package declares the plugin a usage names, whether or not this
    /// workspace builds it.
    func pluginOwner(
        of usage: SwiftPM.PluginUsage,
        from package: SwiftPM.Package)
        -> SwiftPM.Package?
    {
        resolvedPlugin(usage, from: package)?.1
    }

    private func resolvedPlugin(
        _ usage: SwiftPM.PluginUsage,
        from package: SwiftPM.Package)
        -> (SwiftPM.PackageTarget, SwiftPM.Package)?
    {
        let packages: [SwiftPM.Package]
        if let name = usage.package {
            let directory = workspace.directoryByIdentity[name.lowercased()]
            packages = workspace.packages.filter { $0.directory == directory }
        } else {
            packages = [package] + workspace.packages.filter { $0.directory != package.directory }
        }

        for candidate in packages {
            if
                let target = candidate.manifest.targets.first(where: {
                    $0.name == usage.name && $0.type == .plugin
                })
            {
                return (target, candidate)
            }
        }
        return nil
    }

    private func binaries(_ execution: PluginExecution) -> [PluginBinary] {
        [binary(of: execution.plugin, in: execution.pluginPackage)]
            + execution.plugin.dependencies.compactMap { dependency in
                switch dependency.kind {
                case .target(let name), .byName(let name):
                    return toolBinary(named: name, in: execution.pluginPackage)
                case .product:
                    return nil
                }
            }
    }

    private func pluginRequest(
        for execution: PluginExecution,
        workDirectory: Path) throws
        -> SwiftPM.PluginWire.Request
    {
        var builder = SwiftPM.PluginContextBuilder(package: execution.package, generator: self)
        let targetId = try builder.add(package: execution.package, asking: execution.target)
        let workDirectoryId = builder.add(path: workDirectory.absolute().string)

        var tools: [String: SwiftPM.PluginWire.Tool] = [:]
        for dependency in execution.plugin.dependencies {
            let name: String
            switch dependency.kind {
            case .target(let value), .byName(let value):
                name = value
            case .product:
                continue
            }
            guard let binary = toolBinary(named: name, in: execution.pluginPackage) else { continue }
            tools[name] = .init(path: builder.add(path: "$RUNFILES/\(binary.path)"), triples: nil)
        }

        return .init(
            context: builder.context(workDirectoryId: workDirectoryId, tools: tools),
            rootPackageId: 0,
            targetId: targetId,
            pluginGeneratedSources: [],
            pluginGeneratedResources: [])
    }

    private func toolBinary(named name: String, in package: SwiftPM.Package) -> PluginBinary? {
        guard let target = package.manifest.targets.first(where: { $0.name == name }) else {
            return nil
        }
        if target.type == .executable {
            return binary(of: target, in: package)
        }
        guard
            target.type == .binary,
            let artifact = artifact(of: target, in: package),
            case .artifactBundle = artifact.kind,
            Self.executable(inArtifactBundle: artifact.path) != nil
        else {
            return nil
        }
        return binary(of: target, in: package)
    }

    private func binary(
        of target: SwiftPM.PackageTarget,
        in package: SwiftPM.Package)
        -> PluginBinary
    {
        let rule = ruleName(of: target.name, in: package)
        let directory = "\(PluginSwiftPM.packagesDirectory)/\(package.directory)"

        return .init(
            label: "//\(directory):\(rule)",
            path: "\(directory)/\(rule)")
    }
}

// MARK: - SwiftPM.Generator.PluginBinary

extension SwiftPM.Generator {
    /// A program `//:plugins` has Bazel build before it runs.
    struct PluginBinary {
        let label: String
        /// Where it sits in the runner's runfiles.
        let path: String
    }
}

// MARK: - SwiftPM.Generator + plugin plans

extension SwiftPM.Generator {
    /// What `plugin_host` reads to run one command plugin. Fields are declared
    /// in sorted order, which is the order they are written in.
    @CommonEncodable
    struct CommandPlan {
        let executable: String
        let plugin: String
        let request: String
    }

    /// One build tool plugin invocation of `bazel run //:plugins`. Fields are
    /// declared in sorted order, which is the order they are written in.
    @CommonEncodable
    struct PluginPlan {
        let executable: String
        let output: String
        let package: String
        let plugin: String
        let request: String
        let resetOutput: Bool
        let target: String
    }
}

/// A plan as it is written: pretty-printed, slashes unescaped, and ending in a
/// newline.
private func planJSON(_ plan: some CommonEncodable) throws(CodingError.Encoding) -> String {
    let compact = try NewJSONEncoder(options: .init(withoutEscapingSlashes: true))
        .encode(plan) { bytes throws(CodingError.Encoding) in
            bytes.withUnsafeBytes { Array($0) }
        }
    return PrettyJSON.format(compact) + "\n"
}
