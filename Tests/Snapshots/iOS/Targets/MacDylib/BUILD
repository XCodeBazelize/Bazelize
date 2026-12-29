# Generated using Bazelize 0.2.0 - https://github.com/XCodeBazelize/Bazelize

load("@Plist//build-system/ios-utils:plist_fragment.bzl", "plist_fragment")
load("@build_bazel_rules_apple//apple:macos.bzl", "macos_dylib")
load("@build_bazel_rules_swift//swift:swift_library.bzl", "swift_library")
load("//tools:dynamic_library.bzl", "dynamic_library")

swift_library(
    name = "MacDylib_swift",
    testonly = False,
    srcs = [
        "Sources/MacDylib/MacDylib.swift",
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
    module_name = "MacDylib",
    # swiftc_inputs = None,
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:private",
    ],
    # deps = None,
    alwayslink = True,
)

alias(
    name = "MacDylib_library",
    actual = "MacDylib_swift",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
)

plist_fragment(
    name = "plist_default",
    extension = "plist",
    template = """
    <key>CFBundleName</key>
    <string>$(PRODUCT_NAME)</string>
    <key>CFBundleIdentifier</key>
    <string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleExecutable</key>
    <string>$(EXECUTABLE_NAME)</string>
    <key>CFBundleDevelopmentRegion</key>
    <string>$(DEVELOPMENT_LANGUAGE)</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    """,
    visibility = [
        "//visibility:private",
    ],
)

macos_dylib(
    name = "libRenamedMath",
    bundle_id = "com.bazel.MacDylib",
    linkopts = [
        "-install_name",
        "@rpath/libRenamedMath.dylib",
    ],
    minimum_os_version = "13.0",
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":MacDylib_library",
    ],
)

alias(
    name = "MacDylib",
    actual = ":libRenamedMath",
    visibility = [
        "//visibility:public",
    ],
)

dynamic_library(
    name = "MacDylib_dynamic",
    dylib = ":MacDylib",
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":MacDylib_library",
    ],
)
