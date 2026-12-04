# TODO

中文版：[TODO.zh-Hant.md](TODO.zh-Hant.md)

What the SwiftPM side of bazelize does not do yet, and why. The fixture corpus
builds, tests, and runs the supported package shapes through both SwiftPM and
the generated Bazel workspace.

Ordered by what a user would hit first. Finished items are removed; their record
is in git history and the issues. Item numbers are identifiers other documents
and issues cite, so none is renumbered or reused, and gaps are expected.

## A. Generator behaviour

### A3. Not fixing for now: a resource bundle is flat, not wrapped

On macOS SwiftPM produces library and test resource bundles as
`Bundle.bundle/Contents/Resources/…`; rules_apple produces a flat
`Bundle.bundle/…` on every platform by design, which is the iOS shape.
Measured: `Bundle.module.infoDictionary` and every `url(forResource:)` lookup
answer the same on both, and only code that builds `Contents/Resources` paths
by hand would notice. Aligning those bundle shapes means not using
`apple_resource_bundle` and assembling them ourselves, which is not worth it.

`Compare Resource Bundles` keeps that physical layout difference explicit, then
normalizes the resource root and compares the library and test bundles in both
directions. Other known metadata, mode, and compiler-output differences are
individually named in `.github/scripts/bundle-differences.json`; an unlisted or
stale difference fails CI.

### A4. Not fixing for now: a dynamic library product becomes an ordinary library

The manifest still carries `{"library": ["dynamic"]}`, but `PackageProduct.kind`
collapses every library product to `.library`. The generated product is
therefore the same alias or `swift_library_group` as an automatic library, with
no note that SwiftPM was asked to vend a dynamic library.

No complete mapping has been chosen for the dylib-producing rule, product
facade, transitive linking, and packaging behaviour. Partial handling would
still leave the product contract unclear, so this remains documented and is
not scheduled.

### A6. Not fixing for now: configuration cannot select targets or disable generated features

The v1 `bazelize.yaml` schema configures the buildifier release and cache defaults.
Someone who must leave a target out cannot express that without forking the
input project or the generator.

The conservative target-selection contract is exact target names and an error
when an included target depends on an excluded one. Feature switches should be
added only for generated surfaces with a demonstrated cost or incompatibility;
keys name user-visible capabilities rather than internal plugin classes.
Bazel/BCR dependency pins remain generator-owned, and Swift package versions
remain owned by `Package.resolved`.

### A8. Two iOS product types an app embeds are left open

App Clips, iMessage extensions, sticker packs, tvOS app extensions and iMessage
apps are generated. Two cases are not:

- **A sticker pack inside an ordinary app is left out of it.** Xcode embeds one
  in any app's `PlugIns`; rules_apple's `ios_application.extensions` accepts only
  `IosExtensionBundleInfo`, which `ios_sticker_pack_extension` does not provide.
  The generator writes the sticker pack's own rule and says so in a note;
  `ProductKinds` is the case that prints it.
- **An iMessage app has no fixture.** Tuist has no product for
  `com.apple.product-type.application.messages`. It was verified by hand: a
  Tuist project whose target was retyped in `project.pbxproj` and stripped of
  sources builds with `xcodebuild`, and its generated `ios_imessage_application`
  builds with Bazel into the same layout — the extension in `PlugIns` and the
  stub executable. Nothing in CI repeats that.

### A9. A watch-only iOS container is not generated

Xcode copies its platform's `MessagesApplicationStub` into the container
(`watch2AppContainer`) rather than linking an executable. The generated
`ios_application` failed to link with an undefined `_main`; it cannot faithfully
reproduce that stub packaging. The generator emits a note and still generates the
contained watch app, which can be built independently. This container has no CI
fixture; its Xcode build and the Bazel link failure were verified manually.
Support needs a rule that bundles the platform stub, not a fabricated `main`.

## B. Coverage

### B2. `.xcmappingmodel` — not planned

Its source is a Core Data XML persistent store that only Xcode's modeler
writes; a hand-written `xcmapping.xml` is rejected by `mapc` (`Unknown store
type, format, or version`), and there is no sample on a machine with Xcode
installed to copy the format from. Nothing about it is particular to bazelize
either: it is globbed and grouped exactly as `.xcdatamodeld` is, which is built
and asserted, and what would compile it is rules_apple's own action.

What migration is actually built on — a versioned `.xcdatamodeld` with both
versions in the bundle and a mapping derivable between them — is covered.

## C. Process

### C1. Sub-packages have no tests — by design

Fixtures with no tests are not padded with assertions that prove nothing. On
the Bazel side, CI asks `bazel query 'tests(//...)'` before invoking
`bazel test //...`; executable-only packages such as `spm/ExecutableResource`
are built and run by their dedicated program step without turning an empty test
selection into a lane failure.

Thirteen sub-packages (`vendor-kit`, `Alt`, `Other`, `Stamping`, `Marking`,
`Products`, `Macro/Provider`, `Trait/Dependency`, `TraitGraph/*Dependency`,
`DependencyCondition/Extras`, `DependencyCondition/LinuxOnly`) likewise have
nothing of their own to assert.

The SwiftPM side asks the manifest rather than the directory tree: the lane
reads `swift package dump-package` to decide whether a package has anything to
build and whether it has a test target. `spm/TargetPath` keeps its tests in
`Code/Tests`, and they run on both sides.

### C3. `TargetEmbed` is run with `--build-system native`

On the toolchain that lane was written against, `swiftbuild` generated no
`PackageResources` for `.embedInCode` at all — Xcode 27's does — while `native`
has generated it all along. The lane names the build system that implements the
rule rather than inheriting whichever the runner ships, which is why that rule
has a package of its own.

### C5. Not planned: generation opting into formatting

The current contract is explicit formatting with `bazel run //:format`;
generation itself does not format. If generation gets an opt-in, decide between
a `--format` flag and a persistent configuration key. It must invoke the
workspace's `//:format`, which downloads the configured buildifier release and
verifies its checksum, rather than using an arbitrary executable from `PATH`.

Adopting formatted generated output requires re-recording every generated
workspace snapshot. Only after that can the lint gate reject format differences
as well as lint warnings.

Issue #48 proposed the opt-in and was closed as not planned.
