# SwiftPM

## Goal

Bazelize generates the Bazel rules for a project's Swift packages itself. It
used to declare `rules_swift_package_manager` (rspm) in `MODULE.bazel` and
write a synthesized `Package.swift`, leaving rspm to generate the package
BUILD files inside an external repository at fetch time.

This document describes the **output shape**, the mapping from SwiftPM
concepts to rules, and how the switch was staged. It is about artifacts and
responsibility boundaries, not implementation details.

## Why

1. rspm's output needed 4 vendored patches for real projects
   (`Patches/rspm-*.patch` + `single_version_override`), plus a version gate.
2. We were pinned to rspm 1.15.0: from 1.16 every SwiftPM target is
   transitioned to the platform floor it declares itself, and analysis fails
   when a dependency declares a higher floor. Xcode never does this. Platform
   semantics are bazelize's own domain, so generating the rules here removes
   the conflict.
3. Header, resource and plist handling for Xcode targets already lives in
   bazelize; package targets behave consistently only if they share it.
4. The output is checked-in files: a problem is read in the file, not traced
   through a repo rule.
5. One fewer step — no `bazel mod tidy` to maintain the `use_repo` list.

The cost: SwiftPM semantics (traits, registry, binary targets, plugins, macros)
are now our responsibility, and so is the one behaviour still missing — a
package's own platform floor, at the end of this document.

## Previous output (rspm, for contrast)

```text
App/
├── MODULE.bazel              # bazel_dep(rules_swift_package_manager)
│                             # + swift_deps.from_package + use_repo(...)
│                             # + single_version_override(patches = …)
├── Patches/                  # vendored rspm patches, version gated
│   ├── BUILD
│   └── rspm-*.patch
├── Package.swift             # synthesized manifest, read by rspm
├── Package.resolved          # seeded from Xcode's Package.resolved
├── config.bazelrc
├── traits.bazelrc            # one `--config` per trait of the packages
├── BUILD
├── Prebuilt/                 # project-owned .framework/.a/.dylib (symlinks)
└── Targets/<XcodeTarget>/
    ├── BUILD
    ├── Sources/              # symlink tree into the original sources
    ├── Headers/<Module>/     # flattened header tree
    ├── Generated/            # BazelizeDefines.h, entitlements, asset symbols
    └── CopyFiles/<dest>/     # copy phase destinations
```

The package BUILD files were not there; they were in
`external/rules_swift_package_manager++swift_deps+swiftpkg_<name>/`.

## Output

The input is an `.xcodeproj`, or a `Package.swift` — a package handed in directly
is loaded as the one local package of a project with nothing else in it, so
everything below is the same either way. The difference is what a package input
adds: its own test targets, as a test-only library of their sources plus
platform-compatible Apple test bundles. `bazel test //...` selects
`macos_unit_test` on the default macOS host; an explicit Apple Simulator target
platform selects the generated iOS, tvOS, watchOS, or visionOS variant. A package
that lists `.macCatalyst` also gets a `<Target>_maccatalyst` variant, which is
asked for by name (see below).

```text
App/
├── MODULE.bazel              # no rspm
├── Package.swift             # generated: manifest of the project's dependencies
├── Package.resolved          # linked from the input root when present; otherwise
│                             # seeded once from Xcode's pins, then owned by SwiftPM
├── .bazelrc                  # kept: user flags plus generated rc imports
├── config.bazelrc            # generated: configurations, and the deployment
│                             # floor — the project's targets decide it, or the
│                             # package graph's own when a package was handed in
├── traits.bazelrc            # generated: one config per package trait
├── languages.bazelrc         # generated: one config per localization
├── cache.bazelrc             # generated: cache flags from `bazelize.yaml` and the CLI,
│                             # rewritten each run; `user.bazelrc` stays the user's
├── user.bazelrc              # optional, user-owned; imported last for local overrides
├── .bazelignore              # SwiftPM's working directory, kept out of Bazel
├── .bazelversion
├── BUILD
├── lint.sh                   # reports every warning from the pinned buildifier
├── lint-ci.sh                # enforces the behavior-affecting warning allowlist
├── format.sh                 # the same buildifier, rewriting those files
├── plugins.sh                # enters the Bazel-built SwiftPM plugin host
├── plugin-host.swift         # compiled by Bazel for `//:plugins`
├── plugin-plan.json          # plugin requests and runfile paths
├── tools/                    # Bazel-native workspace inspection commands
├── Prebuilt/
├── Targets/<XcodeTarget>/    # unchanged
└── Packages/                 # ★ new
    ├── BUILD                 # trait flags, config settings and their groups
    ├── swiftpm_resource_bundle.bzl   # materializes macOS resource bundle directories
    ├── swiftpm_dynamic_library.bzl   # rule behind a dynamic library product
    ├── swiftpm_plugin_tools.bzl      # builds plugins and their tools for the host
    └── <PackageName>/
        ├── BUILD             # the rules for every target of that package
        ├── Generated/        # resource bundle accessors, module maps, plists
        ├── Sources/<Target>  # symlink to that target's sources
        └── Artifacts/<Target>/<Name>.xcframework   # binary targets, or the
                                                    # `.artifactbundle` one ships
```

`Patches/` disappears entirely.

Generation preserves the workspace root and existing `.bazelrc` content, adding
each generated import once. `Targets/`, `Prebuilt/`, and `Packages/` are
generator-owned and rebuilt as units; project-owned files belong at the root.

### What the workspace can be asked and told

| command | what it does |
|---|---|
| `bazel run //:plugins` | builds this workspace's build tool plugins and their tools, runs them, and writes what they generate back into `Packages/*/Generated/` |
| `bazel run //:lint` | downloads the buildifier pinned for the host — `uname -s` and `uname -m` — verifies it, and reports every generated Starlark warning |
| `bazel run //:lint-ci` | checks only the reviewed behavior-affecting warning categories used as repository CI policy |
| `bazel run //:format` | the same buildifier, rewriting those files the way it formats them |
| `bazel run //tools:list-config` | the `--config=<name>` this workspace defines, and the flags every build gets anyway |
| `bazel run //tools:list-trait` | the traits its packages declare, which are on, and the `--config` that switches each |
| `bazel run //tools:list-language` | the localizations its packages and targets ship, and the `--config` that picks one |

The lint, format, plugin, and listing commands are generated targets. Bazelize
writes generated Starlark in the pinned buildifier's canonical format. `//:lint`
is the complete report. `//:lint-ci` fails only for `constant-glob`,
`duplicated-name`, `no-effect`, `return-value`, `uninitialized`, and
`unreachable`; buildifier provides warning categories rather than severity, so
new categories must be reviewed before they become release policy. Formatting
differences fail neither command. `//:format` rewrites files changed after
generation. `//:plugins` builds
its host, plugins and tools with Bazel, then runs entirely from their runfiles;
it does not look up `bazelize` on `PATH`. The listing answers are embedded from
the same resolved workspace and configuration files that generate the package
rules. The generated `tools/bazel` wrapper keeps
`bazel list config|trait|language` as shorter aliases and forwards every other
command unchanged.

### How a package's sources get in

Every package — remote or local — is a directory in this workspace holding a
generated `BUILD` and one symlink per target into the sources SwiftPM already
has:

```text
Packages/SFSafeSymbols/
├── BUILD
└── Sources/
    └── SFSafeSymbols -> <workspace>/.build/checkouts/SFSafeSymbols/Sources/SFSafeSymbols
```

so a target's sources are globbed as `Sources/<Target>/**/*.swift`. A local
package points at wherever its manifest is, read in place.

Properties of this choice:

- Same shape as `Targets/`: a symlink tree plus a generated `BUILD` beside it.
  One mechanism, not two.
- No external repositories, so no `use_repo` list and no `bazel mod tidy`.
- Resolution stays SwiftPM's job: bazelize runs `swift package resolve` and
  reads each checkout's manifest with `swift package dump-package`, which is
  offline and spans every tools version in the graph.
- A link per target, rather than one for the whole checkout, keeps the rest of
  the checkout out of the build — a package may carry `BUILD` files of its own.

The alternative — one `git_repository` per remote package, pinned to the
revision in `Package.resolved` — is hermetic but reintroduces external repos
and fetches sources Bazel already has on disk.

The generated `Package.swift` declares the project's remote and local packages.
`Package.resolved` is linked from the input root when one exists there; otherwise,
Xcode's pins seed it only when the output has none. Subsequent resolution owns
those pins. For an Xcode input, `swift package resolve` runs in the output and
restores `.build/checkouts` there. For a package input, it runs in the original
package root, whose `.build/checkouts` supply the sources; resolving that root
also fetches dependencies used only by its tests. Run resolution in that same
directory after a fresh clone or cleaning `.build`. Bazel does not read these
manifests or pins: rspm formerly required a `swift = "//:Package.swift"` label
whose directory its module extension ran SwiftPM in on every evaluation.

### Who runs SwiftPM

Every SwiftPM step is the installed toolchain's `swift` command: `swift package
resolve` for the checkouts and `swift package dump-package` per checkout for the
manifests. Not libSwiftPM, which this package no longer depends on at all.

Building Bazelize itself requires Swift 6.4 or newer (the Xcode 27 generation),
and the built tool requires macOS 27: `dump-package` manifests, plugin messages,
and the other JSON it handles go through swift-serialization, which needs it.
YAML configuration is still read with Yams.
CI uses the ARM `xcode-27` image with Xcode 27.2 selected explicitly; SwiftPM
build, test, and run commands use its default `swiftbuild` without a build-system
override. Consumer fixture manifests retain their own tools versions.

- Those two are all that is left of SwiftPM here: a build tool plugin is run by
  a host bazelize generates and Bazel builds, so no step of generation needs a
  SwiftPM build system.
- Depending on it means pinning a branch to match the toolchain, and libSwiftPM
  says of itself that the API is unstable and may change at any time.
  `dump-package`'s JSON spans every tools version in the graph, and it is
  decoded into the few fields the generator reads.
- The cost is measured: 0.6s per manifest, so 10.8s for eighteen checkouts.
  Running them concurrently is slower, not faster — 14.5s with eight at a time,
  consistent with contention on the shared manifest cache — so the loop stays
  sequential. An app in the corpus has around ten packages, which is the six
  seconds a single `loadPackageGraph` would save.

### Label naming

Every package product — remote or local — has one shape in `Targets/*/BUILD`:

| Product of | Before | Now |
|---|---|---|
| a remote package | `@swiftpkg_sfsafesymbols//:SFSafeSymbols` | `//Packages/SFSafeSymbols:SFSafeSymbols` |
| a local package | `@swiftpkg_account//:Account` | `//Packages/Account:Account` |

The directory is named after the package as a human reads it (last path
component of the URL without `.git`, or the directory name for a local
package), so a name with a dot — `//Packages/GRMustache.swift:Mustache` —
works too.

A product is that label whatever generates it, which is what made the switch a
change to `Packages/` alone: the label shape landed first, as aliases into
rspm, and became the rules themselves without a single target's `deps` moving.
No test pins how a package's rules are produced either.

## SwiftPM concept → generated rule

| SwiftPM | Generated |
|---|---|
| Swift target | `swift_library` |
| clang target (C/ObjC/C++) | `objc_library` + `swift_interop_hint`, and a module map when the package ships none |
| clang + Swift in one target (tools version 6.5 or newer) | `mixed_language_library`: one module whose Swift and C-family halves see each other, imported once by a Swift, C-family or cross-package consumer; a mixed executable or macro target is reported, since its C-family sources would not be compiled |
| system-library target | `cc_library` + `swift_interop_hint` over the module map the package ships |
| binary target (xcframework) | `apple_dynamic_xcframework_import` / `apple_static_xcframework_import` |
| binary target (artifact bundle) | `native_binary` over the variant this machine can run, picked by the triples the bundle names |
| binary target (remote artifact) | SwiftPM unpacks it under `.build/artifacts`; bazelize links it into `Artifacts/<Target>/` and imports it as above |
| executable target | `swift_binary` |
| test target of the package handed in | a testonly library of its sources (`<Target>_library`): `swift_library`, `mixed_language_library` when the target mixes languages, or `objc_library` when the target holds no Swift — plus test variants for macOS, every Apple Simulator and, when the package lists `.macCatalyst`, Mac Catalyst (`<Target>_maccatalyst`), and build-only iOS/tvOS/watchOS/visionOS device bundles; each variant uses that platform's package `minimum_os_version`. Only the macOS bundle carries the dylib of a dynamic library product it reaches (in `Frameworks`) |
| executable product | `alias` to the target's binary |
| library product, automatic or `.static`, one target | `alias` |
| library product, automatic or `.static`, several targets | `swift_library_group` |
| library product, `.dynamic` | `cc_binary(linkshared)` building `lib<Product>.dylib`, a `cc_import` of it, and a `swiftpm_dynamic_library` facade under the product's name: dependents compile against the targets' modules and link only the dylib |
| `.process` / `.copy` resources | `apple_resource_bundle` + `Generated/<Target>ResourceBundleAccessor.swift`, or a `.h`/`.m` pair for a C-family target; in a macOS configuration the bundle is instead built by `macos_bundle` as `<Name>.bundle/Contents/{Info.plist,Resources}`, the layout SwiftPM and Xcode produce, while every other platform keeps `apple_resource_bundle`'s flat one |
| resources of a target a program links | the materialized macOS bundle directory also travels in the executable's runfiles: `apple_resource_bundle` only propagates to an Apple bundler, and a command line tool has none |
| `.embedInCode` resources | `Generated/<Target>EmbeddedResources.swift`: the bytes as `PackageResources`, and nothing in a bundle |
| auto-discovered resources (xib/xcassets/xcdatamodel(d)/xcmappingmodel/metal/xcstrings/`.lproj`) | as above; Core Data models and mapping models are compiled by the bundler (`.mom`/`.momd`, `.cdm`); a `.metal` file takes the target's headers into the resource group, because the bundler compiles them as Metal headers |
| `defines` | `-D` flags, not the `defines` attribute, which would propagate to every dependent; `.define("A", to: "1")` is one flag, `-DA=1` |
| `headerSearchPath` | `includes`, and the headers there stay inputs even when `exclude` drops the directory |
| `linkedLibrary` / `linkedFramework` | `linkopts` |
| `swiftLanguageMode` | `-swift-version`; a package that declares none is compiled in the mode its tools version implies, which is what SwiftPM does and not what the compiler defaults to |
| `enableUpcomingFeature` / `enableExperimentalFeature` | `-enable-upcoming-feature` / `-enable-experimental-feature` |
| `defaultIsolation` | `-default-isolation <value>` |
| `interoperabilityMode` | `-cxx-interoperability-mode=default` for `.Cxx`, nothing for `.C`, which is what the compiler does anyway |
| `cLanguageStandard` / `cxxLanguageStandard` | `-std=`, for the language the target is written in; a target that compiles both is named instead, because one rule takes one `-std` |
| `strictMemorySafety` | `-strict-memory-safety` |
| `unsafeFlags` | `copts` |
| Swift warnings in an external dependency | `-suppress-warnings`; that dependency's `treatAllWarnings` / `treatWarning` settings do not apply. Root and local path packages keep their own warning controls, as in SwiftPM |
| build tool plugin, own package | host, plugin and tools all built and run by Bazel (`bazel run //:plugins`); what it writes is globbed into the target that asked for it |
| build tool plugin, dependency | not run; the plugin is named at the end of the run |
| command plugin | an on-demand `sh_binary` wrapper: `bazel run //Packages/<Package>:<verb> -- <arguments>` runs the Bazel-built plugin through the workspace host; a collision with a product name appends `_command` until unique. Requested permissions are printed; no sandbox enforces them |
| macro target | `swift_compiler_plugin`, and `plugins` on whatever declares the macro |
| traits (SE-0450) | a `bool_flag` each, defaulting to what the manifests resolve to, with a `--config=<Package>.<Trait>` that turns one on; a trait that is on defines its own name for that package's Swift sources, the way SwiftPM compiles it |
| `.when(platforms:)` on a setting or a dependency | a `select` on `@platforms//os`, so the target platform decides it at build time; several platforms are a `config_setting_group`, and Mac Catalyst additionally matches Apple support's Catalyst constraint |
| `.when(traits:)` on a setting or a dependency | a `select` on that trait's flag — a condition naming several traits is a `config_setting_group` |
| `.when(configuration:)` on a setting | a `select` on Bazel's compilation mode |

Mixed targets support an unconditional `bridgingHeader`; a conditional one is
reported rather than generated. `spm/MixedLanguage` checks one-module imports,
callbacks and downstream consumers with SwiftPM and Bazel. Its CI job uses the
ARM `xcode-27` image with Xcode 27.2 selected explicitly and skips the fixture
when Swift is older than 6.5; it does not install a newer toolchain to obtain
that coverage. Xcode 27.2's Swift 6.4 skips this fixture.

### Selecting a package test platform

The host platform remains the default, so on the supported macOS host the
existing command and test labels keep their macOS behavior:

```sh
bazel test //...
```

Select a generated Simulator variant with Bazel's target-platform flag:

```sh
bazel test //... --platforms=@apple_support//platforms:ios_sim_arm64
bazel test //... --platforms=@apple_support//platforms:tvos_sim_arm64
bazel test //... --platforms=@apple_support//platforms:watchos_arm64
bazel test //... --platforms=@apple_support//platforms:visionos_sim_arm64
```

The platform-specific test labels are an implementation detail.
`target_compatible_with` makes wildcard expansion skip every other variant.
Each variant uses its own Apple bundle rule and platform transition. The iOS
variant uses rules_apple's runner. rules_apple 5.2.0 deliberately leaves its
tvOS, watchOS, and visionOS runners unimplemented, so Bazelize generates a
runner that boots an available Simulator and passes the bundle to
`xcodebuild test-without-building`.

GitHub-hosted runners have an upstream visionOS Simulator attach/boot failure
([actions/runner-images#13129](https://github.com/actions/runner-images/issues/13129)),
and CI boots no Simulator at all. It executes the macOS and Mac Catalyst variants
and only compiles the visionOS Simulator variant and the iOS, tvOS, watchOS, and
visionOS device bundles (`.github/workflows/platform-builds.yml`); run the
Simulator commands above on a local machine for runtime coverage.

Mac Catalyst is not a Bazel platform: apple_support defines its target
environment but publishes no Catalyst platform or Swift/C++ toolchain, and
rules_apple has no Catalyst unit-test rule. A test target of a package that lists
`.macCatalyst` therefore gets a `<Target>_maccatalyst` rule that transitions onto
the macOS toolchain with the `macabi` triple; a wildcard does not build it, so ask
for it by name:

```sh
bazel test //Packages/Platform:PlatformTests_maccatalyst
```

The README's "Mac Catalyst" section describes the rule and what it does not carry
over yet. Physical-device execution requires a
connected, provisioned device and a device runner. Bazelize therefore exposes
device bundles for honest build validation without reporting a runtime test:

```sh
bazel build //Packages/Package:Tests_ios_device_bundle \
  --platforms=@apple_support//platforms:ios_arm64
bazel build //Packages/Package:Tests_tvos_device_bundle \
  --platforms=@apple_support//platforms:tvos_arm64
bazel build //Packages/Package:Tests_watchos_device_bundle \
  --platforms=@apple_support//platforms:watchos_device_arm64
bazel build //Packages/Package:Tests_xros_device_bundle \
  --platforms=@apple_support//platforms:visionos_arm64
```

Dimensions written in the same `.when` are a `config_setting_group` with
`match_all`: for example, an iOS debug setting needs both the iOS constraint and
a debug compilation mode. A platform name without a corresponding Bazel
constraint is preserved behind a condition no generated target platform
carries, and generation reports that limitation instead of making the value
unconditional.

Two SwiftPM behaviours are matched on every generated `swift_library`:
`alwayslink`, because SwiftPM always links a package library, and
`always_include_developer_search_paths`, which is how a test-support library
such as `RxTest` finds XCTest. Every generated rule is also tagged `manual`: a
package target is built through the bundle rule that transitions it to a
platform, so a wildcard pattern must not compile an iOS-only package for the
host.

A C-family target's public headers are linked into a generated interface
directory with its module map beside them, and that directory is the header
search path. clang looks for `module.modulemap` in the directory a header was
found in, so the map has to sit next to the headers, and the checkout is not
ours to write into. A module map is what names a C-family module. Without one the module is named
after the label and the target cannot be imported by the name its own sources
use; a module map the package ships is preferred, because it is the interface
the package intends. Reaching it through a header search path is what lets every
consumer resolve the module — Swift or C-family, this package, another one, or an
Xcode target — since only a Swift consumer is handed a module by the rules.

A package's sources are linked one target at a time, so the rest of a checkout
stays out of the build, and `.bazelignore` keeps SwiftPM's working directory
out of it too. Both exist for the same reason: a package can carry `BUILD`
files of its own, and Bazel would load them as packages of this workspace.

A package's platform floor is deliberately ignored — honouring it per package
is exactly the rspm behaviour that pins us to 1.15.0. What that costs is in
stage 2's results below.

## Stage 0 results (measured)

Corpus: the **119 packages / 208 non-test targets** the 12 apps expand to, read
from the `dump.json` and `desc.json` rspm generates in its external repos (the
output of `swift package dump-package` and `describe`).

### Target kinds

| module type | count |
|---|---|
| SwiftTarget | 170 |
| ClangTarget | 50 |
| BinaryTarget | 2 |
| SystemLibraryTarget | 2 |
| PluginTarget | 1 |

No macro targets, and no mixed-language targets (SwiftPM before 6.5 does not allow them).
Nothing in the corpus exercises a macro or a source-generating plugin by being
built, so what covers those is `spm/`: one package per thing SwiftPM can do,
with tests that only pass if that thing was generated correctly.

### Build settings (targets / packages using them)

| setting | targets | packages |
|---|---|---|
| `swift.enableUpcomingFeature` | 116 | 5 |
| `c.headerSearchPath` | 44 | 28 |
| `swift.strictMemorySafety` | 23 | 4 |
| `swift.enableExperimentalFeature` | 21 | 14 |
| `swift.define` | 14 | 4 |
| `swift.swiftLanguageMode` | 13 | 13 |
| `swift.defaultIsolation` | 10 | 10 |
| `c.define` | 6 | 3 |
| `linker.linkedLibrary` | 1 | 1 |
| `linker.linkedFramework` | 1 | 1 |
| `swift.unsafeFlags` | 1 | 1 |

### Other shapes

- **resources**: 32 packages (37 `.copy`, 4 `.process`) → resource bundles and
  a `Bundle.module` accessor are required.
- **manifest shape**: 30 targets list `sources` explicitly, 32 use `exclude`,
  33 set `publicHeadersPath` → file collection for a clang target cannot rely
  on convention alone.
- **tools version** ranges from 4.2 to 6.3 (most common: 5.3, 30 packages).
- **plugin usage**: 9 packages, **all SwiftLint** (`SwiftLintPlugin` 5,
  `SwiftLintPlugins` 4) — lint only, they generate no source.
- **plugin target**: exactly one, swift-argument-parser's `GenerateManual`,
  consumed by nobody in the corpus.
- **binary target**: 2 (Sparkle's remote xcframework, CodeEditLanguages' local
  `.zip`).

### What that means

Taking "skip a lint-only build tool plugin with a warning" and "do not generate
a plugin target nobody consumes" as rules, **all 119 packages fall into stages
1–2**:

| Scope of the stage | Packages covered |
|---|---|
| pure Swift libraries, no resources | 58 |
| + clang / resources / binary / system | 61 (119 cumulative) |
| macros, source-generating plugins | 0 (none in the corpus; `spm/Macro` and `spm/BuildToolPlugin` cover them) |

The minimum stage each app needs (expanded from each workspace's
`Package.resolved`):

| app | pins | needs |
|---|---|---|
| Rectangle | 2 | stage 2 |
| SwiftBar | 5 | stage 2 |
| MonitorControl | 6 | stage 2 |
| iina | 4 | stage 2 |
| IceCubesApp | 20 | stage 2 |
| VirtualBuddy | 6 | stage 2 (only needs argument-parser's plugin target skipped) |
| UTM | 15 | stage 2 (same) |
| PlayCover | 8 | stage 2 (same) |
| CotEditor | 29 | stage 2 (+ SwiftLint plugin skipped) |
| CodeEdit | 34 | stage 2 (+ SwiftLint plugin skipped) |

So **macros and real plugins can be deferred as a whole**: stage 2 covers the
entire corpus.

## Stage 1 results (measured)

At this stage only pure-Swift package targets were generated, behind a flag
with rspm still the default. A target whose
kind is not generated yet is skipped with a warning, and so is every target
that depends on it: a library missing a target it links is worse than a library
that is not there at all.

Across the 7 green macOS apps, `bazel build //...`:

| app | result | blocking target kind |
|---|---|---|
| stats | builds | — |
| MacPass | builds | — |
| MonitorControl | needs stage 2 | Sparkle, binary target |
| SwiftBar | needs stage 2 | Sparkle, binary target |
| Rectangle | needs stage 2 | MASShortcut, clang target |
| iina | needs stage 2 | GRMustache.swift's `GRMustacheKeyAccess`, clang target |
| VirtualBuddy | needs stage 2 | BuddyKit, clang target |

Every failure is a missing target kind, not a wrong rule: the products that
reference a skipped target are the only unresolved labels.

## Stage 2 results (measured)

Every kind of target a package in the corpus is made of is generated: C-family,
resource-carrying, binary and system-library targets, next to the Swift ones.

`bazel build //...`, followed by launching the app:

| app | result |
|---|---|
| MonitorControl, SwiftBar, stats, Rectangle, MacPass, iina, VirtualBuddy | build and run |
| CodeEdit | every package builds; the app's own sources are rejected by Swift 6.4 |
| CotEditor | every package builds; the app's own sources are rejected by Swift 6.4 |
| IceCubesApp | every package builds; the app's own sources collide with the iOS 27 SDK (`SwiftUI.Document`) |
| UTM | its packages build; the app needs a prebuilt sysroot, and one source imports a header by basename through Xcode's project headermap |
| PlayCover | `swift package resolve` fails on the package's own manifest |

The four that do not build fail in code that is not generated here: three in
their own sources against a newer compiler and SDK, one in a package manifest
upstream.

### Platform versions

A package declares the platform versions it supports, and SwiftPM compiles each
of its targets at the higher of that and the consumer's. Bazelize compiles every
package target at the project's deployment target: the version lives in the
platform transition of the bundle rule that pulls the target in, and a library
rule has no version of its own. Honouring it per target is what pinned the rspm
dependency at 1.15.0 — later versions transition each target to its own floor
and then fail analysis when a dependency declares a higher one.

The version a package asks for is still decided, the way SwiftPM decides it:

1. what the manifest's `platforms:` declares for that platform;
2. else the oldest version SwiftPM builds that platform for — macOS 12, iOS and
   tvOS 15, watchOS 9, visionOS 1, Mac Catalyst 15, DriverKit 21;
3. else, for a platform the project builds without naming a version, what the
   installed SDK reports: the deployment target of the `XCTest` it ships, which
   is how SwiftPM asks the same question.

That version is compared with the lowest deployment target among the project's
own targets. A package that needs more is named at the end of the run, with both
versions, because the failure otherwise surfaces as an availability error deep
in someone else's source.

Compiling such a package at the version it asks for is not the answer, because
SwiftPM does not do that either. It rejects the graph:

```text
error: The package product 'Dep-product' requires minimum platform version 14.0
for the macOS platform, but this target supports 12.0
```

A module built for a newer platform cannot be imported by an older one — Swift
errors on that too — so the only resolution is the project raising its own
deployment target, or the package lowering what it declares. Saying which
package and which two versions is therefore the whole of it.

The same experiment shows SwiftPM raises *both* sides to its own floor before
comparing them (the project above declares macOS 11 and is reported as 12), so a
package that declares nothing is never the reason a graph is rejected. Only a
version a manifest states is reported here.

### Build tool plugins

A plugin reads whatever it likes under the package directory and puts its output
into the target that asked for it, not into itself. `spm/BuildToolPlugin` is the shape
of it: a plugin whose tool is an executable target of the same package, reading a
`.tb` file at the package root — a file that belongs to no target and is excluded
from one — and generating a source file for the package's test target.

Declaring that to Bazel means knowing commands only the plugin can produce, and a
plugin produces them over a protocol private to SwiftPM: the host asks for build
commands over a pipe, and the request carries the whole package graph in
SwiftPM's own `HostToPluginMessage` format.

A plugin itself is a `swift_binary` compiled against the toolchain's
`PackagePlugin`, and where that module sits is not written down as a path off
the generating machine: `copts` name it under `__BAZEL_SWIFT_TOOLCHAIN_PATH__`,
which `rules_swift`'s worker replaces with the toolchain it resolved for the
action, and `linkopts` name it under `__BAZEL_XCODE_DEVELOPER_DIR__`, which
`apple_support`'s `wrapped_clang` replaces with `DEVELOPER_DIR`. A plugin is
therefore built against whichever Xcode runs the build — the same one every
`swift_library` of the workspace is compiled with — rather than whichever one
generated the workspace.

So the workspace gets a host of its own. bazelize writes `plugin-host.swift`,
which implements only the part of that wire protocol a build tool plugin uses,
and `plugin-plan.json`, which carries one request per plugin invocation. Bazel
builds the host, the plugins and their tools; `bazel run //:plugins` runs each
request from their runfiles, and what a plugin writes goes straight into
`Packages/<Package>/Generated/<Target>Plugin/`. Generation ends by running it
once. A message the host cannot decode is reported as exactly that, rather than
read as an absent command, because the protocol belongs to the toolchain.

Those files are handed to the target that asked for the plugin the way SwiftPM
splits them itself:

- an extension the target compiles (`.swift` for a Swift target, `.c`/`.m`/… for
  a C-family one) goes into its `srcs`;
- a header is neither compiled nor bundled: it is an input of the generated
  source beside it, which includes it by name — and that is all SwiftPM offers
  either, since a hand-written source cannot reach a generated header;
- everything else is a resource of that target, so a target whose only resources
  come from a plugin gets a bundle, exactly as it does under SwiftPM.

What that buys and costs:

- A plugin's inputs need no declaring, and a `prebuildCommand` writing a whole
  directory needs no tree artifact: whatever it wrote is globbed afterwards.
- The generated sources change when bazelize runs again, not when their inputs
  do — already true of every file bazelize writes.
- Only a package in the project's own repository is run this way. Running a
  plugin costs a Bazel build of the host, the plugin and the plugin's own tool,
  and doing that for every dependency that merely lints would make generating a
  workspace unusable; a dependency's plugin is named at the end of the run
  instead.
- A plugin that could not run is named too: what the target loses is whatever
  the plugin generates, and the compile error names those files rather than the
  plugin.

## Stages and exit criteria

The exit criterion is the same at every stage: **the 12 apps at least hold
their ground** (the 7 green ones stay green, the blocked ones keep the same
reason), plus the unit tests and the snapshots of what a run writes for
`fixture/iOS`, `spm/TargetResource` and `spm/Platform`.

| Stage | Scope | Goal |
|---|---|---|
| 0 ✅ | measure the corpus | see above |
| 0.5 ✅ | the `//Packages` facade (aliases into rspm) | all apps; label shape settled |
| 1 ✅ | pure Swift library targets, `swiftLanguageMode` / `define` / upcoming and experimental features / `strictMemorySafety` / `defaultIsolation` / `interoperabilityMode` / `unsafeFlags`; unsupported kinds skipped with a warning, together with their dependents; behind a flag, rspm still the default | 58 packages build on their own |
| 2 ✅ | clang targets (`headerSearchPath` / `publicHeadersPath` / explicit `sources` / `exclude` / module maps), resources + `Bundle.module` accessor, binary targets (remote xcframework and local archive), system libraries | the 7 green apps build and run; every package of the other five builds |
| 3 ✅ | macro targets; per-target platform versions (nothing to build — SwiftPM rejects such a graph, so the report is the answer); build tool plugins, with host and plugins both built and run by Bazel | `spm/BuildToolPlugin`'s tests pass through a plugin-generated source |
| 4 ✅ | the rspm dependency, `Patches/`, the version gate and the mode flag are gone | the 7 green apps build and run |

Stage 4 removed the alternative rather than keeping a flag: two paths would
mean two dependency graphs, and the generated one is at least as good on every
app in the corpus.

## Registry packages

A dependency named by registry identity (`.package(id:)`) is generated like any
other. SwiftPM resolves one into an archive it unpacks under
`.build/registry/downloads/<scope>/<name>/<version>`, so what the rules point at
is a directory on disk; the identity it is filed under — `scope.name` — is what
the package directory is called, and a dependency naming either that or the bare
name resolves to it.

Resolution is SwiftPM's and needs a registry configured for the scope. A run
that cannot resolve carries on with whatever is already unpacked and says so at
the end, rather than losing a dependency quietly.

`spm/RegistryPackage` has an offline Bazel build/test CI lane. No registry is
reachable from this repository, so CI seeds the fixture's checked-in registry
contents under the generated workspace's `.build/registry/downloads`, using the
same setup as the unit test, and skips the native SwiftPM build/test control.
Fetching, checksum verification and version selection are therefore not covered
here.
