extension Target {
    func generateFrameworkProduct(_ builder: CodeBuilder, _ kit: Kit) {
        if isStaticFramework {
            generateStaticFrameworkCode(builder, kit)
        } else {
            generateStrings(builder, kit)
            generateFrameworkCode(builder, kit)
        }
    }

    func generateFrameworkCode(_ builder: CodeBuilder, _ kit: Kit) {
        switch platformSDK {
        case .macOS: buildMacFramework(builder, kit)
        case .visionOS: buildVisionFramework(builder, kit)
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
                families: deviceFamilies,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: prefer(\.platform.iOS),
                resources: .build {
                    bundleResources(project: kit.project)
                },
                strings: .build {
                    if !allStrings.isEmpty {
                        ":Strings"
                    }
                },
                visibility: .public))
    }

    private func buildVisionFramework(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.VisionOS.Rule.visionos_framework(
                name: name,
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build {
                    ":\(name)_library"
                },
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: prefer(\.platform.visionOS),
                resources: .build {
                    bundleResources(project: kit.project)
                },
                strings: .build {
                    if !allStrings.isEmpty {
                        ":Strings"
                    }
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
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: prefer(\.platform.macOS),
                resources: .build {
                    bundleResources(project: kit.project)
                },
                visibility: .public))
    }
}
