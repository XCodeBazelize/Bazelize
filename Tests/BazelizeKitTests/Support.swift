import Foundation
import NewCodable
import PathKit
@testable import BazelizeKit

/// A directory that exists for the length of one test.
func withTemporaryDirectory<T>(_ body: (Path) throws -> T) throws -> T {
    let root = Path(NSTemporaryDirectory()) + UUID().uuidString
    try root.mkpath()
    defer { try? root.delete() }
    return try body(root)
}

// MARK: - SwiftPMFixture

/// The smallest package and generator a condition label can be asked of.
enum SwiftPMFixture {
    static func manifest() throws -> SwiftPM.Manifest {
        let json = """
        {"name": "Package", "platforms": [], "products": [], "targets": [], "dependencies": []}
        """
        return try NewJSONDecoder().decode(SwiftPM.Manifest.self, from: json.utf8Span)
    }

    static func package(_ directory: String = "Example") throws -> SwiftPM.Package {
        try .init(
            directory: directory,
            root: Path("/tmp/\(directory)"),
            manifest: manifest(),
            isLocal: false,
            isRoot: false)
    }

    static func generator() -> SwiftPM.Generator {
        .init(
            output: Path("/tmp/bazelize-tests-output"),
            workspace: .init(packages: [], artifacts: "/tmp/artifacts", directoryByIdentity: [:], traits: [:], notes: []),
            deployment: .init(project: [:]))
    }

    static func decode<T: CommonDecodable>(_ type: T.Type, _ json: String) throws -> T {
        try NewJSONDecoder().decode(type, from: json.utf8Span)
    }
}
