import Foundation
import NewCodable
import PathKit
import Xcode

// MARK: - ProductTypePreflight

/// XcodeProj knows a fixed list of product types: a `project.pbxproj` naming
/// another fails to decode, and a JSON `project.xcproj` reads it as none. Either
/// way the identifier would be lost before anything could name it, so the ones
/// bazelize rejects on purpose are read from the project file first.
enum ProductTypePreflight {
    /// Throws for the first target whose product type is one bazelize rejects: in the
    /// order a JSON project lists its targets, by name for a property list. A project
    /// without a project file is left for XcodeProj to report.
    static func check(projectAt path: Path) throws {
        let targets: [(name: String, productType: String)]
        if let pbxproj = path.glob("*.pbxproj").first {
            targets = try pbxprojTargets(pbxproj)
        } else if let xcproj = path.glob("*.xcproj").first {
            targets = try xcprojTargets(xcproj)
        } else {
            return
        }

        for (name, productType) in targets {
            if let unsupported = Xcode.UnsupportedProductType(target: name, productType: productType) {
                throw unsupported
            }
        }
    }

    // MARK: Private

    /// Xcode 27's JSON project: `targets` is an array of objects with a `name`.
    /// A product type under `com.apple.product-type.` is written without that
    /// prefix as `product-type`; any other is written whole as
    /// `full-product-type`.
    @CommonDecodable
    struct JSONProject {
        @CommonDecodable
        struct Target {
            let name: String
            @CodingKey("product-type") let abbreviatedProductType: String?
            @CodingKey("full-product-type") let fullProductType: String?
        }

        let targets: [Target]?
    }

    private static let abbreviatedProductTypePrefix = "com.apple.product-type."

    private static func xcprojTargets(_ file: Path) throws -> [(name: String, productType: String)] {
        let data = try Data(contentsOf: file.url)
        let project = try NewJSONDecoder().decode(JSONProject.self, from: data.bytes)
        return (project.targets ?? []).compactMap { target in
            let productType = target.abbreviatedProductType.map { abbreviatedProductTypePrefix + $0 }
                ?? target.fullProductType
            return productType.map { (target.name, $0) }
        }
    }

    /// The property list `project.pbxproj` is: every native target is an object
    /// whose `isa` says so. Objects come in no stable order, so they are sorted by
    /// name to make the first one named the same on every run.
    private static func pbxprojTargets(_ file: Path) throws -> [(name: String, productType: String)] {
        let data = try Data(contentsOf: file.url)
        let root = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        let objects = (root as? [String: Any])?["objects"] as? [String: Any] ?? [:]
        return objects.values
            .compactMap { $0 as? [String: Any] }
            .compactMap { object in
                guard
                    object["isa"] as? String == "PBXNativeTarget",
                    let name = object["name"] as? String,
                    let productType = object["productType"] as? String
                else { return nil }
                return (name, productType)
            }
            .sorted { $0.name < $1.name }
    }
}
