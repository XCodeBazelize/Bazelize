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

    /// The Swift program written to `plugin-host.swift`. Bazel compiles it in the
    /// generated workspace against `swift-subprocess`, so it is only a resource
    /// here and is not built as part of `BazelizeKit`.
    static var pluginHost: String {
        String(decoding: PackageResources.plugin_host_swift, as: UTF8.self)
    }

    /// The Starlark rule written to `Packages/swiftpm_resource_bundle.bzl`. It
    /// extracts the archive produced by `macos_bundle` into a directory Bazel can
    /// carry as a runfile, and removes the empty executable `macos_bundle`
    /// synthesizes: this is a resource bundle, not a loadable plug-in.
    static var swiftpmResourceBundle: String {
        String(decoding: PackageResources.swiftpm_resource_bundle_bzl, as: UTF8.self)
    }

    /// The Starlark rule written to `Packages/swiftpm_dynamic_library.bzl`: the
    /// facade a dynamic library product is, which compiles from its targets and
    /// links only the dylib.
    static var swiftpmDynamicLibrary: String {
        String(decoding: PackageResources.swiftpm_dynamic_library_bzl, as: UTF8.self)
    }

    /// The Starlark rule written to `Packages/swiftpm_plugin_tools.bzl`: the
    /// plugins `//:plugins` runs and their tools, built for the machine that
    /// runs them rather than at the packages' deployment floor.
    static var swiftpmPluginTools: String {
        String(decoding: PackageResources.swiftpm_plugin_tools_bzl, as: UTF8.self)
    }
}
