load("@build_bazel_rules_swift//swift:swift_library.bzl", "swift_library")
load("@rules_cc//cc:defs.bzl", "cc_binary", "cc_import")
load("//Packages:swiftpm_dynamic_library.bzl", "swiftpm_dynamic_library")

swift_library(
    name = "Greeter",
    package_name = "Dynamic",
    srcs = glob(
        [
            "Sources/Greeter/**/*.swift",
        ],
        allow_empty = True,
        exclude = [
            "Sources/Greeter/**/*.docc/**",
            "Sources/Greeter/**/*.xcprivacy/**",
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
    module_name = "Greeter",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
    alwayslink = True,
)

cc_binary(
    name = "libGreeterKit.dylib",
    linkshared = True,
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":Greeter",
    ],
)

cc_import(
    name = "GreeterKit_dylib",
    shared_library = ":libGreeterKit.dylib",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)

swiftpm_dynamic_library(
    name = "GreeterKit",
    dylib = ":GreeterKit_dylib",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":Greeter",
    ],
)
