# Generated using Bazelize 0.2.0 - https://github.com/XCodeBazelize/Bazelize

load("@Plist//build-system/ios-utils:plist_fragment.bzl", "plist_fragment")
load("@build_bazel_rules_apple//apple:macos.bzl", "macos_application")
load("@build_bazel_rules_apple//apple:resources.bzl", "apple_metal_library")
load("@build_bazel_rules_swift//swift:swift_library.bzl", "swift_library")

swift_library(
    name = "MetalApp_swift",
    testonly = False,
    srcs = [
        "Sources/Derived/Sources/TuistBundle+MetalApp.swift",
        "Sources/MetalApp/main.swift",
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
    module_name = "MetalApp",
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
    name = "MetalApp_library",
    actual = "MetalApp_swift",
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
    <key>CFBundleIconFile</key>
    <string/>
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
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright \302\251. All rights reserved.</string>
    <key>NSMainStoryboardFile</key>
    <string>Main</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    """,
    visibility = [
        "//visibility:private",
    ],
)

apple_metal_library(
    name = "MetalApp_metal",
    srcs = [
        "Sources/MetalApp/Probe.metal",
    ],
    out = "default.metallib",
    hdrs = glob(
        [
            "Sources/**/*.h",
        ],
        allow_empty = True,
    ),
    copts = select({
        "//:Debug": [
            "-gline-tables-only",
            "-DPROBE_CONFIG=app",
            "-fmetal-math-mode=fast",
            "-fmetal-math-fp32-functions=fast",
            "-std=metal3.2",
        ],
        "//:Release": [
            "-DPROBE_CONFIG=app",
            "-fmetal-math-mode=fast",
            "-fmetal-math-fp32-functions=fast",
            "-std=metal3.2",
        ],
    }),
    visibility = [
        "//visibility:private",
    ],
)

macos_application(
    name = "MetalApp",
    bundle_id = "com.bazel.MetalApp",
    infoplists = [
        ":plist_file",
    ],
    minimum_os_version = "13.0",
    resources = [
        ":MetalApp_metal",
    ],
    # strings = None,
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":MetalApp_library",
    ],
)
