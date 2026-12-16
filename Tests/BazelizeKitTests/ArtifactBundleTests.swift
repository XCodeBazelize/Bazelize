import Foundation
import PathKit
import Testing
@testable import BazelizeKit

/// Which program of an `.artifactbundle` this machine runs.
struct ArtifactBundleTests {
    /// What `info.json` calls the machine the tests run on, and one it is not.
    #if arch(arm64)
    private let host = "arm64-apple-macosx", other = "x86_64-apple-macosx"
    #else
    private let host = "x86_64-apple-macosx", other = "arm64-apple-macosx"
    #endif

    private func bundle(_ info: String?, in root: Path) throws -> Path {
        let bundle = root + "Tool.artifactbundle"
        try bundle.mkpath()
        if let info { try (bundle + "info.json").write(info) }
        return bundle
    }

    private func info(type: String = "executable", variants: [(String, [String]?)]) -> String {
        let entries = variants.map { path, triples in
            let list = triples.map { #", "supportedTriples": [\#($0.map { #""\#($0)""# }.joined(separator: ","))]"# } ?? ""
            return #"{"path": "\#(path)"\#(list)}"#
        }.joined(separator: ",")
        return #"""
        {"schemaVersion": "1.0", "artifacts": {"tool": {"type": "\#(type)", "version": "1", "variants": [\#(entries)]}}}
        """#
    }

    @Test
    func theVariantBuiltForThisMachinesArchitectureIsTheOneRun() throws {
        try withTemporaryDirectory { root in
            let path = try bundle(
                info(variants: [
                    ("linux/tool", ["x86_64-unknown-linux-gnu"]),
                    ("other/tool", [other]),
                    ("host/tool", [host]),
                ]),
                in: root)

            #expect(SwiftPM.Generator.executable(inArtifactBundle: path) == "host/tool")
        }
    }

    @Test
    func aVariantThatNamesNoTripleIsTakenAtItsWord() throws {
        try withTemporaryDirectory { root in
            let path = try bundle(info(variants: [("any/tool", nil)]), in: root)

            #expect(SwiftPM.Generator.executable(inArtifactBundle: path) == "any/tool")
        }
    }

    @Test
    func aTripleMayCarryAVersionAfterTheArchitecture() throws {
        try withTemporaryDirectory { root in
            let path = try bundle(info(variants: [("host/tool", ["\(host)14.0"])]), in: root)

            #expect(SwiftPM.Generator.executable(inArtifactBundle: path) == "host/tool")
        }
    }

    @Test
    func aBundleBuiltOnlyForOtherSystemsHasNothingToRun() throws {
        try withTemporaryDirectory { root in
            let path = try bundle(
                info(variants: [("linux/tool", ["x86_64-unknown-linux-gnu"]), ("other/tool", [other])]),
                in: root)

            #expect(SwiftPM.Generator.executable(inArtifactBundle: path) == nil)
        }
    }

    @Test
    func anArtifactThatIsNotAnExecutableIsNotRun() throws {
        try withTemporaryDirectory { root in
            let path = try bundle(info(type: "swiftSDK", variants: [("sdk/tool", nil)]), in: root)

            #expect(SwiftPM.Generator.executable(inArtifactBundle: path) == nil)
        }
    }

    @Test
    func theFirstArtifactByNameThatHasAVariantForThisMachineWins() throws {
        try withTemporaryDirectory { root in
            let json = """
            {"schemaVersion": "1.0", "artifacts": {
              "b": {"type": "executable", "version": "1", "variants": [{"path": "b/tool", "supportedTriples": ["\(host)"]}]},
              "a": {"type": "executable", "version": "1", "variants": [{"path": "a/tool", "supportedTriples": ["\(other)"]}]},
              "c": {"type": "executable", "version": "1", "variants": [{"path": "c/tool", "supportedTriples": ["\(host)"]}]}
            }}
            """
            let path = try bundle(json, in: root)

            #expect(SwiftPM.Generator.executable(inArtifactBundle: path) == "b/tool")
        }
    }

    @Test(arguments: [nil, "", "not json", #"{"artifacts": 1}"#, #"{"artifacts": {"tool": {"type": "executable"}}}"#])
    func aBundleWithoutAReadableInfoFileHasNothingToRun(info: String?) throws {
        try withTemporaryDirectory { root in
            let path = try bundle(info, in: root)

            #expect(SwiftPM.Generator.executable(inArtifactBundle: path) == nil)
        }
    }
}
