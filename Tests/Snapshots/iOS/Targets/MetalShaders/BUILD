# Generated using Bazelize 0.2.0 - https://github.com/XCodeBazelize/Bazelize

load("@build_bazel_rules_apple//apple:resources.bzl", "apple_metal_library")

apple_metal_library(
    name = "MetalShaders",
    srcs = [
        "Sources/MetalShaders/Scale.metal",
    ],
    out = "MetalShaders.metallib",
    hdrs = glob(
        [
            "Sources/**/*.h",
        ],
        allow_empty = True,
    ),
    copts = select({
        "//:Debug": [
            "-gline-tables-only",
            "-fmetal-math-mode=fast",
            "-fmetal-math-fp32-functions=fast",
        ],
        "//:Release": [
            "-fmetal-math-mode=fast",
            "-fmetal-math-fp32-functions=fast",
        ],
    }),
    visibility = [
        "//visibility:public",
    ],
)
