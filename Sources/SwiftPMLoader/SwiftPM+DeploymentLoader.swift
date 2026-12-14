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

    /// The SDK whose platform directory holds the platform's `XCTest`.
    private var sdkName: String? {
        switch self {
        case .macOS, .macCatalyst: "macosx"
        case .iOS: "iphoneos"
        case .tvOS: "appletvos"
        case .watchOS: "watchos"
        case .visionOS: "xros"
        case .driverKit: nil
        }
    }

    /// How a Mach-O build-version load command names the platform.
    private var machOName: String? {
        switch self {
        case .macOS: "MACOS"
        case .macCatalyst: "MACCATALYST"
        case .iOS: "IOS"
        case .tvOS: "TVOS"
        case .watchOS: "WATCHOS"
        case .visionOS: "XROS"
        case .driverKit: nil
        }
    }

    /// The oldest version the installed SDK can build the platform for.
    ///
    /// This is how SwiftPM answers the question for a platform it has no floor
    /// for: the deployment target of the `XCTest` the SDK ships is the oldest
    /// version that SDK supports. A platform the toolchain does not have stays at
    /// SwiftPM's own floor.
    package func sdkFloor() async -> String? {
        guard let sdkName, let machOName else { return nil }

        guard
            let platformPath = try? await Commands.xcrun.sdkPlatform(sdk: sdkName)
        else {
            return nil
        }

        let binary = platformPath + "Developer/Library/Frameworks/XCTest.framework/XCTest"
        guard binary.exists else { return nil }

        guard let build = try? await Commands.xcrun.binaryBuildInfo(at: binary) else {
            return nil
        }

        /// `vtool` prints the load command as `platform IOS` followed by
        /// `minos 15.0`.
        var seen = false
        for line in build.split(separator: "\n") {
            let statement = line.trimmingCharacters(in: .whitespaces)
            if statement.hasPrefix("platform ") {
                seen = statement.hasSuffix(machOName)
                continue
            }
            if seen, statement.hasPrefix("minos ") {
                return String(statement.dropFirst("minos ".count))
            }
        }

        return nil
    }
}

extension SwiftPM.Deployment {
    /// The versions a package's targets end up compiled at: the lowest deployment
    /// target of the project's own targets, per platform, because that is the one
    /// a package has to be buildable against.
    ///
    /// A platform no target of the project builds for cannot fail, so it is left
    /// out. Where the project says nothing, the oldest version the installed SDK
    /// can build for stands in — the same answer SwiftPM reads out of the SDK.
    package static func of(_ project: borrowing Xcode.Project) async -> Self {
        var declared: [(SwiftPM.ApplePlatform, String?)] = []
        var built: Set<SwiftPM.ApplePlatform> = []

        project.forEachTarget { target in
            if let platform = target.prefer(\.platform.resolvedSDK).flatMap(SwiftPM.ApplePlatform.init(sdk:)) {
                built.insert(platform)
            }

            declared += [
                (.macOS, target.prefer(\.platform.macOS)),
                (.iOS, target.prefer(\.platform.iOS)),
                (.tvOS, target.prefer(\.platform.tvOS)),
                (.watchOS, target.prefer(\.platform.watchOS)),
                (.visionOS, target.prefer(\.platform.visionOS)),
            ]
        }

        var floors = oldest(declared)
        /// A platform the project builds for without saying which version: the
        /// oldest the installed SDK can build is what Xcode would use.
        for platform in built.sorted() where floors[platform] == nil {
            floors[platform] = await platform.sdkFloor()
        }

        return .init(project: floors)
    }
}
