import ProjectDescription

let deploymentTargets = DeploymentTargets.iOS("16.2")
let macOSDeploymentTargets = DeploymentTargets.macOS("13.0")

func settings(
    _ values: SettingsDictionary = [:],
    debug: SettingsDictionary = [:],
    release: SettingsDictionary = [:])
    -> Settings
{
    .settings(
        base: [
            "IPHONEOS_DEPLOYMENT_TARGET": "16.2",
            "SWIFT_VERSION": "5.0",
        ].merging(values) { _, value in value },
        debug: debug,
        release: release)
}

/// `Static2.h` refuses to compile unless `BAZELIZE_OTHER_FLAGS` is defined, and
/// only these two settings define it: `OTHER_CFLAGS` for a clang compile,
/// `-Xcc` in `OTHER_SWIFT_FLAGS` for the clang importer Swift builds that
/// module with. Every target that compiles the header — its own, and everyone
/// who imports the module, directly or through another target — carries them,
/// which is what Xcode requires of such a project too.
let otherFlags: SettingsDictionary = [
    "OTHER_CFLAGS": "-DBAZELIZE_OTHER_FLAGS",
    "OTHER_SWIFT_FLAGS": "-Xcc -DBAZELIZE_OTHER_FLAGS",
]

func target(
    _ name: String,
    product: Product,
    sources: SourceFilesList,
    dependencies: [TargetDependency] = [],
    headers: Headers? = nil,
    resources: ResourceFileElements? = nil,
    settings targetSettings: SettingsDictionary = [:])
    -> Target
{
    .target(
        name: name,
        destinations: .iOS,
        product: product,
        bundleId: "com.bazel.\(name)",
        deploymentTargets: deploymentTargets,
        /// A framework Xcode embeds is validated when the app is built, and one
        /// with no `Info.plist` fails that validation.
        infoPlist: product == .app || product == .framework
            || product == .unitTests || product == .uiTests
            ? .extendingDefault(with: [:])
            : nil,
        sources: sources,
        resources: resources,
        headers: headers,
        dependencies: dependencies,
        settings: settings(targetSettings))
}

let project = Project(
    name: "Example",
    organizationName: "com.bazel",
    options: .options(
        automaticSchemesOptions: .enabled(),
        defaultKnownRegions: ["en", "Base", "zh-Hant"],
        developmentRegion: "en"),
    packages: [
        .remote(
            url: "https://github.com/Flight-School/AnyCodable",
            requirement: .upToNextMajor(from: "0.6.7")),
        .local(path: "Local1"),
        .local(path: "../../spm/ExecutableResource"),
    ],
    settings: settings(),
    targets: [
        .target(
            name: "ProductProbeFramework",
            destinations: .iOS,
            product: .framework,
            bundleId: "com.bazel.ProductProbe.ProductProbeFramework",
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["ProductProbeFramework/**/*.m"],
            headers: .headers(public: ["ProductProbeFramework/**/*.h"]),
            settings: settings()),
        .target(
            name: "ProductProbeExtension",
            destinations: .iOS,
            product: .appExtension,
            bundleId: "com.bazel.ProductProbe.Extension",
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": "Product Probe Extension",
                "NSExtension": [
                    "NSExtensionPointIdentifier": "com.apple.usernotifications.service",
                    "NSExtensionPrincipalClass": "$(PRODUCT_MODULE_NAME).NotificationService",
                ],
            ]),
            sources: ["ProductProbeExtension/**/*.swift"],
            settings: settings(["APPLICATION_EXTENSION_API_ONLY": "YES"])),
        target(
            "ProductProbe",
            product: .app,
            sources: ["ProductProbe/**/*.swift"],
            dependencies: [.target(name: "ProductProbeFramework"), .target(name: "ProductProbeExtension")],
            resources: ["ProductProbe/Probe.txt", "Example/Assets.xcassets", "ProductProbe/Assets.xcassets"],
            settings: [
                "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                "ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES": "AlternateIcon",
                "ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS": "YES",
                "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
            ]),
        /// `com.apple.product-type.library.dynamic`: a macOS `.dylib` (#239).
        .target(
            name: "MacDylib",
            destinations: .macOS,
            product: .dynamicLibrary,
            productName: "RenamedMath",
            bundleId: "com.bazel.MacDylib",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: nil,
            sources: ["MacDylib/**/*.swift"],
            /// An app that embeds a dylib loads it through `@rpath`; without this,
            /// Xcode names it `/usr/local/lib/libRenamedMath.dylib`.
            settings: settings(["PRODUCT_MODULE_NAME": "MacDylib", "DYLIB_INSTALL_NAME_BASE": "@rpath"])),
        .target(
            name: "MacDylibBridge",
            destinations: .macOS,
            product: .staticLibrary,
            bundleId: "com.bazel.MacDylibBridge",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: nil,
            sources: ["MacDylibBridge/**/*.swift"],
            dependencies: [.target(name: "MacDylib")],
            settings: settings()),
        .target(
            name: "MacDylibApp",
            destinations: .macOS,
            product: .app,
            bundleId: "com.bazel.MacDylibApp",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["MacDylibApp/**/*.swift"],
            dependencies: [.target(name: "MacDylib"), .target(name: "MacDylibBridge")],
            settings: settings()),
        .target(
            name: "MacDylibLinkedOnly",
            destinations: .macOS,
            product: .app,
            bundleId: "com.bazel.MacDylibLinkedOnly",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["MacDylibLinkedOnly/**/*.swift"],
            dependencies: [.target(name: "MacDylib")],
            settings: settings()),
        .target(
            name: "PerFileFlags",
            destinations: .macOS,
            product: .commandLineTool,
            bundleId: "com.bazel.PerFileFlags",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: nil,
            sources: [
                .glob("PerFileFlags/main.m"),
                .glob("PerFileFlags/Legacy.m", compilerFlags: "-fno-objc-arc"),
                .glob("PerFileFlags/Flagged.m", compilerFlags: "-DFILE_VALUE=73"),
            ],
            dependencies: [.sdk(name: "Foundation", type: .framework)],
            settings: settings(["CLANG_ENABLE_OBJC_ARC": "YES", "CLANG_ENABLE_MODULES": "YES"])),
        /// `com.apple.product-type.metal-library`, a `.metallib` of shaders alone
        /// (#239). Tuist has no product for it, so `prepare-xcode-fixture.py`
        /// retypes this bundle. The shader includes a header beside it that, as
        /// Tuist writes a bundle, is in the project but not in the target.
        .target(
            name: "MetalShaders",
            destinations: .macOS,
            product: .bundle,
            productName: "SceneShaders",
            bundleId: "com.bazel.MetalShaders",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: nil,
            sources: ["MetalShaders/**/*.metal"],
            headers: .headers(project: ["MetalShaders/**/*.h"]),
            settings: settings()),
        /// Copies the metal library into its resources, the way an Xcode app
        /// carries one, and loads it from its own bundle (#297).
        .target(
            name: "MetalConsumer",
            destinations: .macOS,
            product: .app,
            bundleId: "com.bazel.MetalConsumer",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["MetalConsumer/**/*.swift"],
            dependencies: [.target(name: "MetalShaders")],
            settings: settings()),
        /// Depends on the metal library for build order only:
        /// `prepare-xcode-fixture.py` removes it from the resources Tuist copies.
        .target(
            name: "MetalOrderOnly",
            destinations: .macOS,
            product: .app,
            bundleId: "com.bazel.MetalOrderOnly",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["MetalOrderOnly/**/*.swift"],
            dependencies: [.target(name: "MetalShaders")],
            settings: settings()),
        /// Metal compiler settings (#298). The kernel's name records what the
        /// compiler was given: math mode, language version, a constant from a
        /// header only `MTL_HEADER_SEARCH_PATHS` reaches, and a definition that
        /// references the configuration. `prepare-xcode-fixture.py` retypes it.
        .target(
            name: "MetalSettings",
            destinations: .macOS,
            product: .bundle,
            bundleId: "com.bazel.MetalSettings",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: nil,
            sources: ["MetalSettings/**/*.metal"],
            settings: .settings(
                base: [
                    "MTL_FAST_MATH": "NO",
                    "MTL_LANGUAGE_REVISION": "Metal31",
                    "MTL_HEADER_SEARCH_PATHS": "$(SRCROOT)/MetalShared/include",
                    "MTL_PREPROCESSOR_DEFINITIONS": "PROBE_CONFIG=$(CONFIGURATION)",
                ],
                debug: ["MTL_ENABLE_DEBUG_INFO": "INCLUDE_SOURCE"],
                release: ["MTL_ENABLE_DEBUG_INFO": "NO"])),
        /// The same probe with no Metal setting at all: what Xcode's defaults and
        /// the deployment target choose.
        .target(
            name: "MetalDefaults",
            destinations: .macOS,
            product: .bundle,
            bundleId: "com.bazel.MetalDefaults",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: nil,
            sources: ["MetalDefaults/**/*.metal"],
            settings: settings()),
        /// An app that compiles shaders of its own into `default.metallib`.
        .target(
            name: "MetalApp",
            destinations: .macOS,
            product: .app,
            bundleId: "com.bazel.MetalApp",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["MetalApp/**/*.swift", "MetalApp/**/*.metal"],
            settings: settings([
                "MTL_LANGUAGE_REVISION": "Metal32",
                "MTL_PREPROCESSOR_DEFINITIONS": "PROBE_CONFIG=app",
            ])),
        /// Xcode reads a list setting as shell words, so a quoted value with a
        /// space in it is one argument. `main.m` does not compile, link, or
        /// exit zero unless every value below reached clang or the linker so.
        .target(
            name: "QuotedFlags",
            destinations: .macOS,
            product: .commandLineTool,
            bundleId: "com.bazel.QuotedFlags",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: nil,
            sources: ["QuotedFlags/main.m"],
            dependencies: [.sdk(name: "Foundation", type: .framework)],
            settings: settings([
                "HEADER_SEARCH_PATHS": #"$(inherited) "$(SRCROOT)/QuotedFlags/Header Dir""#,
                "GCC_PREPROCESSOR_DEFINITIONS": #"$(inherited) QUOTED_MESSAGE='"two words"'"#,
                "OTHER_CFLAGS": #"$(inherited) "-DOTHER_MESSAGE=\"other words\"""#,
                "OTHER_LDFLAGS": #"$(inherited) -Xlinker "-alias" -Xlinker "_quoted_flags_symbol" -Xlinker "_quoted_flags_alias""#,
            ])),
        /// The iOS product types an app embeds besides a plain extension: an App
        /// Clip, an iMessage extension, and a sticker pack.
        target(
            "ProductKinds",
            product: .app,
            sources: ["ProductKinds/Application/**/*.swift"],
            dependencies: [
                .target(name: "ProductKindsClip"),
                .target(name: "ProductKindsMessages"),
                .target(name: "ProductKindsStickers"),
            ]),
        .target(
            name: "ProductKindsClip",
            destinations: .iOS,
            product: .appClip,
            bundleId: "com.bazel.ProductKinds.Clip",
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["ProductKinds/Clip/**/*.swift"],
            /// Tuist refuses an App Clip without it. The prefix is the signing
            /// team's, which nothing here signs with.
            entitlements: .dictionary([
                "com.apple.developer.parent-application-identifiers": ["$(AppIdentifierPrefix)com.bazel.ProductKinds"],
            ]),
            settings: settings()),
        .target(
            name: "ProductKindsMessages",
            destinations: .iOS,
            product: .messagesExtension,
            bundleId: "com.bazel.ProductKinds.Messages",
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: [
                "NSExtension": [
                    "NSExtensionPointIdentifier": "com.apple.message-payload-provider",
                    "NSExtensionPrincipalClass": "$(PRODUCT_MODULE_NAME).MessagesViewController",
                ],
            ]),
            sources: ["ProductKinds/Messages/**/*.swift"],
            settings: settings(["APPLICATION_EXTENSION_API_ONLY": "YES"])),
        .target(
            name: "ProductKindsStickers",
            destinations: .iOS,
            product: .stickerPackExtension,
            bundleId: "com.bazel.ProductKinds.Stickers",
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            resources: ["ProductKinds/Stickers/Stickers.xcassets"],
            settings: settings()),
        /// An iMessage app: no code, only the sticker pack it carries. Tuist has
        /// no product for it, so `prepare-xcode-fixture.py` retypes the target
        /// to `com.apple.product-type.application.messages`.
        .target(
            name: "IMessageProbe",
            destinations: .iOS,
            product: .app,
            bundleId: "com.bazel.IMessageProbe",
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            dependencies: [.target(name: "IMessageProbeStickers")],
            settings: settings()),
        .target(
            name: "IMessageProbeStickers",
            destinations: .iOS,
            product: .stickerPackExtension,
            bundleId: "com.bazel.IMessageProbe.Stickers",
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            resources: ["ProductKinds/Stickers/Stickers.xcassets"],
            settings: settings()),
        /// A tvOS app and the Top Shelf extension it embeds.
        .target(
            name: "TVProductKinds",
            destinations: .tvOS,
            product: .app,
            bundleId: "com.bazel.TVProductKinds",
            deploymentTargets: .tvOS("17.0"),
            infoPlist: .extendingDefault(with: [:]),
            sources: ["TVProductKinds/Application/**/*.swift"],
            dependencies: [.target(name: "TVProductKindsTopShelf")],
            settings: settings()),
        .target(
            name: "TVProductKindsTopShelf",
            destinations: .tvOS,
            product: .tvTopShelfExtension,
            bundleId: "com.bazel.TVProductKinds.TopShelf",
            deploymentTargets: .tvOS("17.0"),
            infoPlist: .extendingDefault(with: [
                "NSExtension": [
                    "NSExtensionPointIdentifier": "com.apple.tv-top-shelf",
                    "NSExtensionPrincipalClass": "$(PRODUCT_MODULE_NAME).ContentProvider",
                ],
            ]),
            sources: ["TVProductKinds/TopShelf/**/*.swift"],
            settings: settings(["APPLICATION_EXTENSION_API_ONLY": "YES"])),
        /// A single-target watch app the iPhone app carries in `Watch/`, and the
        /// Intents extension the watch app carries.
        target(
            "WatchCompanion",
            product: .app,
            sources: ["WatchKinds/Companion/**/*.swift"],
            dependencies: [.target(name: "WatchCompanionWatch")]),
        .target(
            name: "WatchCompanionWatch",
            destinations: [.appleWatch],
            product: .app,
            bundleId: "com.bazel.WatchCompanion.watchkitapp",
            deploymentTargets: .watchOS("9.0"),
            infoPlist: .extendingDefault(with: [
                "WKApplication": true,
                "WKCompanionAppBundleIdentifier": "com.bazel.WatchCompanion",
            ]),
            sources: ["WatchKinds/Watch/**/*.swift"],
            dependencies: [.target(name: "WatchCompanionIntents")],
            settings: settings()),
        .target(
            name: "WatchCompanionIntents",
            destinations: [.appleWatch],
            product: .appExtension,
            bundleId: "com.bazel.WatchCompanion.watchkitapp.Intents",
            deploymentTargets: .watchOS("9.0"),
            infoPlist: .extendingDefault(with: [
                "NSExtension": [
                    "NSExtensionPointIdentifier": "com.apple.intents-service",
                    "NSExtensionPrincipalClass": "$(PRODUCT_MODULE_NAME).IntentHandler",
                    "NSExtensionAttributes": ["IntentsSupported": ["INSendMessageIntent"]],
                ],
            ]),
            sources: ["WatchKinds/Intents/**/*.swift"],
            settings: settings(["APPLICATION_EXTENSION_API_ONLY": "YES"])),
        /// The watchOS 2 structure: a watch app with no code of its own around
        /// the WatchKit extension that has it.
        target(
            "Watch2Companion",
            product: .app,
            sources: ["WatchKinds/Companion2/**/*.swift"],
            dependencies: [.target(name: "Watch2CompanionWatch")]),
        .target(
            name: "Watch2CompanionWatch",
            destinations: [.appleWatch],
            product: .watch2App,
            bundleId: "com.bazel.Watch2Companion.watchkitapp",
            deploymentTargets: .watchOS("9.0"),
            infoPlist: .extendingDefault(with: [
                "WKCompanionAppBundleIdentifier": "com.bazel.Watch2Companion",
            ]),
            dependencies: [.target(name: "Watch2CompanionExtension")],
            settings: settings()),
        .target(
            name: "Watch2CompanionExtension",
            destinations: [.appleWatch],
            product: .watch2Extension,
            bundleId: "com.bazel.Watch2Companion.watchkitapp.watchkitextension",
            deploymentTargets: .watchOS("9.0"),
            infoPlist: .extendingDefault(with: [
                "NSExtension": [
                    "NSExtensionPointIdentifier": "com.apple.watchkit",
                    "NSExtensionAttributes": ["WKAppBundleIdentifier": "com.bazel.Watch2Companion.watchkitapp"],
                ],
                "WKExtensionDelegateClassName": "$(PRODUCT_MODULE_NAME).ExtensionDelegate",
            ]),
            sources: ["WatchKinds/Extension/**/*.swift"],
            settings: settings(["APPLICATION_EXTENSION_API_ONLY": "YES"])),
        /// Xcode's watch-only container: no code, a copy of the platform's
        /// `MessagesApplicationStub`, and the watch app in `Watch/`. Tuist has no
        /// such product, so `prepare-xcode-fixture.py` retypes this target.
        target(
            "WatchContainer",
            product: .app,
            sources: [],
            dependencies: [.target(name: "WatchContainerWatch")],
            settings: ["ASSETCATALOG_COMPILER_APPICON_NAME": "MessagesApplicationStub"]),
        .target(
            name: "WatchContainerWatch",
            destinations: [.appleWatch],
            product: .watch2App,
            bundleId: "com.bazel.WatchContainer.watchkitapp",
            deploymentTargets: .watchOS("9.0"),
            infoPlist: .extendingDefault(with: [
                "WKCompanionAppBundleIdentifier": "com.bazel.WatchContainer",
            ]),
            dependencies: [.target(name: "WatchContainerExtension")],
            settings: settings()),
        .target(
            name: "WatchContainerExtension",
            destinations: [.appleWatch],
            product: .watch2Extension,
            bundleId: "com.bazel.WatchContainer.watchkitapp.watchkitextension",
            deploymentTargets: .watchOS("9.0"),
            infoPlist: .extendingDefault(with: [
                "NSExtension": [
                    "NSExtensionPointIdentifier": "com.apple.watchkit",
                    "NSExtensionAttributes": ["WKAppBundleIdentifier": "com.bazel.WatchContainer.watchkitapp"],
                ],
                "WKExtensionDelegateClassName": "$(PRODUCT_MODULE_NAME).ExtensionDelegate",
            ]),
            sources: ["WatchKinds/Extension/**/*.swift"],
            settings: settings(["APPLICATION_EXTENSION_API_ONLY": "YES"])),
        .target(
            name: "StaticPrebuiltApp",
            destinations: .macOS,
            product: .app,
            bundleId: "com.bazel.StaticPrebuiltApp",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["StaticPrebuiltApp/**/*.swift"],
            dependencies: [
                .framework(path: "StaticPrebuilt/StaticPlain.framework"),
                .xcframework(path: "StaticPrebuilt/StaticPacked.xcframework"),
            ],
            settings: settings()),
        .target(
            name: "ResourceBundleApp",
            destinations: .macOS,
            product: .app,
            bundleId: "com.bazel.ResourceBundleApp",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["ResourceBundleApp/**/*.swift"],
            dependencies: [.package(product: "ProbeLibraries")],
            settings: settings()),
        .target(
            name: "MacBundle",
            destinations: .macOS,
            product: .bundle,
            bundleId: "com.bazel.MacBundle",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["MacBundle/**/*.swift"],
            resources: [.folderReference(path: "MacBundle/Resources")],
            settings: settings()),
        .target(
            name: "MacBundleTests",
            destinations: .macOS,
            product: .unitTests,
            bundleId: "com.bazel.MacBundleTests",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["MacBundleTests/**/*.swift"],
            settings: settings()),
        /// Link maps (#311): the app asks for one in Release only — the
        /// configuration `bazelize` generates from by default — and moves Xcode's
        /// file, the program asks for none, and the test bundle asks for one that
        /// rules_apple's test rules cannot write. CI builds their `linkmaps`.
        .target(
            name: "LinkMapApp",
            destinations: .macOS,
            product: .app,
            bundleId: "com.bazel.LinkMapApp",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["LinkMapApp/**/*.swift"],
            settings: settings(
                ["LD_MAP_FILE_PATH": "$(SRCROOT)/LinkMaps/$(PRODUCT_NAME).txt"],
                debug: ["LD_GENERATE_MAP_FILE": "NO"],
                release: ["LD_GENERATE_MAP_FILE": "YES"])),
        .target(
            name: "LinkMapTool",
            destinations: .macOS,
            product: .commandLineTool,
            bundleId: "com.bazel.LinkMapTool",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: nil,
            sources: ["LinkMapTool/**/*.swift"],
            settings: settings(["LD_GENERATE_MAP_FILE": "NO"])),
        .target(
            name: "LinkMapTests",
            destinations: .macOS,
            product: .unitTests,
            bundleId: "com.bazel.LinkMapTests",
            deploymentTargets: macOSDeploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["LinkMapTests/**/*.swift"],
            settings: settings(["LD_GENERATE_MAP_FILE": "YES"])),
        /// Mac Catalyst: an application, the library it links, and a test of
        /// that library. `SUPPORTS_MACCATALYST` is what makes the generator write
        /// the `_maccatalyst` rules beside the iOS ones.
        .target(
            name: "CatalystKit",
            destinations: [.macCatalyst],
            product: .staticLibrary,
            bundleId: "com.bazel.CatalystKit",
            deploymentTargets: deploymentTargets,
            sources: ["CatalystKit/**/*.swift"],
            settings: settings()),
        .target(
            name: "CatalystApp",
            destinations: [.macCatalyst],
            product: .app,
            bundleId: "com.bazel.CatalystApp",
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: [:]),
            sources: ["CatalystApp/**/*.swift"],
            dependencies: [.target(name: "CatalystKit")],
            /// Its Catalyst build writes the link map the `linkmaps` output group
            /// of `CatalystApp_maccatalyst` carries.
            settings: settings(["LD_GENERATE_MAP_FILE": "YES"])),
        .target(
            name: "CatalystKitTests",
            destinations: [.macCatalyst],
            product: .unitTests,
            bundleId: "com.bazel.CatalystKitTests",
            deploymentTargets: deploymentTargets,
            infoPlist: .default,
            sources: ["CatalystKitTests/**/*.swift"],
            dependencies: [.target(name: "CatalystKit")],
            settings: settings()),
        /// visionOS: an application, the static library, and a test of that
        /// library. `XROS_DEPLOYMENT_TARGET` is what the generator reads. A visionOS
        /// framework is not here: rules_apple's visionOS framework rules fail
        /// analysis, so generation stops on one.
        .target(
            name: "SpatialKit",
            destinations: .visionOS,
            product: .staticLibrary,
            bundleId: "com.bazel.SpatialKit",
            deploymentTargets: .visionOS("1.0"),
            sources: ["SpatialKit/**/*.swift"],
            settings: settings()),
        .target(
            name: "VisionApp",
            destinations: .visionOS,
            product: .app,
            bundleId: "com.bazel.VisionApp",
            deploymentTargets: .visionOS("1.0"),
            infoPlist: .extendingDefault(with: [:]),
            sources: ["VisionApp/**/*.swift"],
            dependencies: [.target(name: "SpatialKit")],
            settings: settings()),
        .target(
            name: "SpatialKitTests",
            destinations: .visionOS,
            product: .unitTests,
            bundleId: "com.bazel.SpatialKitTests",
            deploymentTargets: .visionOS("1.0"),
            infoPlist: .default,
            sources: ["SpatialKitTests/**/*.swift"],
            dependencies: [.target(name: "SpatialKit")],
            settings: settings()),
        /// An application built for iOS and visionOS: `SDKROOT = auto`, and the
        /// generator writes `MultiplatformApp_visionos` beside the iOS rule.
        .target(
            name: "MultiplatformApp",
            destinations: [.iPhone, .iPad, .appleVision],
            product: .app,
            bundleId: "com.bazel.MultiplatformApp",
            deploymentTargets: .multiplatform(iOS: "16.2", visionOS: "1.0"),
            infoPlist: .extendingDefault(with: [:]),
            sources: ["MultiplatformApp/**/*.swift"],
            settings: settings()),
        target(
            "Static",
            product: .staticLibrary,
            sources: ["Static/**/*.swift"]),
        target(
            "Static2",
            product: .staticLibrary,
            sources: ["Static2/**/*.m"],
            headers: .headers(public: ["Static2/**/*.h"]),
            settings: otherFlags),
        target(
            "StaticFramework1",
            product: .staticFramework,
            sources: ["StaticFramework1/**/*.swift"]),
        target(
            "Framework3",
            product: .framework,
            sources: ["Framework3/**/*.m"],
            headers: .headers(public: ["Framework3/**/*.h"])),
        target(
            "Framework2",
            product: .framework,
            sources: ["Framework2/**/*.swift"],
            headers: .headers(public: ["Framework2/**/*.h"])),
        target(
            "Framework1",
            product: .framework,
            sources: ["Framework1/**/*.swift"],
            dependencies: [
                .target(name: "Framework2"),
                .target(name: "Static"),
            ],
            headers: .headers(public: ["Framework1/**/*.h"])),
        /// Swift and Objective-C in one target, with a binary framework's type
        /// in the Swift half's Objective-C interface: the Objective-C half
        /// imports `Mixed-Swift.h`, and that header imports the framework's
        /// module.
        target(
            "Mixed",
            product: .framework,
            sources: ["Mixed/**/*.swift", "Mixed/**/*.m"],
            dependencies: [
                .xcframework(path: "SVProgressHUD.xcframework"),
            ],
            headers: .headers(public: ["Mixed/**/*.h"])),
        target(
            "Example",
            product: .app,
            sources: ["Example/**/*.swift"],
            dependencies: [
                .target(name: "Framework1"),
                .target(name: "Framework3"),
                .target(name: "Mixed"),
                .target(name: "Static2"),
                .target(name: "StaticFramework1"),
                .package(product: "AnyCodable"),
                .package(product: "LocalLib1"),
                .package(product: "LocalLib2"),
                .xcframework(path: "SVProgressHUD.xcframework"),
            ],
            resources: [
                "Example/Assets.xcassets",
                "Example/Preview Content/**",
                "Example/*.lproj/**",
            ],
            settings: otherFlags.merging([
                "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                "ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS": "YES",
                "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
                "DEVELOPMENT_ASSET_PATHS": "\"Example/Preview Content\"",
                /// `-D` reaches Swift as a condition, `-Xcc -D` the importer.
                "OTHER_SWIFT_FLAGS": "-DYDebug -D A -Xcc -DBAZELIZE_OTHER_FLAGS",
            ]) { _, value in value }),
        /// Swift tests. Besides the app, they `import Mixed`, which has to reach
        /// both the Objective-C and the Swift half of that framework.
        target(
            "ExampleTests",
            product: .unitTests,
            sources: ["ExampleTests/**/*.swift"],
            dependencies: [
                .target(name: "Example"),
                .target(name: "Mixed"),
            ],
            settings: otherFlags),
        target(
            "Framework1Tests",
            product: .unitTests,
            sources: ["Framework1Tests/**/*.swift"],
            dependencies: [
                .target(name: "Example"),
                .target(name: "Framework1"),
            ],
            settings: otherFlags),
        target(
            "Framework2Tests",
            product: .unitTests,
            sources: ["Framework2Tests/**/*.swift"],
            dependencies: [
                .target(name: "Example"),
                .target(name: "Framework2"),
            ],
            settings: otherFlags),
        /// Objective-C tests. Besides Framework3, they `@import Mixed`, which has
        /// to reach both the Objective-C and the Swift half of that framework.
        target(
            "Framework3Tests",
            product: .unitTests,
            sources: ["Framework3Tests/**/*.m"],
            dependencies: [
                .target(name: "Example"),
                .target(name: "Framework3"),
                .target(name: "Mixed"),
            ],
            settings: otherFlags),
        target(
            "ExampleUITests",
            product: .uiTests,
            sources: ["ExampleUITests/**/*.swift"],
            dependencies: [.target(name: "Example")]),
    ])
