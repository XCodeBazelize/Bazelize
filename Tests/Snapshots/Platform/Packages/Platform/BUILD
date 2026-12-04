load("@build_bazel_rules_apple//apple:ios.bzl", "ios_unit_test")
load("@build_bazel_rules_apple//apple:macos.bzl", "macos_bundle", "macos_unit_test")
load("@build_bazel_rules_apple//apple:resources.bzl", "apple_resource_bundle", "apple_resource_group")
load("@build_bazel_rules_apple//apple:tvos.bzl", "tvos_unit_test")
load("@build_bazel_rules_apple//apple:visionos.bzl", "visionos_unit_test")
load("@build_bazel_rules_apple//apple:watchos.bzl", "watchos_unit_test")
load("@build_bazel_rules_swift//swift:swift_library.bzl", "swift_library")
load("//Packages:swiftpm_resource_bundle.bzl", "swiftpm_resource_bundle")
load("//tools:apple_simulator_test.bzl", "apple_simulator_test")
load("//tools:maccatalyst_unit_test.bzl", "maccatalyst_unit_test")

swift_library(
    name = "Platform",
    package_name = "Platform",
    srcs = glob(
        [
            "Sources/Platform/**/*.swift",
        ],
        allow_empty = True,
        exclude = [
            "Sources/Platform/**/*.docc/**",
            "Sources/Platform/**/*.xcprivacy/**",
        ],
    ),
    always_include_developer_search_paths = True,
    copts = [
        "-DSWIFT_PACKAGE",
        "-Xcc",
        "-DSWIFT_PACKAGE",
        "-swift-version",
        "6",
    ] + select({
        "//Packages:swiftpm_platform_ios_or_maccatalyst_or_macos_or_tvos_or_visionos_or_watchos": [
            "-DAPPLE_PLATFORM",
            "-Xcc",
            "-DAPPLE_PLATFORM",
        ],
        "//conditions:default": [],
    }) + select({
        "//Packages:swiftpm_platform_macos": [
            "-DMACOS_PLATFORM",
            "-Xcc",
            "-DMACOS_PLATFORM",
        ],
        "//conditions:default": [],
    }) + select({
        "//Packages:swiftpm_platform_maccatalyst": [
            "-DMACCATALYST_PLATFORM",
            "-Xcc",
            "-DMACCATALYST_PLATFORM",
        ],
        "//conditions:default": [],
    }) + select({
        "//Packages:swiftpm_platform_ios": [
            "-DIOS_PLATFORM",
            "-Xcc",
            "-DIOS_PLATFORM",
        ],
        "//conditions:default": [],
    }) + select({
        "//Packages:condition_Platform_platform_ios_and_configuration_debug": [
            "-DIOS_DEBUG",
            "-Xcc",
            "-DIOS_DEBUG",
        ],
        "//conditions:default": [],
    }) + select({
        "//conditions:default": [],
        "@platforms//os:tvos": [
            "-DTVOS_PLATFORM",
            "-Xcc",
            "-DTVOS_PLATFORM",
        ],
    }) + select({
        "//conditions:default": [],
        "@platforms//os:watchos": [
            "-DWATCHOS_PLATFORM",
            "-Xcc",
            "-DWATCHOS_PLATFORM",
        ],
    }) + select({
        "//conditions:default": [],
        "@platforms//os:visionos": [
            "-DVISIONOS_PLATFORM",
            "-Xcc",
            "-DVISIONOS_PLATFORM",
        ],
    }) + select({
        "//conditions:default": [],
        "@platforms//os:linux": [
            "-DLINUX_PLATFORM",
            "-Xcc",
            "-DLINUX_PLATFORM",
        ],
    }) + select({
        "//conditions:default": [],
        "@platforms//os:windows": [
            "-DWINDOWS_PLATFORM",
            "-Xcc",
            "-DWINDOWS_PLATFORM",
        ],
    }),
    module_name = "Platform",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
    deps = select({
        "//Packages:swiftpm_platform_ios": [
            ":IOSOnly",
        ],
        "//conditions:default": [],
    }) + select({
        "//Packages:swiftpm_platform_maccatalyst": [
            ":MacCatalystOnly",
        ],
        "//conditions:default": [],
    }) + select({
        "//conditions:default": [],
        "@platforms//os:tvos": [
            ":TVOSOnly",
        ],
    }) + select({
        "//conditions:default": [],
        "@platforms//os:visionos": [
            ":VisionOSOnly",
        ],
    }) + select({
        "//conditions:default": [],
        "@platforms//os:watchos": [
            ":WatchOSOnly",
        ],
    }),
    alwayslink = True,
)

swift_library(
    name = "IOSOnly",
    package_name = "Platform",
    srcs = glob(
        [
            "Sources/IOSOnly/**/*.swift",
        ],
        allow_empty = True,
        exclude = [
            "Sources/IOSOnly/**/*.docc/**",
            "Sources/IOSOnly/**/*.xcprivacy/**",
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
    module_name = "IOSOnly",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
    alwayslink = True,
)

swift_library(
    name = "MacCatalystOnly",
    package_name = "Platform",
    srcs = glob(
        [
            "Sources/MacCatalystOnly/**/*.swift",
        ],
        allow_empty = True,
        exclude = [
            "Sources/MacCatalystOnly/**/*.docc/**",
            "Sources/MacCatalystOnly/**/*.xcprivacy/**",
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
    module_name = "MacCatalystOnly",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
    alwayslink = True,
)

swift_library(
    name = "TVOSOnly",
    package_name = "Platform",
    srcs = glob(
        [
            "Sources/TVOSOnly/**/*.swift",
        ],
        allow_empty = True,
        exclude = [
            "Sources/TVOSOnly/**/*.docc/**",
            "Sources/TVOSOnly/**/*.xcprivacy/**",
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
    module_name = "TVOSOnly",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
    alwayslink = True,
)

swift_library(
    name = "VisionOSOnly",
    package_name = "Platform",
    srcs = glob(
        [
            "Sources/VisionOSOnly/**/*.swift",
        ],
        allow_empty = True,
        exclude = [
            "Sources/VisionOSOnly/**/*.docc/**",
            "Sources/VisionOSOnly/**/*.xcprivacy/**",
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
    module_name = "VisionOSOnly",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
    alwayslink = True,
)

swift_library(
    name = "WatchOSOnly",
    package_name = "Platform",
    srcs = glob(
        [
            "Sources/WatchOSOnly/**/*.swift",
        ],
        allow_empty = True,
        exclude = [
            "Sources/WatchOSOnly/**/*.docc/**",
            "Sources/WatchOSOnly/**/*.xcprivacy/**",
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
    module_name = "WatchOSOnly",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
    alwayslink = True,
)

apple_resource_bundle(
    name = "PlatformTestsResources",
    bundle_name = "Platform_PlatformTests",
    infoplists = [
        "Generated/PlatformTestsResourceBundle-Info.plist",
    ],
    resources = glob(
        [
            "Sources/PlatformTests/Fixtures/**",
        ],
        allow_empty = True,
    ),
    tags = [
        "manual",
    ],
)

macos_bundle(
    name = "PlatformTestsResourcesRunfilesArchive",
    bundle_extension = "bundle",
    bundle_id = "org.swift.Platform_PlatformTests",
    bundle_name = "Platform_PlatformTests",
    infoplists = [
        "Generated/PlatformTestsResourceBundle-Info.plist",
    ],
    minimum_os_version = "13.0",
    resources = glob(
        [
            "Sources/PlatformTests/Fixtures/**",
        ],
        allow_empty = True,
    ),
    tags = [
        "manual",
    ],
)

swiftpm_resource_bundle(
    name = "PlatformTestsResourcesRunfiles",
    archive = ":PlatformTestsResourcesRunfilesArchive",
    bundle_name = "Platform_PlatformTests",
    tags = [
        "manual",
    ],
)

apple_resource_group(
    name = "PlatformTestsResourcesMacOS",
    structured_resources = [
        ":PlatformTestsResourcesRunfiles",
    ],
)

alias(
    name = "PlatformTestsResourcesByPlatform",
    actual = select({
        "//conditions:default": ":PlatformTestsResources",
        "@platforms//os:macos": ":PlatformTestsResourcesMacOS",
    }),
    tags = [
        "manual",
    ],
)

swift_library(
    name = "PlatformTests_library",
    package_name = "Platform",
    testonly = True,
    srcs = [
        "Generated/PlatformTestsResourceBundleAccessor.swift",
    ] + glob(
        [
            "Sources/PlatformTests/**/*.swift",
        ],
        allow_empty = True,
        exclude = [
            "Sources/PlatformTests/**/*.docc/**",
            "Sources/PlatformTests/**/*.xcprivacy/**",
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
    data = [
        ":PlatformTestsResourcesByPlatform",
    ],
    module_name = "PlatformTests",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        ":Platform",
    ],
    alwayslink = True,
)

macos_unit_test(
    name = "PlatformTests",
    minimum_os_version = "13.0",
    target_compatible_with = [
        "@platforms//os:macos",
    ],
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":PlatformTests_library",
    ],
)

maccatalyst_unit_test(
    name = "PlatformTests_maccatalyst",
    bundle = ":PlatformTests.__internal__.__test_bundle",
    ios_version = "16.0",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)

ios_unit_test(
    name = "PlatformTests_ios_simulator",
    timeout = "long",
    minimum_os_version = "16.0",
    target_compatible_with = [
        "@platforms//os:ios",
        "@apple_support//constraints:simulator",
    ],
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":PlatformTests_library",
    ],
)

ios_unit_test(
    name = "PlatformTests_ios_device_bundle_rule",
    minimum_os_version = "16.0",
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
        ":PlatformTests_library",
    ],
)

alias(
    name = "PlatformTests_ios_device_bundle",
    actual = ":PlatformTests_ios_device_bundle_rule.__internal__.__test_bundle",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)

tvos_unit_test(
    name = "PlatformTests_tvos_simulator_bundle",
    minimum_os_version = "16.0",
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
        ":PlatformTests_library",
    ],
)

apple_simulator_test(
    name = "PlatformTests_tvos_simulator",
    timeout = "long",
    bundle = ":PlatformTests_tvos_simulator_bundle.__internal__.__test_bundle",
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
    name = "PlatformTests_tvos_device_bundle_rule",
    minimum_os_version = "16.0",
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
        ":PlatformTests_library",
    ],
)

alias(
    name = "PlatformTests_tvos_device_bundle",
    actual = ":PlatformTests_tvos_device_bundle_rule.__internal__.__test_bundle",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)

watchos_unit_test(
    name = "PlatformTests_watchos_simulator_bundle",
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
        ":PlatformTests_library",
    ],
)

apple_simulator_test(
    name = "PlatformTests_watchos_simulator",
    timeout = "long",
    bundle = ":PlatformTests_watchos_simulator_bundle.__internal__.__test_bundle",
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
    name = "PlatformTests_watchos_device_bundle_rule",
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
        ":PlatformTests_library",
    ],
)

alias(
    name = "PlatformTests_watchos_device_bundle",
    actual = ":PlatformTests_watchos_device_bundle_rule.__internal__.__test_bundle",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)

visionos_unit_test(
    name = "PlatformTests_xros_simulator_bundle",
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
        ":PlatformTests_library",
    ],
)

apple_simulator_test(
    name = "PlatformTests_xros_simulator",
    timeout = "long",
    bundle = ":PlatformTests_xros_simulator_bundle.__internal__.__test_bundle",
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
    name = "PlatformTests_xros_device_bundle_rule",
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
        ":PlatformTests_library",
    ],
)

alias(
    name = "PlatformTests_xros_device_bundle",
    actual = ":PlatformTests_xros_device_bundle_rule.__internal__.__test_bundle",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)
