# TODO（中文版）

英文版：[TODO.md](TODO.md)。兩份內容相同。

bazelize 在 Xcode 與 SwiftPM 兩邊的待辦。支援的套件形狀、fixture 覆蓋範圍與已知限制
記載於 [SwiftPM 文件](docs/SPM_ZH.md)與 [fixture 指南](spm/README.md)；真實 app 的
lane 說明見 [Compatibility](docs/Compatibility_ZH.md)。

依「使用者最先踩到什麼」排序。已完成、決定不做或交給使用者的項目會移除，紀錄在 git
歷史與 issue。項目編號是其他文件與 issue 會引用的識別碼，所以不重新編號、也不重用，
缺號是正常的。標示「待實驗」的項目是實驗：處理掉它的 pull request 會一併移除該項。
標示「待決定」的項目還沒有共識的方向，因此還沒有 issue。

## A. 產生器行為

### A11. visionOS target 會讓產生中止 — #225

Xcode 的 `SDK` enum 沒有 `xros`，visionOS target 會丟出
`UnsupportedTarget.applicationPlatform`（`Codegen+Application.swift:19-20`），而
`Rules+Apple+VisionOS.swift` 只包了 `visionos_unit_test`。

已決定：產生 `visionos_application` 與 visionOS 的 unit、UI test，包括
`SUPPORTED_PLATFORMS` 含 `xros` 的 multiplatform target 的 `<name>_visionos` 變體；
visionOS 比照其他平台寫入 `build --minimum_os_version`，前提是確認它不會改變其他平台的
編譯（Bazel 沒有 `--visionos_minimum_os`）。

等待 rules_apple：它的 visionOS framework rule 沒有 `platform_constraint_attrs()`
（5.4.0、5.5.0 與 `master` 都只有 `visionos_application` 有），`visionos_extension`
則被 `apple/internal/visionos_rules.bzl` 的 `.bzl` visibility 擋住。rules_apple 修好
之前，visionOS 的 framework 或 app extension 會以說明此原因的錯誤中止產生。

### A12. 數種 Xcode product type 會讓產生中止 — #239

`Codegen+Target.swift:95` 對沒有 case 的 product type 一律 throw，而 Xcode 27.2 的
spec 列出的 type 比 `Xcode+ProductType.swift` 認得的多。
`app-extension.intents-service` 不是缺口：Xcode 只在 watchOS 用它，iOS 的 Intents
extension 是一般的 `app-extension`。

已決定：列出每種 product type 並在程式中分類——可透過 rules_apple 建置（每種一個
child pull request）、rules_apple 目前不支援、已淘汰並附 Xcode 的原因，或 Swift Build
內部用。`watchkit2-extension` 繼續支援，執行結束時提醒它已淘汰。

### A16. `MODULE.bazel` 的 module 名稱是 `example` — #226

draft pull request #228 拿掉 `module()` 呼叫。它維持 draft，直到 rules_apple 發布 A11 所
等的 visionOS constraint 修正，並在該版本上重新驗證。

### A17. Linker flag 殘留 Xcode toolchain 變數 — [#273](https://github.com/XCodeBazelize/Bazelize/issues/273)

`OTHER_LDFLAGS` 可能以 `-L$$(DT_TOOLCHAIN_DIR)/usr/lib/swift/macosx` 傳入產生的
rule。靜態預建 fixture 可建置並輸出 `42`，但 ld 會警告該字面值搜尋路徑不存在。
在為 Bazel 跳脫前解析可支援的 build-setting 與 toolchain 引用，保留 symbol 中的
字面值 dollar sign，並回報仍無法解析的引用。可執行的驗收條件已記錄於 issue。

### A18. 依 configuration 而異的 build setting 被壓成單一值 — [#275](https://github.com/XCodeBazelize/Bazelize/issues/275)

`OTHER_CFLAGS[config=Debug]` 與 `[config=Release]` 這類設定，在產生的 rule 中只剩一個值，
也沒有任何產生的 target 對 `//:Debug` 或 `//:Release` 做 select。`--mode`、`--config`、
`--//:mode` 都會設定 `//:mode`，但都不會改變 compiler 或 linker 輸入。應將不同的值以對
configuration setting 的 `select()` 輸出；可執行的驗收條件已記錄於 issue。

## D. 程式組織

### D2. 重建產生器擁有的目錄時吞掉錯誤 — #229

pull request #230。

### D3. SDK 查詢失敗被當成「沒有 SDK framework」 — #231

pull request #233。

### D7. 待決定：各平台的 rule factory

同一平台內有些 factory 完全相同（`ios_framework` 與 `ios_static_framework`）；跨平台的
屬性清單則不同，與 rules_apple 的 rule 一致（`tvos_static_framework` 沒有
`families`、`hdrs`、`strings`；`ios_application` 有 19 個參數，`tvos_application` 10
個）。從程式看不出某個屬性是刻意不放還是漏掉。

## E. Bazel 版本跟進

### E5. 待實驗：`--file_write_strategy=remote`

Bazel 9.4.0rc1 新增：building without the bytes 時，file-write action 的輸出留在 remote
或 disk cache。9.4 之前沒有這個旗標，寫了會讓每個指令失敗。等 9.4 正式發布並依 E1 的流程
升級後再評估：有 remote cache 時自動寫入、提供成 cache 選項，或交給 `user.bazelrc`。

### E6. README 的依賴 pins 已過時 — [#270](https://github.com/XCodeBazelize/Bazelize/issues/270)

README 的現行版本段落仍寫 rules_swift 4.4.0、apple_support 2.13.0，但生成 catalog
與 `docs/Versions.md` 已釘住 4.5.0、2.14.0。讓 README 引用既有版本紀錄，避免 catalog
更新還要維護第二份清單；特定 release 的說明保留為歷史功能註記。

### E7. 等 rules_apple：App Intents hint 依宣告而非 import 加上 — [#240](https://github.com/XCodeBazelize/Bazelize/issues/240)

rules_apple 5.5.0 在帶 hint 的圖內沒有任何 intent 宣告時讓 bundle 失敗：metadata
processor 沒有輸出（`skipping writing output`），wrapper 接著排序不存在的
`version.json`。app 的 intent 全都屬於它嵌入的 framework 時也會失敗。因此 Bazelize 只為
語法上宣告了 intent 的 library 加 hint，rules_apple 會拒絕的圖則不加 hint，並在執行結束時
列出。base protocol 只在其他 module 可見（預建 binary、SDK interface 以外的 module）時，
其 conformance 沒有 metadata。rules_apple 之後的版本若接受沒有 intent 的圖，可放寬為
「import AppIntents 的 library 即加 hint」。

