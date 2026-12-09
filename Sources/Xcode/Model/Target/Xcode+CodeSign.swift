import NewCodable

// MARK: - Xcode.CodeSign

extension Xcode {
    public struct CodeSign {
        public let developmentTeam: String?
        public let codeSignStyle: String?
        public let codeSignIdentity: String?

        package init(developmentTeam: String?, codeSignStyle: String?, codeSignIdentity: String?) {
            self.developmentTeam = developmentTeam
            self.codeSignStyle = codeSignStyle
            self.codeSignIdentity = codeSignIdentity
        }
    }
}

// MARK: - Xcode.CodeSign + CommonEncodable

extension Xcode.CodeSign: CommonEncodable {
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: nil) { s throws(CodingError.Encoding) in
            if let codeSignIdentity { try s.encode(key: "codeSignIdentity", value: codeSignIdentity) }
            if let codeSignStyle { try s.encode(key: "codeSignStyle", value: codeSignStyle) }
            if let developmentTeam { try s.encode(key: "developmentTeam", value: developmentTeam) }
        }
    }
}
