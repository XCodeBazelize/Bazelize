# Hand-written prototype for #310, derived from the BUILD Bazelize 0.2.0 generates
# for SkillsApp. See experiments/app-skills/README.md.

load("@Plist//build-system/ios-utils:plist_fragment.bzl", "plist_fragment")
load("@build_bazel_rules_apple//apple:apple_skills_bundle.bzl", "apple_skills_bundle")
load("@build_bazel_rules_apple//apple:ios.bzl", "ios_application")
load("@build_bazel_rules_swift//swift:swift_library.bzl", "swift_library")

filegroup(
    name = "Resources",
    srcs = [
        "Sources/SkillsApp/Resources/Greeting.txt",
    ],
    visibility = [
        "//visibility:private",
    ],
)

apple_skills_bundle(
    name = "Skills",
    skills = glob([
        "Sources/SkillsApp/Resources/Skills.skillsbundle/Skills/*/SKILL.md",
    ]),
    visibility = [
        "//visibility:private",
    ],
)

swift_library(
    name = "SkillsApp_swift",
    testonly = False,
    srcs = [
        "Sources/Derived/Sources/TuistBundle+SkillsApp.swift",
        "Sources/SkillsApp/Sources/RollDieIntent.swift",
        "Sources/SkillsApp/Sources/SkillsApp.swift",
    ],
    aspect_hints = [
        ":Skills",
        "@build_bazel_rules_apple//apple/hints:app_intents_hint",
    ],
    copts = [
        "-swift-version",
        "6",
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
        "-framework",
        "AppIntents",
    ],
    module_name = "SkillsApp",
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
    name = "SkillsApp_library",
    actual = "SkillsApp_swift",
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
    <key>UISupportedInterfaceOrientations~ipad</key>
    <array>
    <string>UIInterfaceOrientationPortrait</string>
    <string>UIInterfaceOrientationPortraitUpsideDown</string>
    <string>UIInterfaceOrientationLandscapeLeft</string>
    <string>UIInterfaceOrientationLandscapeRight</string>
    </array>
    """,
    visibility = [
        "//visibility:private",
    ],
)

ios_application(
    name = "SkillsApp",
    bundle_id = "com.bazel.AppSkills.SkillsApp",
    # extensions = None,
    families = [
        "iphone",
        "ipad",
    ],
    infoplists = [
        ":plist_file",
    ],
    minimum_os_version = "18.0",
    resources = [
        ":Resources",
    ],
    # sdk_frameworks = None,
    # strings = None,
    visibility = [
        "//visibility:public",
    ],
    deps = [
        ":SkillsApp_library",
    ],
)
