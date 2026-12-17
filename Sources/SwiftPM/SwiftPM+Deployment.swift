//
//  SwiftPM+Deployment.swift
//
//
//  The platform version a package's targets are compiled at.
//

import Foundation
@preconcurrency import PathKit

// MARK: - SwiftPM.ApplePlatform

extension SwiftPM {
    /// An Apple platform a manifest declares a version for, spelled the way the
    /// manifest spells it.
    package enum ApplePlatform: String, CaseIterable, Comparable, Sendable {
        case driverKit = "driverkit"
        case iOS = "ios"
        case macCatalyst = "maccatalyst"
        case macOS = "macos"
        case tvOS = "tvos"
        case visionOS = "visionos"
        case watchOS = "watchos"

        package static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }
}

extension SwiftPM.Platform {
    /// The Apple platform this declaration is for; `nil` for any other.
    package var apple: SwiftPM.ApplePlatform? {
        .init(rawValue: platformName)
    }
}

// MARK: - SwiftPM.Deployment

extension SwiftPM {
    /// Which platform version each of a package's targets is compiled at.
    ///
    /// SwiftPM takes the higher of what the package declares and what the consumer
    /// asks for. A package target here is compiled at the project's deployment
    /// target, because the version lives in the platform transition of the bundle
    /// rule that pulls the target in, and a library rule has no version of its
    /// own. A package that requires more than the project does therefore fails to
    /// compile, and saying so beats an availability error deep in someone else's
    /// source.
    package struct Deployment: Sendable {
        /// A version per platform.
        package typealias Floors = [ApplePlatform: String]

        /// The project's deployment target per platform.
        package let project: Floors

        /// The oldest version the installed SDK builds each platform for, for the
        /// platforms something asked about.
        package let sdk: Floors

        /// The macOS release each Mac Catalyst (iOS) version is, as the SDK's
        /// `VersionMap.iOSMac_macOS` says. Empty until something loaded it.
        package let catalystMacOS: [String: String]

        package init(project: Floors, sdk: Floors = [:], catalystMacOS: [String: String] = [:]) {
            self.project = project
            self.sdk = sdk
            self.catalystMacOS = catalystMacOS
        }

        /// What the package requires: its own declaration, else what the project
        /// builds the platform for, else the oldest version the SDK supports.
        /// `nil` only when none of them is known.
        package func required(_ package: Package, platform: ApplePlatform) -> String? {
            if
                let declared = package.manifest.platforms
                    .first(where: { $0.apple == platform })?
                    .version,
                !declared.isEmpty
            {
                return declared
            }

            return project[platform] ?? sdk[platform]
        }

        /// The platforms where the package asks for more than the project provides.
        ///
        /// Only a version the manifest states counts. SwiftPM raises both sides to
        /// its own floor before comparing them — a package that declares nothing is
        /// never the reason a graph is rejected — so the default is not something to
        /// warn about.
        package func unmet(_ package: Package) -> [(platform: ApplePlatform, required: String, project: String)] {
            project.keys.sorted().compactMap { platform in
                guard
                    let floor = project[platform],
                    let declared = package.manifest.platforms
                        .first(where: { $0.apple == platform })?
                        .version,
                    Self.isNewer(declared, than: floor)
                else {
                    return nil
                }

                return (platform, declared, floor)
            }
        }

        package static func isNewer(_ version: String, than other: String) -> Bool {
            let left = components(version)
            let right = components(other)

            for index in 0 ..< max(left.count, right.count) {
                let lhs = index < left.count ? left[index] : 0
                let rhs = index < right.count ? right[index] : 0
                if lhs != rhs { return lhs > rhs }
            }

            return false
        }

        private static func components(_ version: String) -> [Int] {
            version.split(separator: ".").map { Int($0) ?? 0 }
        }
    }
}

// MARK: - Floors

extension SwiftPM.Deployment {
    /// Per platform, the newest version declared for it. An empty or missing
    /// version declares nothing.
    package static func newest(_ declarations: some Sequence<(SwiftPM.ApplePlatform, String?)>) -> Floors {
        fold(declarations) { candidate, kept in isNewer(candidate, than: kept) }
    }

    /// Per platform, the oldest version declared for it. An empty or missing
    /// version declares nothing.
    package static func oldest(_ declarations: some Sequence<(SwiftPM.ApplePlatform, String?)>) -> Floors {
        fold(declarations) { candidate, kept in isNewer(kept, than: candidate) }
    }

    private static func fold(
        _ declarations: some Sequence<(SwiftPM.ApplePlatform, String?)>,
        replaces: (String, String) -> Bool)
        -> Floors
    {
        var floors: Floors = [:]
        for (platform, version) in declarations {
            guard let version, !version.isEmpty else { continue }
            if let kept = floors[platform], !replaces(version, kept) { continue }
            floors[platform] = version
        }
        return floors
    }
}
