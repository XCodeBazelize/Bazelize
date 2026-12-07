iina:

部分 dylib 不在 repo 裡，是 `other/download_libs.sh` 從 feed 抓的，而 feed 只留最新一版：
在那個 revision 上，它列的 71 個函式庫有 48 個已經不在，少掉的 symbol 會以
`cannot find 'MPV_FORMAT_FLAG' in scope` 這種形式出現在 Swift 編譯錯誤裡。
lane 把 feed 釘在檔案清單對得上該 revision 的版本（1.4.2），問題就消失了。

plist 的 `$(xxx)`：專案自己宣告的（pbxproj／xcconfig）與 Xcode 從 toolchain 帶入的
（`SDK_VERSION`、`XCODE_VERSION_*`、`SDK_NAME`、`PLATFORM_NAME`、`CONFIGURATION`）
都在 Swift 層取代掉了，剩下 `plisttool` 自己認的那幾個原樣交給 rules_apple。
只存在於 CI 環境或 secret 的設定仍然解不出來——那種 key 會被丟掉並具名回報。

Compatibility lane（`.github/workflows/compatibility.yml`）目前沒跑的，在該檔裡以
註解保留，各自寫明原因：

- **MacPass**：Carthage 依賴宣告的 deployment target 是 10.9–10.15，低於 Xcode 27
  接受的 12.0，`carthage bootstrap` 在第一個套件就失敗、`Carthage/Build` 從來沒被
  寫出來，app 因此什麼都連不到。lane 設定改不動這件事。
- **CodeEdit**：先前量測時，Swift 6.3 拒絕舊編譯器接受的 `self` 在所有 stored property
  初始化前使用，`xcodebuild` 同樣失敗。
- **UTM**：五個 macOS target 的 deployment target 是 11.3，低於 Xcode 27 接受的 12.0；
  sysroot 要靠 `scripts/build_dependencies.sh` 從原始碼建，或從需登入的 GitHub Actions 下載，
  lane 兩者都做不到。
- **PlayCover**：沒有提交 `Package.resolved`，依賴每次浮到最新；resolution 本身就在使用
  `visionOS` 的 manifest 上失敗。
- **CotEditor**：不是工具鏈的問題，是我們這邊的：Xcode 能建，產生出來的 build 不能
  （跨 app target 與 local package 的存取層級、一個編譯器放棄型別檢查的運算式）。

NetNewsWire（不產生 application rule）、Mastodon（釘住的 Nuke 在 Xcode 27 失敗）與
Swiftfin（SwiftPM resolution 失敗）也量測過，只在該檔留下 revision 供重現。

目前 CI 的 SwiftPM build、test、run jobs 都使用 ARM `xcode-27` image，明確選定
Xcode 27.2（`DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer`），並使用
SwiftPM 預設的 `swiftbuild`，沒有 build-system override。Bazelize 本身最低需要
Swift 6.4（Xcode 27 世代）；host tests 也在 ARM runner 執行。

以下是先前 Xcode 26 與 27 世代的歷史量測，不代表目前 CI 的工具鏈配置：當時多數 lane
使用 Xcode 26.6（Swift 6.3），Maccy 與 xcproj 格式的 iOS lane 使用 `xcode-27` image，
本機使用 Swift 6.4。當時觀察到的 build tool plugin 差別：

- 6.3 用 product 名查 plugin 的 tool，6.4 接受 target 名。
- 6.3 不為 C 系 target 跑 build tool plugin，而且**回報成功**——沒有產物也沒有錯誤。
  6.4 會跑。Xcode 的 build system 兩邊都不跑，所以 iOS fixture 裡不放 plugin：
  macro 與 plugin 的樣本都在 `spm/`，那裡沒有 Xcode 專案。
- 沒宣告 `platforms:` 的 package，6.3 用它支援的最舊 macOS 去建 macro，會和
  swift-syntax 宣告的版本打架。
