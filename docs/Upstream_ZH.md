# 要留意的上游變化

English: [Upstream.md](Upstream.md)

本頁列出上游已宣布、尚未發生、會改變 Bazelize 比對基準的變化。它們不是待辦。變化宣布時
寫進來；變化實際發生時，該條目轉成 [TODO](../TODO.zh-Hant.md) 的項目並開 issue，同時從本頁
移除。

每個條目寫明來源、對 Bazelize 的影響，以及什麼事件會讓它變成待辦。

## Xcode 以 SwiftPM 的 builder 建置 Swift package

- **來源：** Xcode 26 預覽一套新的 Swift package 建置實作，以和 Swift Package Manager 共用的
  程式碼為基礎，並說它「will become the default in a future release」。以
  `defaults write com.apple.dt.Xcode IDEEnableNewPackagePIFBuilder -bool YES` 啟用
  （[Xcode 26 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-26-release-notes)，
  Swift Packages，132025293）。Xcode 26.1 到 26.4、27 到 27.3 的 release notes 都沒有再提到。
- **影響：** Bazelize 的 package 語意取自 SwiftPM（`swift package dump-package`，
  `Sources/Commands/Commands+SwiftPM.swift`），而 compatibility lane 與 CompareBundles 的
  Xcode 端以 `xcodebuild` 建置。改用新 builder 後，Xcode 建出的 package 產物會向 SwiftPM 靠攏。
  以 Xcode 產物為基準記錄的已接受差異，也就是 `.github/scripts/bundle-differences.json` 與
  [Compatibility](Compatibility_ZH.md) 裡 lane 的紀錄，屆時要重新檢查：有些差異可能消失，
  而過時的差異會讓 CI 失敗。
- **何時變成待辦：** 某個 Xcode 版本把新 builder 改為預設時。
