import NewCodable

// MARK: - Xcode.File

extension Xcode {
    public struct File {
        public let name: String?
        public let path: String?
        public let fullPath: String?
        public let label: String?
        public let fileType: String?
        public let sourceTree: SourceTree
        public let buildPhase: String?
        public let compilerFlags: String?
        public let attributes: [String]

        package init(
            name: String?,
            path: String?,
            fullPath: String?,
            label: String?,
            fileType: String?,
            sourceTree: SourceTree,
            buildPhase: String?,
            compilerFlags: String?,
            attributes: [String])
        {
            self.name = name
            self.path = path
            self.fullPath = fullPath
            self.label = label
            self.fileType = fileType
            self.sourceTree = sourceTree
            self.buildPhase = buildPhase
            self.compilerFlags = compilerFlags
            self.attributes = attributes
        }
    }
}

// MARK: - Xcode.File + CommonEncodable

extension Xcode.File: CommonEncodable {
    /// Keys are written in sorted order: `NewJSONEncoder` has no sorted-keys
    /// option, and `bazelize dump` output is stable only if they are sorted.
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: nil) { s throws(CodingError.Encoding) in
            try s.encode(key: "attributes", value: attributes)
            if let buildPhase { try s.encode(key: "buildPhase", value: buildPhase) }
            if let compilerFlags { try s.encode(key: "compilerFlags", value: compilerFlags) }
            if let fileType { try s.encode(key: "fileType", value: fileType) }
            if let fullPath { try s.encode(key: "fullPath", value: fullPath) }
            if let label { try s.encode(key: "label", value: label) }
            if let name { try s.encode(key: "name", value: name) }
            if let path { try s.encode(key: "path", value: path) }
            try s.encode(key: "sourceTree", value: sourceTree)
        }
    }
}
