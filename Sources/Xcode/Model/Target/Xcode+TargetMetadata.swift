import NewCodable

// MARK: - Xcode.TargetMetadata

extension Xcode {
    public struct TargetMetadata {
        public let bundleID: String?
        public let moduleName: String?
        public let infoPlist: String?
        public let entitlements: String?
        public let deploymentTargets: [String: String]
        public let codeSign: CodeSign

        package init(
            bundleID: String?,
            moduleName: String?,
            infoPlist: String?,
            entitlements: String?,
            deploymentTargets: [String: String],
            codeSign: CodeSign)
        {
            self.bundleID = bundleID
            self.moduleName = moduleName
            self.infoPlist = infoPlist
            self.entitlements = entitlements
            self.deploymentTargets = deploymentTargets
            self.codeSign = codeSign
        }
    }
}

// MARK: - Xcode.TargetMetadata + CommonEncodable

extension Xcode.TargetMetadata: CommonEncodable {
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: nil) { s throws(CodingError.Encoding) in
            if let bundleID { try s.encode(key: "bundleID", value: bundleID) }
            try s.encode(key: "codeSign", value: codeSign)
            try s.encode(key: "deploymentTargets") { e throws(CodingError.Encoding) in
                try e.encodeSortedDictionary(deploymentTargets)
            }
            if let entitlements { try s.encode(key: "entitlements", value: entitlements) }
            if let infoPlist { try s.encode(key: "infoPlist", value: infoPlist) }
            if let moduleName { try s.encode(key: "moduleName", value: moduleName) }
        }
    }
}
