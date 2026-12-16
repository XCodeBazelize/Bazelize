import ArgumentParser
import Commands
import Foundation
import RepoEnumCore

@main
struct RepoEnumGeneratorCommand: AsyncParsableCommand {
    @Option(name: .long, help: "YAML config file listing repo enum sources.")
    var config = "RepoSources.yml"

    @Option(name: .long, help: "Directory where BazelDep+*.swift catalogs are written, and where --check reads the pins.")
    var output = "Sources/BazelizeKit/BazelDep"

    @Option(name: .long, help: "Markdown file listing the pinned versions and their publication dates.")
    var versions = "docs/Versions.md"

    @Flag(
        name: .long,
        help: "Report how far the pins are behind the latest upstream releases, without writing pins or docs. Records the check date in .deps-check.")
    var check = false

    mutating func run() async throws {
        let currentDirectory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        let configPath = RepoEnumPaths.resolve(config, from: currentDirectory)
        let outputPath = RepoEnumPaths.resolve(output, from: currentDirectory, isDirectory: true)
        let versionsPath = RepoEnumPaths.resolve(versions, from: currentDirectory)

        let service = RepoEnumGeneratorService(token: try await Self.githubToken())

        if check {
            let color = Self.colorEnabled
            let comparisons = try await service.check(
                configFile: configPath,
                pinnedDirectory: outputPath)
            for comparison in comparisons {
                print(comparison.line(color: color))
            }
            try Self.stamp(in: currentDirectory)
        } else {
            try await service.generate(
                configFile: configPath,
                outputDirectory: outputPath,
                versionsFile: versionsPath)
        }
    }

    /// `GITHUB_TOKEN` when set and non-empty, otherwise the GitHub CLI's login.
    private static func githubToken() async throws -> String {
        if let token = ProcessInfo.processInfo.environment["GITHUB_TOKEN"], !token.isEmpty {
            return token
        }
        do {
            let token = try await Commands.githubAuthToken()
            guard !token.isEmpty else { throw ValidationError("`gh auth token` printed no token.") }
            return token
        } catch {
            throw ValidationError(
                "No GitHub token: set GITHUB_TOKEN or sign in with `gh auth login`. (\(error))")
        }
    }

    /// Colors only a terminal reader wants them; `NO_COLOR` of any value, even empty, opts out.
    private static var colorEnabled: Bool {
        isatty(STDOUT_FILENO) != 0 && ProcessInfo.processInfo.environment["NO_COLOR"] == nil
    }

    /// Records today's UTC date as the last successful check.
    private static func stamp(in directory: URL) throws {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        formatter.timeZone = TimeZone(identifier: "UTC")
        let day = formatter.string(from: Date())
        try Data((day + "\n").utf8).write(
            to: directory.appendingPathComponent(".deps-check"), options: .atomic)
    }
}
