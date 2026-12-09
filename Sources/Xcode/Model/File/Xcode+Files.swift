import NewCodable
import Util

// MARK: - Xcode.Files

extension Xcode {
    public struct Files {
        public let sources: [File]
        public let headers: [File]
        public let resources: [File]
        public let frameworks: [File]
        public let copyFiles: [File]
        public let others: [File]
        /// Declared local inputs omitted from generated rules because they are
        /// absent. Kept separately so generation can still name each one.
        public var missing: [File] = []

        package init(
            sources: [File],
            headers: [File],
            resources: [File],
            frameworks: [File],
            copyFiles: [File],
            others: [File],
            missing: [File] = [])
        {
            self.sources = sources
            self.headers = headers
            self.resources = resources
            self.frameworks = frameworks
            self.copyFiles = copyFiles
            self.others = others
            self.missing = missing
        }
    }
}

// MARK: - Xcode.Files + CommonEncodable

extension Xcode.Files: CommonEncodable {
    /// Empty lists are omitted, and keys are written in sorted order.
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: nil) { s throws(CodingError.Encoding) in
            if let copyFiles = copyFiles.nonEmpty { try s.encode(key: "copyFiles", value: copyFiles) }
            if let frameworks = frameworks.nonEmpty { try s.encode(key: "frameworks", value: frameworks) }
            if let headers = headers.nonEmpty { try s.encode(key: "headers", value: headers) }
            if let others = others.nonEmpty { try s.encode(key: "others", value: others) }
            if let resources = resources.nonEmpty { try s.encode(key: "resources", value: resources) }
            if let sources = sources.nonEmpty { try s.encode(key: "sources", value: sources) }
        }
    }
}
