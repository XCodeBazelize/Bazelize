//
//  Command.swift
//
//
//  Created by Yume on 2022/4/28.
//

import ArgumentParser
import BazelizeKit
import Foundation
import PathKit
import Xcode
import XcodeLoader

// MARK: - Command

@main
struct Command: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "bazelize",
        abstract: "Generate Bazel workspaces from Xcode and Swift package inputs.",
        discussion: "Run without a subcommand to generate a workspace.",
        version: version,
        subcommands: [
            GenerateCommand.self,
            ConfigCommand.self,
            DumpCommand.self,
            ListCommand.self,
        ],
        defaultSubcommand: GenerateCommand.self)
}

// MARK: - GenerateCommand

struct GenerateCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "generate",
        abstract: "Generate a Bazel workspace from an input.",
        discussion: """
        Generated files are written under --output; the input source tree is not \
        modified.
        """)

    @Option(
        name: [.customLong("input", withSingleDash: false)],
        help: "Path to the Xcode or Swift package input.")
    var input: String

    @Option(
        name: [.customLong("output", withSingleDash: false)],
        help: "Directory where the Bazel workspace is written.")
    var output: String

    @Option(
        name: [.customLong("config-file", withSingleDash: false)],
        help: "Path to bazelize.yaml. Overrides automatic discovery beside the input.")
    var configFile: String?

    @Option(name: [.short], help: "Preferred Xcode build configuration.")
    var config = "Release"

    @Option(help: "Local build-output cache directory. Relative to the current directory.")
    var diskCache: String?

    @Option(help: "Dependency download cache directory. Relative to the current directory.")
    var repositoryCache: String?

    @Option(help: "HTTP(S) or gRPC(S) cache endpoint. Keep credentials in user.bazelrc or CI.")
    var remoteCache: String?

    @Option(help: "Upload local build results to the remote cache (true or false).")
    var remoteUploadLocalResults: Bool?

    func run() async throws {
        let path = Path.current + input
        let outputPath = Path.current + output
        let explicitConfigPath = configFile.map { Path.current + $0 }
        let configuration = try BazelizeConfiguration.load(
            explicitPath: explicitConfigPath,
            inputPath: path).overridingCache(
            disk: diskCache,
            repository: repositoryCache,
            remote: remoteCache,
            uploadLocalResults: remoteUploadLocalResults)
        let kit = try await Kit(
            path,
            config,
            outputPath: outputPath,
            configuration: configuration)

        try await kit.run()
    }
}

// MARK: - ConfigCommand

struct ConfigCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "config",
        abstract: "Work with bazelize.yaml.",
        subcommands: [ConfigInitCommand.self])
}

// MARK: - ConfigInitCommand

struct ConfigInitCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "init",
        abstract: "Write a bazelize.yaml configuration file.",
        discussion: """
        Generation reads the file from the directory the input lives in, so \
        that is where it belongs: beside an .xcodeproj, or in a Swift package \
        root. An existing file is never overwritten.
        """)

    @Option(
        name: [.short, .customLong("output", withSingleDash: false)],
        help: """
        Where to write it: a directory to put \(BazelizeConfiguration.fileName) \
        in, or the path of the file itself. Defaults to the current directory.
        """)
    var output = "."

    func run() throws {
        let path = try BazelizeConfiguration.createExample(at: Path.current + output)
        print("Created \(path.string)")
    }
}

// MARK: - DumpCommand

struct DumpCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "dump",
        abstract: "Inspect a parsed Xcode input.",
        discussion: "Prints the parsed model as JSON unless --print-target is provided.")

    @Option(
        name: [.customLong("input", withSingleDash: false)],
        help: "Path to the Xcode input to inspect.")
    var input: String

    @Option(name: [.short], help: "Preferred Xcode build configuration to resolve.")
    var config: String?

    @Option(
        name: [.customLong("print-target", withSingleDash: false)],
        help: "Print a readable summary for the named target instead of JSON.")
    var printTarget: String?

    func run() async throws {
        let path = Path.current + input
        let dump = try await Xcode.Project.load(path: path, preferConfig: config)

        if let printTarget {
            let summary = dump.withTarget(named: printTarget) { target in
                Xcode.TargetSummaryFormatter.format(project: dump, target: target)
            }
            guard let summary else {
                throw ValidationError("Target '\(printTarget)' not found.")
            }

            print(summary)
            return
        }

        print(try dump.jsonString())
    }
}

// MARK: - ListCommand

struct ListCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "list",
        abstract: "List a generated workspace's build configurations and flags.")

    @Option(name: .long, help: "Generated workspace directory (defaults to the current directory).")
    var input = "."

    func run() throws {
        let output = Path.current + input
        guard (output + "MODULE.bazel").isFile, (output + ".bazelrc").isFile else {
            throw ValidationError("No generated workspace at \(output). Generate it first or pass --input <workspace>.")
        }
        print(try Listing.config(output: output))
    }
}
