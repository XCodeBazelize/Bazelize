extension Target {
    func generateFrameworkProduct(_ builder: CodeBuilder, _ kit: Kit) throws {
        if isStaticFramework {
            generateStaticFrameworkCode(builder, kit)
        } else {
            // Modern framework rules collect localized strings through resources.
            generateStrings(builder, kit)
            try generateFrameworkCode(builder, kit)
        }
    }

    func generateFrameworkCode(_ builder: CodeBuilder, _ kit: Kit) throws {
        switch platformSDK {
        case .macOS: buildMacFramework(builder, kit)
        case .tvOS: buildTVFramework(builder, kit)
        case .watchOS: buildWatchFramework(builder, kit)
        case .visionOS: throw UnsupportedTarget.visionOSFramework(target: name)
        default: buildIOSFramework(builder, kit)
        }
    }

    private func buildIOSFramework(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.IOS.Rule.ios_framework(
                name: name,
                bundle_id: bundleIdentifier(project: kit.project),
                /// Only the target's own code: a sibling framework is linked through
                /// its library, never nested inside this bundle.
                deps: .build {
                    ":\(name)_library"
                },
                extension_safe: selectedSettings[.applicationExtensionAPIOnly].map { $0 == "YES" },
                families: deviceFamilies,
                hdrs: .build { exportedHeaders },
                generate_linkmap: generateLinkmap,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .iOS),
                resources: .build {
                    bundleResources(project: kit.project)
                    if !allStrings.isEmpty { ":Strings" }
                },
                visibility: .public))
    }

    private func buildMacFramework(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.MacOS.Rule.macos_framework(
                name: name,
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build {
                    ":\(name)_library"
                },
                extension_safe: selectedSettings[.applicationExtensionAPIOnly].map { $0 == "YES" },
                families: deviceFamilies,
                hdrs: .build { exportedHeaders },
                generate_linkmap: generateLinkmap,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .macOS),
                resources: .build {
                    bundleResources(project: kit.project)
                    if !allStrings.isEmpty { ":Strings" }
                },
                visibility: .public))
    }

    private func buildTVFramework(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.TVOS.Rule.tvos_framework(
                name: name,
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build { ":\(name)_library" },
                extension_safe: selectedSettings[.applicationExtensionAPIOnly].map { $0 == "YES" },
                families: deviceFamilies,
                hdrs: .build { exportedHeaders },
                generate_linkmap: generateLinkmap,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .tvOS),
                resources: .build {
                    bundleResources(project: kit.project)
                    if !allStrings.isEmpty { ":Strings" }
                },
                visibility: .public))
    }

    private func buildWatchFramework(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.WatchOS.Rule.watchos_framework(
                name: name,
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build { ":\(name)_library" },
                // watchOS applications and extensions require extension-safe frameworks.
                extension_safe: true,
                families: deviceFamilies,
                hdrs: .build { exportedHeaders },
                generate_linkmap: generateLinkmap,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .watchOS),
                resources: .build {
                    bundleResources(project: kit.project)
                    if !allStrings.isEmpty { ":Strings" }
                },
                visibility: .public))
    }
}
