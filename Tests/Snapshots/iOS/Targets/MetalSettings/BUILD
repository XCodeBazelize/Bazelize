# Generated using Bazelize 0.2.0 - https://github.com/XCodeBazelize/Bazelize

load("@build_bazel_rules_apple//apple:resources.bzl", "apple_metal_library")

apple_metal_library(
    name = "MetalSettings",
    srcs = [
        "Sources/MetalSettings/Probe.metal",
    ],
    out = "MetalSettings.metallib",
    hdrs = glob(
        [
            "Sources/**/*.h",
        ],
        allow_empty = True,
    ),
    copts = select({
        "//:Debug": [
            "-gline-tables-only",
            "-frecord-sources",
            "-ITargets/MetalSettings/Sources/MetalShared/include",
            "-DPROBE_CONFIG=Debug",
            "-fmetal-math-mode=safe",
            "-fmetal-math-fp32-functions=precise",
            "-std=metal3.1",
        ],
        "//:Release": [
            "-ITargets/MetalSettings/Sources/MetalShared/include",
            "-DPROBE_CONFIG=Release",
            "-fmetal-math-mode=safe",
            "-fmetal-math-fp32-functions=precise",
            "-std=metal3.1",
        ],
    }),
    visibility = [
        "//visibility:public",
    ],
)
