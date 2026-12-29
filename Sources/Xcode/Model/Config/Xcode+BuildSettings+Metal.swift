import Foundation

extension Xcode.BuildSettings {
    /// What Xcode's Metal compiler takes from the settings.
    public var metal: Metal {
        .init(settings: self)
    }

    /// The `MTL_*` settings, read the way Xcode 27.2's `MetalCompiler.xcspec`
    /// turns them into `metal` arguments.
    public struct Metal {
        fileprivate let settings: Xcode.BuildSettings

        /// `MTL_HEADER_SEARCH_PATHS` as written; the caller places them.
        public var headerSearchPaths: [String] {
            Xcode.BuildSettings.words(settings[.mtlHeaderSearchPaths])
        }

        /// The compiler arguments, in the order Xcode passes them, with the
        /// header search paths' `-I` flags where Xcode puts them.
        public func compilerFlags(includes: [String]) -> [String] {
            debugInfoFlags
                + includes.map { "-I\($0)" }
                + Xcode.BuildSettings.words(settings[.mtlPreprocessorDefinitions]).map { "-D\($0)" }
                + (settings.bool(.mtlTreatWarningsAsErrors) == true ? ["-Werror"] : [])
                + (settings.bool(.mtlIgnoreWarnings) == true ? ["-w"] : [])
                + mathFlags
                + modulesFlags
                + languageFlags
                + Xcode.BuildSettings.words(settings[.mtlCompilerFlags])
                + optimizationFlags
        }

        /// Settings whose value the compiler cannot be given as Xcode gives it,
        /// each described for the end-of-run report.
        public var unsupported: [String] {
            var result: [String] = []
            func check(_ key: Key, _ known: Set<String>) {
                guard let value = settings[key], !value.isEmpty, !known.contains(value) else { return }
                result.append("\(key.rawValue) = \(value) is not a value Xcode 27.2 defines")
            }
            check(.mtlEnableDebugInfo, ["YES", "INCLUDE_SOURCE", "NO"])
            check(.mtlMathMode, ["UseLanguageDefault", "RELAXED", "FAST", "SAFE"])
            check(.mtlMathFP32Functions, ["UseLanguageDefault", "FAST", "PRECISE"])
            check(.mtlEnableModules, ["YES", "STDLIB", "NO"])
            check(.mtlOptimizationLevel, ["default", "s"])
            if let revision = settings[.mtlLanguageRevision], !revision.isEmpty, languageStandard(revision) == nil {
                result.append("MTL_LANGUAGE_REVISION = \(revision) is not a value Xcode 27.2 defines")
            }
            /// `apple_metal_library` compiles and links in one `metal` call, so
            /// no flag reaches the link step alone.
            let linkerFlags = Xcode.BuildSettings.words(settings[.mtlLinkerFlags])
            if !linkerFlags.isEmpty {
                result.append("""
                MTLLINKER_FLAGS (\(linkerFlags.joined(separator: " "))) is left out: \
                apple_metal_library compiles and links in one call and passes no flag to the link step alone
                """)
            }
            return result
        }

        // MARK: Private

        private var debugInfoFlags: [String] {
            switch settings[.mtlEnableDebugInfo] {
            case "YES": ["-gline-tables-only"]
            case "INCLUDE_SOURCE": ["-gline-tables-only", "-frecord-sources"]
            default: []
            }
        }

        /// `MTL_FAST_MATH` only chooses the defaults of the two settings that
        /// make the flags: `NO` picks safe math and precise functions, anything
        /// else fast ones. Xcode passes them even at their defaults, and from
        /// Metal 4.0 on the compiler's own default is not the same library.
        private var mathFlags: [String] {
            let fast = settings[.mtlFastMath] != "NO"
            let mode = settings[.mtlMathMode] ?? (fast ? "FAST" : "SAFE")
            let functions = settings[.mtlMathFP32Functions] ?? (fast ? "FAST" : "PRECISE")

            let modeFlags: [String] = switch mode {
            case "RELAXED": ["-fmetal-math-mode=relaxed"]
            case "SAFE": ["-fmetal-math-mode=safe"]
            case "FAST": ["-fmetal-math-mode=fast"]
            default: []
            }
            let functionFlags: [String] = switch functions {
            case "FAST": ["-fmetal-math-fp32-functions=fast"]
            case "PRECISE": ["-fmetal-math-fp32-functions=precise"]
            default: []
            }
            return modeFlags + functionFlags
        }

        private var modulesFlags: [String] {
            switch settings[.mtlEnableModules] {
            case "YES": ["-fmodules=all"]
            case "NO": ["-fmodules=none"]
            default: []
            }
        }

        private var languageFlags: [String] {
            guard
                let revision = settings[.mtlLanguageRevision],
                case .some(.some(let standard)) = languageStandard(revision) else
            {
                return []
            }
            return ["-std=\(standard)"]
        }

        private var optimizationFlags: [String] {
            settings[.mtlOptimizationLevel] == "s" ? ["-Os"] : []
        }

        /// The `-std` value of a revision: `nil` for a value Xcode does not
        /// define, `.some(nil)` for `UseDeploymentTarget`, which passes none.
        ///
        /// Before Metal 3.0 the standard names its dialect, `macos` on macOS and
        /// `ios` everywhere else.
        private func languageStandard(_ revision: String) -> String?? {
            if revision == "UseDeploymentTarget" {
                return .some(nil)
            }
            if revision == "iOSMetal10" {
                return "\(dialect)-metal1.0"
            }
            guard let match = revision.wholeMatch(of: /Metal([1-9])([0-9])/), let major = Int(match.output.1) else { return nil }

            let version = "\(major).\(match.output.2)"
            return major < 3 ? "\(dialect)-metal\(version)" : "metal\(version)"
        }

        private var dialect: String {
            settings.platform.resolvedSDK == .macOS ? "macos" : "ios"
        }
    }
}
