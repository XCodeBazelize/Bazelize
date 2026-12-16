import Foundation
import PathKit
import Testing
@testable import BazelizeKit

/// The root `.bazelrc` is the user's: the generator adds what it needs and
/// leaves the rest alone, however many times it runs.
struct RootRCTests {
    private let imports = Bazel.RootRC.importLines.joined(separator: "\n")
    private let userImport = Bazel.RootRC.userImport

    @Test
    func aMissingFileGetsEveryGeneratedImportThenTheUserOverrides() throws {
        try withTemporaryDirectory { root in
            let rootRC = Bazel.RootRC(root)

            try rootRC.ensureImport()

            #expect(
                try rootRC.path.read(.utf8) == """
                \(imports)
                \(userImport)

                """)
        }
    }

    @Test(arguments: ["build --config=mine" + "\n", "build --config=mine"])
    func projectLinesStayAndTheImportsFollowThem(existing: String) throws {
        try withTemporaryDirectory { root in
            let rootRC = Bazel.RootRC(root)
            try rootRC.path.write(existing)

            try rootRC.ensureImport()

            #expect(
                try rootRC.path.read(.utf8) == """
                build --config=mine
                \(imports)
                \(userImport)

                """)
        }
    }

    @Test
    func aRepeatedImportIsKeptOnceAndTheUserOverridesMoveToTheEnd() throws {
        try withTemporaryDirectory { root in
            let rootRC = Bazel.RootRC(root)
            let config = Bazel.RootRC.importLines[0]
            try rootRC.path.write("""
            \(config)
            build --x
            \(config)
            \(userImport)

            """)

            try rootRC.ensureImport()

            let rest = Bazel.RootRC.importLines.dropFirst().joined(separator: "\n")
            #expect(
                try rootRC.path.read(.utf8) == """
                \(config)
                build --x
                \(rest)
                \(userImport)

                """)
        }
    }

    @Test
    func anImportIndentedByTheUserStillCountsAsTheImport() throws {
        try withTemporaryDirectory { root in
            let rootRC = Bazel.RootRC(root)
            let config = Bazel.RootRC.importLines[0]
            try rootRC.path.write("  \(config)  " + "\n")

            try rootRC.ensureImport()

            let text = try rootRC.path.read(.utf8)
            #expect(text.components(separatedBy: "config.bazelrc").count == 2)
        }
    }

    @Test
    func runningAgainChangesNothing() throws {
        try withTemporaryDirectory { root in
            let rootRC = Bazel.RootRC(root)
            try rootRC.path.write(
                """
                # mine
                build --x

                """)

            try rootRC.ensureImport()
            let first = try rootRC.path.read(.utf8)
            try rootRC.ensureImport()

            #expect(try rootRC.path.read(.utf8) == first)
        }
    }

    @Test
    func theUserOverridesComeAfterEveryGeneratedImport() throws {
        try withTemporaryDirectory { root in
            let rootRC = Bazel.RootRC(root)
            try rootRC.path.write(
                """
                \(userImport)
                import %workspace%/unrelated.bazelrc

                """)

            try rootRC.ensureImport()

            let lines = try rootRC.path.read(.utf8).components(separatedBy: "\n").filter { !$0.isEmpty }
            #expect(lines.last == userImport)
            #expect(lines.filter { $0 == userImport }.count == 1)
            #expect(lines.contains("import %workspace%/unrelated.bazelrc"))
        }
    }
}
