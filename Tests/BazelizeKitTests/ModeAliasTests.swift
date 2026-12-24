import Foundation
import PathKit
import Testing
@testable import BazelizeKit

struct ModeAliasTests {
    @Test(arguments: [false, true])
    func onlyConfiguredProjectsExposeTheShortModeFlag(configured: Bool) {
        let fixture = Fixture()
        let module = Bazel.Module(fixture.root, hasConfigurations: configured)
        #expect(module.code.contains("flag_alias(") == configured)
        if configured {
            #expect(module.code.contains(#"name = "mode""#))
            #expect(module.code.contains(#"starlark_flag = "//:mode""#))
        }
    }

    @Test(arguments: [false, true])
    func listingDistinguishesProjectModesFromPackageTraitConfigurations(projectModes: Bool) throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.root.mkpath()
        try fixture.rootRC.write("import %workspace%/config.bazelrc")
        try fixture.generatedRC.write(projectModes
            ? """
            build:Debug --//:mode=Debug
            build:Release --//:mode=Release
            build --repository_cache=/tmp/cache
            """
            : """
            build:Package.Trait --//Packages/Package:Trait=true
            build --repository_cache=/tmp/cache
            """)
        let listing = try Listing.config(output: fixture.root)
        #expect(listing.contains("--config=<name>"))
        #expect(listing.contains("--mode=<name>") == projectModes)
        #expect(listing.contains("--repository_cache=/tmp/cache"))
        if projectModes {
            #expect(listing.contains("--//:mode=<name>"))
            #expect(listing.contains("Debug"))
            #expect(listing.contains("Release"))
        } else {
            #expect(listing.contains("Package.Trait"))
        }
    }

    private struct Fixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        var rootRC: Path { root + ".bazelrc" }
        var generatedRC: Path { root + "config.bazelrc" }
    }
}
