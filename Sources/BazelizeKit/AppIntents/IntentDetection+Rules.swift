//
//  IntentDetection+Rules.swift
//
//
//  What a hinted swift_library is written with.
//

import Starlark

extension IntentDetection.Hint {
    /// The `aspect_hints` a library carrying this hint is written with.
    var aspectHints: Starlark.Value {
        switch self {
        case .main:
            .build { [Starlark.Label.named("@build_bazel_rules_apple//apple/hints:app_intents_hint")] }
        case .shared:
            .build { [Starlark.Label.named("@build_bazel_rules_apple//apple/hints:shared_library_app_intents_hint")] }
        }
    }

    /// rules_apple's aspect rejects a hinted library that does not link the
    /// framework, and Swift's autolinking does not count.
    static let linkopts = ["-framework", "AppIntents"]
}
