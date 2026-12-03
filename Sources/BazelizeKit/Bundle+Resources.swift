import Foundation

/// Files that live as real sources under `Sources/BazelizeKit/Resources/`.
///
/// They are compiled into the binary with `.embedInCode`, not bundled: `bazelize`
/// ships as one file, and a `Bundle.module` resource bundle would have to travel
/// beside it. Callers read these accessors and never touch `PackageResources`.
extension Bundle {
    /// The Starlark rule written to `tools/apple_simulator_test.bzl`.
    static var appleSimulatorTest: String {
        String(decoding: PackageResources.apple_simulator_test_bzl, as: UTF8.self)
    }
}
