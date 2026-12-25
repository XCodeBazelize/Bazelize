//
//  SwiftPM+DeploymentLoader.swift
//
//
//  What the installed SDK and the project say a platform version is.
//

import Commands
import Foundation
@preconcurrency import PathKit
import SwiftPM
import Xcode

// MARK: - Platform

extension SwiftPM.ApplePlatform {
    /// The platform an SDK builds for.
    package init?(sdk: SDK) {
        switch sdk {
        case .iOS:
            self = .iOS
        case .macOS:
            self = .macOS
        case .tvOS:
            self = .tvOS
        case .watchOS:
            self = .watchOS
        case .visionOS:
            self = .visionOS
        case .driverKit:
            self = .driverKit
        case .auto:
            return nil
        }
    }

    /// The SDK that holds the platform's `SDKSettings.plist`, and the key of the
    /// platform in its `SupportedTargets`. Mac Catalyst is the macOS SDK's `iosmac`.
    fileprivate var sdkSource: (sdk: String, target: String) {
        switch self {
        case .macOS: ("macosx", "macosx")
        case .macCatalyst: ("macosx", "iosmac")
        case .iOS: ("iphoneos", "iphoneos")
        case .tvOS: ("appletvos", "appletvos")
        case .watchOS: ("watchos", "watchos")
        case .visionOS: ("xros", "xros")
        case .driverKit: ("driverkit", "driverkit")
        }
    }
}

// MARK: - SDKMetadataError

/// Why an SDK could not say what a platform version is. Every case names the SDK.
package enum SDKMetadataError: Error, LocalizedError, CustomStringConvertible, Equatable {
    case unreadable(sdk: String, reason: String)
    case malformed(sdk: String, reason: String)
    case missing(sdk: String, key: String)
    case unmappedCatalystVersion(sdk: String, iOS: String)
    /// A rule needs a minimum version of `platform` for `subject` and nothing
    /// resolved one: not the target, the project nor the SDK.
    case noMinimum(subject: String, platform: String, sdk: String)

    package var errorDescription: String? { description }

    package var description: String {
        switch self {
        case .unreadable(let sdk, let reason):
            "The \(sdk) SDK settings could not be read: \(reason)"
        case .malformed(let sdk, let reason):
            "The \(sdk) SDK settings are malformed: \(reason)"
        case .missing(let sdk, let key):
            "The \(sdk) SDK settings have no \(key)."
        case .noMinimum(let subject, let platform, let sdk):
            "\(subject) has no minimum \(platform) version: it sets none and the \(sdk) SDK settings were not resolved for it."
        case .unmappedCatalystVersion(let sdk, let iOS):
            "The \(sdk) SDK has no macOS release for Mac Catalyst iOS \(iOS) in VersionMap.iOSMac_macOS."
        }
    }
}

// MARK: - SDKMetadata

/// What one SDK's `SDKSettings.plist` says about deployment versions.
package struct SDKMetadata: Sendable, Equatable {
    package let sdk: String
    /// `SupportedTargets.<target>.MinimumDeploymentTarget`, by target.
    package let minimums: [String: String]
    /// `VersionMap.iOSMac_macOS`: the macOS release of each Catalyst iOS version.
    package let catalystMacOS: [String: String]

    package init(sdk: String, minimums: [String: String], catalystMacOS: [String: String]) {
        self.sdk = sdk
        self.minimums = minimums
        self.catalystMacOS = catalystMacOS
    }

    /// Parses the contents of an `SDKSettings.plist`.
    package init(sdk: String, plist data: Data) throws {
        let root: Any
        do {
            root = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        } catch {
            throw SDKMetadataError.malformed(sdk: sdk, reason: error.localizedDescription)
        }

        guard let settings = root as? [String: Any] else {
            throw SDKMetadataError.malformed(sdk: sdk, reason: "the root is not a dictionary")
        }

        var minimums: [String: String] = [:]
        if let supported = settings["SupportedTargets"] {
            guard let targets = supported as? [String: Any] else {
                throw SDKMetadataError.malformed(sdk: sdk, reason: "SupportedTargets is not a dictionary")
            }
            for (target, entry) in targets {
                guard
                    let entry = entry as? [String: Any],
                    let minimum = entry["MinimumDeploymentTarget"] as? String,
                    !minimum.isEmpty
                else {
                    continue
                }
                minimums[target] = minimum
            }
        }

        var catalyst: [String: String] = [:]
        if let versionMap = settings["VersionMap"] {
            guard let maps = versionMap as? [String: Any] else {
                throw SDKMetadataError.malformed(sdk: sdk, reason: "VersionMap is not a dictionary")
            }
            if let raw = maps["iOSMac_macOS"] {
                guard let map = raw as? [String: Any] else {
                    throw SDKMetadataError.malformed(sdk: sdk, reason: "VersionMap.iOSMac_macOS is not a dictionary")
                }
                for (ios, macOS) in map {
                    guard let macOS = macOS as? String, !macOS.isEmpty else {
                        throw SDKMetadataError.malformed(
                            sdk: sdk,
                            reason: "VersionMap.iOSMac_macOS has no macOS version for \(ios)")
                    }
                    catalyst[ios] = macOS
                }
            }
        }

        self.init(sdk: sdk, minimums: minimums, catalystMacOS: catalyst)
    }

    /// Reads the settings of the installed SDK of that name.
    package static func load(sdk: String) async throws -> Self {
        let directory: Path
        do {
            directory = try await Commands.xcrun.showSDK(sdk: sdk)
        } catch {
            throw SDKMetadataError.unreadable(sdk: sdk, reason: "xcrun could not locate it: \(error)")
        }

        return try .init(sdk: sdk, settings: directory + "SDKSettings.plist")
    }

    package init(sdk: String, settings file: Path) throws {
        let data: Data
        do {
            data = try file.read()
        } catch {
            throw SDKMetadataError.unreadable(sdk: sdk, reason: "\(file.string): \(error)")
        }

        self = try .init(sdk: sdk, plist: data)
    }

    /// The oldest version the SDK builds `SupportedTargets.<target>` for.
    package func minimum(target: String) throws -> String {
        guard let minimum = minimums[target] else {
            throw SDKMetadataError.missing(sdk: sdk, key: "SupportedTargets.\(target).MinimumDeploymentTarget")
        }
        return minimum
    }

    /// The Catalyst map; an SDK that has none cannot say.
    package func catalystMap() throws -> [String: String] {
        guard !catalystMacOS.isEmpty else {
            throw SDKMetadataError.missing(sdk: sdk, key: "VersionMap.iOSMac_macOS")
        }
        return catalystMacOS
    }
}

// MARK: - Deployment

extension SwiftPM.Deployment {
    /// What one project target says about the platforms it builds.
    package struct TargetFacts: Sendable {
        /// The deployment target the target sets, per platform. Mac Catalyst's is
        /// the iOS one, on a target that supports Catalyst.
        package var explicit: Floors
        /// The platforms the target builds for.
        package var built: Set<SwiftPM.ApplePlatform>

        package init(explicit: Floors, built: Set<SwiftPM.ApplePlatform>) {
            self.explicit = explicit
            self.built = built
        }
    }

    package typealias SDKLoader = (String) async throws -> SDKMetadata

    /// Reads the installed SDK.
    package static func installedSDK(_ sdk: String) async throws -> SDKMetadata {
        try await SDKMetadataCache.shared.read(sdk)
    }

    /// The versions a package's targets end up compiled at: the lowest deployment
    /// target of the project's own targets, per platform, because that is the one
    /// a package has to be buildable against.
    ///
    /// Every declaration the project makes is kept. A platform a target builds for
    /// without saying which version stands at the oldest the installed SDK can
    /// build, the same answer Xcode uses, and takes part in the aggregation like a
    /// declaration. A platform no target builds for cannot fail, so it is left out
    /// unless something declared it.
    package static func of(_ project: borrowing Xcode.Project) async throws -> Self {
        var facts: [TargetFacts] = []
        project.forEachTarget { target in
            facts.append(Self.facts(of: target))
        }

        return try await resolve(facts, load: { try await installedSDK($0) })
    }

    /// `of`, for the facts of the targets.
    package static func resolve(_ targets: [TargetFacts], load: SDKLoader) async throws -> Self {
        var needed: Set<SwiftPM.ApplePlatform> = []
        for target in targets {
            for platform in target.built where target.explicit[platform] == nil {
                needed.insert(platform)
            }
            /// The Catalyst version map is read once Catalyst is built at all.
            if target.built.contains(.macCatalyst) {
                needed.insert(.macCatalyst)
            }
        }

        let resolved = try await Self(project: [:])
            .resolvingSDKDefaults(for: needed, load: load)

        var declared: [(SwiftPM.ApplePlatform, String?)] = []
        for target in targets {
            declared += target.explicit.map { ($0.key, $0.value) }
            for platform in target.built where target.explicit[platform] == nil {
                declared.append((platform, resolved.sdk[platform]))
            }
        }

        return .init(
            project: oldest(declared),
            sdk: resolved.sdk,
            catalystMacOS: resolved.catalystMacOS)
    }

    /// The oldest versions the installed SDK builds each of the platforms for,
    /// added to what is already known. Only the SDKs those platforms live in are
    /// read, once each, and a platform already known is not read again.
    package func resolvingSDKDefaults(
        for platforms: Set<SwiftPM.ApplePlatform>,
        load: SDKLoader = { try await SwiftPM.Deployment.installedSDK($0) })
        async throws -> Self
    {
        var floors = sdk
        var map = catalystMacOS
        var loaded: [String: SDKMetadata] = [:]

        for platform in platforms.sorted() {
            let needsFloor = floors[platform] == nil
            let needsMap = platform == .macCatalyst && map.isEmpty
            guard needsFloor || needsMap else { continue }

            let source = platform.sdkSource
            let metadata: SDKMetadata
            if let known = loaded[source.sdk] {
                metadata = known
            } else {
                metadata = try await load(source.sdk)
                loaded[source.sdk] = metadata
            }

            if needsFloor {
                floors[platform] = try metadata.minimum(target: source.target)
            }
            if needsMap {
                map = try metadata.catalystMap()
            }
        }

        return .init(project: project, sdk: floors, catalystMacOS: map)
    }

    /// The deployment target a project target builds a platform for: what it
    /// sets, else, only where the target builds that platform at all, the oldest
    /// version the SDK supports. A platform the target does not build has no
    /// version of its own, whatever the SDK could say about it.
    package func minimumOS(
        for target: borrowing Xcode.Target,
        platform: SwiftPM.ApplePlatform)
        -> String?
    {
        if let declared = Self.setting(of: target, platform: platform) {
            return declared
        }
        guard Self.builds(target, platform: platform) else { return nil }
        return sdk[platform]
    }

    /// `minimumOS(for:platform:)`, or the error naming the platform and SDK
    /// when nothing resolved one.
    package func requiredMinimumOS(
        for target: borrowing Xcode.Target,
        named subject: String,
        platform: SwiftPM.ApplePlatform)
        throws -> String
    {
        guard let version = minimumOS(for: target, platform: platform) else {
            throw SDKMetadataError.noMinimum(
                subject: subject,
                platform: platform.rawValue,
                sdk: platform.sdkSource.sdk)
        }
        return version
    }

    /// The macOS release a Catalyst deployment target (an iOS version) is, by the
    /// SDK's own map. Only the bundle's `LSMinimumSystemVersion` reads it.
    package func catalystMacOSVersion(iOS version: String) throws -> String {
        let name = SwiftPM.ApplePlatform.macCatalyst.sdkSource.sdk
        guard !catalystMacOS.isEmpty else {
            throw SDKMetadataError.missing(sdk: name, key: "VersionMap.iOSMac_macOS")
        }

        /// `13.0` and `13` are one version.
        for (ios, macOS) in catalystMacOS where !Self.isNewer(ios, than: version) && !Self.isNewer(version, than: ios) {
            return macOS
        }

        throw SDKMetadataError.unmappedCatalystVersion(sdk: name, iOS: version)
    }

    // MARK: Private

    private static func setting(
        of target: borrowing Xcode.Target,
        platform: SwiftPM.ApplePlatform)
        -> String?
    {
        let value: String? = switch platform {
        case .macOS: target.prefer(\.platform.macOS)
        case .iOS, .macCatalyst: target.prefer(\.platform.iOS)
        case .tvOS: target.prefer(\.platform.tvOS)
        case .watchOS: target.prefer(\.platform.watchOS)
        case .visionOS: target.prefer(\.platform.visionOS)
        case .driverKit: target.prefer(\.platform.driverKit)
        }

        guard let value, !value.isEmpty else { return nil }
        return value
    }

    private static func builds(_ target: borrowing Xcode.Target, platform: SwiftPM.ApplePlatform) -> Bool {
        if platform == .macCatalyst { return target.prefer(\.platform.supportsMacCatalyst) ?? false }
        if target.prefer(\.platform.resolvedSDK).flatMap(SwiftPM.ApplePlatform.init(sdk:)) == platform { return true }
        return target.prefer(\.platform.supportedPlatforms)?.contains { SwiftPM.ApplePlatform(sdk: $0) == platform } ?? false
    }

    private static func facts(of target: borrowing Xcode.Target) -> TargetFacts {
        var built: Set<SwiftPM.ApplePlatform> = []

        if let sdk = target.prefer(\.platform.resolvedSDK).flatMap(SwiftPM.ApplePlatform.init(sdk:)) {
            built.insert(sdk)
        }
        for sdk in target.prefer(\.platform.supportedPlatforms) ?? [] {
            if let platform = SwiftPM.ApplePlatform(sdk: sdk) { built.insert(platform) }
        }
        let catalyst = target.prefer(\.platform.supportsMacCatalyst) ?? false
        if catalyst { built.insert(.macCatalyst) }

        var explicit: Floors = [:]
        for platform in SwiftPM.ApplePlatform.allCases where platform != .macCatalyst || catalyst {
            if let value = setting(of: target, platform: platform) {
                explicit[platform] = value
            }
        }

        return .init(explicit: explicit, built: built)
    }
}

// MARK: - SDKMetadataCache

/// One SDK discovery shared by concurrent generation runs. Cancelling a caller
/// does not cancel the discovery another caller is waiting for.
private actor SDKMetadataCache {
    static let shared = SDKMetadataCache()
    private var pending: [String: Task<SDKMetadata, any Error>] = [:]

    func read(_ sdk: String) async throws -> SDKMetadata {
        if let task = pending[sdk] { return try await task.value }
        let task = Task { @concurrent in try await SDKMetadata.load(sdk: sdk) }
        pending[sdk] = task
        return try await task.value
    }
}
