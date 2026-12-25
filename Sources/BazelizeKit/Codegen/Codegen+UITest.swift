//
//  UITest.swift
//
//
//  Created by Yume on 2023/1/7.
//

import BazelRules
import Foundation
import Starlark

extension Target {
    // MARK: Internal

    func generateUITest(_ builder: CodeBuilder, _ kit: Kit) {
        switch platformSDK {
        case .iOS: generateIOSUITest(builder, kit)
        case .macOS: generateMacUITest(builder, kit)
        case .tvOS: generateTVUITest(builder, kit)
        case .watchOS: generateWatchUITest(builder, kit)
        case .visionOS: generateVisionUITest(builder, kit)
        default: break
        }
    }

    // MARK: Private

    private func generateIOSUITest(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.IOS.Rule.ios_ui_test(
                name: name,
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .iOS),
                test_host: prefer(\.testTargetName).map { target in
                    .init("//Targets/\(target):\(target)")
                },
                visibility: .public))
    }

    private func generateMacUITest(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.MacOS.Rule.macos_ui_test(
                name: name,
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .macOS),
                test_host: prefer(\.testTargetName).map { target in
                    .init("//Targets/\(target):\(target)")
                },
                visibility: .public))
    }

    private func generateTVUITest(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.TVOS.Rule.tvos_ui_test(
                name: name,
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .tvOS),
                test_host: prefer(\.testTargetName).map { target in
                    .init("//Targets/\(target):\(target)")
                },
                visibility: .public))
    }

    private func generateVisionUITest(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.VisionOS.Rule.visionos_ui_test(
                name: name,
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .visionOS),
                test_host: prefer(\.testTargetName).map { target in
                    .init("//Targets/\(target):\(target)")
                },
                visibility: .public))
    }

    private func generateWatchUITest(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.WatchOS.Rule.watchos_ui_test(
                name: name,
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .watchOS),
                test_host: prefer(\.testTargetName).map { target in
                    .init("//Targets/\(target):\(target)")
                },
                visibility: .public))
    }
}
