# Generated using Bazelize 0.2.0 - https://github.com/XCodeBazelize/Bazelize

load("@Plist//build-system/ios-utils:plist_fragment.bzl", "plist_fragment")
load("@build_bazel_rules_apple//apple:macos.bzl", "macos_application")
load("@build_bazel_rules_swift//swift:swift_library.bzl", "swift_library")
load("//tools:maccatalyst_application.bzl", "maccatalyst_application")

swift_library(
    name = "CatalystApp_swift",
    testonly = False,
    srcs = [
        "Sources/CatalystApp/AppDelegate.swift",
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
    module_name = "CatalystApp",
    # swiftc_inputs = None,
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        "//Targets/CatalystKit:CatalystKit_library",
    ],
    alwayslink = True,
)

alias(
    name = "CatalystApp_library",
    actual = "CatalystApp_swift",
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
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSRequiresIPhoneOS</key>
    <true/>
    <key>UIApplicationSceneManifest</key>
    <dict>
    <key>UIApplicationSupportsMultipleScenes</key>
    <false/>
    <key>UISceneConfigurations</key>
    <dict/>
    </dict>
    <key>UIRequiredDeviceCapabilities</key>
    <array>
    <string>armv7</string>
    </array>
    <key>UISupportedInterfaceOrientations</key>
    <array>
    <string>UIInterfaceOrientationPortrait</string>
    <string>UIInterfaceOrientationLandscapeLeft</string>
    <string>UIInterfaceOrientationLandscapeRight</string>
    </array>
    """,
    visibility = [
        "//visibility:private",
    ],
)

macos_application(
    name = "CatalystApp_maccatalyst_application",
    bundle_id = "com.bazel.CatalystApp",
    bundle_name = "CatalystApp",
    generate_linkmap = True,
    infoplists = [
        ":plist_file",
    ],
    minimum_os_version = "13.1",
    # resources = None,
    # strings = None,
    tags = [
        "manual",
    ],
    visibility = [
        "//visibility:private",
    ],
    deps = [
        ":CatalystApp_library",
        "//Targets/CatalystKit",
    ],
)

maccatalyst_application(
    name = "CatalystApp_maccatalyst",
    app = ":CatalystApp_maccatalyst_application",
    ios_version = "16.2",
    visibility = [
        "//visibility:public",
    ],
)
