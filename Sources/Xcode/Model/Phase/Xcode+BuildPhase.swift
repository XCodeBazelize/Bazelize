import NewCodable
import Util

// MARK: - Xcode.BuildPhase

extension Xcode {
    public struct BuildPhase {
        public let type: String
        public let name: String?
        public let files: [BuildPhaseFile]
        public let inputPaths: [String]
        public let outputPaths: [String]
        public let inputFileListPaths: [String]
        public let outputFileListPaths: [String]
        public let shellScript: String?
        public let destination: CopyFilesDestination?

        package init(
            type: String,
            name: String?,
            files: [BuildPhaseFile],
            inputPaths: [String],
            outputPaths: [String],
            inputFileListPaths: [String],
            outputFileListPaths: [String],
            shellScript: String?,
            destination: CopyFilesDestination?)
        {
            self.type = type
            self.name = name
            self.files = files
            self.inputPaths = inputPaths
            self.outputPaths = outputPaths
            self.inputFileListPaths = inputFileListPaths
            self.outputFileListPaths = outputFileListPaths
            self.shellScript = shellScript
            self.destination = destination
        }
    }
}

// MARK: - Xcode.BuildPhase + CommonEncodable

extension Xcode.BuildPhase: CommonEncodable {
    /// Empty lists are omitted, and keys are written in sorted order.
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: nil) { s throws(CodingError.Encoding) in
            if let destination { try s.encode(key: "destination", value: destination) }
            if let files = files.nonEmpty { try s.encode(key: "files", value: files) }
            if let inputFileListPaths = inputFileListPaths.nonEmpty {
                try s.encode(key: "inputFileListPaths", value: inputFileListPaths)
            }
            if let inputPaths = inputPaths.nonEmpty { try s.encode(key: "inputPaths", value: inputPaths) }
            if let name { try s.encode(key: "name", value: name) }
            if let outputFileListPaths = outputFileListPaths.nonEmpty {
                try s.encode(key: "outputFileListPaths", value: outputFileListPaths)
            }
            if let outputPaths = outputPaths.nonEmpty { try s.encode(key: "outputPaths", value: outputPaths) }
            if let shellScript { try s.encode(key: "shellScript", value: shellScript) }
            try s.encode(key: "type", value: type)
        }
    }
}
