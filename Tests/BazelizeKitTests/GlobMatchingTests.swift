import Testing
@testable import BazelizeKit

/// Bazel's glob semantics on path segments, which the generator reimplements to
/// decide which patterns it may emit: Bazel fails a glob that matches nothing.
struct GlobMatchingTests {
    @Test(arguments: [
        ("Package.swift", "Package.swift"),
        ("*.swift", "a.swift"),
        ("Sources/*.swift", "Sources/a.swift"),
        ("a*c", "abc"),
        ("a*c", "ac"),
        ("a*b*c", "aXbYc"),
        ("*", "anything"),
        ("a/**/b", "a/b"),
        ("a/**/b", "a/x/b"),
        ("a/**/b", "a/x/y/b"),
        ("a/**", "a"),
        ("a/**", "a/b/c"),
        ("**/x.swift", "x.swift"),
        ("**/x.swift", "a/b/x.swift"),
        ("**", ""),
        ("**", "a/b"),
        ("", ""),
    ])
    func aPatternMatchesWhatBazelsGlobMatches(pattern: String, file: String) {
        #expect(SwiftPM.Generator.matches(pattern, file))
    }

    @Test(arguments: [
        ("*.swift", "a/b.swift"),
        ("*.swift", "a.m"),
        ("a/b", "a/b/c"),
        ("a/b/c", "a/b"),
        ("a/**/b", "a/x/c"),
        ("a/**/b", "b"),
        ("**/x.swift", "a/y.swift"),
        ("a*b*c", "ac"),
        ("a*a", "a"),
        ("ab*bc", "abc"),
        ("Sources/**/*.swift", "Tests/a.swift"),
        ("", "a"),
    ])
    func aPatternDoesNotMatchWhatBazelsGlobLeavesOut(pattern: String, file: String) {
        #expect(!SwiftPM.Generator.matches(pattern, file))
    }

    @Test
    func aStarStaysInsideOneSegment() {
        #expect(SwiftPM.Generator.matches("Sources/*/main.swift", "Sources/App/main.swift"))
        #expect(!SwiftPM.Generator.matches("Sources/*/main.swift", "Sources/App/Sub/main.swift"))
    }

    @Test
    func onlyThePatternsSomeFileMatchesAreKept() throws {
        let generator = SwiftPMFixture.generator()

        let kept = generator.matching(["*.swift", "*.m", "Resources/**"], ["a.swift", "Resources/x/y.png"])

        #expect(kept == ["*.swift", "Resources/**"])
        #expect(generator.matching(["*.m"], []).isEmpty)
    }
}
