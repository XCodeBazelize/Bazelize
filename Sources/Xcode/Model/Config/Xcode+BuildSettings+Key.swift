extension Xcode.BuildSettings {
    /// The build settings Bazelize reads by name. The raw value is the name
    /// Xcode spells in a project file or an xcconfig.
    ///
    /// `INFOPLIST_KEY_*` has `InfoPlistKey`; a key named by a `$(SETTING)`
    /// reference goes through the `String` subscript instead.
    public enum Key: String, Sendable {
        // MARK: Project

        case targetName = "TARGET_NAME"
        case projectName = "PROJECT_NAME"
        case srcRoot = "SRCROOT"
        case sourceRoot = "SOURCE_ROOT"
        case projectDir = "PROJECT_DIR"
        case configuration = "CONFIGURATION"

        // MARK: Toolchain

        case platformName = "PLATFORM_NAME"
        case sdkName = "SDK_NAME"
        case sdkVersion = "SDK_VERSION"
        case xcodeVersionActual = "XCODE_VERSION_ACTUAL"
        case xcodeVersionMajor = "XCODE_VERSION_MAJOR"
        case xcodeVersionMinor = "XCODE_VERSION_MINOR"

        // MARK: Metadata

        case productBundleIdentifier = "PRODUCT_BUNDLE_IDENTIFIER"
        case productModuleName = "PRODUCT_MODULE_NAME"
        case productName = "PRODUCT_NAME"
        case developmentTeam = "DEVELOPMENT_TEAM"
        case codeSignStyle = "CODE_SIGN_STYLE"
        case codeSignIdentity = "CODE_SIGN_IDENTITY"
        case codeSignEntitlements = "CODE_SIGN_ENTITLEMENTS"

        // MARK: Bundle

        case bundleName = "BUNDLE_NAME"
        case executableName = "EXECUTABLE_NAME"
        case executablePath = "EXECUTABLE_PATH"
        case installPath = "INSTALL_PATH"
        case dylibInstallNameBase = "DYLIB_INSTALL_NAME_BASE"
        case dylibInstallName = "LD_DYLIB_INSTALL_NAME"
        case developmentLanguage = "DEVELOPMENT_LANGUAGE"
        case productBundlePackageType = "PRODUCT_BUNDLE_PACKAGE_TYPE"

        // MARK: Asset catalog

        case appIconName = "ASSETCATALOG_COMPILER_APPICON_NAME"
        case globalAccentColorName = "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME"
        case generateSwiftAssetSymbolExtensions = "ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS"
        case alternateAppIconNames = "ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES"
        case includeAllAppIconAssets = "ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS"

        // MARK: String catalog

        case stringCatalogGenerateSymbols = "STRING_CATALOG_GENERATE_SYMBOLS"

        // MARK: Info.plist

        case infoPlistFile = "INFOPLIST_FILE"
        case generateInfoPlistFile = "GENERATE_INFOPLIST_FILE"
        case currentProjectVersion = "CURRENT_PROJECT_VERSION"
        case marketingVersion = "MARKETING_VERSION"

        // MARK: Platform

        case sdkRoot = "SDKROOT"
        case supportedPlatforms = "SUPPORTED_PLATFORMS"
        case supportsMacCatalyst = "SUPPORTS_MACCATALYST"
        case iphoneOSDeploymentTarget = "IPHONEOS_DEPLOYMENT_TARGET"
        case macOSXDeploymentTarget = "MACOSX_DEPLOYMENT_TARGET"
        case tvOSDeploymentTarget = "TVOS_DEPLOYMENT_TARGET"
        case watchOSDeploymentTarget = "WATCHOS_DEPLOYMENT_TARGET"
        case visionOSDeploymentTarget = "XROS_DEPLOYMENT_TARGET"
        case driverKitDeploymentTarget = "DRIVERKIT_DEPLOYMENT_TARGET"
        case targetedDeviceFamily = "TARGETED_DEVICE_FAMILY"

        // MARK: Swift

        case swiftVersion = "SWIFT_VERSION"
        case swiftDefaultActorIsolation = "SWIFT_DEFAULT_ACTOR_ISOLATION"
        case swiftActiveCompilationConditions = "SWIFT_ACTIVE_COMPILATION_CONDITIONS"
        case swiftApproachableConcurrency = "SWIFT_APPROACHABLE_CONCURRENCY"
        case swiftEnableBareSlashRegex = "SWIFT_ENABLE_BARE_SLASH_REGEX"
        case swiftStrictConcurrency = "SWIFT_STRICT_CONCURRENCY"
        case swiftStrictMemorySafety = "SWIFT_STRICT_MEMORY_SAFETY"
        case swiftObjCBridgingHeader = "SWIFT_OBJC_BRIDGING_HEADER"
        case otherSwiftFlags = "OTHER_SWIFT_FLAGS"

        // MARK: C family

        case otherCFlags = "OTHER_CFLAGS"
        case otherCPlusPlusFlags = "OTHER_CPLUSPLUSFLAGS"
        case gccPrefixHeader = "GCC_PREFIX_HEADER"
        case gccPreprocessorDefinitions = "GCC_PREPROCESSOR_DEFINITIONS"
        case headerSearchPaths = "HEADER_SEARCH_PATHS"
        case userHeaderSearchPaths = "USER_HEADER_SEARCH_PATHS"
        case clangEnableModules = "CLANG_ENABLE_MODULES"

        // MARK: Metal

        case mtlEnableDebugInfo = "MTL_ENABLE_DEBUG_INFO"
        case mtlHeaderSearchPaths = "MTL_HEADER_SEARCH_PATHS"
        case mtlPreprocessorDefinitions = "MTL_PREPROCESSOR_DEFINITIONS"
        case mtlTreatWarningsAsErrors = "MTL_TREAT_WARNINGS_AS_ERRORS"
        case mtlIgnoreWarnings = "MTL_IGNORE_WARNINGS"
        case mtlFastMath = "MTL_FAST_MATH"
        case mtlMathMode = "MTL_MATH_MODE"
        case mtlMathFP32Functions = "MTL_MATH_FP32_FUNCTIONS"
        case mtlEnableModules = "MTL_ENABLE_MODULES"
        case mtlLanguageRevision = "MTL_LANGUAGE_REVISION"
        case mtlCompilerFlags = "MTL_COMPILER_FLAGS"
        case mtlOptimizationLevel = "MTL_OPTIMIZATION_LEVEL"
        case mtlLinkerFlags = "MTLLINKER_FLAGS"

        // MARK: Linking

        case otherLinkerFlags = "OTHER_LDFLAGS"
        case machOType = "MACH_O_TYPE"
        case bundleLoader = "BUNDLE_LOADER"
        case applicationExtensionAPIOnly = "APPLICATION_EXTENSION_API_ONLY"
        case generateMapFile = "LD_GENERATE_MAP_FILE"
        case mapFilePath = "LD_MAP_FILE_PATH"

        // MARK: Testing

        case testTargetName = "TEST_TARGET_NAME"
        case testHost = "TEST_HOST"

        /// How an `Info.plist` or an xcconfig refers to the setting:
        /// `$(PRODUCT_NAME)`.
        public var reference: String {
            "$(\(rawValue))"
        }
    }

    public subscript(key: Key) -> String? {
        self[key.rawValue]
    }

    /// A boolean setting as Xcode spells it: `true` for `YES`, `false` for
    /// `NO`, `nil` when the setting is unset or says anything else.
    func bool(_ key: Key) -> Bool? {
        switch self[key].flatMap(FeatureState.init(rawValue:)) {
        case .yes: true
        case .no: false
        case .migrate, nil: nil
        }
    }
}
