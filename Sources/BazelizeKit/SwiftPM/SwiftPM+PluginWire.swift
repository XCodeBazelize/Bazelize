//
//  SwiftPM+PluginWire.swift
//
//
//  The messages a build tool plugin and its host exchange.
//

import Foundation
import NewCodable

// MARK: - SwiftPM.PluginWire

extension SwiftPM {
    /// What the host sends a plugin and what it says back.
    ///
    /// A plugin is a program that speaks one protocol: length-prefixed JSON over
    /// its standard input and output, carrying enums SwiftPM declares in
    /// `PluginMessages.swift`. Only the part a build tool plugin uses is
    /// mirrored here — the package graph it is given, and the commands it
    /// answers with.
    ///
    /// The protocol belongs to the toolchain, so a message that cannot be
    /// decoded is reported as exactly that rather than read as an absent
    /// command.
    enum PluginWire {
        /// A path, as the wire spells it: a subpath of another path, so a graph
        /// of files repeats no directory.
        struct URLNode: CommonEncodable {
            let baseURLId: Int?
            let subpath: String

            /// An absent parent is left out rather than written as `null`, which
            /// is how SwiftPM's synthesized decoder expects an optional.
            func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
                try encoder.encodeStructFields(count: baseURLId == nil ? 1 : 2) { s throws(CodingError.Encoding) in
                    if let baseURLId { try s.encode(key: "baseURLId", value: baseURLId) }
                    try s.encode(key: "subpath", value: subpath)
                }
            }
        }

        struct Tool: CommonEncodable {
            let path: Int
            let triples: [String]?

            func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
                try encoder.encodeStructFields(count: triples == nil ? 1 : 2) { s throws(CodingError.Encoding) in
                    try s.encode(key: "path", value: path)
                    if let triples { try s.encode(key: "triples", value: triples) }
                }
            }
        }

        @CommonEncodable
        struct File {
            let basePathId: Int
            let name: String
            let type: String
        }

        @CommonEncodable
        struct Target {
            let name: String
            let directoryId: Int
            let dependencies: [Dependency]
            let info: TargetInfo

            enum Dependency: CommonEncodable {
                case target(Int)
                case product(Int)

                func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
                    switch self {
                    case .target(let id):
                        try Keyed("target", Keyed("targetId", id)).encode(to: &encoder)
                    case .product(let id):
                        try Keyed("product", Keyed("productId", id)).encode(to: &encoder)
                    }
                }
            }
        }

        /// What the plugin is told a target is made of.
        ///
        /// Only the kinds a package can hold are spelled out; the shape of each
        /// is SwiftPM's, down to the key names.
        enum TargetInfo: CommonEncodable {
            case swift(module: String, kind: String, sources: [File])
            case clang(module: String, kind: String, sources: [File], publicHeadersDirId: Int?)
            case binary(artifactId: Int)
            case system

            func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
                switch self {
                case .swift(let module, let kind, let sources):
                    try Keyed(
                        "swiftSourceModuleInfo",
                        SwiftInfo(
                            moduleName: module,
                            kind: kind,
                            sourceFiles: sources,
                            compilationConditions: [],
                            linkedLibraries: [],
                            linkedFrameworks: [])).encode(to: &encoder)
                case .clang(let module, let kind, let sources, let headers):
                    try Keyed(
                        "clangSourceModuleInfo",
                        ClangInfo(
                            moduleName: module,
                            kind: kind,
                            sourceFiles: sources,
                            preprocessorDefinitions: [],
                            headerSearchPaths: [],
                            publicHeadersDirId: headers,
                            linkedLibraries: [],
                            linkedFrameworks: [])).encode(to: &encoder)
                case .binary(let artifact):
                    try Keyed(
                        "binaryArtifactInfo",
                        BinaryInfo(
                            kind: Keyed("xcframework", Empty()),
                            origin: Keyed("local", Empty()),
                            artifactId: artifact)).encode(to: &encoder)
                case .system:
                    try Keyed(
                        "systemLibraryInfo",
                        SystemInfo(compilerFlags: [], linkerFlags: [])).encode(to: &encoder)
                }
            }

            @CommonEncodable
            fileprivate struct SwiftInfo {
                let moduleName: String
                let kind: String
                let sourceFiles: [File]
                let compilationConditions: [String]
                let linkedLibraries: [String]
                let linkedFrameworks: [String]
            }

            fileprivate struct ClangInfo: CommonEncodable {
                let moduleName: String
                let kind: String
                let sourceFiles: [File]
                let preprocessorDefinitions: [String]
                let headerSearchPaths: [String]
                let publicHeadersDirId: Int?
                let linkedLibraries: [String]
                let linkedFrameworks: [String]

                func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
                    try encoder.encodeStructFields(count: publicHeadersDirId == nil ? 7 : 8) { s throws(CodingError.Encoding) in
                        try s.encode(key: "moduleName", value: moduleName)
                        try s.encode(key: "kind", value: kind)
                        try s.encode(key: "sourceFiles", value: sourceFiles)
                        try s.encode(key: "preprocessorDefinitions", value: preprocessorDefinitions)
                        try s.encode(key: "headerSearchPaths", value: headerSearchPaths)
                        if let publicHeadersDirId { try s.encode(key: "publicHeadersDirId", value: publicHeadersDirId) }
                        try s.encode(key: "linkedLibraries", value: linkedLibraries)
                        try s.encode(key: "linkedFrameworks", value: linkedFrameworks)
                    }
                }
            }

            @CommonEncodable
            fileprivate struct BinaryInfo {
                let kind: Keyed<Empty>
                let origin: Keyed<Empty>
                let artifactId: Int
            }

            /// The package never names a pkg-config, so that key is never written.
            @CommonEncodable
            fileprivate struct SystemInfo {
                let compilerFlags: [String]
                let linkerFlags: [String]
            }
        }

        @CommonEncodable
        struct Product {
            let name: String
            let targetIds: [Int]
            let info: Info

            enum Info: CommonEncodable {
                case executable(mainTargetId: Int)
                case library

                func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
                    switch self {
                    case .executable(let main):
                        try Keyed("executable", Keyed("mainTargetId", main)).encode(to: &encoder)
                    case .library:
                        try Keyed("library", Keyed("kind", Keyed("automatic", Empty()))).encode(to: &encoder)
                    }
                }
            }
        }

        @CommonEncodable
        struct Package {
            let identity: String
            let displayName: String
            let directoryId: Int
            let origin: Origin
            let toolsVersion: ToolsVersion
            let dependencies: [Dependency]
            let productIds: [Int]
            let targetIds: [Int]

            @CommonEncodable
            struct ToolsVersion {
                let major: Int
                let minor: Int
                let patch: Int
            }

            @CommonEncodable
            struct Dependency {
                let packageId: Int
            }

            /// Where the package came from. A plugin can ask, and one that does
            /// is told the truth: the package under the tool is the root, one in
            /// the project's own repository is local, the rest are checkouts.
            enum Origin: CommonEncodable {
                case root
                case local(pathId: Int)
                case repository(url: String, displayVersion: String, revision: String)

                func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
                    switch self {
                    case .root:
                        try Keyed("root", Empty()).encode(to: &encoder)
                    case .local(let path):
                        try Keyed("local", Keyed("path", path)).encode(to: &encoder)
                    case .repository(let url, let version, let revision):
                        try Keyed(
                            "repository",
                            Repository(url: url, displayVersion: version, scmRevision: revision)).encode(to: &encoder)
                    }
                }

                @CommonEncodable
                fileprivate struct Repository {
                    let url: String
                    let displayVersion: String
                    let scmRevision: String
                }
            }
        }

        /// The whole graph, as one message's worth of it.
        @CommonEncodable
        struct InputContext {
            let paths: [URLNode]
            let targets: [Target]
            let products: [Product]
            let packages: [Package]
            let xcodeTargets: [String]
            let xcodeProjects: [String]
            let pluginWorkDirId: Int
            let toolSearchDirIds: [Int]
            let accessibleTools: [String: Tool]
        }

        /// `createBuildToolCommands`, the only thing the host asks of a build
        /// tool plugin.
        struct Request: CommonEncodable {
            let context: InputContext
            let rootPackageId: Int
            let targetId: Int
            let pluginGeneratedSources: [Int]
            let pluginGeneratedResources: [Int]

            func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
                try Keyed("createBuildToolCommands", Body(self)).encode(to: &encoder)
            }

            @CommonEncodable
            fileprivate struct Body {
                let context: InputContext
                let rootPackageId: Int
                let targetId: Int
                let pluginGeneratedSources: [Int]
                let pluginGeneratedResources: [Int]

                init(_ request: Request) {
                    context = request.context
                    rootPackageId = request.rootPackageId
                    targetId = request.targetId
                    pluginGeneratedSources = request.pluginGeneratedSources
                    pluginGeneratedResources = request.pluginGeneratedResources
                }
            }
        }

        /// `performCommand`, what a command plugin is asked.
        ///
        /// The arguments are whatever the user typed after the verb, which the
        /// host fills in when it runs: the request is written once, at
        /// generation, and a command is run with different arguments every
        /// time.
        struct CommandRequest: CommonEncodable {
            let context: InputContext
            let rootPackageId: Int

            func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
                try Keyed("performCommand", Body(self)).encode(to: &encoder)
            }

            @CommonEncodable
            fileprivate struct Body {
                let context: InputContext
                let rootPackageId: Int
                let arguments: [String]

                init(_ request: CommandRequest) {
                    context = request.context
                    rootPackageId = request.rootPackageId
                    arguments = []
                }
            }
        }

        /// The bytes a plugin reads: compact JSON, with slashes escaped as
        /// SwiftPM's own encoder writes them.
        static func encode(_ message: some CommonEncodable) throws -> Data {
            let bytes = try NewJSONEncoder().encode(message)
            return bytes.span.withUnsafeBufferPointer { Data($0) }
        }

        /// An object holding one member: how an enum case with a payload, and
        /// the one-key objects around it, are spelled.
        fileprivate struct Keyed<Value: CommonEncodable>: CommonEncodable {
            let key: String
            let value: Value

            init(_ key: String, _ value: Value) {
                self.key = key
                self.value = value
            }

            func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
                try encoder.encodeStructFields(count: 1) { s throws(CodingError.Encoding) in
                    try s.encode(key: key, value: value)
                }
            }
        }

        /// `{}`.
        fileprivate struct Empty: CommonEncodable {
            func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
                try encoder.encodeStructFields(count: 0) { _ throws(CodingError.Encoding) in }
            }
        }
    }
}

// MARK: - SwiftPM.PluginError

extension SwiftPM {
    enum PluginError: Error, CustomStringConvertible {
        /// The toolchain's protocol is not the one mirrored here.
        case undecodable(String)

        var description: String {
            switch self {
            case .undecodable(let reason):
                return "the plugin protocol of this toolchain is not the one bazelize speaks: \(reason)"
            }
        }
    }
}
