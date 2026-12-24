# Bazelize

中文版：[Design_ZH.md](Design_ZH.md)

---

## `Bazelize` Objectives

 1. Migrating to `bazel` with minimal impact on existing `Xcode` projects.
     * See [Ref](#ref)
 2. Migrating `xxx.xcodeproj` and its dependencies to `bazel`, for example, `spm` (`pod` is not supported yet).

----

### Parsing `xcodeproj`

`XcodeLoader` parses the project through [XcodeProj](https://github.com/tuist/XcodeProj)
into the `Xcode` model. `BazelizeKit` reads that model to generate Bazel rules.

> `Xcode Target` is treated as [Bazel Packages](https://docs.bazel.build/versions/4.2.1/build-ref.html#packages)

See [`Xcode Target` setting](#xcode-target-setting)

---

## Dependency Management

See [Dependency](Dependency.md)

---

## Design of Bazelize

----

### xxx_library

First, let's talk about the code part. Our code will be applied to special rules, such as `xxx_library`.

The source languages decide which library rule we emit:

 * Swift only -> `swift_library`
 * C family (`.c`/`.m`/`.mm`/`.cc`) only -> `objc_library`
 * both -> `mixed_language_library` (from `rules_swift`)

> A mixed target gets the Objective-C side of the module through the generated header `${module_name}-Swift.h`,
> and the Swift side through the bridging header / module map.


### `Xcode Target` type

The target's product type determines its main bundle or executable rule.

See [PBXProductType][product_type].

#### Identifying `Xcode Target` type

The criterion are [PBXProductType][product_type] and [XCConfigurationList][config_list].

### `Xcode Target` + `Naming Rule`

`BUILD` file contains two types of rules, `xxx_library` and `main rule`.

Suppose `Framework2` is an `iOS Framework` written in Objective-C.

The `xxx_library` is named `TargetName + _xxx`, so it is `Framework2_objc`
(`_swift` for `swift_library`, `_mixed` for `mixed_language_library`).

Since the consumer does not care which language implements the library, an `alias`
named `TargetName + _library` points at it.

```bazel
objc_library(
    name = "Framework2_objc",
)
alias(
    name = "Framework2_library",
    actual = "Framework2_objc",
    visibility = ["//visibility:public"],
)
```

The `main rule` is picked from the `Xcode Target` type (`iOS Framework` -> `ios_framework`)
and keeps the target name itself.

```bazel
ios_framework(
    name = "Framework2",
    deps = [":Framework2_library"],
)
```

The package path is `Targets/<XcodeTarget>`, so another target depends on it through
`//Targets/Framework2:Framework2_library`.

----

#### Example

Take two targets:

 * Target1:
     * iOS Application
     * pure swift
 * Target2:
     * iOS Framework
     * objc

##### Target2

Directory layout:

```bash
└── Targets
    └── Target2
        ├── BUILD
        └── Sources
            └── xxx.m
```

```bazel
# Targets/Target2/BUILD
objc_library(
    name = "Target2_objc", # Target2 + _objc
    srcs = [
        "Sources/xxx.m",
    ],
)
alias(
    name = "Target2_library",
    actual = "Target2_objc",
    visibility = ["//visibility:public"],
)

ios_framework(
    name = "Target2",
    deps = [
        ":Target2_library",
    ],
)
```

##### Target1

Directory layout:

```bash
└── Targets
    └── Target1
        ├── BUILD
        └── Sources
            └── xxx.swift
```


```bazel
# Targets/Target1/BUILD
swift_library(
    name = "Target1_swift",
    srcs = [
        "Sources/xxx.swift",
    ],
    deps = [
        "//Targets/Target2:Target2_library",
    ],
)

alias(
    name = "Target1_library",
    actual = "Target1_swift",
    visibility = ["//visibility:public"],
)

ios_application(
    name = "Target1",
    deps = [
        # ":Target1_swift",
        ":Target1_library",
    ],
    frameworks = [
        "//Targets/Target2:Target2",
    ],
)
```

----

## Expected output layout

Everything generated is written under the directory given by `--output`; the input
project directory is never modified. The output root itself is preserved across runs
(SwiftPM and Bazel keep resolved state there, and `.bazelrc` / `user.bazelrc` may hold
project-owned settings); only `Targets/`, `Prebuilt/` and `Packages/` are rebuilt from
scratch on every run, so a stale rule of a target or dependency that left the graph does
not survive.

```bash
<output>
├── MODULE.bazel            # bzlmod, not WORKSPACE
├── BUILD                   # mode flag / config_setting / lint / format / plugins / xcodeproj
├── .bazelrc                # project-owned: its content is kept, and each generated import below occurs once
├── config.bazelrc          # Debug/Release ... configs
├── traits.bazelrc          # SwiftPM traits
├── languages.bazelrc       # language-related flags
├── cache.bazelrc           # disk / repository / remote cache settings
├── user.bazelrc            # optional, user-owned, never generated; `try-import`ed last so local overrides win
├── .bazelignore
├── .bazelversion
├── lint.sh
├── lint-ci.sh
├── format.sh
├── plugins.sh              # the script `bazel run //:plugins` runs
├── plugin-host.swift       # bazelize's own build tool plugin host
├── plugin-plan.json
├── tools
│   ├── BUILD
│   ├── bazel
│   ├── list-config.sh
│   ├── list-trait.sh
│   ├── list-language.sh
│   └── *.bzl               # rules the generated targets load (apple_simulator_test, asset_symbols, maccatalyst*)
├── Prebuilt                # .framework/.xcframework/static and dynamic library imports
│   └── BUILD
├── Targets                 # only when the input is an xcodeproj
│   ├── Target1
│   │   ├── BUILD
│   │   ├── Sources
│   │   └── Generated
│   └── Target2
│       ├── BUILD
│       ├── Sources
│       └── Generated
├── Packages                # SwiftPM; rebuilt on every run
│   ├── BUILD
│   ├── swiftpm_resource_bundle.bzl
│   ├── swiftpm_dynamic_library.bzl
│   ├── swiftpm_plugin_tools.bzl
│   └── <Package>
│       ├── BUILD
│       ├── Sources
│       │   └── <Target>
│       └── Generated
├── Package.swift           # synthesized when the input has SwiftPM packages
└── Package.resolved        # symlink to the input's, or seeded from Xcode's pins on the first run
```

---

## `Xcode Target` setting

 * [x] type (application/framework/...)
 * [x] setting
   * [x] default setting
   * [x] target setting
 * [x] config (Debug/Release/...)
   * Implemented as a `//:mode` `string_flag` plus `config_setting`s; what differs between configurations is written as a `select`.
 * [x] compile opts
     * [x] swift
     * [x] c
     * [x] link
 * [x] plist
     * [x] plist file
     * [x] plist gen
 * [x] xcconfig
   * Loading an `XCConfigurationList` parses the `.xcconfig` (including `#include`) and merges it with the inline settings.
 * [x] srcs (`sourcesBuildPhase`)
     * [x] .swift -> `swift_library`
     * [x] .m/.c/.mm/.cc -> `objc_library`
     * [x] .swift + C family -> `mixed_language_library`
     * A SwiftPM system library becomes a `cc_library`.

----

### plist file

----

### plist gen

`GENERATE_INFOPLIST_FILE`

Properties written in the Xcode config with the prefix `INFOPLIST_KEY_`, for example
`INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad`, become the
`UISupportedInterfaceOrientations_iPad` key of the generated plist.

---

## Code layout

The Swift package is split so that what describes an input is separate from what reads
it, and both are separate from what writes Bazel rules. `Xcode` and `SwiftPM` hold only
data; the loaders fill them, `XcodeLoader` through the XcodeProj library and
`SwiftPMLoader` by running `swift package` and `xcrun`.

| Target | What it holds | Depends on |
|---|---|---|
| `Bazelize` | the `bazelize` command line | `ArgumentParser`, `PathKit`, `BazelizeKit`, `Xcode`, `XcodeLoader` |
| `BazelizeKit` | the generator: turns `Xcode` and `SwiftPM` models into rules, writes the workspace | `BazelRules`, `Starlark`, `Commands`, `Xcode`, `XcodeLoader`, `SwiftPM`, `SwiftPMLoader`, `Util`, `Yams`, `PathKit` |
| `Xcode` | the project model (`Xcode.Project`, `Xcode.Target`, build settings) | `PathKit`, `Util`, `BasicContainers` |
| `XcodeLoader` | reads an `.xcodeproj` into `Xcode` | `Xcode`, `Commands`, `Util`, `PathKit`, `BasicContainers`, `XcodeProj` |
| `SwiftPM` | the `dump-package` model, `Package`, `Workspace`, deployment floors | `PathKit` |
| `SwiftPMLoader` | resolves packages and reads their manifests into `SwiftPM` | `SwiftPM`, `Xcode`, `Commands`, `Util`, `PathKit` |
| `BazelRules` | typed wrappers for the rules of `rules_apple`, `rules_swift` and others | `Starlark` |
| `Starlark` | the Starlark syntax tree and its printer | `Util` |
| `Commands` | the external commands (`xcrun`, `swift package`, `bazel`, ...) behind purpose-named methods | `Util`, `PathKit`, `Subprocess` |
| `Util` | helpers shared by the targets above | `Yams`, `PathKit` |
| `RepoEnumCore` | reads release tags and writes the `BazelDep` repository enums; independent of the rest | `Yams` |
| `RepoEnumGenerator` | the command line around `RepoEnumCore` | `RepoEnumCore`, `ArgumentParser` |

`RepoEnumCore` does not depend on `Util`: `Util` imports `os`, so it builds only on Apple
platforms.

---

## Generation details

### Mixed-language targets

A target that has both Swift and C-family sources produces a `rules_swift`
`mixed_language_library`. The naming rule stays `TargetName + _mixed`, exposed through an
`alias` named `TargetName + _library`.

```bazel
mixed_language_library(
    name = "RxSwift_mixed",
    clang_srcs = [...],
    swift_srcs = [...],
)
alias(
    name = "RxSwift_library",
    actual = "RxSwift_mixed",
    visibility = ["//visibility:public"],
)
```

### Plugin support

Every plugin is a builtin plugin (`Sources/BazelizeKit/Plugin/`):
`PluginBuildifier`, `PluginGitRepository`, `PluginSwiftPM`, `PluginApple`, `PluginSwift`,
`PluginXcodeProj`, `PluginSubprocess`, `PluginPlistFragment`, `PluginLinker`, registered by `Kit.builtinPlugins`.
A plugin can add dependencies to `MODULE.bazel`, add per-target deps, and print a tip
when generation ends.

---

## Ref

 * [将大型 iOS 应用迁移至 Bazel](https://www.youtube.com/watch?v=PPgiv7GLH6Y&ab_channel=GoogleOpenSource)
 * [iOS and Bazel at Reddit: A Journey](https://www.reddit.com/r/RedditEng/comments/syz5dw/ios_and_bazel_at_reddit_a_journey)
 * [BazelCon 2019 Day 1: Porting iOS Apps to Bazel + Q&A](https://www.youtube.com/watch?v=gVdkJu3QRA4)
 * [Keith Smiley of Lyft on How to Scale Code with Bazel](https://semaphoreci.com/blog/keith-smiley-bazel)
 * [Improving Build Performance of LINE for iOS with Bazel](https://engineering.linecorp.com/en/blog/improving-build-performance-line-ios-bazel)


[product_type]: https://github.com/tuist/XcodeProj/blob/main/Sources/XcodeProj/Objects/Targets/PBXProductType.swift
[config_list]: https://github.com/tuist/XcodeProj/blob/main/Sources/XcodeProj/Objects/Configuration/XCConfigurationList.swift
