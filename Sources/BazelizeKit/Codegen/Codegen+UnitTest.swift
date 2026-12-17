//
//  UnitTest.swift
//
//
//  Created by Yume on 2022/4/29.
//

import BazelRules
import Foundation
import Starlark

extension Target {
    // MARK: Internal

    func generateUnitTest(_ builder: CodeBuilder, _ kit: Kit) throws {
        switch platformSDK {
        case .iOS:
            if !isMacCatalystOnly { generateIOSUnitTest(builder, kit) }
            try generateCatalystUnitTest(builder, kit)
        case .macOS: generateMacUnitTest(builder, kit)
        case .tvOS: generateTVUnitTest(builder, kit)
        case .watchOS: generateWatchUnitTest(builder, kit)
        case .visionOS: generateVisionUnitTest(builder, kit)
        default: break
        }
    }

    // MARK: Private

    private func generateIOSUnitTest(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.IOS.Rule.ios_unit_test(
                name: name,
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .iOS),
                visibility: .public))
    }

    private func generateMacUnitTest(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.MacOS.Rule.macos_unit_test(
                name: name,
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .macOS),
                visibility: .public))
    }

    private func generateTVUnitTest(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.TVOS.Rule.tvos_unit_test(
                name: name,
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .tvOS),
                visibility: .public))
    }

    private func generateVisionUnitTest(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.VisionOS.Rule.visionos_unit_test(
                name: name,
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .visionOS),
                visibility: .public))
    }

    private func generateWatchUnitTest(_ builder: CodeBuilder, _ kit: Kit) {
        builder.call(
            Rules.Apple.WatchOS.Rule.watchos_unit_test(
                name: name,
                deps: .build {
                    ":\(name)_library"
                },
                minimum_os_version: kit.minimumOS(for: self, platform: .watchOS),
                visibility: .public))
    }
}
