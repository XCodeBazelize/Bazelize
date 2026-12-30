import Util

extension Target {
    /// A target's library is compiled through the bundle rule that transitions it
    /// to the target's platform. On its own it would be compiled for the host,
    /// which is not what an iOS target's sources are written against, so no
    /// wildcard pattern may pick one up.
    var manual: [String] {
        ["manual"]
    }

    /// A target with no sources of its own has no library to link, so no rule can
    /// produce its product: UTM wraps an externally built binary in a bundle that
    /// way. Nothing references a rule that is not emitted either.
    var hasSources: Bool {
        !(srcs_c + srcs_cpp + srcs_objc + srcs_objcpp + srcs_swift).isEmpty
    }

    /// A sticker pack, an iMessage app, a watchOS 2 app, and a watch app
    /// container ship what they carry rather than code of their own, so no
    /// library is what they are bundled from.
    var bundlesWithoutSources: Bool {
        switch productType {
        case .stickerPack, .messagesApplication, .watch2App, .watch2AppContainer:
            true
        default:
            false
        }
    }

    /// Whether a rule is written for the target's product.
    var isGenerated: Bool {
        hasSources || bundlesWithoutSources
    }

    func generateCode(_ kit: Kit) throws -> String {
        let builder = CodeBuilder()
        /// A metal library is shaders and nothing else: no library, Info.plist,
        /// or resources go with it.
        if productType == .metalLibrary {
            generateMetalLibrary(builder, kit)
            return builder.build()
        }
        generateIntentLibraries(builder, kit)
        try generateAssetSymbols(builder, kit)
        generateStringSymbols(builder, kit)
        generateCopiedResourceGroup(builder, kit)
        generateLibrary(builder, kit)

        generateLoadPlistFragment(builder, kit)
        generatePlistFile(builder, kit)
        generatePlistAuto(builder, kit)
        generatePlistDefault(builder, kit)

        let name = name

        guard isGenerated else {
            kit.note("""
            \(name) is not generated: a \(productType?.rawValue ?? "target") with no sources of its own \
            has no library for a rule to bundle.
            """)
            return builder.build()
        }

        switch productType {
        case .application:
            generateStrings(builder, kit)
            generateCopiedProducts(builder, kit)
            generateCopiedFiles(builder, kit)
            try generateApplicationCode(builder, kit)
        case .onDemandInstallCapableApplication:
            generateStrings(builder, kit)
            generateCopiedProducts(builder, kit)
            generateCopiedFiles(builder, kit)
            generateAppClip(builder, kit)
        case .messagesApplication:
            generateStrings(builder, kit)
            generateIMessageApplication(builder, kit)
        case .watch2App:
            generateStrings(builder, kit)
            generateWatch2Application(builder, kit)
        case .watch2AppContainer:
            generateStrings(builder, kit)
            generateWatchAppContainer(builder, kit)
        case .bundle, .xpcService, .appExtension, .tvExtension, .messagesExtension, .stickerPack, .watch2Extension,
             .xcodeExtension, .extensionKitExtension:
            try generateBundleProduct(builder, kit)
        /// Xcode defines an Intents extension for watchOS only.
        case .intentsServiceExtension where platformSDK == .watchOS:
            try generateBundleProduct(builder, kit)
        /// A host build tool runs on the machine that builds, which is a Mac.
        case .commandLineTool, .hostBuildTool:
            generateCommandLineApplicationCode(builder, kit)
        case .dynamicLibrary:
            try generateDynamicLibrary(builder, kit)
        case .framework, .staticFramework:
            try generateFrameworkProduct(builder, kit)
        case .staticLibrary:
            generateStaticLibrary(builder, kit)
        case .unitTestBundle:
            try generateUnitTest(builder, kit)
        case .uiTestBundle:
            generateUITest(builder, kit)
        default:
            /// A product type nothing here knows is not a target to skip: whatever
            /// the project builds from it would be missing from every build that
            /// followed, and the error naming it is the only chance to notice.
            throw UnsupportedTarget.productType(target: name, productType: productType?.rawValue)
        }
        return builder.build()
    }
}

// MARK: - UnsupportedTarget

/// What the project asks for and this generator has no rule for. Generation
/// stops: a workspace missing a target is a workspace that builds the wrong
/// thing.
enum UnsupportedTarget: LocalizedError, CustomStringConvertible {
    case productType(target: String, productType: String?)
    case applicationPlatform(target: String, sdk: String?)
    case visionOSFramework(target: String)
    case extensionKitPlatform(target: String, sdk: String?)
    case visionOSExtension(target: String)
    case dynamicLibraryPlatform(target: String, sdk: String?)

    var errorDescription: String? { description }

    var description: String {
        switch self {
        case .productType(let target, let productType):
            return """
            \(target): \(productType ?? "a target with no product type") is a product type \
            bazelize has no rule for.
            """
        case .visionOSFramework(let target):
            return """
            \(target): a visionOS framework cannot be built yet: rules_apple's visionOS \
            framework rules lack the platform constraint attributes its application rule \
            has, and fail analysis. A static framework (MACH_O_TYPE = staticlib) builds.
            """
        case .visionOSExtension(let target):
            return """
            \(target): a visionOS app extension cannot be built yet: rules_apple does not \
            export its visionOS extension rule.
            """
        case .applicationPlatform(let target, let sdk):
            return """
            \(target): an application for \(sdk ?? "no SDK of its own") is a platform \
            bazelize has no application rule for.
            """
        case .dynamicLibraryPlatform(let target, let sdk):
            return """
            \(target): a dynamic library for \(sdk ?? "no SDK of its own") cannot be built: \
            rules_apple has a dynamic library rule for macOS only (macos_dylib).
            """
        case .extensionKitPlatform(let target, let sdk):
            return """
            \(target): an ExtensionKit extension for \(sdk ?? "no SDK of its own") cannot be built: \
            rules_apple has an ExtensionKit rule for iOS, macOS, tvOS and visionOS only.
            """
        }
    }
}
