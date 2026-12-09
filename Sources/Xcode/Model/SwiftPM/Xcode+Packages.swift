import NewCodable

// MARK: - Xcode.Packages

extension Xcode {
    public struct Packages {
        public let remote: [RemotePackage]
        public let local: [LocalPackage]

        package init(remote: [RemotePackage], local: [LocalPackage]) {
            self.remote = remote
            self.local = local
        }
    }
}

// MARK: - Xcode.Packages + CommonEncodable

extension Xcode.Packages: CommonEncodable {
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: 2) { s throws(CodingError.Encoding) in
            try s.encode(key: "local", value: local)
            try s.encode(key: "remote", value: remote)
        }
    }
}
