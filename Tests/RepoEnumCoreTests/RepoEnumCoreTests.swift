import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import RepoEnumCore
import Testing

@Test
func parsesOnlyVersionTags() {
    #expect(RepoVersionTag(rawTag: "1.2.3")?.normalizedVersion == "1.2.3")
    #expect(RepoVersionTag(rawTag: "v4.0.1")?.caseName == "v4_0_1")
    #expect(RepoVersionTag(rawTag: "4.0") == nil)
    #expect(RepoVersionTag(rawTag: "release-4.0.1") == nil)
    #expect(RepoVersionTag(rawTag: "4.0.1-beta.1") == nil)
}

@Test
func rendersDescendingAndDeduplicatedEnumCases() throws {
    let file = RepoEnumFile(
        source: .init(name: "XcodeProj", url: "https://github.com/MobileNativeFoundation/rules_xcodeproj"),
        tags: [
            try #require(RepoVersionTag(rawTag: "v4.0.1")),
            try #require(RepoVersionTag(rawTag: "4.0.0")),
            try #require(RepoVersionTag(rawTag: "v4.0.1")),
            try #require(RepoVersionTag(rawTag: "3.6.0")),
        ])

    #expect(file.filename == "BazelDep+XcodeProj.swift")
    #expect(file.content.contains(#"case v4_0_1 = "4.0.1""#))
    #expect(file.content.contains(#"case v4_0_0 = "4.0.0""#))
    #expect(file.content.contains(#"case v3_6_0 = "3.6.0""#))
    #expect(file.content.contains("static let latest: XcodeProj = .v4_0_1"))
    #expect(file.content.firstRange(of: #"case v4_0_1 = "4.0.1""#)?.lowerBound ?? file.content.startIndex <
        file.content.firstRange(of: #"case v4_0_0 = "4.0.0""#)?.lowerBound ?? file.content.endIndex)
}

@Test
func checksummedReleaseNeedsEveryConfiguredAssetDigest() throws {
    let assets = [
        RepoReleaseAsset(os: "darwin", machine: "arm64", asset: "buildifier-darwin-arm64"),
        RepoReleaseAsset(os: "linux", machine: "x86_64", asset: "buildifier-linux-amd64"),
    ]
    let arm64 = String(repeating: "a", count: 64)
    let amd64 = String(repeating: "b", count: 64)

    let complete = RepoChecksummedReleaseVersion(
        release: .init(
            tagName: "v10.1.0",
            publishedAt: "2024-06-01T00:00:00Z",
            assetDigests: [
                "buildifier-darwin-arm64": "sha256:\(arm64)",
                "buildifier-linux-amd64": "sha256:\(amd64)",
            ]),
        assets: assets)
    #expect(complete?.checksums["darwin_arm64"] == arm64)
    #expect(complete?.checksums["linux_x86_64"] == amd64)

    /// A host without a digest is a host the generated code could not pin, so
    /// the whole release is dropped rather than generated half-pinned.
    #expect(RepoChecksummedReleaseVersion(
        release: .init(
            tagName: "v10.1.0",
            publishedAt: "2024-06-01T00:00:00Z",
            assetDigests: ["buildifier-darwin-arm64": "sha256:\(arm64)"]),
        assets: assets) == nil)

    /// A digest GitHub serves in another algorithm is not a SHA-256.
    #expect(RepoChecksummedReleaseVersion(
        release: .init(
            tagName: "v10.1.0",
            publishedAt: "2024-06-01T00:00:00Z",
            assetDigests: [
                "buildifier-darwin-arm64": "sha512:\(arm64)",
                "buildifier-linux-amd64": "sha256:\(amd64)",
            ]),
        assets: assets) == nil)
}

@Test
func rendersEveryHostBesideEachReleaseVersion() throws {
    let first = String(repeating: "c", count: 64)
    let second = String(repeating: "d", count: 64)
    let file = ChecksummedReleaseEnumFile(
        source: .init(name: "Buildifier", url: "https://github.com/bazel-contrib/buildtools"),
        assets: [
            .init(os: "darwin", machine: "arm64", asset: "buildifier-darwin-arm64"),
            .init(os: "linux", machine: "aarch64", asset: "buildifier-linux-arm64"),
        ],
        releases: [
            .init(
                tag: try #require(RepoVersionTag(rawTag: "8.2.1")),
                checksums: ["darwin_arm64": second, "linux_aarch64": first]),
            .init(
                tag: try #require(RepoVersionTag(rawTag: "v10.1.0")),
                checksums: ["darwin_arm64": first, "linux_aarch64": second]),
        ])

    #expect(file.filename == "BazelDep+Buildifier.swift")
    #expect(file.content == """
    extension BazelDep {
        /// https://github.com/bazel-contrib/buildtools
        enum Buildifier: String {
            static let latest: Buildifier = .v10_1_0

            case v10_1_0 = "10.1.0"
            case v8_2_1 = "8.2.1"

            /// A host as `uname` names it, and the asset built for it.
            enum Host: String, CaseIterable {
                case darwin_arm64 = "buildifier-darwin-arm64"
                case linux_aarch64 = "buildifier-linux-arm64"

                /// `uname -s`, lowercased.
                var os: String {
                    switch self {
                    case .darwin_arm64:
                        return "darwin"
                    case .linux_aarch64:
                        return "linux"
                    }
                }

                /// `uname -m`.
                var machine: String {
                    switch self {
                    case .darwin_arm64:
                        return "arm64"
                    case .linux_aarch64:
                        return "aarch64"
                    }
                }
            }

            func sha256(_ host: Host) -> String {
                switch self {
                case .v10_1_0:
                    switch host {
                    case .darwin_arm64:
                        return "\(first)"
                    case .linux_aarch64:
                        return "\(second)"
                    }
                case .v8_2_1:
                    switch host {
                    case .darwin_arm64:
                        return "\(second)"
                    case .linux_aarch64:
                        return "\(first)"
                    }
                }
            }
        }
    }
    """)
}

@Test
func generatedReleasesAreLimitedToRegistryPublishedVersions() async throws {
    let checksum = String(repeating: "e", count: 64)
    let directory = URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("repo-enum-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: directory) }

    let config = directory.appendingPathComponent("RepoSources.yml")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try """
    - name: Buildifier
      url: https://github.com/bazel-contrib/buildtools
      module: buildifier_prebuilt
      release_assets:
        - os: darwin
          machine: arm64
          asset: buildifier-darwin-arm64
    """.write(to: config, atomically: true, encoding: .utf8)

    let digests = ["buildifier-darwin-arm64": "sha256:\(checksum)"]
    let service = RepoEnumGeneratorService(
        client: StubTagClient(),
        releases: StubReleaseClient(releases: [
            .init(tagName: "v11.0.0", publishedAt: "2024-07-01T00:00:00Z", assetDigests: digests),
            .init(tagName: "v10.1.0", publishedAt: "2024-06-01T00:00:00Z", assetDigests: digests),
        ]),
        registry: StubRegistryClient(versions: ["10.1.0", "8.2.1"]))

    let versionsFile = directory.appendingPathComponent("Versions.md")
    try await service.generate(configFile: config, outputDirectory: directory, versionsFile: versionsFile)

    let generated = try String(
        contentsOf: directory.appendingPathComponent("BazelDep+Buildifier.swift"),
        encoding: .utf8)
    /// A GitHub release the registry does not serve cannot be a `bazel_dep`
    /// version, so it is never generated — including as `latest`.
    #expect(!generated.contains("v11_0_0"))
    #expect(generated.contains("static let latest: Buildifier = .v10_1_0"))
    /// The document pins the registry-served version and its release date,
    /// named by module.
    #expect(try String(contentsOf: versionsFile, encoding: .utf8) == """
    # Dependency versions / 相依版本

    | Module / 模組 | Pinned version / 釘住版本 | Published / 發布日期 |
    | --- | --- | --- |
    | buildifier_prebuilt | 10.1.0 | 2024-06-01 |

    """)
}

@Test
func checkComparesPinnedCatalogsWithLatestStableUpstreamWithoutWriting() async throws {
    let directory = try temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    let config = directory.appendingPathComponent("RepoSources.yml")
    try """
    - name: Alpha
      url: https://github.com/owner/alpha
    - name: Beta
      url: https://github.com/owner/beta
      module: beta_mod
    """.write(to: config, atomically: true, encoding: .utf8)

    let pinned = directory.appendingPathComponent("Pinned", isDirectory: true)
    try FileManager.default.createDirectory(at: pinned, withIntermediateDirectories: true)
    let alpha = RepoSource(name: "Alpha", url: "https://github.com/owner/alpha")
    let beta = RepoSource(name: "Beta", url: "https://github.com/owner/beta", module: "beta_mod")
    try (RepoEnumFile(
        source: alpha,
        tags: ["1.9.0", "0.5.0"].compactMap(RepoVersionTag.init(rawTag:))).content + "\n")
        .write(to: pinned.appendingPathComponent("BazelDep+Alpha.swift"), atomically: true, encoding: .utf8)
    try (RepoEnumFile(
        source: beta,
        tags: ["3.0.0", "2.0.0"].compactMap(RepoVersionTag.init(rawTag:))).content + "\n")
        .write(to: pinned.appendingPathComponent("BazelDep+Beta.swift"), atomically: true, encoding: .utf8)
    let before = try snapshot(of: directory)

    let dates = CountingDateClient(dates: ["https://github.com/owner/alpha#v1.9.0": "2023-01-02T00:00:00Z"])
    let service = RepoEnumGeneratorService(
        client: StubTagClient(tagsByURL: [
            "https://github.com/owner/alpha": ["v2.0.0-rc.1", "v1.9.0", "v1.10.0", "v0.5.0"],
        ]),
        releases: StubURLReleaseClient(releasesByURL: [
            "https://github.com/owner/alpha": [
                /// Late evening at UTC-5 is already the next day in UTC.
                .init(tagName: "v1.10.0", publishedAt: "2024-02-03T23:30:00-05:00", assetDigests: [:]),
            ],
            "https://github.com/owner/beta": [
                .init(tagName: "v3.0.0", publishedAt: "2024-05-06T01:02:03Z", assetDigests: [:]),
            ],
        ]),
        registry: StubRegistryClient(versions: ["3.0.0", "2.0.0"]),
        dates: dates)

    let comparisons = try await service.check(configFile: config, pinnedDirectory: pinned)

    #expect(comparisons == [
        RepoDependencyComparison(
            name: "Alpha",
            pinned: RepoPublishedVersion(version: "1.9.0", date: "2023-01-02"),
            latest: RepoPublishedVersion(version: "1.10.0", date: "2024-02-04")),
        RepoDependencyComparison(
            name: "beta_mod",
            pinned: RepoPublishedVersion(version: "3.0.0", date: "2024-05-06"),
            latest: RepoPublishedVersion(version: "3.0.0", date: "2024-05-06")),
    ])
    /// 1.9.0 is older than 1.10.0 numerically, though not lexically.
    #expect(comparisons.map(\.isBehind) == [true, false])
    /// Only the version no release covers is dated by its tag's commit.
    #expect(dates.calls == ["https://github.com/owner/alpha#v1.9.0"])
    #expect(try snapshot(of: directory) == before)
}

@Test
func checkFallsBackToStableTagsOnlyWhenThereAreNoStableReleases() async throws {
    let directory = try temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    let config = directory.appendingPathComponent("RepoSources.yml")
    try """
    - name: Alpha
      url: https://github.com/owner/alpha
    """.write(to: config, atomically: true, encoding: .utf8)
    let pinned = directory.appendingPathComponent("Pinned", isDirectory: true)
    try FileManager.default.createDirectory(at: pinned, withIntermediateDirectories: true)
    let alpha = RepoSource(name: "Alpha", url: "https://github.com/owner/alpha")
    try (RepoEnumFile(
        source: alpha,
        tags: ["1.0.0"].compactMap(RepoVersionTag.init(rawTag:))).content + "\n")
        .write(to: pinned.appendingPathComponent("BazelDep+Alpha.swift"), atomically: true, encoding: .utf8)

    /// No releases: the newest stable tag wins, and prerelease-looking tags
    /// never count. Both dates come from tag commits.
    let dates = CountingDateClient(dates: [
        "https://github.com/owner/alpha#v1.0.0": "2023-01-02T00:00:00Z",
        "https://github.com/owner/alpha#v1.1.0": "2023-06-07T12:00:00Z",
    ])
    let service = RepoEnumGeneratorService(
        client: StubTagClient(tagsByURL: [
            "https://github.com/owner/alpha": ["v2.0.0-rc.1", "v1.0.0", "v1.1.0"],
        ]),
        releases: StubURLReleaseClient(releasesByURL: [:]),
        registry: StubRegistryClient(versions: []),
        dates: dates)

    let comparisons = try await service.check(configFile: config, pinnedDirectory: pinned)

    #expect(comparisons == [
        RepoDependencyComparison(
            name: "Alpha",
            pinned: RepoPublishedVersion(version: "1.0.0", date: "2023-01-02"),
            latest: RepoPublishedVersion(version: "1.1.0", date: "2023-06-07")),
    ])
    #expect(comparisons.first?.isBehind == true)
}

@Test
func comparisonLinesAreColoredByWhetherPinIsBehind() {
    let behind = RepoDependencyComparison(
        name: "rules_apple",
        pinned: RepoPublishedVersion(version: "v1.9.0", date: "2024-01-02"),
        latest: RepoPublishedVersion(version: "1.10.0", date: "2024-03-04"))
    let plain = "rules_apple: now 1.9.0 (2024-01-02), latest 1.10.0 (2024-03-04)"
    #expect(behind.isBehind)
    #expect(behind.line(color: false) == plain)
    #expect(behind.line(color: true) == "\u{1B}[31m\(plain)\u{1B}[0m")

    let current = RepoDependencyComparison(
        name: "rules_cc",
        pinned: RepoPublishedVersion(version: "0.2.2", date: "2024-01-02"),
        latest: RepoPublishedVersion(version: "0.2.2", date: "2024-01-02"))
    #expect(!current.isBehind)
    #expect(current.line(color: true) == "\u{1B}[32m\(current.line(color: false))\u{1B}[0m")

    let ahead = RepoDependencyComparison(
        name: "rules_swift",
        pinned: RepoPublishedVersion(version: "1.10.0", date: "2024-03-04"),
        latest: RepoPublishedVersion(version: "1.9.0", date: "2024-01-02"))
    #expect(!ahead.isBehind)
    #expect(ahead.line(color: true).hasPrefix("\u{1B}[32m"))
}

@Test
func versionsDocumentChangesOnlyWhenPinsChange() async throws {
    let directory = try temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    let config = directory.appendingPathComponent("RepoSources.yml")
    try """
    - name: Alpha
      url: https://github.com/owner/alpha
    """.write(to: config, atomically: true, encoding: .utf8)
    let output = directory.appendingPathComponent("Out", isDirectory: true)
    let versionsFile = directory.appendingPathComponent("docs/Versions.md")
    let url = "https://github.com/owner/alpha"

    try await RepoEnumGeneratorService(
        client: StubTagClient(tagsByURL: [url: ["v1.2.3"]]),
        releases: StubURLReleaseClient(releasesByURL: [
            url: [.init(tagName: "v1.2.3", publishedAt: "2024-03-04T00:00:00Z", assetDigests: [:])],
        ]),
        registry: StubRegistryClient(versions: []))
        .generate(configFile: config, outputDirectory: output, versionsFile: versionsFile)

    let header = """
    # Dependency versions / 相依版本

    | Module / 模組 | Pinned version / 釘住版本 | Published / 發布日期 |
    | --- | --- | --- |

    """
    let first = try Data(contentsOf: versionsFile)
    #expect(String(decoding: first, as: UTF8.self) == header + "| Alpha | 1.2.3 | 2024-03-04 |\n")

    /// The same pins again: no date is fetched, and the document's bytes stay.
    try await RepoEnumGeneratorService(
        client: StubTagClient(tagsByURL: [url: ["v1.2.3"]]),
        releases: FailingReleaseClient(),
        registry: StubRegistryClient(versions: []))
        .generate(configFile: config, outputDirectory: output, versionsFile: versionsFile)
    #expect(try Data(contentsOf: versionsFile) == first)

    /// A new pin rewrites the document.
    try await RepoEnumGeneratorService(
        client: StubTagClient(tagsByURL: [url: ["v1.3.0", "v1.2.3"]]),
        releases: StubURLReleaseClient(releasesByURL: [
            url: [.init(tagName: "v1.3.0", publishedAt: "2025-01-02T03:04:05Z", assetDigests: [:])],
        ]),
        registry: StubRegistryClient(versions: []))
        .generate(configFile: config, outputDirectory: output, versionsFile: versionsFile)
    #expect(try String(contentsOf: versionsFile, encoding: .utf8) == header + "| Alpha | 1.3.0 | 2025-01-02 |\n")
}

@Test
func missingPublicationDateFailsGenerationBeforeAnyWrite() async throws {
    let directory = try temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    let config = directory.appendingPathComponent("RepoSources.yml")
    try """
    - name: Alpha
      url: https://github.com/owner/alpha
    """.write(to: config, atomically: true, encoding: .utf8)
    let output = directory.appendingPathComponent("Out", isDirectory: true)
    let versionsFile = directory.appendingPathComponent("Versions.md")
    let url = "https://github.com/owner/alpha"

    let service = RepoEnumGeneratorService(
        client: StubTagClient(tagsByURL: [url: ["v1.2.3"]]),
        releases: StubURLReleaseClient(releasesByURL: [
            url: [.init(tagName: "v1.2.3", publishedAt: nil, assetDigests: [:])],
        ]),
        registry: StubRegistryClient(versions: []))

    await #expect(throws: RepoEnumGeneratorError.self) {
        try await service.generate(configFile: config, outputDirectory: output, versionsFile: versionsFile)
    }
    #expect(!FileManager.default.fileExists(atPath: output.path))
    #expect(!FileManager.default.fileExists(atPath: versionsFile.path))
}

@Test
func tagCommitDateResolvesAnnotatedAndLightweightTags() async throws {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [TagDateURLProtocol.self]
    let session = URLSession(configuration: config)
    defer { session.invalidateAndCancel() }

    let client = GitHubTagDateClient(session: session, token: "fixture-token")
    let repository = "https://github.com/owner/repository.git"

    #expect(try await client.commitDate(for: repository, tag: "v1.0.0") == "2024-03-05T23:30:00Z")
    #expect(try await client.commitDate(for: repository, tag: "v2.0.0") == "2023-07-08T09:10:11Z")
    await #expect(throws: RepoEnumGeneratorError.self) {
        _ = try await client.commitDate(for: repository, tag: "v3.0.0")
    }
}

// MARK: - StubTagClient

private struct StubTagClient: GitHubTagFetching {
    var tagsByURL: [String: [String]] = [:]

    func tags(for url: String) async throws -> [String] { tagsByURL[url] ?? [] }
}

// MARK: - StubURLReleaseClient

private struct StubURLReleaseClient: GitHubReleaseFetching {
    let releasesByURL: [String: [GitHubRelease]]

    func releases(for url: String) async throws -> [GitHubRelease] { releasesByURL[url] ?? [] }
}

// MARK: - FailingReleaseClient

private struct FailingReleaseClient: GitHubReleaseFetching {
    func releases(for _: String) async throws -> [GitHubRelease] {
        throw URLError(.notConnectedToInternet)
    }
}

// MARK: - CountingDateClient

/// Dates tags by `<repository URL>#<tag>` and records every lookup.
private final class CountingDateClient: GitHubTagDateFetching, @unchecked Sendable {
    private let lock = NSLock()
    private let dates: [String: String]
    private var recorded: [String] = []

    init(dates: [String: String]) {
        self.dates = dates
    }

    var calls: [String] {
        lock.withLock { recorded }
    }

    func commitDate(for repositoryURL: String, tag: String) async throws -> String {
        let key = "\(repositoryURL)#\(tag)"
        lock.withLock { recorded.append(key) }
        guard let date = dates[key] else {
            throw RepoEnumGeneratorError.missingPublicationDate(key)
        }
        return date
    }
}

private func temporaryDirectory() throws -> URL {
    let directory = URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("repo-enum-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
}

/// Every file under `directory` by relative path, with its bytes.
private func snapshot(of directory: URL) throws -> [String: Data] {
    var files: [String: Data] = [:]
    for path in try FileManager.default.subpathsOfDirectory(atPath: directory.path) {
        let url = directory.appendingPathComponent(path)
        var isDirectory: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        files[path] = isDirectory.boolValue ? Data() : try Data(contentsOf: url)
    }
    return files
}

// MARK: - StubReleaseClient

private struct StubReleaseClient: GitHubReleaseFetching {
    let releases: [GitHubRelease]

    func releases(for _: String) async throws -> [GitHubRelease] { releases }
}

// MARK: - StubRegistryClient

private struct StubRegistryClient: ModuleVersionFetching {
    let versions: [String]

    func versions(forModule _: String) async throws -> [String] { versions }
}

@Test
func githubErrorIsReadable() async {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [MockURLProtocol.self]
    let session = URLSession(configuration: config)

    MockURLProtocolStorage.shared.setHandler { request in
        let body = #"{"message":"API rate limit exceeded"}"#.data(using: .utf8)!
        let response = HTTPURLResponse(
            url: try #require(request.url),
            statusCode: 403,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"])!
        return (response, body)
    }

    let client = GitHubTagClient(session: session, token: nil)

    await #expect(throws: RepoEnumGeneratorError.self) {
        _ = try await client.tags(for: "https://github.com/bazelbuild/rules_apple")
    }
}

@Test
func githubClientsReadPastShortAndFilteredPages() async throws {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [PagedGitHubURLProtocol.self]
    let session = URLSession(configuration: config)
    defer { session.invalidateAndCancel() }

    let tags = try await GitHubTagClient(session: session, token: "fixture-token")
        .tags(for: "https://github.com/owner/repository.git")
    #expect(tags == ["v1.0.0", "v2.0.0"])

    let releases = try await GitHubReleaseClient(session: session, token: "fixture-token")
        .releases(for: "https://github.com/owner/repository.git")
    #expect(releases == [GitHubRelease(
        tagName: "v2.0.0",
        publishedAt: "2024-03-04T05:06:07Z",
        assetDigests: ["tool.zip": "sha256:abcd"])])
}

@Test
func registryVersionsSkipYankedReleases() async throws {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [RegistryMockURLProtocol.self]
    let session = URLSession(configuration: config)

    let client = BazelRegistryClient(session: session)
    let versions = try await client.versions(forModule: "rules_cc")

    #expect(versions == ["0.2.20", "0.2.22"])
}

// MARK: - RegistryMockURLProtocol

/// Serves one fixed BCR metadata payload; kept separate from `MockURLProtocol`
/// so the two network tests can run in parallel without sharing a handler.
private final class RegistryMockURLProtocol: URLProtocol, @unchecked Sendable {
    private static let payload = #"""
    {
        "versions": ["0.2.20", "0.2.21", "0.2.22"],
        "yanked_versions": {"0.2.21": "broken release"}
    }
    """#

    override class func canInit(with _: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(Self.payload.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() { }
}

// MARK: - MockURLProtocol

private final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with _: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        do {
            let (response, data) = try MockURLProtocolStorage.shared.handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() { }
}

// MARK: - MockURLProtocolStorage

private final class MockURLProtocolStorage: @unchecked Sendable {
    static let shared = MockURLProtocolStorage()

    private let lock = NSLock()
    private var currentHandler: @Sendable (URLRequest) throws -> (HTTPURLResponse, Data) = { _ in
        fatalError("Handler not set")
    }

    func setHandler(_ handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)) {
        lock.withLock { currentHandler = handler }
    }

    func handler(_ request: URLRequest) throws -> (HTTPURLResponse, Data) {
        let handler = lock.withLock { currentHandler }
        return try handler(request)
    }
}

// MARK: - PagedGitHubURLProtocol

private final class PagedGitHubURLProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with _: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        do {
            let url = try #require(request.url)
            let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
            let query = components.queryItems ?? []
            let page = try #require(query.first { $0.name == "page" }?.value)
            try #require(query.first { $0.name == "per_page" }?.value == "100")
            try #require(request.value(forHTTPHeaderField: "Accept") == "application/vnd.github+json")
            try #require(request.value(forHTTPHeaderField: "User-Agent") == "Bazelize RepoEnumGenerator")
            try #require(request.value(forHTTPHeaderField: "Authorization") == "Bearer fixture-token")

            let payload: String
            switch (url.path, page) {
            case ("/repos/owner/repository/tags", "1"):
                payload = #"[{"name":"v1.0.0"}]"#
            case ("/repos/owner/repository/tags", "2"):
                payload = #"[{"name":"v2.0.0"}]"#
            case ("/repos/owner/repository/releases", "1"):
                payload = #"[{"tag_name":"draft","draft":true,"prerelease":false,"assets":[]},{"tag_name":"rc","draft":false,"prerelease":true,"assets":[]}]"#
            case ("/repos/owner/repository/releases", "2"):
                payload = #"[{"tag_name":"v2.0.0","published_at":"2024-03-04T05:06:07Z","draft":false,"prerelease":false,"assets":[{"name":"tool.zip","digest":"sha256:abcd"},{"name":"unsigned.zip","digest":null}]}]"#
            case ("/repos/owner/repository/tags", "3"), ("/repos/owner/repository/releases", "3"):
                payload = "[]"
            default:
                throw URLError(.badServerResponse)
            }
            let response = try #require(HTTPURLResponse(
                url: url, statusCode: 200, httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]))
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(payload.utf8))
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() { }
}

// MARK: - TagDateURLProtocol

private final class TagDateURLProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with _: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        do {
            let url = try #require(request.url)
            try #require(request.value(forHTTPHeaderField: "Authorization") == "Bearer fixture-token")

            let payload: String
            switch url.path {
            /// The commit endpoint resolves both annotated and lightweight tags.
            case "/repos/owner/repository/commits/tags/v1.0.0":
                payload = #"{"commit":{"committer":{"date":"2024-03-05T23:30:00Z"}}}"#
            case "/repos/owner/repository/commits/tags/v2.0.0":
                payload = #"{"commit":{"committer":{"date":"2023-07-08T09:10:11Z"}}}"#
            /// A commit GitHub reports no committer for has no date.
            case "/repos/owner/repository/commits/tags/v3.0.0":
                payload = #"{"commit":{"committer":null}}"#
            default:
                throw URLError(.badServerResponse)
            }
            let response = try #require(HTTPURLResponse(
                url: url, statusCode: 200, httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]))
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(payload.utf8))
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() { }
}
