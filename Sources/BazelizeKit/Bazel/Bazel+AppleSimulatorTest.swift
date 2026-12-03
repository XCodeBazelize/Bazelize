import Foundation
import PathKit

extension Bazel {
    /// tools/apple_simulator_test.bzl
    ///
    /// rules_apple bundles tvOS, watchOS, and visionOS tests but its runners for
    /// those platforms intentionally exit without running them. This workspace
    /// rule executes the generated bundle through Xcode's supported xctestrun
    /// interface instead.
    struct AppleSimulatorTest: BazelFile {
        init(_ root: Path) {
            path = root + "tools" + "apple_simulator_test.bzl"
        }

        let path: Path

        var code: String { Bundle.appleSimulatorTest }
    }
}
