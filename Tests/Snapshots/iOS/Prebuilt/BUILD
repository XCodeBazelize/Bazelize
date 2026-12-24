# Generated using Bazelize 0.2.0 - https://github.com/XCodeBazelize/Bazelize

load("@build_bazel_rules_apple//apple:apple.bzl", "apple_dynamic_xcframework_import", "apple_static_framework_import", "apple_static_xcframework_import")

apple_static_framework_import(
    name = "StaticPlain",
    framework_imports = glob([
        "StaticPlain.framework/**",
    ]),
    visibility = [
        "//visibility:public",
    ],
)

apple_dynamic_xcframework_import(
    name = "SVProgressHUD",
    visibility = [
        "//visibility:public",
    ],
    xcframework_imports = glob([
        "SVProgressHUD.xcframework/**",
    ]),
)

apple_static_xcframework_import(
    name = "StaticPacked",
    visibility = [
        "//visibility:public",
    ],
    xcframework_imports = glob([
        "StaticPacked.xcframework/**",
    ]),
)
