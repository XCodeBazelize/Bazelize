// swift-tools-version: 6.0

import PackageDescription

/// `.embedInCode`: the one resource rule that produces no bundle at all — the
/// file's bytes become a generated source the target compiles.
let package = Package(
    name: "TargetEmbed",
    products: [
        .library(name: "TargetEmbed", targets: ["TargetEmbed"]),
    ],
    targets: [
        .target(
            name: "TargetEmbed",
            resources: [
                .embedInCode("Embedded/greeting.txt"),
            ]),
        .testTarget(
            name: "TargetEmbedTests",
            dependencies: ["TargetEmbed"]),
    ])
