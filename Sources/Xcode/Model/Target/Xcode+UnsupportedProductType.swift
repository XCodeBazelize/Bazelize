import Foundation

// MARK: - Xcode.UnsupportedProductType

extension Xcode {
    /// A product type bazelize recognizes and deliberately does not convert.
    /// Loading and generation both stop with this one error, so a project that
    /// holds one never produces a workspace that quietly lacks its target.
    public struct UnsupportedProductType: LocalizedError, CustomStringConvertible, Equatable {
        // MARK: Lifecycle

        /// `nil` for a product type that is not one of these.
        public init?(target: String, productType: String) {
            switch productType {
            case ProductType.kernelExtension.rawValue, ProductType.ioKitKernelExtension.rawValue:
                reason = .kernelExtension
            case ProductType.instrumentsPackage.rawValue:
                reason = .instrumentsPackage
            default:
                return nil
            }
            self.target = target
            self.productType = productType
        }

        // MARK: Public

        public let target: String
        /// The identifier as the project file spells it.
        public let productType: String

        public var errorDescription: String? { description }

        public var description: String {
            switch reason {
            case .kernelExtension:
                """
                \(target): \(productType) is a kernel extension, and bazelize does not currently \
                support kernel extensions.
                """
            case .instrumentsPackage:
                """
                \(target): \(productType) is an Instruments package, and rules_apple has no \
                corresponding rule for bazelize to map it to.
                """
            }
        }

        // MARK: Private

        private enum Reason { case kernelExtension, instrumentsPackage }

        private let reason: Reason
    }
}
