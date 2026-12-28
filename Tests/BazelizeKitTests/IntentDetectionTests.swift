import Foundation
import PathKit
import Testing
@testable import BazelizeKit

struct IntentDetectionTests {
    // MARK: Roots

    @Test
    func interfaceRootsFollowInheritanceAndMacroConformances() {
        let roots = IntentDetection.Roots(interface: """
        public protocol AppIntent : AppIntents::PersistentlyIdentifiable, Swift::Sendable {}
        public protocol SystemIntent : AppIntents::AppIntent {}
        public protocol AudioPlaybackIntent : AppIntents::SystemIntent {}
        public protocol AppEntity : AppIntents::AppValue {}
        public protocol IndexedEntity : AppIntents::AppEntity {}
        public protocol AppValue : Swift::Sendable {}
        public protocol AppShortcutsProvider : Swift::Sendable {}
        @attached(extension, conformances: AppIntents::AppIntent, AppIntents::OpenIntent, names: named(x)) public macro AppIntent<T>(schema: T) = #externalMacro(module: "M", type: "A")
        @attached(peer, names: prefixed(`$`)) public macro ComputedProperty() = #externalMacro(module: "M", type: "P")
        """)

        #expect(roots.protocols == [
            "AppIntent", "SystemIntent", "AudioPlaybackIntent", "AppEntity", "IndexedEntity", "AppEnum",
            "AppShortcutsProvider",
        ])
        #expect(roots.macros == ["AppIntent"])
    }

    @Test
    func installedSDKDeclaresTheIntentProtocolsAndMacros() async throws {
        let roots = try await IntentDetection.Roots.load(sdks: ["iphoneos"])

        #expect(roots.protocols.isSuperset(of: [
            "AppIntent", "AppEntity", "AppEnum", "AppShortcutsProvider", "SystemIntent", "IndexedEntity",
        ]))
        #expect(!roots.protocols.contains("AppValue"))
        #expect(roots.macros.isSuperset(of: ["AppIntent", "AppEntity", "AppEnum"]))
        #expect(!roots.macros.contains("ComputedProperty"))
    }

    // MARK: Libraries

    @Test
    func baseProtocolInOneLibraryMakesAConformanceInAnotherAnIntent() throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        let sources = try fixture.write([
            "Base": "import AppIntents\npublic protocol OpenIntent: AppIntent {}\n",
            /// Never spells `AppIntent`: found once `OpenIntent` is a known name.
            "Feature": "import Base\nstruct OpenDocument: OpenIntent {}\n",
            "Plain": "struct Document: Codable {}\n",
        ])

        let declaring = try IntentDetection.libraries(declaringIntentsIn: sources, roots: Self.roots)

        #expect(declaring == ["Feature"])
    }

    @Test
    func typealiasChainsAndCompositionsReachTheRoots() throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        let sources = try fixture.write([
            "Alias": "import AppIntents\ntypealias MyIntent = AppIntent\ntypealias Mine = MyIntent\n",
            "Chained": "struct Run: Mine {}\n",
            "Composed": "import AppIntents\ntypealias Both = AppIntents.AppEntity & Sendable\nstruct Item: Both {}\n",
        ])

        let declaring = try IntentDetection.libraries(declaringIntentsIn: sources, roots: Self.roots)

        #expect(declaring == ["Chained", "Composed"])
    }

    @Test
    func extensionsAndMacrosDeclareIntents() throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        let sources = try fixture.write([
            "Extended": "import AppIntents\nstruct Color {}\nextension Color: AppEnum {}\n",
            "Macro": "import AppIntents\n@AppIntent(schema: .photos.openAsset)\nstruct OpenAsset {}\n",
        ])

        let declaring = try IntentDetection.libraries(declaringIntentsIn: sources, roots: Self.roots)

        #expect(declaring == ["Extended", "Macro"])
    }

    @Test
    func importsCommentsAndStringsDeclareNothing() throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        let sources = try fixture.write([
            "Imported": "import AppIntents\nlet title: LocalizedStringResource = \"Open\"\n",
            "Commented": "// struct Open: AppIntent {}\n/* struct Close: AppIntent {} */\nstruct Open {}\n",
            "Quoted": "let note = \"struct Open: AppIntent {}\"\nstruct Note: Codable {}\n",
        ])

        let declaring = try IntentDetection.libraries(declaringIntentsIn: sources, roots: Self.roots)

        #expect(declaring.isEmpty)
    }

    // MARK: Hints

    @Test
    func ownIntentsAndDependencyIntentsGetMainAndSharedHints() {
        let hints = IntentDetection.hints(IntentDetection.Graph(
            dependencies: ["App": ["Feature", "Plain"], "Plain": []],
            declaring: ["Feature"],
            bundles: [Self.bundle("App")]))

        #expect(hints.main == ["App"])
        #expect(hints.shared == ["Feature"])
        #expect(hints.notes.isEmpty)
    }

    @Test
    func bundleWithoutIntentsInItsGraphGetsNoHint() {
        let hints = IntentDetection.hints(IntentDetection.Graph(
            dependencies: ["App": ["Plain"], "Widget": ["Feature"]],
            declaring: ["Feature"],
            bundles: [Self.bundle("App"), Self.bundle("Widget")]))

        #expect(hints.main == ["Widget"])
        #expect(hints.shared == ["Feature"])
    }

    @Test
    func appWhoseOnlyIntentsBelongToAnEmbeddedFrameworkDropsThemAll() {
        let hints = IntentDetection.hints(IntentDetection.Graph(
            dependencies: ["App": ["Kit"]],
            declaring: ["Kit"],
            bundles: [Self.bundle("App", embedding: ["Kit"]), Self.bundle("Kit")]))

        #expect(hints == IntentDetection.Hints(notes: hints.notes))
        #expect(hints.notes.count == 1)
        #expect(hints.notes.first?.contains("App is generated without App Intents metadata") == true)
    }

    @Test
    func appAndEmbeddedFrameworkWithIntentsOfTheirOwnBothGetMain() {
        let hints = IntentDetection.hints(IntentDetection.Graph(
            dependencies: ["App": ["Kit"]],
            declaring: ["App", "Kit"],
            bundles: [Self.bundle("App", embedding: ["Kit"]), Self.bundle("Kit")]))

        #expect(hints.main == ["App", "Kit"])
        #expect(hints.shared.isEmpty)
    }

    @Test
    func frameworkLinkedWithoutBeingEmbeddedWouldBeASecondMain() {
        let hints = IntentDetection.hints(IntentDetection.Graph(
            dependencies: ["App": ["Kit"]],
            declaring: ["App", "Kit"],
            bundles: [Self.bundle("App"), Self.bundle("Kit")]))

        #expect(hints.main.isEmpty)
        #expect(hints.shared.isEmpty)
        #expect(hints.notes.count == 1)
    }

    @Test
    func skippedExtractionLeavesItsGraphUnhinted() {
        let hints = IntentDetection.hints(IntentDetection.Graph(
            dependencies: ["App": ["Feature"], "Other": ["Shared"]],
            declaring: ["Feature", "Shared"],
            bundles: [
                Self.bundle("App", blocked: "it sets LM_SKIP_METADATA_EXTRACTION"),
                Self.bundle("Other"),
            ]))

        #expect(hints.main == ["Other"])
        #expect(hints.shared == ["Shared"])
        #expect(hints.notes == [
            "App is generated without App Intents metadata, because it sets LM_SKIP_METADATA_EXTRACTION: "
                + "Feature carry no App Intents hint.",
        ])
    }

    // MARK: Private

    private static let roots = IntentDetection.Roots(
        protocols: ["AppIntent", "AppEntity", "AppEnum", "AppShortcutsProvider"],
        macros: ["AppIntent", "AppEntity", "AppEnum"])

    private static func bundle(_ name: String, embedding: Set<String> = [], blocked: String? = nil)
        -> IntentDetection.Bundle
    {
        IntentDetection.Bundle(name: name, library: name, embedded: embedding, blocked: blocked)
    }

    private struct Fixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString

        /// One file per library, named after it.
        func write(_ libraries: [String: String]) throws -> [String: [Path]] {
            try root.mkpath()
            var sources: [String: [Path]] = [:]
            for (library, source) in libraries {
                let file = root + "\(library).swift"
                try file.write(source)
                sources[library] = [file]
            }
            return sources
        }
    }
}
