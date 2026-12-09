//
//  SwiftPM+Manifest.swift
//
//
//  The subset of `swift package dump-package` the generator needs.
//

import NewCodable

// MARK: - SwiftPM

/// Generating Bazel rules for the Swift packages a project depends on.
public enum SwiftPM { }

extension SwiftPM {
    /// A package manifest, as `swift package dump-package` prints it.
    ///
    /// SwiftPM evaluates the manifest code and applies API defaults; build
    /// conditions remain explicit metadata for the generated rules. Reading
    /// the dump beats re-implementing `Package.swift`.
    package struct Manifest: TolerantModel {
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

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> Manifest?
        {
            var name: String?
            var platforms: [Platform]?
            var products: [PackageProduct]?
            var targets: [PackageTarget]?
            var dependencies: [Dependency]?
            var traits: [Trait]?
            var cLanguageStandard: String?
            var cxxLanguageStandard: String?
            var swiftLanguageModes: [String]?
            var defaultLocalization: String?
            var toolsVersion: [String: String]?

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                switch key {
                case "name": name = try value.decode(Tolerant<String>.self).value
                case "platforms": platforms = try value.decode(Tolerant<[Platform]>.self).value
                case "products": products = try value.decode(Tolerant<[PackageProduct]>.self).value
                case "targets": targets = try value.decode(Tolerant<[PackageTarget]>.self).value
                case "dependencies": dependencies = try value.decode(Tolerant<[Dependency]>.self).value
                case "traits": traits = try value.decode(Tolerant<[Trait]>.self).value
                case "cLanguageStandard": cLanguageStandard = try value.decode(Tolerant<String>.self).value
                case "cxxLanguageStandard": cxxLanguageStandard = try value.decode(Tolerant<String>.self).value
                case "swiftLanguageVersions": swiftLanguageModes = try value.decode(Tolerant<[String]>.self).value
                case "defaultLocalization": defaultLocalization = try value.decode(Tolerant<String>.self).value
                case "toolsVersion": toolsVersion = try value.decode(Tolerant<[String: String]>.self).value
                default: try value.skip()
                }
            }

            guard let name else { return nil }
            return Manifest(
                name: name,
                platforms: platforms ?? [],
                products: products ?? [],
                targets: targets ?? [],
                dependencies: dependencies ?? [],
                traits: traits ?? [],
                cLanguageStandard: cLanguageStandard,
                cxxLanguageStandard: cxxLanguageStandard,
                swiftLanguageModes: swiftLanguageModes ?? [],
                defaultLocalization: defaultLocalization,
                toolsVersion: toolsVersion?["_version"] ?? "5.9.0")
        }
    }

    package struct Platform: TolerantModel {
        package let platformName: String
        package let version: String?

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> Platform?
        {
            var platformName: String?
            var version: Nullable<String>?
            var wellFormed = true

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                switch key {
                case "platformName": platformName = try value.decode(Tolerant<String>.self).value
                case "version":
                    version = try value.decode(Tolerant<Nullable<String>>.self).value
                    if version == nil { wellFormed = false }
                default: try value.skip()
                }
            }

            guard wellFormed, let platformName else { return nil }
            return Platform(platformName: platformName, version: version?.wrapped)
        }
    }

    package enum ProductKind {
        case library
        case executable
        case plugin
    }

    package struct PackageProduct: TolerantModel {
        package let name: String
        package let targets: [String]
        /// The keys of `{"library": ["automatic"]}`, `{"executable": null}`,
        /// `{"plugin": null}`: which kind of product it is.
        package let type: Set<String>
        /// How a library product asked to be linked: `automatic`, `static`
        /// or `dynamic`. Empty for a product that is not a library.
        package let linkage: [String]

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> PackageProduct?
        {
            var name: String?
            var targets: [String]?
            var type: ProductType?

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                switch key {
                case "name": name = try value.decode(Tolerant<String>.self).value
                case "targets": targets = try value.decode(Tolerant<[String]>.self).value
                case "type": type = try value.decode(Tolerant<ProductType>.self).value
                default: try value.skip()
                }
            }

            guard let name, let targets, let type else { return nil }
            return PackageProduct(name: name, targets: targets, type: Set(type.kinds), linkage: type.linkage)
        }

        /// What `type` holds: the kind it is under, and the linkage of a library.
        /// The linkage is only believed when every kind in the object has the
        /// shape SwiftPM gives it: null, or a list of names.
        private struct ProductType: TolerantValue {
            var kinds: [String] = []
            var linkage: [String] = []

            static func fields(
                from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
                -> ProductType?
            {
                var result = ProductType()
                var library: [String] = []
                var wellFormed = true

                try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                    result.kinds.append(key)
                    guard let names = try value.decode(Tolerant<Nullable<[String]>>.self).value else {
                        wellFormed = false
                        return
                    }
                    if key == "library" { library = names.wrapped ?? [] }
                }

                result.linkage = wellFormed ? library : []
                return result
            }
        }

        package var kind: ProductKind {
            if type.contains("executable") { return .executable }
            if type.contains("plugin") { return .plugin }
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

    package struct PackageTarget: TolerantModel {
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

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> PackageTarget?
        {
            var name: String?
            var type: String?
            var path: String?
            var sources: [String]?
            var exclude: [String]?
            var publicHeadersPath: String?
            var settings: [Setting]?
            var resources: [Resource]?
            var dependencies: [TargetDependency]?
            var pluginUsages: [PluginUsage]?
            var url: String?
            var checksum: String?
            var pkgConfig: String?
            var providers: [Provider]?
            var pluginCapability: PluginCapability?

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                switch key {
                case "name": name = try value.decode(Tolerant<String>.self).value
                case "type": type = try value.decode(Tolerant<String>.self).value
                case "path": path = try value.decode(Tolerant<String>.self).value
                case "sources": sources = try value.decode(Tolerant<[String]>.self).value
                case "exclude": exclude = try value.decode(Tolerant<[String]>.self).value
                case "publicHeadersPath": publicHeadersPath = try value.decode(Tolerant<String>.self).value
                case "settings": settings = try value.decode(Tolerant<[Setting]>.self).value
                case "resources": resources = try value.decode(Tolerant<[Resource]>.self).value
                case "dependencies": dependencies = try value.decode(Tolerant<[TargetDependency]>.self).value
                case "pluginUsages": pluginUsages = try value.decode(Tolerant<[PluginUsage]>.self).value
                case "url": url = try value.decode(Tolerant<String>.self).value
                case "checksum": checksum = try value.decode(Tolerant<String>.self).value
                case "pkgConfig": pkgConfig = try value.decode(Tolerant<String>.self).value
                case "providers": providers = try value.decode(Tolerant<[Provider]>.self).value
                case "pluginCapability": pluginCapability = try value.decode(Tolerant<PluginCapability>.self).value
                default: try value.skip()
                }
            }

            guard let name else { return nil }
            return PackageTarget(
                name: name,
                type: type.map(TargetType.init(rawValue:)) ?? .regular,
                path: path,
                sources: sources,
                exclude: exclude ?? [],
                publicHeadersPath: publicHeadersPath,
                settings: settings ?? [],
                resources: resources ?? [],
                dependencies: dependencies ?? [],
                pluginUsages: pluginUsages ?? [],
                url: url,
                checksum: checksum,
                pkgConfig: pkgConfig,
                providers: providers ?? [],
                pluginCapability: pluginCapability)
        }
    }

    /// `{"buildTool": null}`, or a command's verb and what it asks to be
    /// allowed to do:
    /// `{"command": [{"custom": {"verb": "hello", "description": "…"}},
    ///               [{"writeToPackageDirectory": {"reason": "…"}}]]}`
    package struct PluginCapability: TolerantModel {
        /// The word a command plugin is run by — `swift package hello`. A build
        /// tool plugin has none: it is run by the build.
        package let verb: String?
        package let description: String?
        /// What the plugin asks for before SwiftPM widens its sandbox, and the
        /// reason it gives. Nothing here grants anything.
        package let permissions: [Permission]

        package var isCommand: Bool { verb != nil }

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> PluginCapability?
        {
            var command: Command?

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                if key == "command" {
                    command = try value.decode(Tolerant<Command>.self).value
                } else {
                    try value.skip()
                }
            }

            // No command at all is a build tool plugin.
            guard let command else { return PluginCapability(verb: nil, description: nil, permissions: []) }
            guard let intent = command.intent else { return nil }
            return PluginCapability(verb: intent.verb, description: intent.description, permissions: command.permissions)
        }

        /// The array `command` is dumped as: the intent, then the permissions.
        /// Neither is optional in what SwiftPM prints, but a missing or
        /// malformed permission list is just none.
        private struct Command: TolerantValue {
            var intent: Intent?
            var permissions: [Permission] = []

            static func elements(
                from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
                -> Command?
            {
                var result = Command()
                var index = 0

                try decoder.decodeEachElement { element throws(CodingError.Decoding) in
                    switch index {
                    case 0: result.intent = try element.decode(Tolerant<Intent>.self).value
                    case 1: result.permissions = try element.decode(Tolerant<[Permission]>.self).value ?? []
                    default: try element.skip()
                    }
                    index += 1
                }
                return result
            }
        }

        /// `{"custom": {"verb": "hello", "description": "…"}}`, or one of the
        /// intents SwiftPM names itself, each of which has a verb of its own.
        package struct Intent: TolerantModel {
            package let verb: String?
            package let description: String?

            package static func fields(
                from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
                -> Intent?
            {
                var isFirst = true
                var verb: String?
                var description: String?
                var wellFormed = true

                try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                    // An intent names exactly one thing; the first is the one.
                    guard isFirst else { return try value.skip() }
                    isFirst = false

                    if key == "custom" {
                        guard let custom = try value.decode(Tolerant<Custom>.self).value else {
                            wellFormed = false
                            return
                        }
                        verb = custom.verb
                        description = custom.description
                        return
                    }

                    let known = [
                        "documentationGeneration": "generate-documentation",
                        "sourceCodeFormatting": "format-source-code",
                    ]
                    verb = known[key] ?? key
                    try value.skip()
                }

                return wellFormed ? Intent(verb: verb, description: description) : nil
            }

            private struct Custom: TolerantValue {
                let verb: String?
                let description: String?

                static func fields(
                    from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
                    -> Custom?
                {
                    var verb: Nullable<String>?
                    var description: Nullable<String>?
                    var wellFormed = true

                    try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                        switch key {
                        case "verb":
                            verb = try value.decode(Tolerant<Nullable<String>>.self).value
                            if verb == nil { wellFormed = false }
                        case "description":
                            description = try value.decode(Tolerant<Nullable<String>>.self).value
                            if description == nil { wellFormed = false }
                        default: try value.skip()
                        }
                    }

                    return wellFormed ? Custom(verb: verb?.wrapped, description: description?.wrapped) : nil
                }
            }
        }

        /// `{"writeToPackageDirectory": {"reason": "…"}}`
        package struct Permission: TolerantModel {
            package let name: String
            package let reason: String?

            package static func fields(
                from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
                -> Permission?
            {
                var name: String?
                var reason: String?

                try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                    guard name == nil else { return try value.skip() }
                    name = key
                    reason = try value.decode(Tolerant<Body>.self).value?.reason
                }

                return Permission(name: name ?? "", reason: reason)
            }

            private struct Body: TolerantValue {
                let reason: String?

                static func fields(
                    from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
                    -> Body?
                {
                    var reason: Nullable<String>?
                    var wellFormed = true

                    try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                        if key == "reason" {
                            reason = try value.decode(Tolerant<Nullable<String>>.self).value
                            if reason == nil { wellFormed = false }
                        } else {
                            try value.skip()
                        }
                    }

                    return wellFormed ? Body(reason: reason?.wrapped) : nil
                }
            }
        }
    }

    /// `{"brew": [["zlib"]]}`: a package manager, and what it installs.
    package struct Provider: TolerantModel {
        package let manager: String
        package let packages: [String]

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> Provider?
        {
            var result: Provider?

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                let names = try value.decode(Tolerant<[[String]]>.self).value?.first
                if result == nil, let names {
                    result = Provider(manager: key, packages: names)
                }
            }

            return result
        }
    }

    /// `{"plugin": ["SwiftLint", "SwiftLintPlugin"]}`: the plugin's name first,
    /// then the package it comes from, which is absent for one in the same
    /// package.
    package struct PluginUsage: TolerantModel {
        package let name: String
        package let package: String?

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> PluginUsage?
        {
            var plugin: [Nullable<String>]?
            var byName: [Nullable<String>]?

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                switch key {
                case "plugin": plugin = try value.decode(Tolerant<[Nullable<String>]>.self).value
                case "byName": byName = try value.decode(Tolerant<[Nullable<String>]>.self).value
                default: try value.skip()
                }
            }

            let values = (plugin ?? byName ?? []).map(\.wrapped)
            return PluginUsage(
                name: values.first.flatMap { $0 } ?? "",
                package: values.count > 1 ? values[1] : nil)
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
    package struct Setting: TolerantModel {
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

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> Setting?
        {
            var tool: String?
            var kind: [String: SettingValues]?
            var condition: Nullable<SettingCondition>?
            var wellFormed = true

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                switch key {
                case "tool": tool = try value.decode(Tolerant<String>.self).value
                case "kind": kind = try value.decode(Tolerant<[String: SettingValues]>.self).value
                case "condition":
                    condition = try value.decode(Tolerant<Nullable<SettingCondition>>.self).value
                    if condition == nil { wellFormed = false }
                default: try value.skip()
                }
            }

            guard wellFormed, let tool, let kind else { return nil }
            return Setting(tool: tool, kind: kind, condition: condition?.wrapped)
        }
    }

    /// `{"platformNames": ["ios"], "traits": ["Fast"], "config": "debug"}`
    package struct SettingCondition: TolerantModel {
        package let platformNames: [String]
        package let traits: [String]
        package let config: String?

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> SettingCondition?
        {
            var platformNames: [String]?
            var traits: [String]?
            var config: String?

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                switch key {
                case "platformNames": platformNames = try value.decode(Tolerant<[String]>.self).value
                case "traits": traits = try value.decode(Tolerant<[String]>.self).value
                case "config": config = try value.decode(Tolerant<String>.self).value
                default: try value.skip()
                }
            }

            return SettingCondition(platformNames: platformNames ?? [], traits: traits ?? [], config: config)
        }
    }

    /// `{"_0": "FOO"}`, `{"_0": ["-Xfrontend", "-warn-long"]}` or `{}`: the
    /// values in the order of their keys. Whatever else is there, or anything
    /// that is not an object, is no values.
    package struct SettingValues: TolerantValue {
        package let values: [String]

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> SettingValues?
        {
            var entries: [(key: String, values: [String])] = []

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                switch try value.decode(Tolerant<StringOrStrings>.self).value {
                case .text(let string)?: entries.append((key, [string]))
                case .list(let strings)?: entries.append((key, strings))
                default: break
                }
            }

            return SettingValues(values: entries.sorted { $0.key < $1.key }.flatMap(\.values))
        }

        package static func string(_: String) -> SettingValues? { SettingValues(values: []) }
        package static func null() -> SettingValues? { SettingValues(values: []) }
        package static func scalar() -> SettingValues? { SettingValues(values: []) }
        package static func elements(
            from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
            -> SettingValues?
        {
            try decoder.skipElements()
            return SettingValues(values: [])
        }
    }

    /// `{"rule": {"copy": {}}, "path": "Resources"}`
    package struct Resource: TolerantModel {
        package let path: String
        /// The key of `{"copy": {}}` or `{"embedInCode": {}}`: what is done
        /// with the file.
        package let rule: Set<String>

        package var isCopy: Bool {
            rule.contains("copy")
        }

        /// `.embedInCode`: the file is not bundled at all, its bytes are a
        /// generated source the target compiles.
        package var isEmbedInCode: Bool {
            rule.contains("embedInCode")
        }

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> Resource?
        {
            var path: String?
            var rule: Keys?

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                switch key {
                case "path": path = try value.decode(Tolerant<String>.self).value
                case "rule": rule = try value.decode(Tolerant<Keys>.self).value
                default: try value.skip()
                }
            }

            guard let path, let rule else { return nil }
            return Resource(path: path, rule: Set(rule.names))
        }

        /// An object that is only asked which keys it has.
        private struct Keys: TolerantValue {
            let names: [String]

            static func fields(
                from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
                -> Keys?
            {
                var names: [String] = []
                try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                    names.append(key)
                    try value.skip()
                }
                return Keys(names: names)
            }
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

    package struct TargetDependency: TolerantModel {
        package let kind: TargetDependencyKind
        /// The last element of the array a dependency is dumped as: its
        /// platform, traits and build configuration.
        package let condition: SettingCondition?
        /// `moduleAliases`: what the modules of that product are called here,
        /// which is how two packages that both ship a `Core` are both used.
        package let moduleAliases: [String: String]

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> TargetDependency?
        {
            var result: TargetDependency?

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                let values = try value.decode(Tolerant<[DependencyElement]>.self).value ?? []
                let strings = values.compactMap(\.name)
                guard result == nil, let name = strings.first else { return }

                let kind: TargetDependencyKind
                switch key {
                case "byName":
                    kind = .byName(name)
                case "target":
                    kind = .target(name)
                case "product":
                    kind = .product(name: name, package: strings.dropFirst().first)
                default:
                    return
                }

                result = TargetDependency(
                    kind: kind,
                    condition: values.compactMap(\.condition).last,
                    moduleAliases: values.compactMap(\.aliases).reduce(into: [:]) { all, aliases in
                        all.merge(aliases) { _, later in later }
                    })
            }

            return result
        }
    }

    /// One element of the array a target dependency is dumped as: a name,
    /// `null`, the module aliases, or the condition. Whatever else is there is
    /// nothing.
    package struct DependencyElement: TolerantValue {
        package let name: String?
        package let condition: SettingCondition?
        package let aliases: [String: String]?

        package static func string(_ name: String) -> DependencyElement? {
            DependencyElement(name: name, condition: nil, aliases: nil)
        }

        package static func null() -> DependencyElement? { nothing }
        package static func scalar() -> DependencyElement? { nothing }

        package static func elements(
            from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
            -> DependencyElement?
        {
            try decoder.skipElements()
            return nothing
        }

        /// Module aliases are an object too, so an object is only a condition
        /// when it names one of a condition's keys.
        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> DependencyElement?
        {
            var entries: [String: StringOrStrings] = [:]

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                entries[key] = try value.decode(Tolerant<StringOrStrings>.self).value
            }

            guard entries.keys.contains(where: { conditionKeys.contains($0) }) else {
                var aliases: [String: String] = [:]
                for (key, value) in entries {
                    guard case .text(let alias) = value else { return nothing }
                    aliases[key] = alias
                }
                return DependencyElement(name: nil, condition: nil, aliases: aliases)
            }

            var config: String?
            if case .text(let value)? = entries["config"] { config = value }
            let condition = SettingCondition(
                platformNames: entries["platformNames"]?.strings ?? [],
                traits: entries["traits"]?.strings ?? [],
                config: config)
            return DependencyElement(name: nil, condition: condition, aliases: nil)
        }

        private static let nothing = DependencyElement(name: nil, condition: nil, aliases: nil)
        private static let conditionKeys: Set = ["platformNames", "traits", "config"]
    }

    /// `{"fileSystem": [{...}]}` or `{"sourceControl": [{...}]}`
    package struct Dependency: TolerantModel {
        package let identity: String
        package let name: String?
        package let path: String?
        package let url: String?
        /// The traits of that package this one turns on. Empty means the
        /// dependency's own defaults, which is what a dependency that says
        /// nothing gets.
        package let traits: [String]

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> Dependency?
        {
            var result: Dependency?

            try decoder.eachField { (_: String, value) throws(CodingError.Decoding) in
                let entry = try value.decode(Tolerant<[DependencyEntry]>.self).value?.first
                guard result == nil, let entry else { return }

                result = Dependency(
                    identity: entry.identity,
                    name: entry.nameForTargetDependencyResolutionOnly,
                    path: entry.path,
                    url: entry.location?.url,
                    traits: (entry.traits ?? []).map(\.name))
            }

            return result
        }
    }

    package struct DependencyEntry: TolerantModel {
        package let identity: String
        package let nameForTargetDependencyResolutionOnly: String?
        package let path: String?
        package let location: DependencyLocation?
        package let traits: [Trait]?

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> DependencyEntry?
        {
            var identity: String?
            var name: Nullable<String>?
            var path: Nullable<String>?
            var location: Nullable<DependencyLocation>?
            var traits: Nullable<[Trait]>?
            var wellFormed = true

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                switch key {
                case "identity":
                    identity = try value.decode(Tolerant<String>.self).value
                case "nameForTargetDependencyResolutionOnly":
                    name = try value.decode(Tolerant<Nullable<String>>.self).value
                    if name == nil { wellFormed = false }
                case "path":
                    path = try value.decode(Tolerant<Nullable<String>>.self).value
                    if path == nil { wellFormed = false }
                case "location":
                    location = try value.decode(Tolerant<Nullable<DependencyLocation>>.self).value
                    if location == nil { wellFormed = false }
                case "traits":
                    traits = try value.decode(Tolerant<Nullable<[Trait]>>.self).value
                    if traits == nil { wellFormed = false }
                default:
                    try value.skip()
                }
            }

            guard wellFormed, let identity else { return nil }
            return DependencyEntry(
                identity: identity,
                nameForTargetDependencyResolutionOnly: name?.wrapped,
                path: path?.wrapped,
                location: location?.wrapped,
                traits: traits?.wrapped)
        }
    }

    /// `{"name": "Fast", "enabledTraits": []}`: one of a package's build-time
    /// options. The one named `default` is what a build that asks for nothing
    /// gets.
    package struct Trait: TolerantModel {
        package let name: String
        package let enabledTraits: [String]

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> Trait?
        {
            var name: String?
            var enabledTraits: [String]?

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                switch key {
                case "name": name = try value.decode(Tolerant<String>.self).value
                case "enabledTraits": enabledTraits = try value.decode(Tolerant<[String]>.self).value
                default: try value.skip()
                }
            }

            guard let name else { return nil }
            return Trait(name: name, enabledTraits: enabledTraits ?? [])
        }
    }

    /// `{"remote": [{"urlString": "https://…"}]}`. Anything that is not an
    /// object is a location without a URL.
    package struct DependencyLocation: TolerantValue {
        package let url: String?

        package static func string(_: String) -> DependencyLocation? { DependencyLocation(url: nil) }
        package static func scalar() -> DependencyLocation? { DependencyLocation(url: nil) }
        package static func elements(
            from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
            -> DependencyLocation?
        {
            try decoder.skipElements()
            return DependencyLocation(url: nil)
        }

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> DependencyLocation?
        {
            var url: String?

            try decoder.eachField { (_: String, value) throws(CodingError.Decoding) in
                let remote = try value.decode(Tolerant<[DependencyRemote]>.self).value?.first
                if url == nil { url = remote?.urlString }
            }

            return DependencyLocation(url: url)
        }
    }

    package struct DependencyRemote: TolerantModel {
        package let urlString: String

        package static func fields(
            from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
            -> DependencyRemote?
        {
            var urlString: String?

            try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
                if key == "urlString" {
                    urlString = try value.decode(Tolerant<String>.self).value
                } else {
                    try value.skip()
                }
            }

            return urlString.map(DependencyRemote.init(urlString:))
        }
    }
}

// MARK: - TolerantValue

/// A value read out of whatever the dump holds under a key.
///
/// The dump spans every tools version, and a key that does not apply is simply
/// missing, so a field that is absent, null or of another shape than expected
/// means "not there" rather than a failure of the whole manifest. A decoder
/// cannot be told to carry on after an error, so a value is never decoded
/// into a shape it may not have: each one is read by what it turns out to be
/// (`decodeAny`), and every shape a type does not take is consumed and
/// answered with `nil`.
package protocol TolerantValue {
    static func string(_ value: String) -> Self?
    static func null() -> Self?
    /// A number, a boolean or bytes.
    static func scalar() -> Self?
    static func elements(from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding) -> Self?
    static func fields(from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding) -> Self?
}

extension TolerantValue {
    package static func string(_: String) -> Self? { nil }
    package static func null() -> Self? { nil }
    package static func scalar() -> Self? { nil }

    package static func elements(
        from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
        -> Self?
    {
        try decoder.skipElements()
        return nil
    }

    package static func fields(
        from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
        -> Self?
    {
        try decoder.eachField { (_: String, value) throws(CodingError.Decoding) in
            try value.skip()
        }
        return nil
    }
}

// MARK: - TolerantModel

/// A part of the dump that is an object, and is a model when it is decoded on
/// its own: one that is not an object, or lacks what it needs, is an error.
package protocol TolerantModel: TolerantValue, CommonDecodable { }

extension TolerantModel {
    package static func decode(
        from decoder: inout some(CommonDecoder & ~Escapable)) throws(CodingError.Decoding)
        -> Self
    {
        let model = try decoder.decodeStruct { fields throws(CodingError.Decoding) in
            try Self.fields(from: &fields)
        }
        guard let model else {
            throw CodingError.dataCorrupted(debugDescription: "Not a \(Self.self)")
        }
        return model
    }
}

// MARK: - CommonStructDecoder + eachField

extension CommonStructDecoder where Self: ~Escapable {
    /// Every field of the object, read to its end.
    ///
    /// `decodeEachKeyAndValue` is overloaded on a closure that returns `Bool` to
    /// stop early; a multi-statement closure without an explicit `-> Void`
    /// picks that one and fails to compile. Only this name is used here, so no
    /// spelling of the closure can select the wrong overload.
    mutating func eachField(
        _ body: (String, inout ValueDecoder) throws(CodingError.Decoding) -> Void) throws(CodingError.Decoding)
    {
        try decodeEachKeyAndValue { key, value throws(CodingError.Decoding) in
            try body(key, &value)
            return false
        }
    }
}

// MARK: - Tolerant

/// What `T` makes of a value, or `nil` when the value is not one.
struct Tolerant<Value: TolerantValue>: CommonDecodable {
    let value: Value?

    static func decode(
        from decoder: inout some(CommonDecoder & ~Escapable)) throws(CodingError.Decoding)
        -> Tolerant
    {
        try decoder.decodeAny(TolerantVisitor<Value>())
    }
}

// MARK: - TolerantVisitor

private struct TolerantVisitor<Value: TolerantValue>: CommonDecodingVisitor {
    typealias DecodedValue = Tolerant<Value>

    func visit(_: Bool) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visit(_: Int64) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visit(_: UInt64) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visit(_: Int128) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visit(_: UInt128) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visit(_: Double) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visitBytes(_: [UInt8]) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visitNone() throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.null()) }

    func visitString(_ string: String) throws(CodingError.Decoding) -> Tolerant<Value> {
        Tolerant(value: Value.string(string))
    }

    func visitUTF8Bytes(_ buffer: UTF8Span) throws(CodingError.Decoding) -> Tolerant<Value> {
        Tolerant(value: Value.string(String(copying: buffer)))
    }

    func visit(decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding) -> Tolerant<Value> {
        Tolerant(value: try Value.fields(from: &decoder))
    }

    func visit(decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding) -> Tolerant<Value> {
        Tolerant(value: try Value.elements(from: &decoder))
    }
}

extension CommonDecoder where Self: ~Escapable {
    /// Reads a value to get past it.
    mutating func skip() throws(CodingError.Decoding) {
        _ = try decode(Tolerant<Ignored>.self)
    }
}

extension CommonArrayDecoder where Self: ~Escapable {
    mutating func skipElements() throws(CodingError.Decoding) {
        try decodeEachElement { element throws(CodingError.Decoding) in
            try element.skip()
        }
    }
}

// MARK: - Ignored

/// A value that is read only to be passed over.
private struct Ignored: TolerantValue { }

// MARK: - Nullable

/// `null`, or a `Wrapped`: for a field that is allowed to be null but not to
/// be something else.
package struct Nullable<Wrapped: TolerantValue>: TolerantValue {
    package let wrapped: Wrapped?

    package static func null() -> Nullable? { Nullable(wrapped: nil) }
    package static func string(_ value: String) -> Nullable? { Wrapped.string(value).map { Nullable(wrapped: $0) } }
    package static func scalar() -> Nullable? { Wrapped.scalar().map { Nullable(wrapped: $0) } }

    package static func elements(
        from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
        -> Nullable?
    {
        try Wrapped.elements(from: &decoder).map { Nullable(wrapped: $0) }
    }

    package static func fields(
        from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
        -> Nullable?
    {
        try Wrapped.fields(from: &decoder).map { Nullable(wrapped: $0) }
    }
}

// MARK: - StringOrStrings

/// A string, a list of strings, or anything else: the shapes the value of a
/// setting or of a condition takes.
enum StringOrStrings: TolerantValue {
    case text(String)
    case list([String])
    case other

    var strings: [String]? {
        if case .list(let strings) = self { strings } else { nil }
    }

    static func string(_ value: String) -> StringOrStrings? { .text(value) }
    static func null() -> StringOrStrings? { .other }
    static func scalar() -> StringOrStrings? { .other }

    static func elements(
        from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
        -> StringOrStrings?
    {
        var strings: [String] = []
        var allStrings = true

        try decoder.decodeEachElement { element throws(CodingError.Decoding) in
            if let string = try element.decode(Tolerant<String>.self).value {
                strings.append(string)
            } else {
                allStrings = false
            }
        }

        return allStrings ? .list(strings) : .other
    }

    static func fields(
        from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
        -> StringOrStrings?
    {
        try decoder.eachField { (_: String, value) throws(CodingError.Decoding) in
            try value.skip()
        }
        return .other
    }
}

// MARK: - String + TolerantValue

extension String: TolerantValue {
    package static func string(_ value: String) -> String? { value }
}

// MARK: - Array + TolerantValue

extension Array: TolerantValue where Element: TolerantValue {
    /// A list is only believed whole: one element that is not an `Element`
    /// makes the rest as good as nothing.
    package static func elements(
        from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
        -> [Element]?
    {
        var result: [Element] = []
        var wellFormed = true

        try decoder.decodeEachElement { element throws(CodingError.Decoding) in
            if let value = try element.decode(Tolerant<Element>.self).value {
                result.append(value)
            } else {
                wellFormed = false
            }
        }

        return wellFormed ? result : nil
    }
}

// MARK: - Dictionary + TolerantValue

extension Dictionary: TolerantValue where Key == String, Value: TolerantValue {
    package static func fields(
        from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
        -> [String: Value]?
    {
        var result: [String: Value] = [:]
        var wellFormed = true

        try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
            if let element = try value.decode(Tolerant<Value>.self).value {
                result[key] = element
            } else {
                wellFormed = false
            }
        }

        return wellFormed ? result : nil
    }
}
