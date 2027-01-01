import Util
extension Target {
    // MARK: Internal

    func generateApplicationCode(_ builder: CodeBuilder, _ kit: Kit) throws {
        switch platformSDK {
        case .iOS:
            if !isMacCatalystOnly { buildIOS(builder, kit) }
            try generateCatalystApplication(builder, kit)
            generateVisionApplication(builder, kit)
        case .macOS: buildMac(builder, kit)
        case .tvOS: buildTV(builder, kit)
        case .watchOS: buildWatch(builder, kit)
        case .visionOS: buildVision(builder, kit, name: name)
        case .auto:
            /// No SDK of its own: the device families the project targets are what
            /// is left to read the platform from.
            guard let family = prefer(\.platform.deviceFamily), family.contains(.iphone) else {
                throw UnsupportedTarget.applicationPlatform(target: name, sdk: platformSDK?.rawValue)
            }
            buildIOS(builder, kit)
            generateVisionApplication(builder, kit)
        default:
            throw UnsupportedTarget.applicationPlatform(target: name, sdk: platformSDK?.rawValue)
        }
    }

    func generateCommandLineApplicationCode(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.MacOS.Rule.macos_command_line_application(
                name: name,
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build {
                    ":\(name)_library"
                },
                generate_linkmap: generateLinkmap,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .macOS),
                visibility: .public))
    }

    // MARK: Private

    /// A native visionOS application, or the visionOS variant of a multiplatform
    /// one, which `generateVisionApplication` names `<name>_visionos`.
    func buildVision(_ builder: CodeBuilder, _ kit: Kit, name ruleName: String) {
        let icons = appIconSelection(project: kit.project, platform: .visionOS)
        builder.call(
            Rules.Apple.VisionOS.Rule.visionos_application(
                name: ruleName,
                app_icons: icons?.appIcons,
                primary_app_icon: icons?.primaryAppIcon,
                bundle_id: bundleIdentifier(project: kit.project),
                bundle_name: ruleName == name ? nil : name,
                deps: .build {
                    ":\(name)_library"
                    linkedFrameworks(project: kit.project)
                },
                entitlements: entitlementsLabel(project: kit.project),
                extensions: ruleName == name ? embeddedExtensions(project: kit.project) : nil,
                frameworks: ruleName == name ? embeddedFrameworks(project: kit.project) : nil,
                families: prefer(\.platform.deviceFamily)?.filter { $0 == .applevision }.map(\.code),
                generate_linkmap: generateLinkmap,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .visionOS),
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

    private func buildWatch(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.WatchOS.Rule.watchos_application(
                name: name,
                app_icons: appIcons(project: kit.project),
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build {
                    ":\(name)_library"
                    linkedFrameworks(project: kit.project)
                },
                entitlements: entitlementsLabel(project: kit.project),
                extensions: embeddedExtensions(project: kit.project),
                families: deviceFamilies,
                frameworks: embeddedFrameworks(project: kit.project),
                generate_linkmap: generateLinkmap,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .watchOS),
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

    private func buildIOS(_ builder: CodeBuilder, _ kit: Kit) {
        let icons = appIconSelection(project: kit.project)
        let watchApplication = embeddedWatchApplication(project: kit.project, kit)
        builder.call(
            Rules.Apple.IOS.Rule.ios_application(
                name: name,
                app_icons: icons?.appIcons,
                primary_app_icon: icons?.primaryAppIcon,
                app_clips: embeddedAppClips(project: kit.project),
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build {
                    ":\(name)_library"
                    linkedFrameworks(project: kit.project)
                },
                entitlements: entitlementsLabel(project: kit.project),
                extensions: embeddedExtensions(project: kit.project),
                frameworks: embeddedFrameworks(project: kit.project),
                families: deviceFamilies,
                generate_linkmap: generateLinkmap,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                // "launch_storyboard" => ":Base.lproj/LaunchScreen.storyboard"
                minimum_os_version: kit.minimumOS(for: self, platform: .iOS),
                resources: .build {
                    bundleResources(project: kit.project)
                },
                sdk_frameworks: frameworksSDK,
                strings: .build {
                    if !allStrings.isEmpty {
                        ":Strings"
                    }
                },
                visibility: .public,
                watch_application: watchApplication))
    }

    private func buildMac(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.MacOS.Rule.macos_application(
                name: name,
                additional_contents: additionalContents(project: kit.project),
                app_icons: appIcons(project: kit.project),
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build {
                    ":\(name)_library"
                },
                entitlements: entitlementsLabel(project: kit.project),
                extensions: embeddedExtensions(project: kit.project),
                frameworks: embeddedFrameworks(project: kit.project),
                families: deviceFamilies,
                generate_linkmap: generateLinkmap,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .macOS),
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

    private func buildTV(_ builder: CodeBuilder, _ kit: Kit) {
        let icons = appIconSelection(project: kit.project)
        builder.call(
            Rules.Apple.TVOS.Rule.tvos_application(
                name: name,
                app_icons: icons?.appIcons,
                primary_app_icon: icons?.primaryAppIcon,
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build {
                    ":\(name)_library"
                    linkedFrameworks(project: kit.project)
                },
                entitlements: entitlementsLabel(project: kit.project),
                extensions: embeddedExtensions(project: kit.project),
                families: deviceFamilies,
                frameworks: embeddedFrameworks(project: kit.project),
                generate_linkmap: generateLinkmap,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .tvOS),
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

    /// An App Clip: an application of its own that its parent embeds in
    /// `AppClips`.
    func generateAppClip(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.IOS.Rule.ios_app_clip(
                name: name,
                bundle_id: bundleIdentifier(project: kit.project),
                deps: .build {
                    ":\(name)_library"
                    linkedFrameworks(project: kit.project)
                },
                entitlements: entitlementsLabel(project: kit.project),
                families: deviceFamilies,
                frameworks: embeddedFrameworks(project: kit.project),
                generate_linkmap: generateLinkmap,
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

    /// An iMessage app has no code: it is the one iMessage extension or sticker
    /// pack it carries, which rules_apple takes as `extension`. One that carries
    /// none, or several, has no rule that bundles it.
    func generateIMessageApplication(_ builder: CodeBuilder, _ kit: Kit) {
        let carried = embeddedExtensionTargetNames(project: kit.project).sorted()
        guard carried.count == 1, let only = carried.first else {
            kit.note("""
            \(name) is not generated: an iMessage app carries exactly one iMessage extension or sticker \
            pack, and it carries \(carried.isEmpty ? "none" : carried.joined(separator: ", ")).
            """)
            return
        }

        builder.call(
            Rules.Apple.IOS.Rule.ios_imessage_application(
                name: name,
                app_icons: appIcons(project: kit.project),
                bundle_id: bundleIdentifier(project: kit.project),
                entitlements: entitlementsLabel(project: kit.project),
                extension: .named("//Targets/\(only):\(only)"),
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

    /// A watch-only container is what Xcode builds for a watch app the iPhone
    /// never installs code for: its executable is a copy of the platform's
    /// `MessagesApplicationStub`, which `ios_imessage_application` packages and
    /// `ios_application` cannot. The patched rule takes the watch app where an
    /// iMessage app takes its extension.
    func generateWatchAppContainer(_ builder: CodeBuilder, _ kit: Kit) {
        guard let watchApplication = embeddedWatchApplication(project: kit.project, kit) else {
            kit.note("""
            \(name) is not generated: a watch app container carries a watch app, and it carries none.
            """)
            return
        }

        builder.call(
            Rules.Plist.Rule.plist_fragment(
                name: "plist_container",
                ext: "plist",
                template: Starlark.tripleQuoted(Self.watchOnlyContainerPlist),
                visibility: .private))
        builder.call(
            Rules.Apple.IOS.Rule.ios_imessage_application(
                name: name,
                app_icons: appIcons(project: kit.project),
                bundle_id: bundleIdentifier(project: kit.project),
                entitlements: entitlementsLabel(project: kit.project),
                families: deviceFamilies,
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                    ":plist_container"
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
                visibility: .public,
                watch_application: watchApplication))
    }

    /// The keys Xcode adds to a container's `Info.plist` for its product type.
    private static let watchOnlyContainerPlist = """
    <key>ITSWatchOnlyContainer</key>
    <true/>
    <key>LSApplicationLaunchProhibited</key>
    <true/>

    """

    /// A watchOS 2 app has no code: it is the WatchKit extension it carries,
    /// which rules_apple takes as `extension`. One that carries none, or
    /// several, has no rule that bundles it.
    func generateWatch2Application(_ builder: CodeBuilder, _ kit: Kit) {
        let carried = watchKitExtensionNames(project: kit.project)
        guard carried.count == 1, let only = carried.first else {
            kit.note("""
            \(name) is not generated: a watchOS 2 app carries exactly one WatchKit extension, \
            and it carries \(carried.isEmpty ? "none" : carried.joined(separator: ", ")).
            """)
            return
        }

        builder.call(
            Rules.Apple.WatchOS.Rule.watchos_application(
                name: name,
                app_icons: appIcons(project: kit.project),
                bundle_id: bundleIdentifier(project: kit.project),
                entitlements: entitlementsLabel(project: kit.project),
                extension: .named("//Targets/\(only):\(only)"),
                families: deviceFamilies,
                frameworks: embeddedFrameworks(project: kit.project),
                infoplists: .build {
                    plistFile(kit)
                    plist_auto
                    plistDefault(kit)
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .watchOS),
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
}
