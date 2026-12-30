# Upstream changes to watch

中文版：[Upstream_ZH.md](Upstream_ZH.md)

This page lists changes upstream has announced but not yet made that would move
a baseline Bazelize is compared against. They are not work items. An entry is
written when the change is announced; once the change happens, the entry becomes
an item in [TODO](../TODO.md) with an issue and leaves this page.

Each entry names its source, what it would change for Bazelize, and the event
that turns it into work.

## Xcode builds Swift packages with SwiftPM's builder

- **Source:** Xcode 26 previews a new implementation of Swift package builds,
  based on code shared with Swift Package Manager, and says it "will become the
  default in a future release". It is opted into with
  `defaults write com.apple.dt.Xcode IDEEnableNewPackagePIFBuilder -bool YES`
  ([Xcode 26 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-26-release-notes),
  Swift Packages, 132025293). The release notes for Xcode 26.1 through 26.4 and
  27 through 27.3 do not mention it again.
- **Effect:** Bazelize takes package semantics from SwiftPM
  (`swift package dump-package`, `Sources/Commands/Commands+SwiftPM.swift`),
  while the Xcode side of the compatibility lane and CompareBundles builds with
  `xcodebuild`. With the new builder, Xcode's package products move toward
  SwiftPM's. The accepted differences recorded against Xcode products, in
  `.github/scripts/bundle-differences.json` and in the lane's notes in
  [Compatibility](Compatibility_ZH.md), then need to be checked again: some may
  disappear, and a stale one fails CI.
- **Becomes work:** when an Xcode release makes the new builder the default.
