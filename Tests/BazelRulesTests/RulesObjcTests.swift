import Starlark
import Testing
@testable import BazelRules

struct RulesObjcTests {
    @Test
    func testObjcBzl() {
        #expect(
            Rules.Objc.objc_library.bzl
                == "@rules_cc//cc:defs.bzl")
    }

    @Test
    func testObjcLibraryTypedCall() {
        let call = Rules.Objc.Rule.objc_library(
            name: "CoreObjC",
            srcs: ["A.m"],
            hdrs: ["A.h"],
            deps: ["//Lib:Support"],
            sdk_frameworks: ["UIKit"],
            visibility: .public)

        #expect(
            call.text
                == """
                objc_library(
                    name = "CoreObjC",
                    srcs = [
                        "A.m",
                    ],
                    hdrs = [
                        "A.h",
                    ],
                    sdk_frameworks = [
                        "UIKit",
                    ],
                    visibility = [
                        "//visibility:public",
                    ],
                    deps = [
                        "//Lib:Support",
                    ],
                )
                """)
    }

    @Test
    func testAvailableXcodesTypedCall() {
        let call = Rules.Objc.Rule.available_xcodes(
            name: "xcodes",
            default: ":xcode_16",
            versions: [":xcode_16", ":xcode_15"])

        #expect(
            call.text
                == """
                available_xcodes(
                    name = "xcodes",
                    default = ":xcode_16",
                    versions = [
                        ":xcode_16",
                        ":xcode_15",
                    ],
                )
                """)
    }

    @Test
    func testXcodeVersionTypedCall() {
        let call = Rules.Objc.Rule.xcode_version(
            name: "xcode_16",
            version: "16.0",
            aliases: ["16", "16.0"],
            default_ios_sdk_version: "18.0")

        #expect(
            call.text
                == """
                xcode_version(
                    name = "xcode_16",
                    aliases = [
                        "16",
                        "16.0",
                    ],
                    default_ios_sdk_version = "18.0",
                    version = "16.0",
                )
                """)
    }

    @Test
    func testXcodeConfigTypedCall() {
        let call = Rules.Objc.Rule.xcode_config(
            name: "versions",
            default: ":xcode_16",
            versions: [":xcode_16"])

        #expect(
            call.text
                == """
                xcode_config(
                    name = "versions",
                    default = ":xcode_16",
                    versions = [
                        ":xcode_16",
                    ],
                )
                """)
    }

    @Test
    func testJ2ObjCLibraryTypedCall() {
        let call = Rules.Objc.Rule.j2objc_library(
            name: "ModelJava",
            deps: ["//java/model:model"],
            entry_classes: ["com.example.Model"])

        #expect(
            call.text
                == """
                j2objc_library(
                    name = "ModelJava",
                    entry_classes = [
                        "com.example.Model",
                    ],
                    deps = [
                        "//java/model",
                    ],
                )
                """)
    }
}
