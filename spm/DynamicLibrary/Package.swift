// swift-tools-version: 6.0

import PackageDescription

/// Consumes a dynamic library product from a local package.
let package = Package(
    name: "DynamicLibrary",
    products: [
        .executable(name: "dynamic-probe", targets: ["Probe"]),
    ],
    dependencies: [
        .package(path: "Dynamic"),
    ],
    targets: [
        .executableTarget(
            name: "Probe",
            dependencies: [
                .product(name: "GreeterKit", package: "Dynamic"),
            ]),
        .testTarget(
            name: "DynamicLibraryTests",
            dependencies: [
                .product(name: "GreeterKit", package: "Dynamic"),
            ]),
    ])
