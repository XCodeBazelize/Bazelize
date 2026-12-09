import NewCodable
import Testing
@testable import Xcode

struct EncodingTests {
    private func json(_ value: some CommonEncodable) throws -> String {
        try NewJSONEncoder().encode(value) { bytes throws(CodingError.Encoding) in
            bytes.withUnsafeBytes { String(decoding: $0, as: UTF8.self) }
        }
    }

    @Test
    func filesEncodingOmitsEmptyCopyFiles() throws {
        let value = Xcode.Files(
            sources: [],
            headers: [],
            resources: [],
            frameworks: [],
            copyFiles: [],
            others: [])

        #expect(try json(value) == "{}")
    }

    @Test(arguments: [0, 1, 6, 7, 10, 12, 13, 16, 999] as [UInt])
    func copyDestinationsKeepNumericJSON(spec: UInt) throws {
        let destination = Xcode.CopyFilesDestination(
            path: "Assets",
            subfolder: nil,
            subfolderSpec: .init(rawValue: spec))

        #expect(try json(destination) == "{\"path\":\"Assets\",\"subfolderSpec\":\(spec)}")
    }

    @Test
    func buildSettingsEncodeKeysSorted() throws {
        let settings = Xcode.BuildSettings(name: "Debug", setting: ["B": "2", "A": "1", "a": "3"])

        #expect(try json(settings) == "{\"name\":\"Debug\",\"setting\":{\"A\":\"1\",\"B\":\"2\",\"a\":\"3\"}}")
    }

    @Test
    func requirementsEncodeLikeSynthesizedEnums() throws {
        #expect(try json(Xcode.RemotePackage.Requirement.exact("1.0.0")) == "{\"exact\":{\"_0\":\"1.0.0\"}}")
        #expect(
            try json(Xcode.RemotePackage.Requirement.range(from: "1.0.0", to: "2.0.0"))
                == "{\"range\":{\"from\":\"1.0.0\",\"to\":\"2.0.0\"}}")
    }
}
