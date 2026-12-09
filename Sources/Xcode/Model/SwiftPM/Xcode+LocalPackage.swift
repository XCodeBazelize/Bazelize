import NewCodable

// MARK: - Xcode.LocalPackage

extension Xcode {
    public struct LocalPackage {
        public let name: String?
        public let relativePath: String

        package init(name: String?, relativePath: String) {
            self.name = name
            self.relativePath = relativePath
        }
    }
}

// MARK: - Xcode.LocalPackage + CommonEncodable

extension Xcode.LocalPackage: CommonEncodable {
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: nil) { s throws(CodingError.Encoding) in
            if let name { try s.encode(key: "name", value: name) }
            try s.encode(key: "relativePath", value: relativePath)
        }
    }
}
