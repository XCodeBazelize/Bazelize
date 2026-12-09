import NewCodable
import Util

// MARK: - Xcode.Dependencies

extension Xcode {
    public struct Dependencies {
        public let targets: [String]
        public let packageProducts: [PackageProductDependency]
        public let frameworks: [String]
        public let sdkDylibs: [String]
        public let sdkFrameworks: [String]
        /// Directories holding the linked system frameworks, e.g.
        /// `/System/Library/PrivateFrameworks`, which the linker does not search by
        /// default.
        public let sdkFrameworkSearchPaths: [String]
        public let weakSDKFrameworks: [String]

        package init(
            targets: [String],
            packageProducts: [PackageProductDependency],
            frameworks: [String],
            sdkDylibs: [String],
            sdkFrameworks: [String],
            sdkFrameworkSearchPaths: [String],
            weakSDKFrameworks: [String])
        {
            self.targets = targets
            self.packageProducts = packageProducts
            self.frameworks = frameworks
            self.sdkDylibs = sdkDylibs
            self.sdkFrameworks = sdkFrameworks
            self.sdkFrameworkSearchPaths = sdkFrameworkSearchPaths
            self.weakSDKFrameworks = weakSDKFrameworks
        }
    }
}

// MARK: - Xcode.Dependencies + CommonEncodable

extension Xcode.Dependencies: CommonEncodable {
    /// Empty lists are omitted, and keys are written in sorted order.
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: nil) { s throws(CodingError.Encoding) in
            if let frameworks = frameworks.nonEmpty { try s.encode(key: "frameworks", value: frameworks) }
            if let packageProducts = packageProducts.nonEmpty { try s.encode(key: "packageProducts", value: packageProducts) }
            if let sdkDylibs = sdkDylibs.nonEmpty { try s.encode(key: "sdkDylibs", value: sdkDylibs) }
            if let sdkFrameworkSearchPaths = sdkFrameworkSearchPaths.nonEmpty {
                try s.encode(key: "sdkFrameworkSearchPaths", value: sdkFrameworkSearchPaths)
            }
            if let sdkFrameworks = sdkFrameworks.nonEmpty { try s.encode(key: "sdkFrameworks", value: sdkFrameworks) }
            if let targets = targets.nonEmpty { try s.encode(key: "targets", value: targets) }
            if let weakSDKFrameworks = weakSDKFrameworks.nonEmpty {
                try s.encode(key: "weakSDKFrameworks", value: weakSDKFrameworks)
            }
        }
    }
}
