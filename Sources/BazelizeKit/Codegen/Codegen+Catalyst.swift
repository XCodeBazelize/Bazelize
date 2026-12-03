import BazelRules
import Foundation
import Starlark
import Util
import Xcode

extension Target {
    /// Whether the target is also built for Mac Catalyst (`SUPPORTS_MACCATALYST`).
    var supportsMacCatalyst: Bool {
        prefer(\.platform.supportsMacCatalyst) ?? false
    }

    /// A target whose only device family is the Mac, which is how Xcode spells
    /// a Catalyst-only target. There is nothing for an iOS rule to build.
    var isMacCatalystOnly: Bool {
        supportsMacCatalyst && prefer(\.platform.deviceFamily) == [.mac]
    }

    /// The macOS release a Catalyst deployment target (an iOS version) is.
    ///
    /// Only the bundle's `LSMinimumSystemVersion` reads it: what the code is
    /// compiled for is the iOS version in the `macabi` triple.
    static func catalystMacOSVersion(iOS version: String) -> String {
        let parts = version.split(separator: ".").map { Int($0) ?? 0 }
        guard let major = parts.first else { return "10.15" }

        let minor = parts.dropFirst().first ?? 0
        switch major {
        case ..<14: return "10.15"
        case 14 ... 18: return "\(major - 3).\(minor)"
        default: return "\(major).\(minor)"
        }
    }

    /// `<name>_maccatalyst`: the application built the way Catalyst builds an
    /// iOS one, next to the iOS rule.
    ///
    /// It is a `macos_application` over the target's own library, so it has
    /// the sources and resources the iOS rule has; what it cannot carry is what
    /// rules_apple only embeds in an iOS bundle.
    func generateCatalystApplication(_ builder: CodeBuilder, _ kit: Kit) {
        guard supportsMacCatalyst, let iOS = prefer(\.platform.iOS) else { return }

        let embedded = embeddedExtensions(project: kit.project) + embeddedFrameworks(project: kit.project)
        if !embedded.isEmpty {
            kit.note("""
            \(name)_maccatalyst leaves out what \(name) embeds (\(embedded.count) extension or framework \
            products): rules_apple embeds an iOS framework or extension only in an iOS bundle.
            """)
        }

        let application = "\(name)_maccatalyst_application"
        builder.call(
            Rules.Apple.MacOS.Rule.macos_application(
                name: application,
                additional_contents: additionalContents(project: kit.project),
                app_icons: appIcons(project: kit.project),
                bundle_id: bundleIdentifier(project: kit.project),
                bundle_name: name,
                deps: .build {
                    ":\(name)_library"
                    linkedFrameworks(project: kit.project)
                },
                entitlements: entitlementsLabel(project: kit.project),
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: Self.catalystMacOSVersion(iOS: iOS),
                resources: .build {
                    bundleResources(project: kit.project)
                },
                strings: .build {
                    if !allStrings.isEmpty {
                        ":Strings"
                    }
                },
                tags: manual,
                visibility: .private))
        builder.call(
            Rules.Workspace.Rule.maccatalyst_application(
                name: "\(name)_maccatalyst",
                app: .named(":\(application)"),
                ios_version: iOS,
                visibility: .public))
    }

    /// `<name>_maccatalyst`: the unit test, run as a Catalyst process.
    func generateCatalystUnitTest(_ builder: CodeBuilder, _: Kit) {
        guard supportsMacCatalyst, let iOS = prefer(\.platform.iOS) else { return }

        let bundle = "\(name)_maccatalyst_bundle"
        builder.call(
            Rules.Apple.MacOS.Rule.macos_unit_test(
                name: bundle,
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: Self.catalystMacOSVersion(iOS: iOS),
                tags: manual,
                visibility: .private))
        builder.call(
            Rules.Workspace.Rule.maccatalyst_unit_test(
                name: "\(name)_maccatalyst",
                bundle: .named(":\(bundle).__internal__.__test_bundle"),
                ios_version: iOS,
                visibility: .public))
    }
}
