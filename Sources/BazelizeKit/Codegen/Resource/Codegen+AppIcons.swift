import Foundation
import PathKit
import Starlark
import Util
import Xcode

// MARK: - AppIconSelection

/// The icons an application hands to its rule's `app_icons`, and the one of them
/// the bundle shows by default.
struct AppIconSelection {
    /// `ASSETCATALOG_COMPILER_APPICON_NAME`.
    let primary: String
    /// Directory globs, in the order primary first, then alternates by name.
    let patterns: [String]
    /// The primary is the only icon and comes from a legacy asset catalog:
    /// the rule needs no alternate-icon selector.
    let isLegacyPrimaryOnly: Bool

    var appIcons: Starlark.Value {
        Starlark.glob(patterns)
    }

    var primaryAppIcon: Starlark.Value? {
        isLegacyPrimaryOnly ? nil : .string(primary)
    }
}

extension Target {
    /// `app_icons` globs would fail analysis on a catalog without the icon set
    /// (`glob` disallows empty matches), and targets commonly carry several
    /// catalogs — SwiftUI previews add one — so only icons found on disk are named.
    ///
    /// - The primary is `ASSETCATALOG_COMPILER_APPICON_NAME`: an Icon Composer
    ///   `.icon` of that name wherever the target keeps it, plus a same-named
    ///   `.appiconset` when provided for older deployment targets.
    /// - Alternates are the names in `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`
    ///   and, when `ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS` is `YES`,
    ///   every other icon the target owns. Absent and explicitly empty or `NO` both
    ///   select none.
    /// - macOS and watchOS keep the primary alone; their rules do not accept
    ///   an alternate-icon selector.
    func appIconSelection(project: borrowing Project, platform: SDK? = nil) -> AppIconSelection? {
        guard let primary = prefer(\.assetCatalog.appIconName) else { return nil }

        let workspace = Path(project.workspacePath)
        func onDisk(_ label: String) -> Path {
            workspace + (label.delete(prefix: "Sources/") ?? label)
        }

        let platform = platform ?? platformSDK
        let supportsAlternates = platform == .auto || platform == .iOS || platform == .tvOS || platform == .visionOS
        let supportsComposer = platform == .auto || platform == .iOS || platform == .macOS || platform == .watchOS
        let catalogKind = switch platform {
        case .tvOS: "brandassets"
        case .visionOS: "solidimagestack"
        default: "appiconset"
        }
        var composerIcons: [String: String] = [:]
        for label in resources where supportsComposer && label.hasSuffix(".icon") && onDisk(label).isDirectory {
            let name = Path(label).lastComponentWithoutExtension
            if composerIcons[name] == nil { composerIcons[name] = label }
        }

        var catalogIcons: [String: [String]] = [:]
        for catalog in assets {
            let sets = (try? onDisk(catalog).children()) ?? []
            for set in sets where set.extension == catalogKind && set.isDirectory {
                catalogIcons[set.lastComponentWithoutExtension, default: []].append(catalog)
            }
        }

        func patterns(for name: String) -> [String] {
            let composer = composerIcons[name].map { ["\($0)/**"] } ?? []
            let legacy = (catalogIcons[name] ?? []).map { "\($0)/\(name).\(catalogKind)/**" }
            return composer + legacy
        }

        let primaryPatterns = patterns(for: primary)
        guard !primaryPatterns.isEmpty else { return nil }

        var alternates: [String] = []
        if supportsAlternates {
            if prefer(\.assetCatalog.includeAllAppIconAssets) == true {
                alternates += composerIcons.keys
                alternates += catalogIcons.keys
            }
            alternates += prefer(\.assetCatalog.alternateAppIconNames) ?? []
        }
        let alternatePatterns = Set(alternates).subtracting([primary]).sorted().flatMap(patterns(for:))

        return AppIconSelection(
            primary: primary,
            patterns: primaryPatterns + alternatePatterns,
            isLegacyPrimaryOnly: composerIcons[primary] == nil && alternatePatterns.isEmpty)
    }

    func appIcons(project: borrowing Project) -> Starlark.Value? {
        appIconSelection(project: project)?.appIcons
    }
}
