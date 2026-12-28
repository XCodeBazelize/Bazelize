import Foundation
import PathKit
import Testing
@testable import BazelizeKit

/// What a generated workspace hints for App Intents, from a project written
/// the way Xcode writes one.
struct AppIntentsGenerationTests {
    @Test
    func appDeclaringItsOwnIntentIsTheMainLibrary() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(targets: [
            .init("App", .application, source: Self.intent("OpenApp")),
        ])
        try await fixture.generate()

        let app = try fixture.build("App")
        #expect(app.contains(Self.main))
        #expect(app.contains(#""-framework","#) && app.contains(#""AppIntents","#))
    }

    @Test
    func intentInAStaticLibraryIsSharedAndTheAppIsMain() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(targets: [
            .init("App", .application, source: "import Feature\n", dependencies: ["Feature"]),
            .init("Feature", .staticLibrary, source: Self.intent("OpenFeature")),
        ])
        try await fixture.generate()

        #expect(try fixture.build("App").contains(Self.main))
        #expect(try fixture.build("Feature").contains(Self.shared))
    }

    @Test
    func conformanceToAProtocolDeclaredInAnotherTargetIsDetected() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(targets: [
            .init("App", .application, source: "import Feature\n", dependencies: ["Feature"]),
            .init("Base", .staticLibrary, source: """
            import AppIntents
            public typealias Intent = AppIntent
            public protocol OpenIntent: Intent {}
            """),
            /// Never spells `AppIntent`.
            .init("Feature", .staticLibrary, source: """
            import Base
            public struct OpenFeature: OpenIntent {
                public static let title: LocalizedStringResource = "Feature"
                public init() {}
                public func perform() async throws -> some IntentResult { .result() }
            }
            """, dependencies: ["Base"]),
        ])
        try await fixture.generate()

        #expect(try fixture.build("App").contains(Self.main))
        #expect(try fixture.build("Feature").contains(Self.shared))
        #expect(try !fixture.build("Base").contains("aspect_hints"))
    }

    @Test
    func embeddedFrameworkAndAppDeclaringIntentsAreBothMain() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(targets: [
            .init("App", .application, source: Self.intent("OpenApp"), dependencies: ["Kit"], embeds: ["Kit"]),
            .init("Kit", .framework, source: Self.intent("OpenKit")),
        ])
        try await fixture.generate()

        #expect(try fixture.build("App").contains(Self.main))
        #expect(try fixture.build("Kit").contains(Self.main))
    }

    @Test
    func appWhoseOnlyIntentsAreAnEmbeddedFrameworksIsLeftWithoutHints() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(targets: [
            .init("App", .application, source: "import Kit\n", dependencies: ["Kit"], embeds: ["Kit"]),
            .init("Kit", .framework, source: Self.intent("OpenKit")),
        ])
        let kit = try await fixture.generate()

        #expect(try !fixture.build("App").contains("aspect_hints"))
        #expect(try !fixture.build("Kit").contains("aspect_hints"))
        #expect(kit.projectTips.contains { $0.hasPrefix("App is generated without App Intents metadata") })
    }

    @Test
    func intentInALocalPackageIsShared() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(
            targets: [.init("App", .application, source: "import IntentKit\n", products: ["IntentKit"])],
            package: Self.intent("OpenPackage"))
        try await fixture.generate()

        #expect(try fixture.build("App").contains(Self.main))
        let package: String = try fixture.packageBuild.read(.utf8)
        #expect(package.contains(Self.shared))
        #expect(package.contains(#""AppIntents""#))
    }

    @Test
    func importWithoutADeclarationAddsNoHint() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(targets: [
            .init("App", .application, source: """
            import AppIntents
            // struct Open: AppIntent {}
            let title = "struct Open: AppIntent {}"
            """),
        ])
        try await fixture.generate()

        let app = try fixture.build("App")
        #expect(!app.contains("aspect_hints"))
        #expect(!app.contains(#""AppIntents""#))
    }

    @Test
    func skippedMetadataExtractionAddsNoHint() async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.prepare(targets: [
            .init(
                "App",
                .application,
                source: Self.intent("OpenApp"),
                dependencies: ["Feature"],
                settings: ["LM_SKIP_METADATA_EXTRACTION": "YES"]),
            .init("Feature", .staticLibrary, source: Self.intent("OpenFeature")),
        ])
        let kit = try await fixture.generate()

        #expect(try !fixture.build("App").contains("aspect_hints"))
        #expect(try !fixture.build("Feature").contains("aspect_hints"))
        #expect(kit.projectTips.contains { $0.contains("it sets LM_SKIP_METADATA_EXTRACTION: //Targets/Feature") })
    }

    // MARK: Private

    private static let main = #""@build_bazel_rules_apple//apple/hints:app_intents_hint""#
    private static let shared = #""@build_bazel_rules_apple//apple/hints:shared_library_app_intents_hint""#

    private static func intent(_ name: String) -> String {
        """
        import AppIntents

        public struct \(name): AppIntent {
            public static let title: LocalizedStringResource = "\(name)"
            public init() {}
            public func perform() async throws -> some IntentResult { .result() }
        }
        """
    }

    private struct Target {
        enum Product {
            case application
            case framework
            case staticLibrary

            var type: String {
                switch self {
                case .application: "application"
                case .framework: "framework"
                case .staticLibrary: "library.static"
                }
            }

            var file: (suffix: String, type: String) {
                switch self {
                case .application: (".app", "wrapper.application")
                case .framework: (".framework", "wrapper.framework")
                case .staticLibrary: (".a", "archive.ar")
                }
            }
        }

        let name: String
        let product: Product
        let source: String
        let dependencies: [String]
        let embeds: [String]
        let products: [String]
        let settings: [String: String]

        init(
            _ name: String,
            _ product: Product,
            source: String,
            dependencies: [String] = [],
            embeds: [String] = [],
            products: [String] = [],
            settings: [String: String] = [:])
        {
            self.name = name
            self.product = product
            self.source = source
            self.dependencies = dependencies
            self.embeds = embeds
            self.products = products
            self.settings = settings
        }

        var productPath: String {
            product == .staticLibrary ? "lib\(name).a" : "\(name)\(product.file.suffix)"
        }
    }

    private struct Fixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        var project: Path { root + "Probe.xcodeproj" }
        var projectFile: Path { project + "project.xcproj" }
        var output: Path { root + "App" }
        var package: Path { root + "IntentKit" }
        var manifest: Path { package + "Package.swift" }
        var packageSource: Path { package + "Sources/IntentKit/IntentKit.swift" }
        var packageBuild: Path { output + "Packages/IntentKit/BUILD" }

        func build(_ target: String) throws -> String {
            try (output + "Targets/\(target)/BUILD").read(.utf8)
        }

        @discardableResult
        func generate() async throws -> Kit {
            let kit = try await Kit(project, "Debug", outputPath: output)
            kit.runsBuildToolPlugins = false
            try await kit.run()
            return kit
        }

        func prepare(targets: [Target], package source: String? = nil) throws {
            try project.mkpath()
            for target in targets {
                try (root + "\(target.name).swift").write(target.source)
            }

            let embedPhase = "Embed Frameworks"
            let json: [String: Any] = [
                "default-configuration": "Debug", "configurations": ["Debug"],
                "localizations": ["development": "en", "supported": ["en"]],
                "packages": source == nil ? [] : [["kind": "local", "path": "IntentKit"]],
                "files": targets.map { target -> [String: Any] in
                    ["path": "\(target.name).swift", "target-membership": ["\(target.name)/compile-sources"]]
                } + [
                    ["kind": "group", "name": "Products", "children": targets.enumerated().map { index, target in
                        let embedders = targets.filter { $0.embeds.contains(target.name) }.map(\.name)
                        let linkers = targets.filter { $0.dependencies.contains(target.name) }.map(\.name)
                        return [
                            "path": "<PRODUCTS>/\(target.productPath)",
                            "type": target.product.file.type,
                            "id": String(format: "%024X", index + 200),
                            "target-membership": linkers.map { "\($0)/frameworks" }
                                + embedders.map { "\($0)/copy/\(embedPhase)" },
                        ] as [String: Any]
                    }],
                ],
                "targets": targets.enumerated().map { index, target -> [String: Any] in
                    var phases: [Any] = ["compile-sources", "frameworks"]
                    if !target.embeds.isEmpty {
                        phases.append([
                            "kind": "copy",
                            "name": embedPhase,
                            "bundle-base-path": "frameworks-directory",
                        ])
                    }
                    var entry: [String: Any] = [
                        "name": target.name,
                        "id": String(format: "%024X", index + 100),
                        "product": "Products/\(target.productPath)",
                        "product-type": target.product.type,
                        "build-phases": phases,
                        "dependencies": target.dependencies,
                        "build-settings": target.settings,
                    ]
                    if !target.products.isEmpty {
                        entry["package-product-members"] = target.products.map { product in
                            ["product-name": product, "build-phase": ["build-phase": "frameworks"]]
                        }
                    }
                    return entry
                },
                "build-settings": [
                    "SDKROOT": "macosx", "MACOSX_DEPLOYMENT_TARGET": "15.0",
                    "PRODUCT_BUNDLE_IDENTIFIER": "com.bazelize.$(TARGET_NAME)",
                    "SWIFT_VERSION": "6.0", "CODE_SIGNING_ALLOWED": "NO",
                ],
            ]
            try projectFile.write(JSONSerialization.data(withJSONObject: json, options: [.sortedKeys]))

            guard let source else { return }
            try packageSource.parent().mkpath()
            try packageSource.write(source)
            try manifest.write("""
            // swift-tools-version: 6.0
            import PackageDescription
            let package = Package(
                name: "IntentKit",
                platforms: [.macOS(.v15)],
                products: [.library(name: "IntentKit", targets: ["IntentKit"])],
                targets: [.target(name: "IntentKit")])
            """)
        }
    }
}
