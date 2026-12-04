//
//  SwiftPM+Manifest.swift
//
//
//  The subset of `swift package dump-package` the generator needs.
//

import Foundation

// MARK: - SwiftPM

/// Generating Bazel rules for the Swift packages a project depends on.
public enum SwiftPM { }

extension SwiftPM {
    /// A package manifest, as `swift package dump-package` prints it.
    ///
    /// SwiftPM evaluates the manifest code and applies API defaults; build
    /// conditions remain explicit metadata for the generated rules. Reading
    /// the dump beats re-implementing `Package.swift`.
    package struct Manifest: Decodable {
        package let name: String
        package let platforms: [Platform]
        package let products: [PackageProduct]
        package var targets: [PackageTarget]
        package let dependencies: [Dependency]
        /// The package's own build-time options.
        package let traits: [Trait]
        package let cLanguageStandard: String?
        package let cxxLanguageStandard: String?
        /// `swiftLanguageModes`, which the dump still calls by its old name:
        /// the language modes the package's targets compile in unless one of
        /// them says otherwise.
        package let swiftLanguageModes: [String]
        /// The localization a package's resources fall back to, which is the
        /// one a resource declared without a language is filed under.
        package let defaultLocalization: String?
        /// `{"_version": "6.0.0"}`: which `PackageDescription` the manifest was
        /// written against, which a plugin has to be compiled against too.
        package let toolsVersion: String

        package init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: AnyKey.self)
            name = try container.decode(String.self, forKey: AnyKey("name"))
            platforms = container.list(Platform.self, "platforms")
            products = container.list(PackageProduct.self, "products")
            targets = container.list(PackageTarget.self, "targets")
            dependencies = container.list(Dependency.self, "dependencies")
            traits = container.list(Trait.self, "traits")
            cLanguageStandard = container.value(String.self, "cLanguageStandard")
            cxxLanguageStandard = container.value(String.self, "cxxLanguageStandard")
            swiftLanguageModes = container.list(String.self, "swiftLanguageVersions")
            defaultLocalization = container.value(String.self, "defaultLocalization")
            toolsVersion = container.value([String: String].self, "toolsVersion")?["_version"] ?? "5.9.0"
        }
    }

    package struct Platform: Decodable {
        package let platformName: String
        package let version: String?
    }

    package enum ProductKind {
        case library
        case executable
        case plugin
    }

    package struct PackageProduct: Decodable {
        package let name: String
        package let targets: [String]
        /// `{"library": ["automatic"]}`, `{"executable": null}`, `{"plugin": null}`.
        package let type: [String: AnyDecodable?]
        /// How a library product asked to be linked: `automatic`, `static`
        /// or `dynamic`. Empty for a product that is not a library.
        package let linkage: [String]

        package init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: AnyKey.self)
            name = try container.decode(String.self, forKey: AnyKey("name"))
            targets = try container.decode([String].self, forKey: AnyKey("targets"))
            type = try container.decode([String: AnyDecodable?].self, forKey: AnyKey("type"))
            let library = try? container.decode([String: [String]?].self, forKey: AnyKey("type"))
            linkage = library?["library"].flatMap { $0 } ?? []
        }

        package var kind: ProductKind {
            if type.keys.contains("executable") { return .executable }
            if type.keys.contains("plugin") { return .plugin }
            return .library
        }

        /// A library SwiftPM links as a dylib for whoever depends on the product,
        /// rather than compiling its targets into that consumer.
        package var isDynamicLibrary: Bool {
            kind == .library && linkage.contains("dynamic")
        }
    }

    /// `regular`, `executable`, `test`, `system`, `binary`, `plugin`, `macro`,
    /// `snippet`: the `type` of a target in the dump.
    package enum TargetType: RawRepresentable, Hashable {
        case regular
        case executable
        case test
        case system
        case binary
        case plugin
        case macro
        case snippet
        case other(String)

        package init(rawValue: String) {
            switch rawValue {
            case "regular": self = .regular
            case "executable": self = .executable
            case "test": self = .test
            case "system": self = .system
            case "binary": self = .binary
            case "plugin": self = .plugin
            case "macro": self = .macro
            case "snippet": self = .snippet
            default: self = .other(rawValue)
            }
        }

        package var rawValue: String {
            switch self {
            case .regular: "regular"
            case .executable: "executable"
            case .test: "test"
            case .system: "system"
            case .binary: "binary"
            case .plugin: "plugin"
            case .macro: "macro"
            case .snippet: "snippet"
            case .other(let value): value
            }
        }
    }

    package struct PackageTarget: Decodable {
        package let name: String
        /// What the manifest says the target is. A kind this tool does not know
        /// is kept as it was written.
        package let type: TargetType
        package let path: String?
        package let sources: [String]?
        package let exclude: [String]
        package let publicHeadersPath: String?
        package var settings: [Setting]
        package let resources: [Resource]
        package var dependencies: [TargetDependency]
        /// The plugins the target asks to be run while it is built.
        package let pluginUsages: [PluginUsage]
        /// A binary target's remote archive.
        package let url: String?
        package let checksum: String?
        /// A system library target's `pkg-config` name, which is how the
        /// machine is asked where that library is.
        package let pkgConfig: String?
        /// What installs the library this target wraps, by package manager.
        package let providers: [Provider]
        /// What kind of plugin this is, for a `plugin` target.
        package let pluginCapability: PluginCapability?

        package init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: AnyKey.self)
            name = try container.decode(String.self, forKey: AnyKey("name"))
            type = container.value(String.self, "type").map(TargetType.init(rawValue:)) ?? .regular
            path = container.value(String.self, "path")
            sources = container.value([String].self, "sources")
            exclude = container.list(String.self, "exclude")
            publicHeadersPath = container.value(String.self, "publicHeadersPath")
            settings = container.list(Setting.self, "settings")
            resources = container.list(Resource.self, "resources")
            dependencies = container.list(TargetDependency.self, "dependencies")
            pluginUsages = container.list(PluginUsage.self, "pluginUsages")
            url = container.value(String.self, "url")
            checksum = container.value(String.self, "checksum")
            pkgConfig = container.value(String.self, "pkgConfig")
            providers = container.list(Provider.self, "providers")
            pluginCapability = container.value(PluginCapability.self, "pluginCapability")
        }
    }

    /// `{"buildTool": null}`, or a command's verb and what it asks to be
    /// allowed to do:
    /// `{"command": [{"custom": {"verb": "hello", "description": "…"}},
    ///               [{"writeToPackageDirectory": {"reason": "…"}}]]}`
    package struct PluginCapability: Decodable {
        /// The word a command plugin is run by — `swift package hello`. A build
        /// tool plugin has none: it is run by the build.
        package let verb: String?
        package let description: String?
        /// What the plugin asks for before SwiftPM widens its sandbox, and the
        /// reason it gives. Nothing here grants anything.
        package let permissions: [Permission]

        package var isCommand: Bool { verb != nil }

        package init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: AnyKey.self)
            guard var command = try? container.nestedUnkeyedContainer(forKey: AnyKey("command")) else {
                verb = nil
                description = nil
                permissions = []
                return
            }

            let intent = try command.decode(Intent.self)
            verb = intent.verb
            description = intent.description
            permissions = (try? command.decode([Permission].self)) ?? []
        }

        /// `{"custom": {"verb": "hello", "description": "…"}}`, or one of the
        /// intents SwiftPM names itself, each of which has a verb of its own.
        package struct Intent: Decodable {
            package let verb: String?
            package let description: String?

            package init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: AnyKey.self)
                guard let key = container.allKeys.first else {
                    verb = nil
                    description = nil
                    return
                }

                if key.stringValue == "custom" {
                    let custom = try container.decode(Custom.self, forKey: key)
                    verb = custom.verb
                    description = custom.description
                    return
                }

                let known = [
                    "documentationGeneration": "generate-documentation",
                    "sourceCodeFormatting": "format-source-code",
                ]
                verb = known[key.stringValue] ?? key.stringValue
                description = nil
            }

            private struct Custom: Decodable {
                package let verb: String?
                package let description: String?
            }
        }

        /// `{"writeToPackageDirectory": {"reason": "…"}}`
        package struct Permission: Decodable {
            package let name: String
            package let reason: String?

            package init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: AnyKey.self)
                guard let key = container.allKeys.first else {
                    name = ""
                    reason = nil
                    return
                }

                name = key.stringValue
                reason = (try? container.decode(Body.self, forKey: key))?.reason
            }

            private struct Body: Decodable {
                package let reason: String?
            }
        }
    }

    /// `{"brew": [["zlib"]]}`: a package manager, and what it installs.
    package struct Provider: Decodable {
        package let manager: String
        package let packages: [String]

        package init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: AnyKey.self)

            for key in container.allKeys {
                guard let names = container.list([String].self, key.stringValue).first else { continue }
                manager = key.stringValue
                packages = names
                return
            }

            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unknown provider"))
        }
    }

    /// `{"plugin": ["SwiftLint", "SwiftLintPlugin"]}`: the plugin's name first,
    /// then the package it comes from, which is absent for one in the same
    /// package.
    package struct PluginUsage: Decodable {
        package let name: String
        package let package: String?

        package init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: AnyKey.self)
            let values = container.value([String?].self, "plugin")
                ?? container.value([String?].self, "byName")
                ?? []

            name = values.first.flatMap { $0 } ?? ""
            package = values.count > 1 ? values[1] : nil
        }
    }

    /// The name of a setting in the dump: the key of its `kind`. One this tool
    /// does not know is kept as it was written.
    package enum SettingName: RawRepresentable, Hashable {
        case define
        case headerSearchPath
        case bridgingHeader
        case swiftLanguageMode
        case swiftLanguageVersion
        case defaultIsolation
        case enableUpcomingFeature
        case enableExperimentalFeature
        case strictMemorySafety
        case interoperabilityMode
        case unsafeFlags
        case treatAllWarnings
        case treatWarning
        case linkedLibrary
        case linkedFramework
        case other(String)

        package init(rawValue: String) {
            switch rawValue {
            case "define": self = .define
            case "headerSearchPath": self = .headerSearchPath
            case "bridgingHeader": self = .bridgingHeader
            case "swiftLanguageMode": self = .swiftLanguageMode
            case "swiftLanguageVersion": self = .swiftLanguageVersion
            case "defaultIsolation": self = .defaultIsolation
            case "enableUpcomingFeature": self = .enableUpcomingFeature
            case "enableExperimentalFeature": self = .enableExperimentalFeature
            case "strictMemorySafety": self = .strictMemorySafety
            case "interoperabilityMode": self = .interoperabilityMode
            case "unsafeFlags": self = .unsafeFlags
            case "treatAllWarnings": self = .treatAllWarnings
            case "treatWarning": self = .treatWarning
            case "linkedLibrary": self = .linkedLibrary
            case "linkedFramework": self = .linkedFramework
            default: self = .other(rawValue)
            }
        }

        package var rawValue: String {
            switch self {
            case .define: "define"
            case .headerSearchPath: "headerSearchPath"
            case .bridgingHeader: "bridgingHeader"
            case .swiftLanguageMode: "swiftLanguageMode"
            case .swiftLanguageVersion: "swiftLanguageVersion"
            case .defaultIsolation: "defaultIsolation"
            case .enableUpcomingFeature: "enableUpcomingFeature"
            case .enableExperimentalFeature: "enableExperimentalFeature"
            case .strictMemorySafety: "strictMemorySafety"
            case .interoperabilityMode: "interoperabilityMode"
            case .unsafeFlags: "unsafeFlags"
            case .treatAllWarnings: "treatAllWarnings"
            case .treatWarning: "treatWarning"
            case .linkedLibrary: "linkedLibrary"
            case .linkedFramework: "linkedFramework"
            case .other(let value): value
            }
        }
    }

    /// `{"tool": "swift", "kind": {"define": {"_0": "FOO"}}}`
    package struct Setting: Decodable {
        package let tool: String
        package let kind: [String: SettingValues]
        /// When the setting applies: its platform, traits and build
        /// configuration. Absent means always.
        package let condition: SettingCondition?

        /// `define`, `headerSearchPath`, `defaultIsolation`…
        package var name: SettingName? {
            kind.keys.first.map(SettingName.init(rawValue:))
        }

        package var values: [String] {
            kind.values.first?.values ?? []
        }
    }

    /// `{"platformNames": ["ios"], "traits": ["Fast"], "config": "debug"}`
    package struct SettingCondition: Decodable {
        package let platformNames: [String]
        package let traits: [String]
        package let config: String?

        package init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: AnyKey.self)
            platformNames = container.list(String.self, "platformNames")
            traits = container.list(String.self, "traits")
            config = container.value(String.self, "config")
        }
    }

    /// `{"_0": "FOO"}`, `{"_0": ["-Xfrontend", "-warn-long"]}` or `{}`.
    package struct SettingValues: Decodable {
        package let values: [String]

        package init(from decoder: Decoder) throws {
            guard let container = try? decoder.container(keyedBy: AnyKey.self) else {
                values = []
                return
            }

            var result: [String] = []
            for key in container.allKeys.sorted(by: { $0.stringValue < $1.stringValue }) {
                if let value = try? container.decode(String.self, forKey: key) {
                    result.append(value)
                } else if let list = try? container.decode([String].self, forKey: key) {
                    result.append(contentsOf: list)
                }
            }
            values = result
        }
    }

    /// `{"rule": {"copy": {}}, "path": "Resources"}`
    package struct Resource: Decodable {
        package let path: String
        package let rule: [String: AnyDecodable?]

        package var isCopy: Bool {
            rule.keys.contains("copy")
        }

        /// `.embedInCode`: the file is not bundled at all, its bytes are a
        /// generated source the target compiles.
        package var isEmbedInCode: Bool {
            rule.keys.contains("embedInCode")
        }
    }

    package enum TargetDependencyKind {
        /// A target in the same package, or a product with the same name.
        case byName(String)
        /// A target in the same package.
        case target(String)
        /// `product: [productName, packageName, moduleAliases, condition]`
        case product(name: String, package: String?)
    }

    package struct TargetDependency: Decodable {
        package let kind: TargetDependencyKind
        /// The last element of the array a dependency is dumped as: its
        /// platform, traits and build configuration.
        package let condition: SettingCondition?
        /// `moduleAliases`: what the modules of that product are called here,
        /// which is how two packages that both ship a `Core` are both used.
        package let moduleAliases: [String: String]

        package init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: AnyKey.self)

            for key in container.allKeys {
                let values = container.list(DependencyElement.self, key.stringValue)
                let strings = values.compactMap(\.name)
                guard let name = strings.first else { continue }

                let kind: TargetDependencyKind
                switch key.stringValue {
                case "byName":
                    kind = .byName(name)
                case "target":
                    kind = .target(name)
                case "product":
                    kind = .product(name: name, package: strings.dropFirst().first)
                default:
                    continue
                }

                self.kind = kind
                condition = values.compactMap(\.condition).last
                moduleAliases = values.compactMap(\.aliases).reduce(into: [:]) { all, aliases in
                    all.merge(aliases) { _, later in later }
                }
                return
            }

            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unknown target dependency"))
        }
    }

    /// One element of the array a target dependency is dumped as: a name,
    /// `null`, the module aliases, or the condition.
    package struct DependencyElement: Decodable {
        package let name: String?
        package let condition: SettingCondition?
        package let aliases: [String: String]?

        package init(from decoder: Decoder) throws {
            if
                let single = try? decoder.singleValueContainer(),
                let name = try? single.decode(String.self)
            {
                self.name = name
                condition = nil
                aliases = nil
                return
            }

            name = nil
            /// Module aliases are a dictionary too, so a dictionary is only a
            /// condition when it names one of a condition's keys.
            guard
                let container = try? decoder.container(keyedBy: AnyKey.self),
                container.allKeys.contains(where: { Self.conditionKeys.contains($0.stringValue) })
            else {
                condition = nil
                aliases = try? decoder.singleValueContainer().decode([String: String].self)
                return
            }

            condition = try? SettingCondition(from: decoder)
            aliases = nil
        }

        private static let conditionKeys: Set = ["platformNames", "traits", "config"]
    }

    /// `{"fileSystem": [{...}]}` or `{"sourceControl": [{...}]}`
    package struct Dependency: Decodable {
        package let identity: String
        package let name: String?
        package let path: String?
        package let url: String?
        /// The traits of that package this one turns on. Empty means the
        /// dependency's own defaults, which is what a dependency that says
        /// nothing gets.
        package let traits: [String]

        package init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: AnyKey.self)

            for key in container.allKeys {
                guard let entry = container.list(DependencyEntry.self, key.stringValue).first else { continue }

                identity = entry.identity
                name = entry.nameForTargetDependencyResolutionOnly
                path = entry.path
                url = entry.location?.url
                traits = (entry.traits ?? []).map(\.name)
                return
            }

            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unknown package dependency"))
        }
    }

    package struct DependencyEntry: Decodable {
        package let identity: String
        package let nameForTargetDependencyResolutionOnly: String?
        package let path: String?
        package let location: DependencyLocation?
        package let traits: [Trait]?
    }

    /// `{"name": "Fast", "enabledTraits": []}`: one of a package's build-time
    /// options. The one named `default` is what a build that asks for nothing
    /// gets.
    package struct Trait: Decodable {
        package let name: String
        package let enabledTraits: [String]

        package init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: AnyKey.self)
            name = try container.decode(String.self, forKey: AnyKey("name"))
            enabledTraits = container.list(String.self, "enabledTraits")
        }
    }

    /// `{"remote": [{"urlString": "https://…"}]}`
    package struct DependencyLocation: Decodable {
        package let url: String?

        package init(from decoder: Decoder) throws {
            guard let container = try? decoder.container(keyedBy: AnyKey.self) else {
                url = nil
                return
            }

            for key in container.allKeys {
                if let remote = container.list(DependencyRemote.self, key.stringValue).first {
                    url = remote.urlString
                    return
                }
            }
            url = nil
        }
    }

    package struct DependencyRemote: Decodable {
        package let urlString: String
    }

    /// The dump uses payload keys (`_0`) and wrapper keys (`byName`), so every
    /// container is keyed dynamically.
    package struct AnyKey: CodingKey {
        package let stringValue: String
        package let intValue: Int? = nil

        package init(_ value: String) { stringValue = value }
        package init?(stringValue: String) { self.stringValue = stringValue }
        package init?(intValue _: Int) { nil }
    }
}


extension KeyedDecodingContainer where Key == SwiftPM.AnyKey {
    /// Absent, null and malformed all mean "not there": a manifest dump spans every
    /// tools version, and a key that does not apply is simply missing.
    package func value<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
        try? decodeIfPresent(type, forKey: SwiftPM.AnyKey(key))
    }

    package func list<T: Decodable>(_: T.Type, _ key: String) -> [T] {
        (try? decodeIfPresent([T].self, forKey: SwiftPM.AnyKey(key))) ?? []
    }
}

// MARK: - AnyDecodable

/// Anything, decoded only to be ignored.
package struct AnyDecodable: Decodable {
    package let value: Any?

    package init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if let value = try? container.decode(String.self) {
            self.value = value
        } else if let value = try? container.decode(Int.self) {
            self.value = value
        } else if let value = try? container.decode(Bool.self) {
            self.value = value
        } else {
            value = nil
        }
    }
}
