import Foundation
import PathKit
import Synchronization
import Testing
@testable import SwiftPM
@testable import SwiftPMLoader

// MARK: - SDKMetadataTests

/// What an SDK's settings say a deployment version is, read from injected data so
/// nothing depends on the installed Xcode.
struct SDKMetadataTests {
    private func plist(_ body: String) -> Data {
        Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict>\(body)</dict></plist>
        """.utf8)
    }

    private let settings = """
    <key>SupportedTargets</key><dict>
        <key>macosx</key><dict><key>MinimumDeploymentTarget</key><string>12.0</string></dict>
        <key>iosmac</key><dict><key>MinimumDeploymentTarget</key><string>13.1</string></dict>
        <key>broken</key><dict><key>MinimumDeploymentTarget</key><string></string></dict>
    </dict>
    <key>VersionMap</key><dict><key>iOSMac_macOS</key><dict>
        <key>13.1</key><string>10.15</string>
        <key>16.2</key><string>13.1</string>
        <key>27.1</key><string>27.2</string>
    </dict></dict>
    """

    @Test
    func minimumsAndTheCatalystMapAreRead() throws {
        let metadata = try SDKMetadata(sdk: "macosx", plist: plist(settings))

        #expect(try metadata.minimum(target: "macosx") == "12.0")
        #expect(try metadata.minimum(target: "iosmac") == "13.1")
        #expect(metadata.catalystMacOS == ["13.1": "10.15", "16.2": "13.1", "27.1": "27.2"])
    }

    @Test
    func aMissingOrEmptyMinimumNamesTheSDK() throws {
        let metadata = try SDKMetadata(sdk: "xros", plist: plist(settings))

        for target in ["xros", "broken"] {
            #expect(throws: SDKMetadataError.missing(
                sdk: "xros",
                key: "SupportedTargets.\(target).MinimumDeploymentTarget"))
            {
                try metadata.minimum(target: target)
            }
        }
    }

    @Test
    func anSDKWithoutACatalystMapCannotMapOne() throws {
        let metadata = try SDKMetadata(sdk: "macosx", plist: plist(""))

        #expect(throws: SDKMetadataError.missing(sdk: "macosx", key: "VersionMap.iOSMac_macOS")) {
            try metadata.catalystMap()
        }
    }

    @Test(arguments: [
        Data("not a plist".utf8),
        Data(#"<?xml version="1.0"?><plist version="1.0"><array/></plist>"#.utf8),
    ])
    func malformedSettingsNameTheSDK(data: Data) {
        do {
            _ = try SDKMetadata(sdk: "watchos", plist: data)
            Issue.record("malformed settings were accepted")
        } catch let error as SDKMetadataError {
            #expect(error.description.contains("watchos"))
            if case .malformed = error {} else { Issue.record("\(error)") }
        } catch {
            Issue.record("\(error)")
        }
    }

    @Test
    func aWronglyTypedMapIsMalformed() {
        let body = "<key>VersionMap</key><dict><key>iOSMac_macOS</key><array/></dict>"

        #expect(throws: SDKMetadataError.self) {
            try SDKMetadata(sdk: "macosx", plist: plist(body))
        }
    }

    @Test
    func anUnreadableSettingsFileNamesTheSDKAndPath() throws {
        let fixture = MissingSettings()
        defer { try? fixture.root.delete() }
        try fixture.root.mkpath()
        do {
            _ = try SDKMetadata(sdk: "iphoneos", settings: fixture.settings)
            Issue.record("missing SDK settings were accepted")
        } catch let error as SDKMetadataError {
            #expect(error.localizedDescription.contains("iphoneos"))
            #expect(error.localizedDescription.contains(fixture.settings.string))
        }
    }

    private struct MissingSettings {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        var settings: Path { root + "SDKSettings.plist" }
    }

    // MARK: Resolution

    private func loader(_ reads: Reads) -> SwiftPM.Deployment.SDKLoader {
        { sdk in
            reads.record(sdk)
            return SDKMetadata(
                sdk: sdk,
                minimums: ["macosx": "12.0", "iosmac": "13.1", "iphoneos": "15.0", "xros": "1.0"],
                catalystMacOS: ["13.1": "10.15", "16.2": "13.1", "27.1": "27.2"])
        }
    }

    @Test
    func onlyTheSDKsOfTheAskedPlatformsAreReadOnce() async throws {
        let reads = Reads()
        let resolved = try await SwiftPM.Deployment(project: [:])
            .resolvingSDKDefaults(for: [.macOS, .macCatalyst, .iOS], load: loader(reads))

        #expect(reads.sdks.sorted() == ["iphoneos", "macosx"])
        #expect(resolved.sdk == [.macOS: "12.0", .macCatalyst: "13.1", .iOS: "15.0"])
        #expect(resolved.catalystMacOS["16.2"] == "13.1")
    }

    @Test
    func whatIsKnownIsNotReadAgain() async throws {
        let reads = Reads()
        let known = SwiftPM.Deployment(project: [:], sdk: [.macOS: "99.0"])
        let resolved = try await known.resolvingSDKDefaults(for: [.macOS], load: loader(reads))

        #expect(reads.sdks.isEmpty)
        #expect(resolved.sdk == [.macOS: "99.0"])
    }

    @Test
    func anSDKThatCannotBeReadFailsResolutionByName() async {
        let failing: SwiftPM.Deployment.SDKLoader = { sdk in
            throw SDKMetadataError.unreadable(sdk: sdk, reason: "gone")
        }

        await #expect(throws: SDKMetadataError.unreadable(sdk: "appletvos", reason: "gone")) {
            try await SwiftPM.Deployment(project: [:]).resolvingSDKDefaults(for: [.tvOS], load: failing)
        }
    }

    @Test
    func aProjectKeepsEveryDeclarationAndTheSDKMinimumOfWhatItLeavesOut() async throws {
        let reads = Reads()
        let deployment = try await SwiftPM.Deployment.resolve(
            [
                .init(explicit: [.macOS: "14.0", .iOS: "17.0"], built: [.macOS]),
                /// Builds iOS and says nothing: the SDK minimum is the oldest.
                .init(explicit: [:], built: [.iOS]),
                /// Builds macOS at the SDK minimum beside the one declaring 14.0.
                .init(explicit: [:], built: [.macOS]),
            ],
            load: loader(reads))

        #expect(deployment.project == [.macOS: "12.0", .iOS: "15.0"])
        #expect(reads.sdks.sorted() == ["iphoneos", "macosx"])
    }

    @Test
    func aPlatformNoTargetBuildsIsNotReadFromTheSDK() async throws {
        let reads = Reads()
        let deployment = try await SwiftPM.Deployment.resolve(
            [.init(explicit: [.tvOS: "16.0"], built: [.tvOS])],
            load: loader(reads))

        #expect(deployment.project == [.tvOS: "16.0"])
        #expect(reads.sdks.isEmpty)
    }

    // MARK: Catalyst

    @Test
    func aCatalystVersionIsTheMacOSTheSDKMapsItTo() throws {
        let deployment = SwiftPM.Deployment(
            project: [:],
            catalystMacOS: ["13.1": "10.15", "16.2": "13.1", "27.1": "27.2"])

        #expect(try deployment.catalystMacOSVersion(iOS: "16.2") == "13.1")
        #expect(try deployment.catalystMacOSVersion(iOS: "27.1") == "27.2")
        #expect(try deployment.catalystMacOSVersion(iOS: "13.1.0") == "10.15")
    }

    @Test
    func anUnmappedCatalystVersionIsAnError() {
        let deployment = SwiftPM.Deployment(project: [:], catalystMacOS: ["13.1": "10.15"])

        #expect(throws: SDKMetadataError.unmappedCatalystVersion(sdk: "macosx", iOS: "14.0")) {
            try deployment.catalystMacOSVersion(iOS: "14.0")
        }
        #expect(throws: SDKMetadataError.missing(sdk: "macosx", key: "VersionMap.iOSMac_macOS")) {
            try SwiftPM.Deployment(project: [:]).catalystMacOSVersion(iOS: "14.0")
        }
    }
}

// MARK: - Reads

/// The SDKs a loader was asked for.
private final class Reads: Sendable {
    private let names = Mutex<[String]>([])

    var sdks: [String] { names.withLock { $0 } }

    func record(_ sdk: String) {
        names.withLock { $0.append(sdk) }
    }
}
