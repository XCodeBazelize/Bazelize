//
//  SwiftPM+Settings.swift
//
//
//  `SwiftSetting` and `LinkerSetting` as compiler and linker flags.
//

import Foundation
import Starlark

extension SwiftPM.Generator {
    /// What the target compiles with, beyond the defaults.
    ///
    /// SwiftPM hands these to `swiftc` directly, so they are copts rather than
    /// anything the rules model: a `defines` attribute would re-tokenize a value
    /// and a feature is not a flag the rules know.
    ///
    /// A conditional setting becomes a `select` on its platform, traits and
    /// build configuration, so the build decides it rather than this run.
    func copts(
        of target: SwiftPM.PackageTarget,
        in package: SwiftPM.Package,
        extra: [String] = [])
        -> Starlark.Value?
    {
        let suppressWarnings = !package.isRoot && !package.isLocal
        return grouped(
            target.settings,
            in: package,
            /// `SWIFT_PACKAGE` is what a package's own sources test for; SwiftPM
            /// defines it for every target it builds.
            ///
            /// A flag, not the `defines` attribute: that attribute propagates to
            /// everything that depends on the library, and a project's own target
            /// must not compile as if it were a package — Xcode's generated asset
            /// symbols, for one, switch on `SWIFT_PACKAGE`.
            always: Self.define("SWIFT_PACKAGE")
                + Self.aliasFlags(of: target)
                + Self.languageMode(of: target, in: package)
                + (suppressWarnings ? ["-suppress-warnings"] : [])
                + extra,
            /// A trait is a compilation condition of the package that declares
            /// it: `#if Fast` is how a source asks. Swift only — SwiftPM does
            /// not hand it to clang, so neither is it handed to `-Xcc`.
            conditional: traitDefines(of: package),
            flags: { setting in
                // SwiftPM keeps diagnostics for root and local packages. External
                // dependencies suppress them, and swiftc rejects combining that
                // with warnings-as-errors, so their warning controls do not apply.
                if
                    suppressWarnings,
                    setting.name == .treatAllWarnings || setting.name == .treatWarning
                {
                    return []
                }
                return Self.swiftFlags(setting)
            })
    }

    /// `-D<Trait>` for every trait the package declares, each behind its own
    /// flag: the traits the build turned on are the ones defined.
    private func traitDefines(of package: SwiftPM.Package) -> [(condition: String, values: [String])] {
        package.manifest.traits
            .filter { $0.name != "default" }
            .sorted { $0.name < $1.name }
            .compactMap { trait in
                guard let condition = traitCondition([trait.name], in: package) else { return nil }
                return (condition, ["-D\(trait.name)"])
            }
    }

    /// `-module-alias <name in source>=<name it is compiled under>` for every
    /// module this target renamed: the alias is what keeps two packages that
    /// ship the same module name apart, and the sources keep saying what they
    /// always said.
    private static func aliasFlags(of target: SwiftPM.PackageTarget) -> [String] {
        target.dependencies
            .flatMap { dependency in
                dependency.moduleAliases.sorted { $0.key < $1.key }
            }
            .flatMap { module, alias in
                ["-module-alias", "\(module)=\(alias)"]
            }
    }

    /// `-swift-version`: the language mode the package's targets compile in.
    ///
    /// SwiftPM builds a package that declares `swiftLanguageModes` in the
    /// newest mode it declares that its own tools version reaches: swift-syntax
    /// declares 5 and 6 from a 5.8 manifest, and is compiled as Swift 5 — where
    /// `@retroactive` on a type of the same package is a warning rather than an
    /// error.
    ///
    /// A package that declares none compiles in the mode its tools version
    /// implies, which is not the compiler's own default: a 6.x manifest means
    /// Swift 6 even when the compiler would have chosen 5. The flag is always
    /// passed, because what rules_swift defaults to is not what SwiftPM decided.
    ///
    /// A target that names a mode of its own is compiled in that instead, so
    /// the package's is only passed when the target says nothing.
    private static func languageMode(
        of target: SwiftPM.PackageTarget,
        in package: SwiftPM.Package)
        -> [String]
    {
        let overridden = target.settings.contains { setting in
            setting.tool == "swift" && (setting.name == .swiftLanguageMode || setting.name == .swiftLanguageVersion)
        }
        guard !overridden else { return [] }

        let tools = version(package.manifest.toolsVersion)
        let newest = package.manifest.swiftLanguageModes
            .filter { !tools.lexicographicallyPrecedes(version($0)) }
            .max { left, right in
                version(left).lexicographicallyPrecedes(version(right))
            }

        return ["-swift-version", newest ?? defaultLanguageMode(toolsVersion: tools)]
    }

    /// The language mode SwiftPM compiles a manifest in when it names none:
    /// the tools version's own major, down to the one minor that is a mode of
    /// its own.
    private static func defaultLanguageMode(toolsVersion: [Int]) -> String {
        let major = toolsVersion.first ?? 4
        if major >= 6 { return "6" }
        if major >= 5 { return "5" }
        if major == 4, toolsVersion.dropFirst().first ?? 0 >= 2 { return "4.2" }
        return "4"
    }

    /// `6.1` as the numbers it compares by.
    private static func version(_ value: String) -> [Int] {
        value.split(separator: ".").map { Int($0) ?? 0 }
    }

    /// A package can name a system library or framework it needs; nothing else in
    /// the graph knows about it. A library hinted for App Intents also links
    /// AppIntents, which rules_apple's aspect requires.
    func linkopts(of target: SwiftPM.PackageTarget, in package: SwiftPM.Package) -> Starlark.Value? {
        let intents = intentHint(of: target, in: package) == nil ? [] : IntentDetection.Hint.linkopts
        return grouped(target.settings, in: package, always: intents, flags: Self.linkerFlags)
    }

    /// The flags of one Swift setting.
    private static func swiftFlags(_ setting: SwiftPM.Setting) -> [String] {
        guard setting.tool == "swift", let name = setting.name else { return [] }

        switch name {
        case .define:
            return setting.values.flatMap { define(String($0)) }
        case .swiftLanguageMode, .swiftLanguageVersion:
            guard let version = setting.values.first else { return [] }
            return ["-swift-version", version]
        case .defaultIsolation:
            guard let isolation = setting.values.first else { return [] }
            return ["-default-isolation", isolation]
        case .enableUpcomingFeature:
            return setting.values.flatMap { feature in
                ["-enable-upcoming-feature", feature]
            }
        case .enableExperimentalFeature:
            return setting.values.flatMap { feature in
                ["-enable-experimental-feature", feature]
            }
        case .strictMemorySafety:
            return ["-strict-memory-safety"]
        case .interoperabilityMode:
            /// The manifest names the language; the compiler takes a mode.
            /// `.C` is what it does anyway, and has no flag.
            guard setting.values.first == "Cxx" else { return [] }
            return ["-cxx-interoperability-mode=default"]
        case .unsafeFlags:
            return setting.values
        /// `treatAllWarnings(as:)` and `treatWarning(_:as:)`: the first decides
        /// what every warning is, the second overrides one diagnostic group by
        /// the name the compiler prints in brackets.
        case .treatAllWarnings:
            guard let level = setting.values.first else { return [] }
            return level == "error" ? ["-warnings-as-errors"] : ["-no-warnings-as-errors"]
        case .treatWarning:
            guard setting.values.count == 2 else { return [] }
            let group = setting.values[0]
            return setting.values[1] == "error" ? ["-Werror", group] : ["-Wwarning", group]
        default:
            return []
        }
    }

    private static func linkerFlags(_ setting: SwiftPM.Setting) -> [String] {
        guard setting.tool == "linker", let name = setting.name else { return [] }

        switch name {
        case .linkedLibrary:
            return setting.values.map { library in
                "-l\(library)"
            }
        case .linkedFramework:
            return setting.values.flatMap { framework in
                ["-framework", framework]
            }
        case .unsafeFlags:
            return setting.values
        default:
            return []
        }
    }

    /// A Swift define reaches clang too, the way SwiftPM passes it.
    private static func define(_ name: String) -> [String] {
        ["-D\(name)", "-Xcc", "-D\(name)"]
    }

    /// Settings as one list plus one `select` per platform, trait or
    /// configuration condition.
    ///
    /// One `select` per condition rather than one with every key: two conditions
    /// can be on at once, and a `select` whose keys both match is an error rather
    /// than both lists.
    func grouped(
        _ settings: [SwiftPM.Setting],
        in package: SwiftPM.Package,
        always base: [String],
        conditional seeds: [(condition: String, values: [String])] = [],
        flags: (SwiftPM.Setting) -> [String])
        -> Starlark.Value?
    {
        var always = base
        var conditions: [String] = []
        var byCondition: [String: [String]] = [:]

        for seed in seeds {
            if byCondition[seed.condition] == nil { conditions.append(seed.condition) }
            byCondition[seed.condition, default: []] += seed.values
        }

        for setting in settings {
            let values = flags(setting)
            guard !values.isEmpty else { continue }

            guard let condition = settingCondition(setting.condition, in: package) else {
                always += values
                continue
            }

            if byCondition[condition] == nil { conditions.append(condition) }
            byCondition[condition, default: []] += values
        }

        return conditionalValue(
            always,
            conditional: conditions.map { ($0, byCondition[$0] ?? []) })
    }
}
