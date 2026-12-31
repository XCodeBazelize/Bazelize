// swift-tools-version:6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Bazelize",
    /// swift-serialization, which replaces Foundation's `Codable` for every JSON
    /// Bazelize reads or writes, needs macOS 27. That also covers `Xcode.Target`
    /// living in swift-collections' `UniqueArray`, whose `libswiftCompatibilitySpan`
    /// macOS ships from 26 on.
    platforms: [
        .macOS("27"),
    ],
    products: [
        .executable(name: "bazelize", targets: ["Bazelize"]),
    ],
    dependencies: [
        // Dependencies declare other packages that this package depends on.

        .package(url: "https://github.com/tuist/XcodeProj", from: "9.17.8"),
        .package(url: "https://github.com/jpsim/Yams", from: "6.2.2"),
        .package(url: "https://github.com/kylef/PathKit", from: "1.0.1"),
        .package(url: "https://github.com/apple/swift-collections", from: "1.7.5"),

        .package(url: "https://github.com/swiftlang/swift-subprocess", from: "1.0.0"),
        /// Already in the graph through swift-subprocess: `FilePath` comes from
        /// Apple's `System` on Darwin and from `SystemPackage` elsewhere.
        .package(url: "https://github.com/apple/swift-system", from: "1.8.1"),

        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.8.2"),

        .package(url: "https://github.com/swiftlang/swift-serialization", from: "0.0.1"),
        /// Already in the graph through swift-serialization, and pinned to its
        /// range: App Intents detection parses the project's Swift sources.
        .package(url: "https://github.com/swiftlang/swift-syntax", "604.0.0"..<"700.0.0"),
    ],
    targets: [
        // Targets are the basic building blocks of a package. A target can define a module or a test suite.
        // Targets can depend on other targets in this package, and on products in packages this package depends on.
        .executableTarget(
            name: "Bazelize",
            dependencies: [
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                "PathKit",
                "BazelizeKit",
                "Xcode",
                "XcodeLoader",
                .product(name: "NewCodable", package: "swift-serialization"),
            ]),
        .executableTarget(
            name: "RepoEnumGenerator",
            dependencies: [
                "RepoEnumCore",
                "Commands",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]),

        .target(
            name: "BazelRules",
            dependencies: [
                "Starlark",
            ]),
        .testTarget(
            name: "BazelRulesTests",
            dependencies: ["BazelRules"]),
        .target(
            name: "Starlark",
            dependencies: [
                "Util",
            ]),
        .testTarget(
            name: "StarlarkTests",
            dependencies: ["Starlark"]),

        .target(
            name: "BazelizeKit",
            dependencies: [
                "Yams",
                "PathKit",

                "BazelRules",
                "Commands",
                "Xcode",
                "XcodeLoader",
                "SwiftPM",
                "SwiftPMLoader",
                "Util",
                "Starlark",
                .product(name: "NewCodable", package: "swift-serialization"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ],
            resources: [
                .embedInCode("Resources/apple_simulator_test.bzl"),
                .embedInCode("Resources/plugin_host.swift"),
                .embedInCode("Resources/dynamic_library.bzl"),
                .embedInCode("Resources/swiftpm_resource_bundle.bzl"),
                .embedInCode("Resources/swiftpm_plugin_tools.bzl"),
            ]),
        .testTarget(
            name: "BazelizeKitTests",
            dependencies: [
                "BazelizeKit",
                "BazelRules",
                "PathKit",
                "Starlark",
                .product(name: "NewCodable", package: "swift-serialization"),
            ]),
        .target(
            name: "Commands",
            dependencies: [
                "PathKit",
                "Util",
                .product(name: "Subprocess", package: "swift-subprocess"),
                .product(name: "SystemPackage", package: "swift-system", condition: .when(platforms: [.linux])),
            ]),
        .target(
            name: "RepoEnumCore",
            dependencies: [
                "Yams",
                .product(name: "NewCodable", package: "swift-serialization"),
            ]),

        .target(
            name: "Util",
            dependencies: [
                "Yams",
                "PathKit",
            ]),
        .testTarget(
            name: "UtilTests",
            dependencies: ["Util"]),

        .target(
            name: "SwiftPM",
            dependencies: [
                "PathKit",
                .product(name: "NewCodable", package: "swift-serialization"),
            ]),
        .target(
            name: "SwiftPMLoader",
            dependencies: [
                "Commands",
                "PathKit",
                "SwiftPM",
                "Util",
                "Xcode",
                .product(name: "NewCodable", package: "swift-serialization"),
            ]),

        .target(
            name: "Xcode",
            dependencies: [
                "PathKit",
                "Util",

                .product(name: "BasicContainers", package: "swift-collections"),
                .product(name: "NewCodable", package: "swift-serialization"),
            ]),
        .target(
            name: "XcodeLoader",
            dependencies: [
                "Commands",
                "Xcode",
                "PathKit",
                "Util",

                .product(name: "BasicContainers", package: "swift-collections"),
                .product(name: "XcodeProj", package: "XcodeProj"),
                .product(name: "NewCodable", package: "swift-serialization"),
            ]),
        .testTarget(
            name: "XcodeTests",
            dependencies: [
                "Xcode",
                "XcodeLoader",
                "BazelizeKit",
                "SwiftPMLoader",
                "Util",
                .product(name: "NewCodable", package: "swift-serialization"),
            ]),
        .testTarget(
            name: "RepoEnumCoreTests",
            dependencies: ["RepoEnumCore"]),
    ])
