import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import NewCodable
import Yams

// MARK: - RepoReleaseAsset

/// A release asset for one host, named the way `uname` names that host.
public struct RepoReleaseAsset: Codable, Sendable, Equatable {
    /// `uname -s`, lowercased.
    public let os: String
    /// `uname -m`.
    public let machine: String
    /// The asset's file name in the GitHub release.
    public let asset: String

    public init(os: String, machine: String, asset: String) {
        self.os = os
        self.machine = machine
        self.asset = asset
    }

    /// The Swift case this host is generated as.
    public var caseName: String {
        "\(os)_\(machine)"
    }
}

// MARK: - RepoSource

public struct RepoSource: Codable, Sendable, Equatable {
    public let name: String
    public let url: String
    /// Bazel Central Registry module name.
    ///
    /// Present means generated versions must also be published and not yanked
    /// in the registry, because `bazel_dep` can only resolve those versions.
    public let module: String?
    /// GitHub release assets whose API-provided SHA-256 digests are generated
    /// beside each release version.
    public let releaseAssets: [RepoReleaseAsset]?

    public init(
        name: String,
        url: String,
        module: String? = nil,
        releaseAssets: [RepoReleaseAsset]? = nil)
    {
        self.name = name
        self.url = url
        self.module = module
        self.releaseAssets = releaseAssets
    }

    enum CodingKeys: String, CodingKey {
        case name
        case url
        case module
        case releaseAssets = "release_assets"
    }
}

// MARK: - RepoVersionTag

public struct RepoVersionTag: Sendable, Equatable {
    public let normalizedVersion: String
    public let caseName: String
    private let components: [Int]

    public init?(rawTag: String) {
        guard let match = rawTag.wholeMatch(of: /v?(\d+)\.(\d+)\.(\d+)/) else { return nil }

        let values = [match.output.1, match.output.2, match.output.3].compactMap { Int($0) }
        guard values.count == 3 else { return nil }

        components = values
        normalizedVersion = values.map(String.init).joined(separator: ".")
        caseName = "v" + normalizedVersion.replacingOccurrences(of: ".", with: "_")
    }

    public static func sortDescending(_ lhs: RepoVersionTag, _ rhs: RepoVersionTag) -> Bool {
        lhs.components.lexicographicallyPrecedes(rhs.components) == false && lhs.components != rhs.components
            ? true
            : lhs.components == rhs.components ? lhs.normalizedVersion > rhs.normalizedVersion : false
    }

    public static func sortedDescending(_ tags: [RepoVersionTag]) -> [RepoVersionTag] {
        tags.sorted { lhs, rhs in
            for (left, right) in zip(lhs.components, rhs.components) {
                if left != right {
                    return left > right
                }
            }
            return lhs.normalizedVersion > rhs.normalizedVersion
        }
    }

    /// Numeric semantic ordering, never lexical: 1.9.0 is older than 1.10.0.
    public func isOlder(than other: RepoVersionTag) -> Bool {
        components.lexicographicallyPrecedes(other.components)
    }
}

// MARK: - GitHubTagFetching

public protocol GitHubTagFetching: Sendable {
    func tags(for repositoryURL: String) async throws -> [String]
}

// MARK: - GitHubTagDateFetching

public protocol GitHubTagDateFetching: Sendable {
    /// The ISO-8601 timestamp of the commit `tag` points at, annotated tags
    /// resolved to the commit they wrap.
    func commitDate(for repositoryURL: String, tag: String) async throws -> String
}

// MARK: - GitHubRelease

public struct GitHubRelease: Sendable, Equatable {
    public let tagName: String
    /// The ISO-8601 `published_at` GitHub reports; nil when it reports none.
    public let publishedAt: String?
    public let assetDigests: [String: String]

    public init(tagName: String, publishedAt: String?, assetDigests: [String: String]) {
        self.tagName = tagName
        self.publishedAt = publishedAt
        self.assetDigests = assetDigests
    }
}

// MARK: - GitHubReleaseFetching

public protocol GitHubReleaseFetching: Sendable {
    func releases(for repositoryURL: String) async throws -> [GitHubRelease]
}

// MARK: - ModuleVersionFetching

public protocol ModuleVersionFetching: Sendable {
    func versions(forModule module: String) async throws -> [String]
}

// MARK: - RepoEnumGeneratorError

public enum RepoEnumGeneratorError: LocalizedError {
    case invalidArguments(String)
    case invalidGitHubURL(String)
    case githubRequestFailed(statusCode: Int, message: String)
    case noChecksummedReleases(String)
    case noStableVersions(String)
    case registryRequestFailed(module: String, statusCode: Int)
    case missingPublicationDate(String)
    case invalidPublicationDate(subject: String, value: String)
    case invalidPinnedCatalog(String)

    public var errorDescription: String? {
        switch self {
        case .invalidArguments(let message):
            return message
        case .invalidGitHubURL(let url):
            return "Invalid GitHub repository URL: \(url)"
        case .githubRequestFailed(let statusCode, let message):
            return "GitHub API request failed (\(statusCode)): \(message)"
        case .noChecksummedReleases(let name):
            return "No stable \(name) releases have all configured SHA-256 digests."
        case .noStableVersions(let name):
            return "No stable versions of \(name) were found."
        case .registryRequestFailed(let module, let statusCode):
            return "Bazel Central Registry request for \(module) failed (\(statusCode))."
        case .missingPublicationDate(let subject):
            return "GitHub reports no publication date for \(subject)."
        case .invalidPublicationDate(let subject, let value):
            return #"Publication date "\#(value)" of \#(subject) is not an ISO-8601 timestamp."#
        case .invalidPinnedCatalog(let filename):
            return "\(filename) has no readable `latest` pin."
        }
    }
}

// MARK: - RepoEnumFile

public struct RepoEnumFile: Equatable {
    public let source: RepoSource
    public let tags: [RepoVersionTag]

    public init(source: RepoSource, tags: [RepoVersionTag]) {
        var deduplicated: [String: RepoVersionTag] = [:]
        for tag in tags {
            deduplicated[tag.normalizedVersion] = tag
        }

        self.source = source
        self.tags = RepoVersionTag.sortedDescending(Array(deduplicated.values))
    }

    public var filename: String {
        "BazelDep+\(source.name).swift"
    }

    public var content: String {
        let cases = tags.map { #"        case \#($0.caseName) = "\#($0.normalizedVersion)""# }
            .joined(separator: "\n")

        let latest = tags.first.map { tag in
            "        static let latest: \(source.name) = .\(tag.caseName)" + "\n\n"
        } ?? ""

        let body = cases.isEmpty ? "" : "\(latest)\(cases)" + "\n"
        return """
        extension BazelDep {
            /// \(source.url)
            enum \(source.name): String {
        \(body)    }
        }
        """
    }
}

// MARK: - RepoChecksummedReleaseVersion

/// A release every configured host has a SHA-256 digest for.
public struct RepoChecksummedReleaseVersion: Sendable, Equatable {
    public let tag: RepoVersionTag
    /// Digest by `RepoReleaseAsset.caseName`.
    public let checksums: [String: String]

    public init?(release: GitHubRelease, assets: [RepoReleaseAsset]) {
        guard let tag = RepoVersionTag(rawTag: release.tagName), !assets.isEmpty else {
            return nil
        }

        var checksums: [String: String] = [:]
        for asset in assets {
            guard let checksum = Self.checksum(release.assetDigests[asset.asset]) else {
                return nil
            }
            checksums[asset.caseName] = checksum
        }

        self.tag = tag
        self.checksums = checksums
    }

    public init(tag: RepoVersionTag, checksums: [String: String]) {
        self.tag = tag
        self.checksums = checksums
    }

    private static func checksum(_ digest: String?) -> String? {
        guard let digest, digest.hasPrefix("sha256:") else { return nil }
        let checksum = String(digest.dropFirst("sha256:".count))
        guard checksum.count == 64, checksum.allSatisfy(\.isHexDigit) else {
            return nil
        }
        return checksum.lowercased()
    }
}

// MARK: - ChecksummedReleaseEnumFile

public struct ChecksummedReleaseEnumFile: Equatable {
    public let source: RepoSource
    public let assets: [RepoReleaseAsset]
    public let releases: [RepoChecksummedReleaseVersion]

    public init(
        source: RepoSource,
        assets: [RepoReleaseAsset],
        releases: [RepoChecksummedReleaseVersion])
    {
        var deduplicated: [String: RepoChecksummedReleaseVersion] = [:]
        for release in releases {
            deduplicated[release.tag.normalizedVersion] = release
        }

        self.source = source
        self.assets = assets
        self.releases = deduplicated.values.sorted {
            RepoVersionTag.sortDescending($0.tag, $1.tag)
        }
    }

    public var filename: String {
        "BazelDep+\(source.name).swift"
    }

    public var content: String {
        let cases = releases
            .map { #"        case \#($0.tag.caseName) = "\#($0.tag.normalizedVersion)""# }
            .joined(separator: "\n")
        let latest = releases.first.map { release in
            "        static let latest: \(source.name) = .\(release.tag.caseName)" + "\n\n"
        } ?? ""

        return """
        extension BazelDep {
            /// \(source.url)
            enum \(source.name): String {
        \(latest)\(cases)

                /// A host as `uname` names it, and the asset built for it.
                enum Host: String, CaseIterable {
        \(hostCases)

                    /// `uname -s`, lowercased.
                    var os: String {
                        switch self {
        \(hostProperty(\.os))
                        }
                    }

                    /// `uname -m`.
                    var machine: String {
                        switch self {
        \(hostProperty(\.machine))
                        }
                    }
                }

                func sha256(_ host: Host) -> String {
                    switch self {
        \(checksumCases)
                    }
                }
            }
        }
        """
    }

    private var hostCases: String {
        assets
            .map { #"            case \#($0.caseName) = "\#($0.asset)""# }
            .joined(separator: "\n")
    }

    private func hostProperty(_ keyPath: KeyPath<RepoReleaseAsset, String>) -> String {
        assets.map { asset in
            """
                            case .\(asset.caseName):
                                return "\(asset[keyPath: keyPath])"
            """
        }
        .joined(separator: "\n")
    }

    private var checksumCases: String {
        releases.map { release in
            let hosts = assets.map { asset in
                let checksum = release.checksums[asset.caseName] ?? ""
                return """
                                case .\(asset.caseName):
                                    return "\(checksum)"
                """
            }
            .joined(separator: "\n")

            return """
                        case .\(release.tag.caseName):
                            switch host {
            \(hosts)
                            }
            """
        }
        .joined(separator: "\n")
    }
}

// MARK: - GitHubAPI

struct GitHubAPI: Sendable {
    @CommonDecodable
    struct ErrorResponse {
        let message: String
    }

    let session: URLSession
    let token: String?

    init(session: URLSession, token: String?) {
        self.session = session
        self.token = token ?? ProcessInfo.processInfo.environment["GITHUB_TOKEN"]?.nilIfEmpty
    }

    func forEachPage<Value: CommonDecodable>(
        for repositoryURL: String,
        endpoint: String,
        _ body: ([Value]) -> Void) async throws
    {
        var components = try Self.components(for: repositoryURL, endpoint: endpoint)
        var page = 1

        while true {
            components.query = "per_page=100&page=\(page)"
            guard let url = components.url else {
                throw RepoEnumGeneratorError.invalidGitHubURL(repositoryURL)
            }
            let values = try await NewJSONDecoder().decode([Value].self, from: send(url).bytes)
            if values.isEmpty { return }
            body(values)
            page += 1
        }
    }

    /// Reads one JSON object, such as a ref or a commit.
    func object<Value: CommonDecodable>(
        for repositoryURL: String,
        endpoint: String) async throws
        -> Value
    {
        guard let url = try Self.components(for: repositoryURL, endpoint: endpoint).url else {
            throw RepoEnumGeneratorError.invalidGitHubURL(repositoryURL)
        }
        return try await NewJSONDecoder().decode(Value.self, from: send(url).bytes)
    }

    private func send(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Bazelize RepoEnumGenerator", forHTTPHeaderField: "User-Agent")
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            let message = (try? NewJSONDecoder().decode(ErrorResponse.self, from: data.bytes).message)
                ?? HTTPURLResponse.localizedString(forStatusCode: httpResponse.statusCode)
            throw RepoEnumGeneratorError.githubRequestFailed(
                statusCode: httpResponse.statusCode,
                message: message)
        }
        return data
    }

    private static func components(for repositoryURL: String, endpoint: String) throws -> URLComponents {
        let repositoryPath = try repositoryPath(from: repositoryURL)
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.github.com"
        components.path = "/repos/\(repositoryPath)/\(endpoint)"
        return components
    }

    private static func repositoryPath(from repositoryURL: String) throws -> String {
        guard let url = URL(string: repositoryURL), let host = url.host?.lowercased(), host == "github.com" else {
            throw RepoEnumGeneratorError.invalidGitHubURL(repositoryURL)
        }

        let parts = url.pathComponents.filter { $0 != "/" }
        guard parts.count >= 2 else {
            throw RepoEnumGeneratorError.invalidGitHubURL(repositoryURL)
        }

        let owner = parts[0]
        let repo = parts[1].replacingOccurrences(of: ".git", with: "")
        return "\(owner)/\(repo)"
    }
}

// MARK: - GitHubTagClient

public struct GitHubTagClient: GitHubTagFetching {
    @CommonDecodable
    struct ResponseTag {
        let name: String
    }

    private let api: GitHubAPI

    public init(
        session: URLSession = .shared,
        token: String? = nil)
    {
        api = GitHubAPI(session: session, token: token)
    }

    public func tags(for repositoryURL: String) async throws -> [String] {
        var allTags: [String] = []
        try await api.forEachPage(for: repositoryURL, endpoint: "tags") { (tags: [ResponseTag]) in
            for tag in tags {
                allTags.append(tag.name)
            }
        }
        return allTags
    }
}

// MARK: - GitHubReleaseClient

public struct GitHubReleaseClient: GitHubReleaseFetching {
    @CommonDecodable
    struct ResponseRelease {
        @CommonDecodable
        struct Asset {
            let name: String
            let digest: String?
        }

        @CodingKey("tag_name") let tagName: String
        @CodingKey("published_at") let publishedAt: String?
        let draft: Bool
        let prerelease: Bool
        let assets: [Asset]
    }

    private let api: GitHubAPI

    public init(
        session: URLSession = .shared,
        token: String? = nil)
    {
        api = GitHubAPI(session: session, token: token)
    }

    public func releases(for repositoryURL: String) async throws -> [GitHubRelease] {
        var result: [GitHubRelease] = []
        try await api.forEachPage(for: repositoryURL, endpoint: "releases") { (releases: [ResponseRelease]) in
            for release in releases where !release.draft && !release.prerelease {
                var digests: [String: String] = [:]
                for asset in release.assets {
                    if let digest = asset.digest {
                        digests[asset.name] = digest
                    }
                }
                result.append(GitHubRelease(
                    tagName: release.tagName,
                    publishedAt: release.publishedAt,
                    assetDigests: digests))
            }
        }
        return result
    }
}

// MARK: - GitHubTagDateClient

/// Dates a tag by the commit it points at, for repositories that publish tags
/// without releases.
public struct GitHubTagDateClient: GitHubTagDateFetching {
    @CommonDecodable
    struct ResponseCommit {
        @CommonDecodable
        struct Detail {
            @CommonDecodable
            struct Person {
                let date: String
            }

            let committer: Person?
        }

        let commit: Detail
    }

    private let api: GitHubAPI

    public init(
        session: URLSession = .shared,
        token: String? = nil)
    {
        api = GitHubAPI(session: session, token: token)
    }

    public func commitDate(for repositoryURL: String, tag: String) async throws -> String {
        let subject = "\(repositoryURL) tag \(tag)"
        let commit: ResponseCommit = try await api.object(
            for: repositoryURL,
            endpoint: "commits/tags/\(tag)")
        guard let date = commit.commit.committer?.date else {
            throw RepoEnumGeneratorError.missingPublicationDate(subject)
        }
        return date
    }
}

// MARK: - BazelRegistryClient

/// Reads published module versions from the Bazel Central Registry.
public struct BazelRegistryClient: ModuleVersionFetching {
    @CommonDecodable
    struct Metadata {
        let versions: [String]
        let yanked_versions: [String: String]?
    }

    private let session: URLSession
    private let registry: URL

    public init(
        session: URLSession = .shared,
        registry: URL = URL(string: "https://bcr.bazel.build")!)
    {
        self.session = session
        self.registry = registry
    }

    public func versions(forModule module: String) async throws -> [String] {
        let url = registry
            .appendingPathComponent("modules")
            .appendingPathComponent(module)
            .appendingPathComponent("metadata.json")

        let (data, response) = try await session.data(from: url)

        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            throw RepoEnumGeneratorError.registryRequestFailed(
                module: module,
                statusCode: httpResponse.statusCode)
        }

        let metadata = try NewJSONDecoder().decode(Metadata.self, from: data.bytes)
        let yanked = Set((metadata.yanked_versions ?? [:]).keys)
        return metadata.versions.filter { !yanked.contains($0) }
    }
}

// MARK: - RepoPublishedVersion

/// A version and the UTC day it was published.
public struct RepoPublishedVersion: Sendable, Equatable {
    /// Normalized semantic version, `1.2.3`.
    public let version: String
    /// `YYYY-MM-DD`.
    public let date: String

    public init(version: String, date: String) {
        self.version = RepoVersionTag(rawTag: version)?.normalizedVersion ?? version
        self.date = date
    }
}

// MARK: - RepoDependencyComparison

public struct RepoDependencyComparison: Sendable, Equatable {
    public let name: String
    public let pinned: RepoPublishedVersion
    public let latest: RepoPublishedVersion

    public init(name: String, pinned: RepoPublishedVersion, latest: RepoPublishedVersion) {
        self.name = name
        self.pinned = pinned
        self.latest = latest
    }

    /// Whether upstream has a newer stable version, by numeric ordering.
    public var isBehind: Bool {
        guard
            let pinnedTag = RepoVersionTag(rawTag: pinned.version),
            let latestTag = RepoVersionTag(rawTag: latest.version)
        else { return false }
        return pinnedTag.isOlder(than: latestTag)
    }

    /// Red when behind, green otherwise, wrapping the whole line.
    public func line(color: Bool) -> String {
        let plain = "\(name): now \(pinned.version) (\(pinned.date)), latest \(latest.version) (\(latest.date))"
        guard color else { return plain }
        return "\u{1B}[\(isBehind ? 31 : 32)m\(plain)\u{1B}[0m"
    }
}

// MARK: - RepoVersionsDocument

/// The pinned-versions table; it records only pins, never when it was checked.
enum RepoVersionsDocument {
    struct Row: Equatable {
        let name: String
        let version: String
        let date: String
    }

    static func render(_ rows: [Row]) -> String {
        let header = """
        # Dependency versions / 相依版本

        | Module / 模組 | Pinned version / 釘住版本 | Published / 發布日期 |
        | --- | --- | --- |

        """
        return header + rows.map { "| \($0.name) | \($0.version) | \($0.date) |\n" }.joined()
    }

    /// Table rows only; the header and separator lines carry no date.
    static func rows(in content: String) -> [Row] {
        content.split(separator: "\n").compactMap { line in
            guard line.hasPrefix("| "), line.hasSuffix(" |") else { return nil }
            let cells = line.dropFirst(2).dropLast(2).components(separatedBy: " | ")
            guard cells.count == 3, cells[2].wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil else { return nil }
            return Row(name: cells[0], version: cells[1], date: cells[2])
        }
    }
}

// MARK: - RepoPublicationDate

enum RepoPublicationDate {
    /// The UTC `YYYY-MM-DD` of an ISO-8601 timestamp.
    static func day(from timestamp: String, subject: String) throws -> String {
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime]
        var date = parser.date(from: timestamp)
        if date == nil {
            parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            date = parser.date(from: timestamp)
        }
        guard let date else {
            throw RepoEnumGeneratorError.invalidPublicationDate(subject: subject, value: timestamp)
        }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.string(from: date)
    }
}

// MARK: - PublicationLookup

/// Dates the versions of one source, fetching its releases and tags at most
/// once each. Used by one task at a time.
private final class PublicationLookup {
    private let source: RepoSource
    private let releases: GitHubReleaseFetching
    private let tags: GitHubTagFetching
    private let dates: GitHubTagDateFetching
    private var cachedReleases: [GitHubRelease]?
    private var cachedTags: [String]?

    init(
        source: RepoSource,
        releases: GitHubReleaseFetching,
        tags: GitHubTagFetching,
        dates: GitHubTagDateFetching)
    {
        self.source = source
        self.releases = releases
        self.tags = tags
        self.dates = dates
    }

    func releaseList() async throws -> [GitHubRelease] {
        if let cachedReleases { return cachedReleases }
        let fetched = try await releases.releases(for: source.url)
        cachedReleases = fetched
        return fetched
    }

    func tagList() async throws -> [String] {
        if let cachedTags { return cachedTags }
        let fetched = try await tags.tags(for: source.url)
        cachedTags = fetched
        return fetched
    }

    /// The newest stable release; tags only for a repository with no stable
    /// release at all.
    func latestStableVersion() async throws -> String {
        let released = try await releaseList().compactMap { RepoVersionTag(rawTag: $0.tagName) }
        let candidates = if released.isEmpty {
            try await tagList().compactMap(RepoVersionTag.init(rawTag:))
        } else {
            released
        }
        guard let latest = RepoVersionTag.sortedDescending(candidates).first else {
            throw RepoEnumGeneratorError.noStableVersions(source.name)
        }
        return latest.normalizedVersion
    }

    /// A release's `published_at`; for a version that is only a tag, the date
    /// of the commit the tag points at.
    func date(forVersion version: String) async throws -> String {
        let subject = "\(source.name) \(version)"

        let release = try await releaseList()
            .first { RepoVersionTag(rawTag: $0.tagName)?.normalizedVersion == version }
        if let release {
            guard let publishedAt = release.publishedAt else {
                throw RepoEnumGeneratorError.missingPublicationDate(subject)
            }
            return try RepoPublicationDate.day(from: publishedAt, subject: subject)
        }

        let tag = try await tagList().first { RepoVersionTag(rawTag: $0)?.normalizedVersion == version }
        guard let tag else {
            throw RepoEnumGeneratorError.missingPublicationDate(subject)
        }
        let timestamp = try await dates.commitDate(for: source.url, tag: tag)
        return try RepoPublicationDate.day(from: timestamp, subject: subject)
    }
}

// MARK: - RepoEnumGeneratorService

public struct RepoEnumGeneratorService {
    private let client: GitHubTagFetching
    private let releases: GitHubReleaseFetching
    private let registry: ModuleVersionFetching
    private let dates: GitHubTagDateFetching
    private let decoder = YAMLDecoder()
    private let fileManager = FileManager.default

    public init(
        client: GitHubTagFetching = GitHubTagClient(),
        releases: GitHubReleaseFetching = GitHubReleaseClient(),
        registry: ModuleVersionFetching = BazelRegistryClient(),
        dates: GitHubTagDateFetching = GitHubTagDateClient())
    {
        self.client = client
        self.releases = releases
        self.registry = registry
        self.dates = dates
    }

    /// Authenticated GitHub clients on the shared session.
    public init(token: String) {
        self.init(
            client: GitHubTagClient(token: token),
            releases: GitHubReleaseClient(token: token),
            registry: BazelRegistryClient(),
            dates: GitHubTagDateClient(token: token))
    }

    /// Writes one catalog per source into `outputDirectory`, and rewrites
    /// `versionsFile` only when the set of pinned versions changed.
    public func generate(configFile: URL, outputDirectory: URL, versionsFile: URL) async throws {
        let sources = try loadSources(configFile)

        var catalogs: [(catalog: ResolvedCatalog, lookup: PublicationLookup)] = []
        for source in sources {
            let lookup = makeLookup(for: source)
            catalogs.append((try await resolve(source, lookup: lookup), lookup))
        }

        let previous: String? = if fileManager.fileExists(atPath: versionsFile.path) {
            try String(contentsOf: versionsFile, encoding: .utf8)
        } else {
            nil
        }
        let document = try await versionsDocument(
            for: catalogs.compactMap { entry in
                entry.catalog.latest.map { (entry.catalog.name, $0, entry.lookup) }
            },
            replacing: previous)

        try fileManager.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        for (catalog, _) in catalogs {
            let fileURL = outputDirectory.appendingPathComponent(catalog.filename)
            /// A Swift file ends in a newline, here as everywhere else in the
            /// package.
            try (catalog.content + "\n").write(to: fileURL, atomically: true, encoding: .utf8)
        }

        if let document {
            try fileManager.createDirectory(
                at: versionsFile.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            try document.write(to: versionsFile, atomically: true, encoding: .utf8)
        }
    }

    /// Compares each catalog's `latest` pin in `pinnedDirectory` with the
    /// newest stable upstream version, in config order. Writes nothing.
    public func check(configFile: URL, pinnedDirectory: URL) async throws -> [RepoDependencyComparison] {
        var comparisons: [RepoDependencyComparison] = []
        for source in try loadSources(configFile) {
            let lookup = makeLookup(for: source)
            let latest = try await lookup.latestStableVersion()
            let pinned = try pinnedVersion(of: source, in: pinnedDirectory)

            let current = RepoPublishedVersion(
                version: pinned,
                date: try await lookup.date(forVersion: pinned))
            let upstream = if pinned == latest {
                current
            } else {
                RepoPublishedVersion(
                    version: latest,
                    date: try await lookup.date(forVersion: latest))
            }
            comparisons.append(RepoDependencyComparison(name: source.dependencyName, pinned: current, latest: upstream))
        }
        return comparisons
    }

    private func loadSources(_ configFile: URL) throws -> [RepoSource] {
        let data = try Data(contentsOf: configFile)
        return try decoder.decode([RepoSource].self, from: String(decoding: data, as: UTF8.self))
    }

    private func makeLookup(for source: RepoSource) -> PublicationLookup {
        PublicationLookup(source: source, releases: releases, tags: client, dates: dates)
    }

    /// The new document, or nil when the existing one already records exactly
    /// these pins. Dates of unchanged pins are kept, so nothing is fetched
    /// for them.
    private func versionsDocument(
        for pins: [(name: String, version: String, lookup: PublicationLookup)],
        replacing previous: String?) async throws
        -> String?
    {
        let previousRows = previous.map(RepoVersionsDocument.rows(in:)) ?? []
        if previous != nil {
            let previousPins = Dictionary(previousRows.map { ($0.name, $0.version) }) { $1 }
            let currentPins = Dictionary(pins.map { ($0.name, $0.version) }) { $1 }
            if previousPins == currentPins { return nil }
        }

        var rows: [RepoVersionsDocument.Row] = []
        for pin in pins {
            let date = if let row = previousRows.first(where: { $0.name == pin.name && $0.version == pin.version }) {
                row.date
            } else {
                try await pin.lookup.date(forVersion: pin.version)
            }
            rows.append(.init(name: pin.name, version: pin.version, date: date))
        }
        return RepoVersionsDocument.render(rows)
    }

    /// The `latest` case's version in the source's generated catalog.
    private func pinnedVersion(of source: RepoSource, in directory: URL) throws -> String {
        let filename = "BazelDep+\(source.name).swift"
        let text = try String(
            contentsOf: directory.appendingPathComponent(filename),
            encoding: .utf8)

        guard let match = text.firstMatch(of: /static let latest: \w+ = \.(\w+)/) else {
            throw RepoEnumGeneratorError.invalidPinnedCatalog(filename)
        }
        let prefix = #"case \#(match.output.1) = ""#
        for line in text.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix(prefix) else { continue }
            let rest = trimmed.dropFirst(prefix.count)
            guard
                let end = rest.firstIndex(of: "\""),
                let tag = RepoVersionTag(rawTag: String(rest[..<end]))
            else { continue }
            return tag.normalizedVersion
        }
        throw RepoEnumGeneratorError.invalidPinnedCatalog(filename)
    }

    private func resolve(_ source: RepoSource, lookup: PublicationLookup) async throws -> ResolvedCatalog {
        if let assets = source.releaseAssets {
            return try await checksummedCatalog(for: source, assets: assets, lookup: lookup)
        }
        return try await versionCatalog(for: source, lookup: lookup)
    }

    private func versionCatalog(for source: RepoSource, lookup: PublicationLookup) async throws -> ResolvedCatalog {
        let rawVersions = if let module = source.module {
            try await registry.versions(forModule: module)
        } else {
            try await lookup.tagList()
        }
        let file = RepoEnumFile(
            source: source,
            tags: rawVersions.compactMap(RepoVersionTag.init(rawTag:)))
        return ResolvedCatalog(
            name: source.dependencyName,
            filename: file.filename,
            content: file.content,
            latest: file.tags.first?.normalizedVersion)
    }

    /// A release is generated only when its binaries carry the digests the
    /// generated code pins, and — when the source names a module — only when
    /// the Bazel Central Registry serves that version too.
    private func checksummedCatalog(
        for source: RepoSource,
        assets: [RepoReleaseAsset],
        lookup: PublicationLookup) async throws
        -> ResolvedCatalog
    {
        let published: Set<String>? = if let module = source.module {
            Set(try await registry.versions(forModule: module)
                .compactMap { RepoVersionTag(rawTag: $0)?.normalizedVersion })
        } else {
            nil
        }

        let versions = try await lookup.releaseList()
            .compactMap { RepoChecksummedReleaseVersion(release: $0, assets: assets) }
            .filter { published?.contains($0.tag.normalizedVersion) ?? true }

        guard !versions.isEmpty else {
            throw RepoEnumGeneratorError.noChecksummedReleases(source.name)
        }

        let file = ChecksummedReleaseEnumFile(
            source: source,
            assets: assets,
            releases: versions)
        return ResolvedCatalog(
            name: source.dependencyName,
            filename: file.filename,
            content: file.content,
            latest: file.releases.first?.tag.normalizedVersion)
    }
}

// MARK: - ResolvedCatalog

private struct ResolvedCatalog {
    /// The dependency's name in the versions document.
    let name: String
    let filename: String
    let content: String
    /// The version the catalog's `latest` pins; nil for a catalog with no case.
    let latest: String?
}

extension RepoSource {
    /// How the dependency is named in reports: its registry module, or else
    /// its source name.
    fileprivate var dependencyName: String {
        module ?? name
    }
}

// MARK: - RepoEnumPaths

public enum RepoEnumPaths {
    public static func resolve(_ path: String, from base: URL, isDirectory: Bool = false) -> URL {
        let url = URL(fileURLWithPath: path, isDirectory: isDirectory)
        return url.path.hasPrefix("/") ? url : base.appendingPathComponent(path, isDirectory: isDirectory)
    }
}

extension String {
    fileprivate var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
