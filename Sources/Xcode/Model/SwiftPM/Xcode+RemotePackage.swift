import NewCodable

// MARK: - Xcode.RemotePackage

extension Xcode {
    public struct RemotePackage {
        public enum Requirement: Equatable {
            case upToNextMajorVersion(String)
            case upToNextMinorVersion(String)
            case range(from: String, to: String)
            case exact(String)
            case branch(String)
            case revision(String)
        }

        public let name: String?
        public let repositoryURL: String?
        public let version: Requirement?

        package init(name: String?, repositoryURL: String?, version: Requirement?) {
            self.name = name
            self.repositoryURL = repositoryURL
            self.version = version
        }
    }
}

// MARK: - Xcode.RemotePackage + CommonEncodable

extension Xcode.RemotePackage: CommonEncodable {
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: nil) { s throws(CodingError.Encoding) in
            if let name { try s.encode(key: "name", value: name) }
            if let repositoryURL { try s.encode(key: "repositoryURL", value: repositoryURL) }
            if let version { try s.encode(key: "version", value: version) }
        }
    }
}

// MARK: - Xcode.RemotePackage.Requirement + CommonEncodable

extension Xcode.RemotePackage.Requirement: CommonEncodable {
    /// A case is a one-key object named after it; its associated values are keyed
    /// by label, or `_0` when unlabeled.
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        switch self {
        case .upToNextMajorVersion(let value):
            try encoder.encodeEnumCase("upToNextMajorVersion", associatedValueCount: 1) { s throws(CodingError.Encoding) in
                try s.encode(key: "_0", value: value)
            }
        case .upToNextMinorVersion(let value):
            try encoder.encodeEnumCase("upToNextMinorVersion", associatedValueCount: 1) { s throws(CodingError.Encoding) in
                try s.encode(key: "_0", value: value)
            }
        case .range(let from, let to):
            try encoder.encodeEnumCase("range", associatedValueCount: 2) { s throws(CodingError.Encoding) in
                try s.encode(key: "from", value: from)
                try s.encode(key: "to", value: to)
            }
        case .exact(let value):
            try encoder.encodeEnumCase("exact", associatedValueCount: 1) { s throws(CodingError.Encoding) in
                try s.encode(key: "_0", value: value)
            }
        case .branch(let value):
            try encoder.encodeEnumCase("branch", associatedValueCount: 1) { s throws(CodingError.Encoding) in
                try s.encode(key: "_0", value: value)
            }
        case .revision(let value):
            try encoder.encodeEnumCase("revision", associatedValueCount: 1) { s throws(CodingError.Encoding) in
                try s.encode(key: "_0", value: value)
            }
        }
    }
}
