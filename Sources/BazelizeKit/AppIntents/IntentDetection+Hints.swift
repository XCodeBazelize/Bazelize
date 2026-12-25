//
//  IntentDetection+Hints.swift
//
//
//  Which library carries which App Intents hint, under rules_apple's rules.
//

import Foundation

extension IntentDetection {
    /// A rule that bundles a library and collects its App Intents metadata.
    struct Bundle: Equatable, Sendable {
        /// The target, as the generation report names it.
        let name: String
        /// The library the bundle is built from.
        let library: String
        /// The libraries of the frameworks it embeds: rules_apple leaves the
        /// metadata a framework owns to that framework's bundle.
        let embedded: Set<String>
        /// Why its library cannot be the main one, if it cannot:
        /// `LM_SKIP_METADATA_EXTRACTION`, or no Swift library to carry a hint.
        let blocked: String?
    }

    /// Every library and bundle of the workspace, as far as hints are concerned.
    struct Graph: Sendable {
        /// What each library links, by identifier.
        var dependencies: [String: Set<String>]
        /// The libraries that declare an intent and may carry a hint.
        var declaring: Set<String>
        var bundles: [Bundle]
    }

    /// The hints a workspace's libraries carry.
    struct Hints: Equatable, Sendable {
        /// `app_intents_hint`: the library of a bundle whose graph declares intents.
        var main: Set<String> = []
        /// `shared_library_app_intents_hint`: a dependency that declares intents.
        var shared: Set<String> = []
        /// The bundles whose graph is left without hints, and why.
        var notes: [String] = []

        static let none = Hints()

        func hint(for library: String) -> Hint? {
            if main.contains(library) { return .main }
            if shared.contains(library) { return .shared }
            return nil
        }
    }

    enum Hint: Equatable, Sendable {
        case main
        case shared
    }

    /// Hints that rules_apple 5.5.0 accepts in every bundle.
    ///
    /// Every declaring library is hinted, and the library of every bundle that
    /// reaches one is the main one. A bundle then has to see exactly that one
    /// main hint, and at least one declaring library that no framework it
    /// embeds owns: otherwise rules_apple fails it — two mains, shared
    /// libraries without a main, or a graph whose only intents belong to an
    /// embedded framework. Such a bundle's whole graph loses its hints, which
    /// leaves it building as it did before, and the check runs again until
    /// every bundle passes.
    static func hints(_ graph: Graph) -> Hints {
        var closure: [String: Set<String>] = [:]
        func reach(_ library: String) -> Set<String> {
            if let known = closure[library] { return known }
            closure[library] = [library]
            var reached: Set<String> = [library]
            for dependency in graph.dependencies[library] ?? [] {
                reached.formUnion(reach(dependency))
            }
            closure[library] = reached
            return reached
        }

        var banned: Set<String> = []
        var notes: [String] = []
        while true {
            let declaring = graph.declaring.subtracting(banned)
            let mains = Set(graph.bundles.compactMap { bundle -> String? in
                guard bundle.blocked == nil, !banned.contains(bundle.library) else { return nil }
                return reach(bundle.library).isDisjoint(with: declaring) ? nil : bundle.library
            })
            let hinted = declaring.union(mains)

            var rejected = false
            for bundle in graph.bundles {
                let library = bundle.library
                let reached = reach(library).intersection(hinted)
                guard !reached.isEmpty else { continue }

                let owned = bundle.embedded
                    .filter(mains.contains)
                    .reduce(into: Set<String>()) { owned, framework in
                        owned.formUnion(reach(framework).intersection(hinted))
                    }
                let exclusive = reached.subtracting(owned)
                let accepted = bundle.blocked == nil
                    && exclusive.intersection(mains) == [library]
                    && !exclusive.isDisjoint(with: declaring)
                guard !accepted else { continue }

                banned.formUnion(reached)
                notes.append(note(for: bundle, dropping: reached.intersection(graph.declaring)))
                rejected = true
            }

            guard rejected else {
                return Hints(main: mains, shared: declaring.subtracting(mains), notes: notes)
            }
        }
    }

    private static func note(for bundle: Bundle, dropping libraries: Set<String>) -> String {
        let reason = bundle.blocked
            ?? "rules_apple 5.5.0 rejects its graph (each bundle needs one main App Intents library, " +
            "and intents of its own beside those of the frameworks it embeds)"
        return """
        \(bundle.name) is generated without App Intents metadata, because \(reason): \
        \(libraries.sorted().joined(separator: ", ")) carry no App Intents hint.
        """
    }
}
