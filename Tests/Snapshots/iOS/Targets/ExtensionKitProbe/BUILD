# Generated using Bazelize 0.2.0 - https://github.com/XCodeBazelize/Bazelize

load("@Plist//build-system/ios-utils:plist_fragment.bzl", "plist_fragment")
load("@build_bazel_rules_apple//apple:macos.bzl", "macos_extension")
load("@build_bazel_rules_swift//swift:swift_library.bzl", "swift_library")

swift_library(
    name = "ExtensionKitProbe_swift",
    testonly = False,
    srcs = [
        "Sources/ExtensionKitProbe/ProbeExtension.swift",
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
        "-L$$(DT_TOOLCHAIN_DIR)/usr/lib/swift/macosx",
    ],
    module_name = "ExtensionKitProbe",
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
    name = "ExtensionKitProbe_library",
    actual = "ExtensionKitProbe_swift",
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
    <string>XPC!</string>
    <key>EXAppExtensionAttributes</key>
    <dict>
    <key>EXExtensionPointIdentifier</key>
    <string>com.bazel.ExtensionKitHost.probe</string>
    </dict>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright \302\251. All rights reserved.</string>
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

macos_extension(
    name = "ExtensionKitProbe",
    bundle_id = "com.bazel.ExtensionKitHost.Probe",
    extensionkit_extension = True,
    infoplists = [
        ":plist_file",
        ":plist_default",
    ],
    minimum_os_version = "13.0",
    # resources = None,
    # strings = None,
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":ExtensionKitProbe_library",
    ],
)
