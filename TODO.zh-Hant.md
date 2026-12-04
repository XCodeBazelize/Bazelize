# TODO（中文版）

英文版：[TODO.md](TODO.md)。兩份內容相同。

bazelize 的 SwiftPM 這一側還沒做的事，以及為什麼。fixture corpus 會把支援的套件
形狀分別透過 SwiftPM 與生成的 Bazel workspace 建置、測試並實際執行。

依「使用者最先踩到什麼」排序。已完成、決定不做或交給使用者的項目會移除，紀錄在 git
歷史與 issue。項目編號是其他文件與 issue 會引用的識別碼，所以不重新編號、也不重用，
缺號是正常的。標示「待實驗」的項目是實驗：處理掉它的 pull request 會一併移除該項。

## A. 產生器行為

### A3. 待實驗：讓 resource bundle 與 Xcode 的一致，不再扁平

macOS 上 SwiftPM 的 library 與 test resource bundle 是
`Bundle.bundle/Contents/Resources/…`；rules_apple 在所有平台都刻意產扁平的
`Bundle.bundle/…`，那是 iOS 的形狀。實測過：`Bundle.module.infoDictionary` 與
各種 `url(forResource:)` 查找在兩邊答案相同，只有自己手拼
`Contents/Resources` 路徑的程式碼會看見差異。要對齊這些 bundle 形狀就得放棄
`apple_resource_bundle` 自己組 bundle。實驗就是在 macOS 上這樣做，再與 Xcode 建出來的
結果比較。

`Compare Resource Bundles` 會明確留下這個實體 layout 差異，再正規化 resource root，
雙向比較 library 與 test bundles。其他已知的 metadata、mode 與 compiler output
差異都逐項列在 `.github/scripts/bundle-differences.json`；未列出或已消失的差異會讓
CI 失敗。

### A4. 待實驗：dynamic library product 會變成一般 library

manifest 仍帶著 `{"library": ["dynamic"]}`，但 `PackageProduct.kind` 把所有 library
product 都折成 `.library`。所以生成的 product 與 automatic library 一樣，只是一個
alias 或 `swift_library_group`，也沒有 note 說 SwiftPM 原本要求的是 dynamic library。

目前還沒有決定完整的 dylib rule、product facade、transitive linking 與 packaging
契約。實驗就是選定一種做法，看它留下哪些仍不清楚的地方。

### A8. app 內嵌的 iOS product type 有兩種情況未解

App Clip、iMessage extension、sticker pack、tvOS app extension 與 iMessage app 都會
生成。還沒解決的兩種，都待實驗：

- **一般 app 裡的 sticker pack 會被拿掉。** Xcode 可以把 sticker pack 嵌進任何 app
  的 `PlugIns`；但 rules_apple 的 `ios_application.extensions` 只接受
  `IosExtensionBundleInfo`，而 `ios_sticker_pack_extension` 不提供它。generator
  會照樣寫出 sticker pack 自己的 rule，並發一則 note 說明；`ProductKinds` 就會印出
  這則 note。
- **iMessage app 沒有 fixture。** Tuist 沒有對應
  `com.apple.product-type.application.messages` 的 product。這部分是手動驗證的：
  把一個 Tuist 專案的 target 在 `project.pbxproj` 裡改成這個類型並拿掉原始碼後，
  `xcodebuild` 可以 build，生成的 `ios_imessage_application` 也能用 Bazel build，
  結構相同——extension 在 `PlugIns`，外加 stub 執行檔。CI 裡沒有重複這個驗證。

### A9. 待實驗：watch-only iOS container 不生成

Xcode 將平台的 `MessagesApplicationStub` 複製進 container（`watch2AppContainer`），
而非連結出執行檔。生成的 `ios_application` 會因缺少 `_main` 而連結失敗，無法忠實
重現這種 stub 打包。generator 會發出 note，仍照常生成內部 watch app，讓它可以獨立
build。container 沒有 CI fixture；Xcode build 與 Bazel 連結失敗已手動驗證。要支援它，
需要能打包平台 stub 的 rule，而非自行編造 `main`；實驗就是寫出這樣的 rule。

## B. 覆蓋率

### B2. 待實驗：`.xcmappingmodel`，從 Xcode 產生的 mapping model 開始

它的原始檔是 Core Data 的 XML persistent store，只有 Xcode 的 modeler 寫得
出來；手寫的 `xcmapping.xml` 會被 `mapc` 拒絕（`Unknown store type, format,
or version`）。實驗從 Xcode 產生的 mapping model 開始，再往下用生成的 workspace
build 它。它對 bazelize 來說沒有特別之處：glob 與分組的路徑與 `.xcdatamodeld`
完全相同，而後者有 fixture 也有斷言；真正會編譯它的是 rules_apple 自己的 action。

migration 真正立足的東西 —— 有版本的 `.xcdatamodeld`、兩個版本都在 bundle 裡、
兩版之間能推導出 mapping —— 已經覆蓋了。

## C. 流程

### C1. 子套件沒有測試 —— 刻意如此

沒有測試的 fixture 不會為了湊數塞入證明不了任何事的斷言。Bazel 這側的 CI 會先問
`bazel query 'tests(//...)'`，有結果才執行 `bazel test //...`；
`spm/ExecutableResource` 這類只有 executable 的套件照常建置，並由專用 program step
實際執行，不再因空的 test selection 讓 lane 失敗。

13 個子套件（`vendor-kit`、`Alt`、`Other`、`Stamping`、`Marking`、`Products`、
`Macro/Provider`、`Trait/Dependency`、`TraitGraph/*Dependency`、
`DependencyCondition/Extras`、`DependencyCondition/LinuxOnly`）同樣沒有自己的內容
需要斷言。

SwiftPM 這側問的是 manifest 而不是目錄：lane 讀取 `swift package dump-package`，
判斷套件有沒有東西要建置、有沒有 test target。`spm/TargetPath` 把測試放在
`Code/Tests`，兩側都會執行。

### C3. `TargetEmbed` 用 `--build-system native` 跑

在當初寫那條 lane 的工具鏈上，`swiftbuild` 完全不產 `.embedInCode` 需要的
`PackageResources` —— Xcode 27 的會 —— 而 `native` 一直都會產。那條 lane 指名
實作了這條規則的 build system，而不是繼承 runner 當下附的那個；這也正是那條規則
被拆成獨立套件的原因。
