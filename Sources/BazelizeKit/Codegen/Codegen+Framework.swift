extension Target {
    func generateFrameworkProduct(_ builder: CodeBuilder, _ kit: Kit) throws {
        if isStaticFramework {
            generateStaticFrameworkCode(builder, kit)
        } else {
            generateStrings(builder, kit)
            try generateFrameworkCode(builder, kit)
        }
    }

    func generateFrameworkCode(_ builder: CodeBuilder, _ kit: Kit) throws {
        switch platformSDK {
        case .macOS: buildMacFramework(builder, kit)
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
                families: deviceFamilies,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .iOS),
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
                minimum_os_version: kit.minimumOS(for: self, platform: .macOS),
                resources: .build {
                    bundleResources(project: kit.project)
                },
                visibility: .public))
    }
}
