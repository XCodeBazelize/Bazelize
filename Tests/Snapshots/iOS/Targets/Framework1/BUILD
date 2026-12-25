# Generated using Bazelize 0.2.0 - https://github.com/XCodeBazelize/Bazelize

load("@Plist//build-system/ios-utils:plist_fragment.bzl", "plist_fragment")
load("@build_bazel_rules_apple//apple:ios.bzl", "ios_framework")
load("@build_bazel_rules_swift//swift:swift_library.bzl", "swift_library")

swift_library(
    name = "Framework1_swift",
    testonly = False,
    srcs = [
        "Sources/Framework1/Test.swift",
    ],
    copts = [
        "-swift-version",
        "5",
        "-enable-bare-slash-regex",
    ],
    # data = None,
    defines = select({
        "//:Debug": [
            "DEBUG",
        ],
        "//:Release": None,
    }),
    linkopts = [
        "-L$$(DT_TOOLCHAIN_DIR)/usr/lib/swift/iphoneos",
    ],
    module_name = "Framework1",
    # swiftc_inputs = None,
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        "//Targets/Framework2:Framework2_library",
        "//Targets/Static:Static_library",
    ],
    alwayslink = True,
)

alias(
    name = "Framework1_library",
    actual = "Framework1_swift",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)

plist_fragment(
    name = "plist_file",
    extension = "plist",
    template = """
    <key>CFBundleDevelopmentRegion</key>
    <string>$(DEVELOPMENT_LANGUAGE)</string>
    <key>CFBundleExecutable</key>
    <string>$(EXECUTABLE_NAME)</string>
    <key>CFBundleIdentifier</key>
    <string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$(PRODUCT_NAME)</string>
    <key>CFBundlePackageType</key>
    <string>FMWK</string>
    """,
    visibility = [
        "//visibility:private",
    ],
)

plist_fragment(
    name = "plist_default",
    extension = "plist",
    template = """
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    """,
    visibility = [
        "//visibility:private",
    ],
)

ios_framework(
    name = "Framework1",
    hdrs = [
        "Sources/Framework1/Framework1.h",
    ],
    bundle_id = "com.bazel.Example.Framework1",
    families = [
        "iphone",
        "ipad",
    ],
    infoplists = [
        ":plist_file",
        ":plist_default",
    ],
    minimum_os_version = "16.2",
    # resources = None,
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":Framework1_library",
    ],
)
