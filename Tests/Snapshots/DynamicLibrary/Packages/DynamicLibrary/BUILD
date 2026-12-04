load("@build_bazel_rules_apple//apple:ios.bzl", "ios_unit_test")
load("@build_bazel_rules_apple//apple:macos.bzl", "macos_unit_test")
load("@build_bazel_rules_apple//apple:tvos.bzl", "tvos_unit_test")
load("@build_bazel_rules_apple//apple:visionos.bzl", "visionos_unit_test")
load("@build_bazel_rules_apple//apple:watchos.bzl", "watchos_unit_test")
load("@build_bazel_rules_swift//swift:swift_binary.bzl", "swift_binary")
load("@build_bazel_rules_swift//swift:swift_library.bzl", "swift_library")
load("//tools:apple_simulator_test.bzl", "apple_simulator_test")

swift_binary(
    name = "Probe",
    srcs = glob(
        [
            "Sources/Probe/**/*.swift",
        ],
        allow_empty = True,
        exclude = [
            "Sources/Probe/**/*.docc/**",
            "Sources/Probe/**/*.xcprivacy/**",
        ],
    ),
    copts = [
        "-DSWIFT_PACKAGE",
        "-Xcc",
        "-DSWIFT_PACKAGE",
        "-swift-version",
        "6",
    ],
    module_name = "Probe",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
    deps = [
        "//Packages/Dynamic:GreeterKit",
    ],
)

swift_library(
    name = "DynamicLibraryTests_library",
    package_name = "DynamicLibrary",
    testonly = True,
    srcs = glob(
        [
            "Sources/DynamicLibraryTests/**/*.swift",
        ],
        allow_empty = True,
        exclude = [
            "Sources/DynamicLibraryTests/**/*.docc/**",
            "Sources/DynamicLibraryTests/**/*.xcprivacy/**",
        ],
    ),
    always_include_developer_search_paths = True,
    copts = [
        "-DSWIFT_PACKAGE",
        "-Xcc",
        "-DSWIFT_PACKAGE",
        "-swift-version",
        "6",
    ],
    module_name = "DynamicLibraryTests",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        "//Packages/Dynamic:GreeterKit",
    ],
    alwayslink = True,
)

macos_unit_test(
    name = "DynamicLibraryTests",
    additional_contents = {
        "//Packages/Dynamic:libGreeterKit.dylib": "Frameworks",
    },
    minimum_os_version = "12.0",
    target_compatible_with = [
        "@platforms//os:macos",
    ],
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":DynamicLibraryTests_library",
    ],
)

ios_unit_test(
    name = "DynamicLibraryTests_ios_simulator",
    timeout = "long",
    minimum_os_version = "15.0",
    target_compatible_with = [
        "@platforms//os:ios",
        "@apple_support//constraints:simulator",
    ],
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":DynamicLibraryTests_library",
    ],
)

ios_unit_test(
    name = "DynamicLibraryTests_ios_device_bundle_rule",
    minimum_os_version = "15.0",
    tags = [
        "manual",
    ],
    target_compatible_with = [
        "@platforms//os:ios",
        "@apple_support//constraints:device",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        ":DynamicLibraryTests_library",
    ],
)

alias(
    name = "DynamicLibraryTests_ios_device_bundle",
    actual = ":DynamicLibraryTests_ios_device_bundle_rule.__internal__.__test_bundle",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)

tvos_unit_test(
    name = "DynamicLibraryTests_tvos_simulator_bundle",
    minimum_os_version = "15.0",
    tags = [
        "manual",
    ],
    target_compatible_with = [
        "@platforms//os:tvos",
        "@apple_support//constraints:simulator",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        ":DynamicLibraryTests_library",
    ],
)

apple_simulator_test(
    name = "DynamicLibraryTests_tvos_simulator",
    timeout = "long",
    bundle = ":DynamicLibraryTests_tvos_simulator_bundle.__internal__.__test_bundle",
    destination_platform = "tvOS Simulator",
    developer_platform = "AppleTVSimulator",
    product_family = "Apple TV",
    runtime_platform = "tvOS",
    target_compatible_with = [
        "@platforms//os:tvos",
        "@apple_support//constraints:simulator",
    ],
    visibility = [
        "//visibility:public",
    ],
)

tvos_unit_test(
    name = "DynamicLibraryTests_tvos_device_bundle_rule",
    minimum_os_version = "15.0",
    tags = [
        "manual",
    ],
    target_compatible_with = [
        "@platforms//os:tvos",
        "@apple_support//constraints:device",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        ":DynamicLibraryTests_library",
    ],
)

alias(
    name = "DynamicLibraryTests_tvos_device_bundle",
    actual = ":DynamicLibraryTests_tvos_device_bundle_rule.__internal__.__test_bundle",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)

watchos_unit_test(
    name = "DynamicLibraryTests_watchos_simulator_bundle",
    minimum_os_version = "9.0",
    tags = [
        "manual",
    ],
    target_compatible_with = [
        "@platforms//os:watchos",
        "@apple_support//constraints:simulator",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        ":DynamicLibraryTests_library",
    ],
)

apple_simulator_test(
    name = "DynamicLibraryTests_watchos_simulator",
    timeout = "long",
    bundle = ":DynamicLibraryTests_watchos_simulator_bundle.__internal__.__test_bundle",
    destination_platform = "watchOS Simulator",
    developer_platform = "WatchSimulator",
    product_family = "Apple Watch",
    runtime_platform = "watchOS",
    target_compatible_with = [
        "@platforms//os:watchos",
        "@apple_support//constraints:simulator",
    ],
    visibility = [
        "//visibility:public",
    ],
)

watchos_unit_test(
    name = "DynamicLibraryTests_watchos_device_bundle_rule",
    minimum_os_version = "9.0",
    tags = [
        "manual",
    ],
    target_compatible_with = [
        "@platforms//os:watchos",
        "@apple_support//constraints:device",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        ":DynamicLibraryTests_library",
    ],
)

alias(
    name = "DynamicLibraryTests_watchos_device_bundle",
    actual = ":DynamicLibraryTests_watchos_device_bundle_rule.__internal__.__test_bundle",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)

visionos_unit_test(
    name = "DynamicLibraryTests_xros_simulator_bundle",
    minimum_os_version = "1.0",
    tags = [
        "manual",
    ],
    target_compatible_with = [
        "@platforms//os:visionos",
        "@apple_support//constraints:simulator",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        ":DynamicLibraryTests_library",
    ],
)

apple_simulator_test(
    name = "DynamicLibraryTests_xros_simulator",
    timeout = "long",
    bundle = ":DynamicLibraryTests_xros_simulator_bundle.__internal__.__test_bundle",
    destination_platform = "visionOS Simulator",
    developer_platform = "XRSimulator",
    product_family = "Apple Vision",
    runtime_platform = "xrOS",
    target_compatible_with = [
        "@platforms//os:visionos",
        "@apple_support//constraints:simulator",
    ],
    visibility = [
        "//visibility:public",
    ],
)

visionos_unit_test(
    name = "DynamicLibraryTests_xros_device_bundle_rule",
    minimum_os_version = "1.0",
    tags = [
        "manual",
    ],
    target_compatible_with = [
        "@platforms//os:visionos",
        "@apple_support//constraints:device",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        ":DynamicLibraryTests_library",
    ],
)

alias(
    name = "DynamicLibraryTests_xros_device_bundle",
    actual = ":DynamicLibraryTests_xros_device_bundle_rule.__internal__.__test_bundle",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)

alias(
    name = "dynamic-probe",
    actual = ":Probe",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)
