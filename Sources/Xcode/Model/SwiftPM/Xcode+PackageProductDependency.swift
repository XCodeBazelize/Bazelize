import NewCodable

// MARK: - Xcode.PackageProductDependency

extension Xcode {
    public struct PackageProductDependency {
        public let productName: String
        public let package: String?
        public let packagePath: String?

        package init(productName: String, package: String?, packagePath: String?) {
            self.productName = productName
            self.package = package
            self.packagePath = packagePath
        }
    }
}

// MARK: - Xcode.PackageProductDependency + CommonEncodable

extension Xcode.PackageProductDependency: CommonEncodable {
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: nil) { s throws(CodingError.Encoding) in
            if let package { try s.encode(key: "package", value: package) }
            if let packagePath { try s.encode(key: "packagePath", value: packagePath) }
            try s.encode(key: "productName", value: productName)
        }
    }
}
