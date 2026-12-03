import Testing
@testable import BazelizeKit

/// What `swift package dump-package` says, as the generator reads it: payload
/// keys (`_0`), wrapper keys, and fields that are absent, null, or unknown.
struct ManifestDecodingTests {
    private func setting(_ json: String) throws -> SwiftPM.Setting {
        try SwiftPMFixture.decode(SwiftPM.Setting.self, json)
    }

    @Test
    func aLibraryProductIsALibraryWhateverItsLinkage() throws {
        for linkage in ["automatic", "static"] {
            let product = try SwiftPMFixture.decode(
                SwiftPM.PackageProduct.self,
                #"{"name": "P", "targets": ["T"], "type": {"library": ["\#(linkage)"]}}"#)

            #expect(product.kind == .library)
            #expect(product.targets == ["T"])
        }
    }

    @Test
    func anExecutableOrAPluginProductIsKnownByItsWrapperKey() throws {
        let executable = try SwiftPMFixture.decode(
            SwiftPM.PackageProduct.self,
            #"{"name": "E", "targets": [], "type": {"executable": null}}"#)
        let plugin = try SwiftPMFixture.decode(
            SwiftPM.PackageProduct.self,
            #"{"name": "P", "targets": [], "type": {"plugin": null}}"#)

        #expect(executable.kind == .executable)
        #expect(plugin.kind == .plugin)
    }

    @Test(arguments: ["regular", "executable", "test", "system", "binary", "plugin", "macro", "snippet"])
    func aKnownTargetTypeRoundTrips(name: String) {
        #expect(SwiftPM.TargetType(rawValue: name).rawValue == name)
        if case .other = SwiftPM.TargetType(rawValue: name) { Issue.record("\(name) was not recognized") }
    }

    @Test
    func anUnknownTargetTypeIsKeptAsWritten() {
        let type = SwiftPM.TargetType(rawValue: "futureKind")

        #expect(type == .other("futureKind"))
        #expect(type.rawValue == "futureKind")
    }

    @Test
    func aSettingCarriesItsToolItsNameAndItsValue() throws {
        let define = try setting(#"{"tool": "swift", "kind": {"define": {"_0": "FOO"}}}"#)

        #expect(define.tool == "swift")
        #expect(define.name == .define)
        #expect(define.values == ["FOO"])
        #expect(define.condition == nil)
    }

    @Test
    func aListValueKeepsEveryElementInOrder() throws {
        let flags = try setting(#"{"tool": "swift", "kind": {"unsafeFlags": {"_0": ["-Xfrontend", "-warn-long"]}}}"#)

        #expect(flags.name == .unsafeFlags)
        #expect(flags.values == ["-Xfrontend", "-warn-long"])
    }

    @Test
    func severalPayloadKeysAreReadInKeyOrder() throws {
        let both = try setting(#"{"tool": "c", "kind": {"headerSearchPath": {"_1": "second", "_0": "first"}}}"#)

        #expect(both.values == ["first", "second"])
    }

    @Test(arguments: [
        #"{"tool": "swift", "kind": {"strictMemorySafety": {}}}"#,
        #"{"tool": "swift", "kind": {"strictMemorySafety": null}}"#,
    ])
    func aSettingWithNoPayloadHasNoValues(json: String) throws {
        let flag = try setting(json)

        #expect(flag.name == .strictMemorySafety)
        #expect(flag.values.isEmpty)
    }

    @Test
    func aSettingKindThisToolDoesNotKnowIsKept() throws {
        let future = try setting(#"{"tool": "swift", "kind": {"somethingNew": {"_0": "x"}}}"#)

        #expect(future.name?.rawValue == "somethingNew")
        #expect(future.values == ["x"])
    }

    @Test
    func aConditionNamesPlatformsTraitsAndConfiguration() throws {
        let conditioned = try setting("""
        {"tool": "swift", "kind": {"define": {"_0": "X"}},
         "condition": {"platformNames": ["ios", "macos"], "traits": ["Fast"], "config": "debug"}}
        """)

        #expect(conditioned.condition?.platformNames == ["ios", "macos"])
        #expect(conditioned.condition?.traits == ["Fast"])
        #expect(conditioned.condition?.config == "debug")
    }

    @Test(arguments: [
        "{}",
        #"{"platformNames": null, "traits": null, "config": null}"#,
        #"{"config": null}"#,
    ])
    func aMissingOrNullFieldOfAConditionMeansNothing(json: String) throws {
        let condition = try SwiftPMFixture.decode(SwiftPM.SettingCondition.self, json)

        #expect(condition.platformNames.isEmpty)
        #expect(condition.traits.isEmpty)
        #expect(condition.config == nil)
    }

    @Test
    func aCopiedResourceIsCopyAndNotEmbedded() throws {
        let resource = try SwiftPMFixture.decode(SwiftPM.Resource.self, #"{"rule": {"copy": {}}, "path": "tds"}"#)

        #expect(resource.path == "tds")
        #expect(resource.isCopy)
        #expect(!resource.isEmbedInCode)
    }

    @Test
    func anEmbeddedResourceIsCompiledIntoTheTargetRatherThanBundled() throws {
        let resource = try SwiftPMFixture.decode(SwiftPM.Resource.self, #"{"rule": {"embedInCode": {}}, "path": "blob.bin"}"#)

        #expect(resource.isEmbedInCode)
        #expect(!resource.isCopy)
    }

    @Test
    func aProcessedResourceIsNeitherCopiedNorEmbedded() throws {
        let resource = try SwiftPMFixture.decode(
            SwiftPM.Resource.self,
            #"{"rule": {"process": {"localization": null}}, "path": "Assets.xcassets"}"#)

        #expect(!resource.isCopy)
        #expect(!resource.isEmbedInCode)
    }
}
