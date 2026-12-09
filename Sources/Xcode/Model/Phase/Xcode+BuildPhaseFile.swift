import NewCodable

// MARK: - Xcode.BuildPhaseFile

extension Xcode {
    public struct BuildPhaseFile {
        public let name: String?
        public let path: String?
        public let fileType: String?
        public let compilerFlags: String?
        public let attributes: [String]

        package init(name: String?, path: String?, fileType: String?, compilerFlags: String?, attributes: [String]) {
            self.name = name
            self.path = path
            self.fileType = fileType
            self.compilerFlags = compilerFlags
            self.attributes = attributes
        }
    }
}

// MARK: - Xcode.BuildPhaseFile + CommonEncodable

extension Xcode.BuildPhaseFile: CommonEncodable {
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: nil) { s throws(CodingError.Encoding) in
            try s.encode(key: "attributes", value: attributes)
            if let compilerFlags { try s.encode(key: "compilerFlags", value: compilerFlags) }
            if let fileType { try s.encode(key: "fileType", value: fileType) }
            if let name { try s.encode(key: "name", value: name) }
            if let path { try s.encode(key: "path", value: path) }
        }
    }
}
