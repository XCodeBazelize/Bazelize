//
//  Codegen+Intents.swift
//
//
//  The project side of App Intents: which targets collect metadata, what
//  their libraries link, and the hint each library is written with.
//

import Foundation
@preconcurrency import PathKit
import Starlark

extension Target {
    /// The label every rule of the workspace links the target's library by.
    var intentLibraryLabel: String {
        "//Targets/\(name):\(name)_library"
    }

    /// The hint the target's library carries, if any.
    func intentHint(_ kit: Kit) -> IntentDetection.Hint? {
        kit.appIntentHints.hint(for: intentLibraryLabel)
    }

    /// The linker flags of the target's Swift library: those of its Frameworks
    /// phase, and AppIntents when the library is hinted.
    func linkopts(_ kit: Kit) -> [String]? {
        let flags = (sdkLinkopts ?? []) + (intentHint(kit) == nil ? [] : IntentDetection.Hint.linkopts)
        return flags.isEmpty ? nil : flags
    }

    /// Whether the rule the target becomes collects App Intents metadata in
    /// rules_apple 5.5.0: application rules, and the extension and dynamic
    /// framework rules of every platform but visionOS. Static frameworks, test
    /// bundles, App Clips, Messages bundles and the other macOS bundles do not.
    var collectsAppIntents: Bool {
        switch productType {
        case .application, .watch2Extension:
            true
        case .appExtension, .tvExtension:
            platformSDK != .visionOS
        case .intentsServiceExtension:
            platformSDK == .watchOS
        case .framework:
            !isStaticFramework && platformSDK != .visionOS
        default:
            false
        }
    }

    /// `LM_SKIP_METADATA_EXTRACTION = YES`: Xcode extracts no metadata, and
    /// the library carries no hint either.
    var skipsIntentExtraction: Bool {
        selectedSettings["LM_SKIP_METADATA_EXTRACTION"] == "YES"
    }

    /// Whether the library is a `swift_library` a hint can go on: a mixed
    /// library has no `aspect_hints` of its own.
    fileprivate var hasHintableLibrary: Bool {
        !srcs_swift.isEmpty && (srcs_c + srcs_cpp + srcs_objc + srcs_objcpp).isEmpty
    }

    /// Why the target's library cannot be its bundle's main App Intents
    /// library, if it cannot.
    fileprivate var intentBlocker: String? {
        if skipsIntentExtraction { return "it sets LM_SKIP_METADATA_EXTRACTION" }
        if srcs_swift.isEmpty { return "it has no Swift library to carry the App Intents hint" }
        if !hasHintableLibrary {
            return "its library mixes Swift with C-family sources, and a mixed library takes no App Intents hint"
        }
        return nil
    }
}

extension Kit {
    /// The App Intents hints of every library the workspace generates.
    ///
    /// Nothing is read when no target becomes a rule that collects metadata:
    /// a hint only matters to such a rule.
    func resolveAppIntentHints(packages generator: SwiftPM.Generator) async throws -> IntentDetection.Hints {
        var bundles: [IntentDetection.Bundle] = []
        var sdks: Set<String> = []
        project.forEachTarget { target in
            guard target.collectsAppIntents, target.hasSources else { return }
            bundles.append(IntentDetection.Bundle(
                name: target.name,
                library: target.intentLibraryLabel,
                embedded: Set(target.embeddedFrameworks(project: project).map { "\($0.value)_library" }),
                blocked: target.intentBlocker))
            sdks.insert(SDKFrameworks.sdkName(for: target.platformSDK))
        }
        guard !bundles.isEmpty else { return .none }

        let packages = try generator.intentLibraries()
        var sources = packages.sources
        var dependencies = packages.dependencies
        let products = builtinPlugins.compactMap(\.target)

        project.forEachTarget { target in
            guard target.hasSources else { return }
            let label = target.intentLibraryLabel
            let linked = target.linkedFrameworksLibrary(project: project).map(\.value)
                + products.flatMap { $0[target.name] ?? [] }
            dependencies[label, default: []].formUnion(linked.filter { $0 != label })

            guard target.hasHintableLibrary, !target.skipsIntentExtraction else { return }
            let root = outputRoot + "Targets" + target.name
            sources[label] = target.srcs_swift.map { root + $0 }
        }

        let roots = try await IntentDetection.Roots.load(sdks: sdks)
        let declaring = try IntentDetection.libraries(declaringIntentsIn: sources, roots: roots)
        return IntentDetection.hints(IntentDetection.Graph(
            dependencies: dependencies,
            declaring: declaring,
            bundles: bundles))
    }
}
