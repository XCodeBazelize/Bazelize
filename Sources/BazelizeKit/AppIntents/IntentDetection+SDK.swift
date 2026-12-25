//
//  IntentDetection+SDK.swift
//
//
//  The intent protocols and macros the selected SDKs declare.
//

import Commands
import Foundation
@preconcurrency import PathKit

extension IntentDetection.Roots {
    /// The roots of every SDK named, merged: a protocol one platform's
    /// framework adds counts only where a source names it.
    ///
    /// An SDK without the AppIntents framework adds nothing. One that cannot
    /// be found stops the run, as every other SDK lookup does.
    static func load(sdks: Set<String>) async throws -> Self {
        var roots = Self.empty
        for sdk in sdks.sorted() {
            let root = try await Commands.xcrun.showSDK(sdk: sdk)
            guard let interface = try interface(in: root) else { continue }
            roots = roots.union(Self(interface: try interface.read(.utf8)))
        }
        return roots
    }

    /// The framework's public interface for one architecture of the SDK's own
    /// platform; the architectures declare the same names.
    private static func interface(in sdk: Path) throws -> Path? {
        let module = sdk + "System/Library/Frameworks/AppIntents.framework/Modules/AppIntents.swiftmodule"
        guard module.isDirectory else { return nil }

        return try module.children()
            .filter { path in
                path.extension == "swiftinterface"
                    && !path.lastComponent.contains(".private.")
                    && !path.lastComponent.contains("-macabi")
            }
            .sorted { $0.lastComponent < $1.lastComponent }
            .first
    }
}
