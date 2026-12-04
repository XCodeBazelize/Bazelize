// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Dynamic",
    products: [
        /// SwiftPM links this into `libGreeterKit.dylib` for whoever depends
        /// on the product; the same target under an automatic product would be
        /// compiled into its consumer.
        .library(name: "GreeterKit", type: .dynamic, targets: ["Greeter"]),
    ],
    targets: [
        .target(name: "Greeter"),
    ])
