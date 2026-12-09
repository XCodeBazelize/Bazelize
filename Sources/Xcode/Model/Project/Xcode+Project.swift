import BasicContainers
import Foundation
import NewCodable
import PathKit

// MARK: - Xcode.Project

extension Xcode {
    /// The loaded project, and the sole owner of its targets.
    public struct Project: ~Copyable {
        public let name: String
        public let workspacePath: String
        public let projectPath: String
        public let preferConfig: String?
        public let configs: [String: BuildSettings]
        public let packages: Packages
        /// Targets in the project's declaration order. Read them in place
        /// through the subscript or `forEachTarget`; a target is never copied.
        public let targets: UniqueArray<Target>

        package init(
            name: String,
            workspacePath: String,
            projectPath: String,
            preferConfig: String?,
            configs: [String: BuildSettings],
            packages: Packages,
            targets: consuming UniqueArray<Target>)
        {
            self.name = name
            self.workspacePath = workspacePath
            self.projectPath = projectPath
            self.preferConfig = preferConfig
            self.configs = configs
            self.packages = packages
            self.targets = targets
        }

        /// The `Package.swift` a path names, directly or as its directory.
        package static func manifest(at path: Path) -> Path? {
            if path.lastComponent == "Package.swift", path.exists { return path }

            let manifest = path + "Package.swift"
            return manifest.exists ? manifest : nil
        }

        /// A Swift package on its own, described as a project with no targets of its
        /// own.
        ///
        /// Everything a package needs is already generated for a package a project
        /// depends on: the rules live under `Packages/`, reached by product labels.
        /// A package given directly is the same thing — the one local package of a
        /// project that has nothing else in it — so nothing else has to know the
        /// input was a manifest.
        package static func package(at manifest: Path) -> Self {
            let root = manifest.parent().absolute()

            return .init(
                name: root.lastComponent,
                workspacePath: root.string,
                projectPath: (root + manifest.lastComponent).string,
                preferConfig: nil,
                configs: [:],
                packages: .init(
                    remote: [],
                    local: [.init(name: root.lastComponent, relativePath: ".")]),
                targets: .init())
        }
    }
}

extension Xcode.Project {
    /// The package that was handed to bazelize, when the input was a manifest
    /// rather than an `.xcodeproj`.
    public var packageRoot: Path? {
        let path = Path(projectPath)
        guard path.lastComponent == "Package.swift" else { return nil }
        return path.parent()
    }

    public var config: [String: Xcode.BuildSettings]? {
        configs
    }

    public var workspaceRoot: Path {
        Path(workspacePath)
    }

    /// The directory of the local package that declares a product, for the
    /// products Xcode references without naming their package.
    public var localPackageDirectoryByProduct: [String: String] {
        var result: [String: String] = [:]

        for package in packages.local {
            let packagePath = workspaceRoot + package.relativePath
            let manifest = packagePath + "Package.swift"
            guard let content = try? String(contentsOfFile: manifest.string, encoding: .utf8) else { continue }

            let directory = Path(package.relativePath).lastComponent
            for product in content.swiftPackageProductNames {
                result[product] = directory
            }
        }

        return result
    }

    public var localPackagePathByProduct: [String: String] {
        var result: [String: String] = [:]

        forEachTarget { target in
            for product in target.dependencies.packageProducts {
                if let packagePath = product.packagePath {
                    result[product.productName] = packagePath
                }
            }
        }

        return result
    }
}

// MARK: - Borrowing access

extension Xcode.Project {
    public var targetNames: [String] {
        mapTargets { $0.name }
    }

    public func forEachTarget<E: Error>(_ body: (borrowing Xcode.Target) throws(E) -> Void) throws(E) {
        for index in targets.indices {
            try body(targets[index])
        }
    }

    public func mapTargets<T, E: Error>(_ transform: (borrowing Xcode.Target) throws(E) -> T) throws(E) -> [T] {
        var result: [T] = []
        result.reserveCapacity(targets.count)
        for index in targets.indices {
            try result.append(transform(targets[index]))
        }
        return result
    }

    /// The position of the first target with this name.
    public func targetIndex(named name: String) -> Int? {
        targets.indices.first { targets[$0].name == name }
    }

    /// Lends the first target with this name to `body`.
    public func withTarget<R, E: Error>(
        named name: String,
        _ body: (borrowing Xcode.Target) throws(E) -> R) throws(E)
        -> R?
    {
        guard let index = targetIndex(named: name) else { return nil }
        return try body(targets[index])
    }
}

// MARK: - Xcode.Project + CommonEncodable

extension Xcode.Project: CommonEncodable {
    /// Borrows every target in place: the project owns them and they are
    /// noncopyable.
    public func encode(to encoder: inout some CommonEncoder & ~Copyable & ~Escapable) throws(CodingError.Encoding) {
        try encoder.encodeStructFields(count: nil) { s throws(CodingError.Encoding) in
            try s.encode(key: "configs") { e throws(CodingError.Encoding) in
                try e.encodeSortedDictionary(configs)
            }
            try s.encode(key: "name", value: name)
            try s.encode(key: "packages", value: packages)
            if let preferConfig { try s.encode(key: "preferConfig", value: preferConfig) }
            try s.encode(key: "projectPath", value: projectPath)
            try s.encode(key: "targets") { e throws(CodingError.Encoding) in
                try e.encodeArray(elementCount: targets.count) { a throws(CodingError.Encoding) in
                    for index in targets.indices {
                        try a.encode(targets[index])
                    }
                }
            }
            try s.encode(key: "workspacePath", value: workspacePath)
        }
    }

    /// The project as the pretty-printed JSON `bazelize dump` prints, with keys
    /// sorted and slashes left unescaped.
    public func jsonString() throws(CodingError.Encoding) -> String {
        let encoder = NewJSONEncoder(options: .init(withoutEscapingSlashes: true))
        let compact = try encoder.encode(self) { bytes throws(CodingError.Encoding) in
            bytes.withUnsafeBytes { Array($0) }
        }
        return PrettyJSON.format(compact)
    }
}

extension String {
    package var swiftPackageProductNames: [String] {
        matches(of: /\.library\s*\(\s*name:\s*"([^"]+)"/).map { String($0.output.1) }
    }
}
