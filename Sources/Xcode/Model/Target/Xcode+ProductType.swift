// MARK: - Xcode.ProductType

extension Xcode {
    /// What a native target builds, as the project file spells it in
    /// `productType`.
    public enum ProductType: String, Hashable, Sendable {
        case application = "com.apple.product-type.application"
        case framework = "com.apple.product-type.framework"
        case staticFramework = "com.apple.product-type.framework.static"
        case xcFramework = "com.apple.product-type.xcframework"
        case dynamicLibrary = "com.apple.product-type.library.dynamic"
        case staticLibrary = "com.apple.product-type.library.static"
        case bundle = "com.apple.product-type.bundle"
        case unitTestBundle = "com.apple.product-type.bundle.unit-test"
        case uiTestBundle = "com.apple.product-type.bundle.ui-testing"
        case appExtension = "com.apple.product-type.app-extension"
        case extensionKitExtension = "com.apple.product-type.extensionkit-extension"
        case commandLineTool = "com.apple.product-type.tool"
        case hostBuildTool = "com.apple.product-type.tool.host-build"
        case watchApp = "com.apple.product-type.application.watchapp"
        case watch2App = "com.apple.product-type.application.watchapp2"
        case watch2AppContainer = "com.apple.product-type.application.watchapp2-container"
        case watchExtension = "com.apple.product-type.watchkit-extension"
        case watch2Extension = "com.apple.product-type.watchkit2-extension"
        case tvExtension = "com.apple.product-type.tv-app-extension"
        case messagesApplication = "com.apple.product-type.application.messages"
        case messagesExtension = "com.apple.product-type.app-extension.messages"
        case stickerPack = "com.apple.product-type.app-extension.messages-sticker-pack"
        case xpcService = "com.apple.product-type.xpc-service"
        case ocUnitTestBundle = "com.apple.product-type.bundle.ocunit-test"
        case xcodeExtension = "com.apple.product-type.xcode-extension"
        case instrumentsPackage = "com.apple.product-type.instruments-package"
        case intentsServiceExtension = "com.apple.product-type.app-extension.intents-service"
        case onDemandInstallCapableApplication = "com.apple.product-type.application.on-demand-install-capable"
        case metalLibrary = "com.apple.product-type.metal-library"
        case driverExtension = "com.apple.product-type.driver-extension"
        case systemExtension = "com.apple.product-type.system-extension"

        /// Every product type based on `app-extension`: the plain one, the
        /// tvOS, Messages, sticker pack, and Intents variants, an Xcode source
        /// editor extension, and an ExtensionKit extension.
        public var isAppExtension: Bool {
            switch self {
            case .appExtension, .tvExtension, .messagesExtension, .stickerPack, .intentsServiceExtension,
                 .xcodeExtension, .extensionKitExtension:
                true
            default:
                false
            }
        }

        /// A bare Mach-O executable: a command line tool, or a host build tool,
        /// which is the same product built for the machine that runs the build.
        public var isCommandLineTool: Bool {
            switch self {
            case .commandLineTool, .hostBuildTool:
                true
            default:
                false
            }
        }

        public var isTest: Bool {
            switch self {
            case .unitTestBundle, .uiTestBundle:
                true
            default:
                false
            }
        }
    }
}
