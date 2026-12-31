import Foundation
import NewCodable
import Util

// MARK: - Xcode.BuildSettings

extension Xcode {
    public struct BuildSettings {
        public let name: String
        private let setting: [String: String]

        public init(name: String, setting: [String: String]) {
            self.name = name
            self.setting = setting
        }

        /// These settings placed over `lower`, the level below them: Xcode's
        /// target over its project.
        package func merged(with lower: BuildSettings?) -> BuildSettings {
            guard let lower else {
                return self
            }

            return .init(
                name: name,
                setting: setting.merging(lower.setting) { current, below in
                    Self.inherit(current, over: below)
                })
        }

        package func with(overrides: [Key: String]) -> BuildSettings {
            .init(
                name: name,
                setting: setting.merging(overrides.lazy.map { ($0.key.rawValue, $0.value) }) { _, new in
                    new
                })
        }

        /// Values for the settings this configuration does not state itself,
        /// and for the `$(inherited)` of those it does: these are the level
        /// below the project.
        package func with(defaults: [Key: String]) -> BuildSettings {
            .init(
                name: name,
                setting: setting.merging(defaults.lazy.map { ($0.key.rawValue, $0.value) }) { current, below in
                    Self.inherit(current, over: below)
                })
        }

        /// `value` written over `lower`, the value the level below gives the
        /// same setting, as Xcode reads it: every `$(inherited)` or
        /// `${inherited}` stands for `lower`, wherever and however often it
        /// appears, and a value without one replaces `lower`. A level with no
        /// value for the setting passes `nil`, which leaves the marker for the
        /// level below that one.
        ///
        /// The levels, from the bottom: Xcode's defaults, the project's base
        /// `.xcconfig`, the project, the target's base `.xcconfig`, the target.
        /// In an `.xcconfig`, an assignment is also over the one before it.
        package static func inherit(_ value: String, over lower: String?) -> String {
            guard let lower else { return value }
            return value.replacing(inheritedMarker, with: lower)
        }

        private static var inheritedMarker: Regex<Substring> {
            /\$(?:\(inherited\)|\{inherited\})/
        }

        public subscript(key: String) -> String? {
            resolved(stated(key), visited: [key])
        }

        /// The setting as its levels state it. A `$(inherited)` none of them
        /// filled in is Xcode's own default, which Bazelize knows only as far
        /// as `with(defaults:)` placed it: otherwise nothing.
        private func stated(_ key: String) -> String? {
            setting[key].map { Self.inherit($0, over: "") }
        }

        var keys: [String] {
            Array(setting.keys)
        }
    }
}

// MARK: - Xcode.BuildSettings + CommonEncodable

extension Xcode.BuildSettings: CommonEncodable {
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: 2) { s throws(CodingError.Encoding) in
            try s.encode(key: "name", value: name)
            try s.encode(key: "setting") { e throws(CodingError.Encoding) in
                try e.encodeSortedDictionary(setting)
            }
        }
    }
}

extension Xcode.BuildSettings {
    public var swiftVersion: String? { self[.swiftVersion] }

    /// `SWIFT_DEFAULT_ACTOR_ISOLATION`: the module-wide default Xcode compiles with
    /// (SE-0466). Code written against `MainActor` by default does not compile
    /// without it.
    public var swiftDefaultActorIsolation: String? {
        guard let value = self[.swiftDefaultActorIsolation], !value.isEmpty else { return nil }
        return value
    }

    /// Everything Swift compiles with `-D`: the conditions Xcode dedicates a
    /// setting to, plus any `-D` smuggled through `OTHER_SWIFT_FLAGS`.
    ///
    /// `SWIFT_ACTIVE_COMPILATION_CONDITIONS` is how a project spells `#if FEATURE`
    /// for Swift — UTM decides which SPICE module to import with it.
    public var swiftDefines: [String] {
        var result: [String] = []
        for define in Self.words(self[.swiftActiveCompilationConditions])
            + Self.swiftFlags(self[.otherSwiftFlags]).defines
            where !result.contains(define)
        {
            /// `swiftc` rejects anything that is not an identifier, and a project
            /// routinely leaves a build setting reference in here — iina spells one
            /// condition `$AVAILABLE_$(SDK_VERSION_MAJOR)`.
            guard define.wholeMatch(of: /[A-Za-z_][A-Za-z0-9_]*/) != nil else {
                continue
            }
            result.append(define)
        }
        return result
    }

    /// What `OTHER_SWIFT_FLAGS` says apart from the conditions `swiftDefines`
    /// already took out of it. A project reaches the frontend through this
    /// setting — `-Xfrontend`, `-enable-experimental-feature`, `-Xcc` — and a
    /// module written against those flags does not compile without them.
    public var otherSwiftFlags: [String] {
        Self.swiftFlags(self[.otherSwiftFlags]).flags
    }

    /// `OTHER_SWIFT_FLAGS` as the two things it holds: the conditions it
    /// defines, and every other flag in the order it was written.
    ///
    /// A `-D` is Swift's own define, but the one in `-Xcc -DFOO` belongs to the
    /// clang importer and stays a flag — the header it guards is not compiled
    /// by `swiftc`.
    private static func swiftFlags(_ value: String?) -> (defines: [String], flags: [String]) {
        var defines: [String] = []
        var flags: [String] = []
        var remaining = words(value).makeIterator()

        while let flag = remaining.next() {
            if flag == "-D" {
                /// `-D ABC`
                if let define = remaining.next() { defines.append(define) }
            } else if flag.hasPrefix("-D") {
                /// `-DABC`
                defines.append(String(flag.dropFirst(2)))
            } else if passthroughPairs.contains(flag) {
                flags.append(flag)
                if let argument = remaining.next() { flags.append(argument) }
            } else {
                flags.append(flag)
            }
        }

        return (defines, flags)
    }

    /// Flags whose argument is another tool's, and is therefore read by
    /// neither this type nor `swiftc` itself.
    private static let passthroughPairs: Set = ["-Xcc", "-Xfrontend", "-Xllvm", "-Xclang-linker"]

    /// `OTHER_CFLAGS`: what every C-family compile of the target takes.
    public var otherCFlags: [String] {
        Self.words(self[.otherCFlags])
    }

    /// `OTHER_CPLUSPLUSFLAGS`: what the C++ compiles take on top of
    /// `OTHER_CFLAGS`, which is how Xcode spells a C++ dialect a C file would
    /// be rejected for.
    public var otherCPlusPlusFlags: [String] {
        Self.words(self[.otherCPlusPlusFlags])
    }

    /// A list setting — or a file's `COMPILER_FLAGS` — as Xcode reads it: shell
    /// words. A value read through the settings has no `$(inherited)` left;
    /// one in a file's flags, which have no level below, is dropped.
    ///
    /// Whitespace separates words. Single quotes keep what they enclose as it
    /// is; double quotes do too, except that a backslash in them escapes `"`
    /// and `\`; outside quotes a backslash keeps the character after it. The
    /// quotes are not part of the word, wherever in it they open:
    /// `"$(SRCROOT)/Vendor Dir"` is one path and `-DNAME='"a b"'` one flag.
    public static func words(_ value: String?) -> [String] {
        var words: [String] = []
        var word = ""
        var inWord = false
        var quote: Character?
        var escaped = false

        for character in value ?? "" {
            if escaped {
                if quote == "\"", character != "\"", character != #"\"# {
                    word.append(#"\"#)
                }
                word.append(character)
                escaped = false
            } else if character == #"\"#, quote != "'" {
                escaped = true
                inWord = true
            } else if let open = quote {
                if character == open {
                    quote = nil
                } else {
                    word.append(character)
                }
            } else if character == "'" || character == "\"" {
                quote = character
                inWord = true
            } else if character.isWhitespace {
                if inWord {
                    words.append(word)
                }
                word = ""
                inWord = false
            } else {
                word.append(character)
                inWord = true
            }
        }
        if escaped {
            word.append(#"\"#)
        }
        if inWord {
            words.append(word)
        }

        return words.filter { !$0.isEmpty && $0 != "$(inherited)" && $0 != "${inherited}" }
    }

    public var bridgingHeader: String? { self[.swiftObjCBridgingHeader] }

    /// `GCC_PREFIX_HEADER`: a header Xcode force-includes into every C-family
    /// compile of the target, which is how a source file gets away without
    /// importing the framework it uses.
    public var prefixHeader: String? {
        guard let header = self[.gccPrefixHeader]?.unquoted, !header.isEmpty else { return nil }
        return header
    }

    /// `HEADER_SEARCH_PATHS` plus `USER_HEADER_SEARCH_PATHS`.
    public var headerSearchPaths: [String] {
        Self.words(self[.headerSearchPaths]) + Self.words(self[.userHeaderSearchPaths])
    }

    /// `OTHER_LDFLAGS`.
    public var otherLinkerFlags: [String] {
        Self.words(self[.otherLinkerFlags])
    }

    /// `GCC_PREPROCESSOR_DEFINITIONS`.
    ///
    /// Xcode passes each entry through a shell, so a value is often quoted
    /// (`ID='@"com.example"'`); Bazel hands `defines` to the compiler directly and
    /// the quotes would end up inside the macro.
    public var preprocessorDefinitions: [String] {
        Self.words(self[.gccPreprocessorDefinitions])
    }

    public var testTargetName: String? { self[.testTargetName] }
    public var testHost: String? { self[.testHost] }
    public var bundleLoader: String? { self[.bundleLoader] }
    public var enableModules: Bool { bool(.clangEnableModules) == true }

    /// `MACH_O_TYPE`: how a target's objects are linked — `staticlib` makes a
    /// framework target a static one, which has no bundle to load at runtime.
    public var machOType: MachOType? { self[.machOType].flatMap(MachOType.init(rawValue:)) }
}

extension Xcode.BuildSettings {
    /// Xcode spells a reference `$(NAME)` or `${NAME}` and allows a modifier:
    /// `$(PRODUCT_NAME:rfc1034identifier)`.
    private static var reference: Regex<(Substring, Substring, Substring?)> {
        /\$[({]([A-Za-z0-9_]+)(?::([A-Za-z0-9_]+))?[)}]/
    }

    private func resolved(_ value: String?, visited: Set<String>) -> String? {
        guard let value else { return nil }

        let matches = value.matches(of: Self.reference)
        guard !matches.isEmpty else { return value }

        var result = value
        for match in matches.reversed() {
            let key = String(match.output.1)
            guard !visited.contains(key), let replacement = resolved(stated(key), visited: visited.union([key])) else {
                continue
            }

            result.replaceSubrange(match.range, with: Self.apply(match.output.2.map(String.init), to: replacement))
        }

        return result
    }

    private enum Modifier: String {
        case rfc1034identifier
        case identifier
        case c99extidentifier
        case lower
        case upper
    }

    private static func apply(_ modifier: String?, to value: String) -> String {
        switch modifier.flatMap(Modifier.init(rawValue:)) {
        case .rfc1034identifier:
            return value.map { character in
                character.isLetter || character.isNumber || character == "." || character == "-"
                    ? String(character)
                    : "-"
            }.joined()
        case .identifier, .c99extidentifier:
            return value.map { character in
                character.isLetter || character.isNumber ? String(character) : "_"
            }.joined()
        case .lower:
            return value.lowercased()
        case .upper:
            return value.uppercased()
        case nil:
            return value
        }
    }
}
