//
//  Module.swift
//
//
//  Created by Yume on 2023/1/30.
//

import BazelRules
import Foundation
import PathKit
import Starlark

extension Bazel {
    /// https://github.com/bazelbuild/bazel-central-registry
    struct Module: BazelFile {
        let path: Path
        public let builder = CodeBuilder()
        private let skylib: BazelDep.BazelSkylib = .latest
        private let cc: BazelDep.RulesCC = .latest
        private let appleSupport: BazelDep.AppleSupport = .latest
        private let platforms: BazelDep.Platforms = .latest
        /// What `//:plugins` is a `sh_binary` of: Bazel itself no longer has
        /// that rule.
        private let shell: BazelDep.RulesShell = .latest

        init(_ root: Path, hasConfigurations: Bool) {
            path = root + "MODULE.bazel"

            setup()
            if hasConfigurations {
                builder.call(
                    Rules.Builtin.Rule.flag_alias(
                        name: "mode",
                        starlark_flag: "//:mode"))
            }
        }

        var code: String {
            builder.build()
        }

        private func setup() {
            builder.call(
                Rules.Builtin.Rule.module(
                    name: "example",
                    version: "0.0.1"))
            builder.bazel_dep(
                name: "bazel_skylib",
                version: skylib.rawValue)
            builder.bazel_dep(
                name: "apple_support",
                version: appleSupport.rawValue)
            builder.bazel_dep(
                name: "platforms",
                version: platforms.rawValue)
            builder.bazel_dep(
                name: "rules_cc",
                version: cc.rawValue)
            builder.bazel_dep(
                name: "rules_shell",
                version: shell.rawValue)
        }
    }
}
