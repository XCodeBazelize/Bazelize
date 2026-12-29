//
//  Rules+Apple.swift
//
//
//  Created by Yume on 2022/7/1.
//

import Foundation
import Starlark

// MARK: - Rules.Apple

/// https://github.com/bazelbuild/rules_apple/tree/main/doc
extension Rules {
    public enum Apple {
        // MARK: - Platform Rules

        public enum IOS: String, LoadableRule {
            public var bzl: Starlark.Label {
                "@build_bazel_rules_apple//apple:ios.bzl"
            }

            /// Builds an iOS application bundle.
            case ios_application
            /// Builds an iOS App Clip bundle.
            case ios_app_clip
            /// Builds an iOS application extension.
            case ios_extension
            /// Builds an iOS iMessage application.
            case ios_imessage_application
            /// Builds an iOS iMessage extension.
            case ios_imessage_extension
            /// Builds an iOS sticker pack extension.
            case ios_sticker_pack_extension
            /// Builds and bundles an iOS dynamic framework.
            case ios_framework
            /// Builds and bundles an iOS static framework.
            case ios_static_framework
            /// Builds and bundles an iOS dynamic framework that Xcode can consume.
            case ios_dynamic_framework

            /// Builds and runs an iOS UI test bundle.
            case ios_ui_test
            /// Generates a test suite that runs an iOS UI test bundle on each of several runners.
            case ios_ui_test_suite
            /// Builds and runs an iOS unit test bundle.
            case ios_unit_test
            /// Generates a test suite that runs an iOS unit test bundle on each of several runners.
            case ios_unit_test_suite
            /// Verifies that the given targets build for iOS.
            case ios_build_test
        }

        public enum MacOS: String, LoadableRule {
            public var bzl: Starlark.Label {
                "@build_bazel_rules_apple//apple:macos.bzl"
            }

            /// Builds a macOS application bundle.
            case macos_application
            /// Builds a macOS loadable bundle.
            case macos_bundle
            /// Builds a macOS command line executable.
            case macos_command_line_application
            /// Builds a macOS application extension.
            case macos_extension
            /// Builds and bundles a macOS framework.
            case macos_framework
            /// Builds and bundles a macOS static framework.
            case macos_static_framework
            /// Builds and bundles a macOS dynamic framework that Xcode can consume.
            case macos_dynamic_framework

            /// Builds and runs a macOS UI test bundle.
            case macos_ui_test
            /// Builds and runs a macOS unit test bundle.
            case macos_unit_test
            /// Verifies that the given targets build for macOS.
            case macos_build_test

            /// Builds a macOS dynamic library.
            case macos_dylib
            /// Builds a macOS kernel extension.
            case macos_kernel_extension
            /// Builds a macOS Quick Look plugin.
            case macos_quick_look_plugin
            /// Builds a macOS Spotlight importer.
            case macos_spotlight_importer
            /// Builds a macOS XPC service.
            case macos_xpc_service
        }

        public enum TVOS: String, LoadableRule {
            public var bzl: Starlark.Label {
                "@build_bazel_rules_apple//apple:tvos.bzl"
            }

            /// Builds a tvOS application bundle.
            case tvos_application
            /// Builds a tvOS application extension.
            case tvos_extension
            /// Builds a tvOS framework for applications and extensions.
            case tvos_framework
            /// Builds and bundles a tvOS static framework.
            case tvos_static_framework
            /// Builds and bundles a tvOS dynamic framework that Xcode can consume.
            case tvos_dynamic_framework
            /// Builds and runs a tvOS UI test bundle.
            case tvos_ui_test
            /// Builds and runs a tvOS unit test bundle.
            case tvos_unit_test
            /// Verifies that the given targets build for tvOS.
            case tvos_build_test
        }

        public enum WatchOS: String, LoadableRule {
            public var bzl: Starlark.Label {
                "@build_bazel_rules_apple//apple:watchos.bzl"
            }

            /// Builds a watchOS application bundle.
            case watchos_application
            /// Builds a watchOS application extension.
            case watchos_extension
            /// Builds a watchOS framework for applications and extensions.
            case watchos_framework
            /// Builds and bundles a watchOS static framework.
            case watchos_static_framework
            /// Builds and bundles a watchOS dynamic framework that Xcode can consume.
            case watchos_dynamic_framework
            /// Builds and runs a watchOS UI test bundle.
            case watchos_ui_test
            /// Builds and runs a watchOS unit test bundle.
            case watchos_unit_test
            /// Verifies that the given targets build for watchOS.
            case watchos_build_test
        }

        public enum VisionOS: String, LoadableRule {
            public var bzl: Starlark.Label {
                "@build_bazel_rules_apple//apple:visionos.bzl"
            }

            /// Builds a visionOS application bundle.
            case visionos_application
            /// Builds and runs a visionOS UI test bundle.
            case visionos_ui_test
            /// Builds and runs a visionOS unit test bundle.
            case visionos_unit_test
        }

        // MARK: - Shared Apple Rules

        public enum General: String, LoadableRule {
            public var bzl: Starlark.Label {
                "@build_bazel_rules_apple//apple:apple.bzl"
            }

            /// Imports a prebuilt Apple dynamic framework.
            case apple_dynamic_framework_import
            /// Imports a prebuilt Apple dynamic XCFramework.
            case apple_dynamic_xcframework_import
            /// Imports a prebuilt Apple static framework.
            case apple_static_framework_import
            /// Builds a static library for an Apple platform from its dependencies.
            case apple_static_library
            /// Builds a static XCFramework from its dependencies.
            case apple_static_xcframework
            /// Imports a prebuilt Apple static XCFramework.
            case apple_static_xcframework_import
            /// Builds a binary that holds the slices of several architectures.
            case apple_universal_binary
            /// Builds an XCFramework from its dependencies.
            case apple_xcframework
            /// Finds a provisioning profile installed on the local machine.
            case local_provisioning_profile
            /// Repository rule that collects the local provisioning profiles.
            case provisioning_profile_repository
            /// Module extension that exposes the local provisioning profile repository.
            case provisioning_profile_repository_extension
        }

        public enum Resources: String, LoadableRule {
            public var bzl: Starlark.Label {
                "@build_bazel_rules_apple//apple:resources.bzl"
            }

            /// Imports a prebuilt `.bundle` of resources.
            case apple_bundle_import
            /// Generates source code from `.intentdefinition` files.
            case apple_intent_library
            /// Generates source code from a Core Data model.
            case apple_core_data_model
            /// Generates source code from a Core ML model.
            case apple_core_ml_library
            /// Compiles Metal shader sources into a `.metallib`.
            case apple_metal_library
            /// Builds a resource bundle.
            case apple_resource_bundle
            /// Groups resources so they can be shared by several targets.
            case apple_resource_group
            /// Generates Swift source code from a Core ML model.
            case swift_apple_core_ml_library
            /// Generates Swift source code from `.intentdefinition` files.
            case swift_intent_library
        }

        public enum Versioning: String, LoadableRule {
            public var bzl: Starlark.Label {
                "@build_bazel_rules_apple//apple:versioning.bzl"
            }

            /// Defines the version numbers a bundle takes.
            case apple_bundle_version
        }

        public enum Packaging: String, LoadableRule {
            public var bzl: Starlark.Label {
                "@build_bazel_rules_apple//apple:packaging.bzl"
            }

            /// Packages a built application as an `.xcarchive`.
            case xcarchive
            /// Builds the `.xctrunner` application that runs UI tests on a device.
            case xctrunner
        }
    }
}
