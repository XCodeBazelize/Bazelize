//
//  Commands+Xcrun.swift
//
//  SDK paths from the selected Xcode.
//

import Foundation
@preconcurrency import PathKit

extension Commands.xcrun {
    public static func showSDK(sdk: String) async throws -> Path {
        Path(try await Commands.text("/usr/bin/xcrun", ["--sdk", sdk, "--show-sdk-path"])
            .trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
