# Instagram 限時動態內部驗證

本次整合接續 [PR #728](https://github.com/ExpTechTW/DPIP/pull/728) 的地震分享自訂。
PR 2 以該 PR 的分支為基底，公開建置的功能預設值維持關閉。

## 啟用方式

預設 Debug、Profile、Release 都關閉。由 repo 根目錄執行
`tool/dev/instagram_stories_internal.sh` 明確啟用。這個指令使用 production
renderer 與正式套件識別碼 `com.exptech.dpip.dpip`（iOS）及 `com.exptech.dpip`
（Android），讓 Meta 平台設定與待驗證的裝置套件一致。請將產物留在內部裝置，
並在建置其他用途的套件前留存或移出本次產物，避免共用建置路徑覆蓋檔案。

Flutter 讀取 `DPIP_INSTAGRAM_STORIES_INTERNAL=true`。Android 由同一個 Dart
define 設定合併 manifest 中 provider 與到期 receiver 的 `android:enabled`，MainActivity
依 provider 是否啟用註冊通道。iOS 啟動指令選用內部 xcconfig，Swift 讀取
最終 Info.plist 的 `DPIPInstagramStoriesEnabled` 後才註冊通道。iOS 方案也略過
既有 Crashlytics dSYM 上傳階段。一般建置保留 Instagram URL scheme 查詢宣告
與 Android 套件可見性宣告，功能入口和原生通道則依上述建置設定啟用。

## 簽署裝置指令

沿用已核准的本機簽署與測試裝置。使用專用測試機或與既有安裝相同的簽章，
先確認裝置上的 DPIP 資料可以保留。

### iOS

```sh
xcrun devicectl list devices
tool/dev/instagram_stories_internal.sh run --release -d '<iPhone UDID>'
```

這條命令使用 Flutter 的裝置建置與既有 Xcode 簽署。若要驗證已簽署的 archive，
以同一組內部設定準備 Flutter，並套用團隊已核准的簽署流程。

```sh
tool/dev/instagram_stories_internal.sh ios --release --config-only
out="$PWD/build/instagram-stories-signed"
XCODE_XCCONFIG_FILE="$PWD/ios/Flutter/InstagramStoriesInternal.xcconfig" \
  xcodebuild archive -workspace ios/Runner.xcworkspace -scheme production \
    -configuration Release -destination 'generic/platform=iOS' \
    -clonedSourcePackagesDirPath "$PWD/build/ios/SourcePackages" \
    -derivedDataPath "$out/DerivedData" -archivePath "$out/DPIP.xcarchive"
app="$out/DPIP.xcarchive/Products/Applications/Runner.app"
link_map="$(find "$out/DerivedData/Build/Intermediates.noindex/ArchiveIntermediates" \
  -name Runner-LinkMap-normal-arm64.txt -type f -print -quit)"
tool/dev/verify_report_picture_package.sh ios "$app" native/eq_report_pic/production "$link_map"
```

### Android

```sh
adb devices -l
tool/dev/instagram_stories_internal.sh android
apk="$PWD/build/app/outputs/flutter-apk/app-production-release.apk"
apksigner verify --print-certs "$apk"
adb -s '<Android serial>' install -r "$apk"
adb -s '<Android serial>' shell am start -W -n com.exptech.dpip/.MainActivity
```

`apksigner` 位於 Android SDK `build-tools` 目錄。當本機缺少
`android/key.properties` 時，repo 的 Release 建置使用 Debug key。
正式簽章驗收須比對 `apksigner` 輸出與已核准的憑證指紋。遇到簽章衝突時保留既有
安裝，改用相容的測試簽章或專用測試機。

## 裝置驗收清單

1. 以現代地震報告開啟分享面板，確認預設 9:16、站點地圖模式、沿用 DPIP 主題。
   分別確認 9:16 全版背景與 4:5 可移動貼紙出現在 Instagram 編輯器。
   16:9 應保留複製、儲存及系統分享。
2. 以有測試角色的帳號及未受邀、沒有 App Role 的一般帳號各重做兩種模式。
   記錄 OS、Instagram 版本、套件簽章、帳號類型、匯入結果和錯誤。
   若需要驗證發佈，依團隊核准的測試帳號與可見範圍執行。
3. 複製 → Stories → 返回 → 再複製，確認新複製結果可用。iOS 刻意讓開啟失敗，
   接著立刻複製其他內容，等到期後驗證該份內容仍可貼上。舊版 iOS 驗證未安裝
   時的可用性預查。iOS 27+ 驗證點擊後才得到開啟結果。
4. Android 連續分享、切到背景後延遲讀取、結束 DPIP 程序並重開，驗證未到期且
   接收 Activity 仍有授權的 URI 可用，以及到期拒絕新讀取。既有已開啟的檔案
   描述符可由接收端讀完。容量飽和時確認仍在匯入的圖保留，並於到期後可再分享。
5. 重新建置對照的預設停用版，確認同一份報告沒有 Instagram 入口，且三個既有
   匯出動作仍可完成。

## Meta 文件與責任歸屬

- Meta 的 Stories 文件要求使用發送端的 Meta App ID，並記載 Android
  `source_application`、iOS URL scheme、背景及貼紙資料欄位。實作沿用 POC
  的 App ID，透過原生交接開啟編輯器。Meta 的背景最低尺寸為 720×1280，
  貼紙尺寸屬建議值。DPIP 對自己產出的兩種格式採精確尺寸檢查。
  [Sharing to Stories](https://developers.facebook.com/documentation/instagram-platform/sharing-to-stories/)
- Meta 的發布文件把發布定義為開放給沒有 App Role 的帳號，並分別描述 use
  case 的 Go live、App Type 的 Live mode、App Review、進階存取與 Business
  Verification。Stories 文件沒有列出這個原生交接在現有 App ID 上的專屬審查
  項目。實際 App Type／use case、發布狀態、平台設定、審查及驗證要求，由
  **Meta App 管理員**在 Dashboard 確認。由 **行動 QA** 用一般帳號驗證。
  [Meta Publish](https://developers.facebook.com/documentation/development/release/)
- **Meta App 擁有者**應確認 POC App ID 的所有權，指定可信任的備援管理員，
  依工作分派 Developer 和 Tester，並記錄交接與離職撤權程序。若 App 已連結
  團隊 Business Portfolio，角色透過 Business Manager 管理。是否需新增或
  移轉 Portfolio，由擁有者依目前歸屬與 Dashboard 要求決定。
  [Meta App Roles](https://developers.facebook.com/documentation/development/build-and-test/app-roles/)
- **品牌負責人**另行確認字標或圖示的使用方式和再散布條件。Meta Brand 資源
  頁在本次查閱要求登入，現行 UI 使用原有相機圖示。
  [Instagram Brand Resources](https://about.meta.com/brand/resources/instagram/instagram-brand/)
- Apple 自 iOS 27 棄用 `canOpenURL`，建議嘗試開啟並處理失敗。舊系統仍走
  公開預查 API。Stories 寫入五分鐘本機剪貼簿項目。失敗、切換 App 或程序結束
  時由系統對該項目到期，DPIP 不讀取、還原或清空一般剪貼簿。
  [iOS 27 Release Notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27-release-notes?changes=latest_maj_2_9_8__1_5_10__4)
  [UIPasteboard expirationDate](https://developer.apple.com/documentation/uikit/uipasteboard/optionskey/expirationdate)
  [UIPasteboard localOnly](https://developer.apple.com/documentation/uikit/uipasteboard/optionskey/localonly)
- Android 背景以 intent data 的唯讀 grant 交接。貼紙保留 Meta 的
  `interactive_asset_uri`，把同一 URI 放進 ClipData 交給系統建立 Activity
  grant。這與 Meta 範例的手動 package grant 有差異，由 **Android QA**
  在實機確認 Instagram 的延遲匯入。接收 Activity 結束後，系統會結束其
  intent grant。DPIP 到期回收，provider 可在程序重啟後拒絕已到期的新讀取。
  [Android Intent](https://developer.android.com/reference/android/content/Intent#FLAG_GRANT_READ_URI_PERMISSION)
  [Activity URI permissions](https://developer.android.com/reference/android/app/Activity#permissions)
  [Android FileProvider](https://developer.android.com/reference/androidx/core/content/FileProvider)

## 2026-12-01 人工驗收

開發者確認測試時 Meta App 為未發布（Unpublished），兩端皆使用沒有 Meta App Role
的一般 Instagram 帳號。

| 平台 | 環境 | 9:16 全版背景 | 4:5 可移動貼紙 |
| --- | --- | --- | --- |
| iOS | 實體裝置 | PASS | PASS |
| Android | 模擬器 | PASS | PASS |

兩端均成功將素材匯入 Instagram 限時動態編輯器。PASS 的範圍是上述環境的編輯器匯入。
iOS 人工回報未提供機型、OS、Instagram 版本或簽署憑證。Android 人工結果的環境為
模擬器，既有 Android 模擬器封裝記錄見下表。公開發布所需的 Meta 發布、App Review
及 Business Verification 適用性仍待確認。

## 2026-12-01 既有本機驗證結果

| 驗證 | 結果 |
| --- | --- |
| Flutter 與 repo 閘門 | `tool/check.sh` 全數通過，Flutter 5,102 通過、55 跳過。分享面板 57 項單獨通過，包含 Android 準備階段關閉面板與停用版既有動作。 |
| Renderer ABI | 重新執行 `tool/dev/test_report_picture.sh`，56 項通過。 |
| iOS 原生 | iOS 27.2 模擬器上的完整 RunnerTests 為 525 通過、5 跳過，包含 6 項 Stories 測試。 |
| Android 原生 | 13 項 Stories Robolectric 測試與 `tool/dev/lint_android.sh` 通過。涵蓋暫存檔、逾時、授權範圍、重啟復原、容量、清理例外與 Activity 失效。 |
| Android 模擬器 | Android 17／API 37、Instagram 457.0.0.55.73。以 Debug 憑證簽署的內部 Release APK，在真實 Instagram 編輯器看到 9:16 背景與 4:5 貼紙。兩次使用同一張現代地震報告，從編輯器捨棄測試內容。換回預設停用的 Release APK 後，分享面板顯示複製、儲存及分享。 |
| 建置模式 | iOS 的 Xcode 設定與 Dart defines，以及 Android 的合併 manifest，在兩種狀態下皆核對 Debug、Profile、Release。預設版停用，內部版啟用。 |
| iOS 最終封存 | 內部及預設版的無簽署 arm64 archive 均保留 11 個動態匯出，且連結查核指向已驗證的 production 靜態庫。兩份最終 Info.plist 的啟用值符合各自設定，均含 `instagram-stories` 查詢宣告。 |
| Android 最終封裝 | 內部及預設 APK、預設 AAB 的 arm64-v8a／x86_64 renderer 各有 11 個動態匯出。APK、AAB、universal APK 與 split APK 通過 repo 的內容及 16 KiB 對齊檢查。內部 APK 的 provider 限定私有 `cache/instagram-stories/`，預設 APK 的 provider 為 disabled。 |
| 簽署與實機（當時狀態） | iOS 封存為無簽署，Android 模擬器使用 Debug 憑證。原本待補的實機與一般帳號證據，以本頁人工驗收及發布閘門更新為準。 |

本機記錄位於 `build/instagram-stories-validation/`。設定矩陣見
`ios-configuration-matrix.log` 和 `android-configuration-matrix.log`，封裝證據見
`ios-*-abi.log`、`android-*-abi.log` 和 `android-elf-exports.log`，
模擬器匯入畫面見 `android-story-background.png` 和 `android-story-sticker.png`。

## PR 2 Android 素材期限

- 每份 PNG 的五分鐘期限由 `SystemClock.elapsedRealtime()` 計算，包含深度休眠。
  待交接 token、provider 開檔、程序重啟掃描、寫入前回收和排程清理都採用此期限。
  剛好到五分鐘就拒絕新開檔，已開啟的描述符仍可讀完。牆上時鐘或檔案修改時間
  改變時，素材期限維持原值。
- 原始 PNG 與固定長度的版本化期限資料先寫入私有暫存目錄，寫完後在同一父目錄用
  原子移動一併發布。期限資料記錄建立時的單調時間和原始檔案長度。缺少資料、
  格式或版本無效、檔案不完整、搬移失敗或不支援時都拒絕交接或開檔。舊版快取
  和中斷後遺留的暫存目錄會在掃描時移除。
- 同次開機由 Android 系統為每份素材保留一個一次性、不可變的 PendingIntent。
  `AlarmManager` 用它安排不會喚醒裝置的清理，在 DPIP 程序結束後仍可用，重新
  開機則失效。讀取時只能查詢現有 token。復原時不會重新建立 token。
  SDK 提供 `Settings.Global.BOOT_COUNT`，但 AOSP 的 SettingsProvider
  同步持久化清單未包含該欄位，無法用它獨立證實重新開機後舊素材一定失效。
  [SystemClock](https://developer.android.com/reference/android/os/SystemClock)
  [BOOT_COUNT](https://developer.android.com/reference/android/provider/Settings.Global#BOOT_COUNT)
  [AOSP SettingsProvider](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/packages/SettingsProvider/src/com/android/providers/settings/SettingsProvider.java)
  [AlarmManager](https://developer.android.com/reference/android/app/AlarmManager)
  [PendingIntent](https://developer.android.com/reference/android/app/PendingIntent)
  [原子移動](https://developer.android.com/reference/java/nio/file/Files#move(java.nio.file.Path,%20java.nio.file.Path,%20java.nio.file.CopyOption...))
- 快取最多八份，每份最多 16 MiB。寫入前只清理過期或無法驗證的項目。容量飽和時
  拒絕新分享，保留期限內的匯入。清除檔案或撤銷授權失敗時會重試。provider
  限制在私有快取路徑，要求唯讀模式，並在回傳檔案描述符前再次核對期限與 token。
  Instagram 接收 Activity 只取得單一 URI 的讀取權限，背景用 intent data，
  貼紙用 ClipData。
  [ContentProvider](https://developer.android.com/reference/android/content/ContentProvider)
  [Intent URI 授權](https://developer.android.com/reference/android/content/Intent#FLAG_GRANT_READ_URI_PERMISSION)

## PR 2 重新驗證

### 2026-12-02 整合後本機驗證

| 驗證 | 結果 |
| --- | --- |
| Flutter 與 repo 閘門 | `tool/check.sh` 通過，覆蓋率測試 5,220 項通過、62 項略過。分享面板與平台通道的替身測試 59 項通過，包含停用版、不同格式及交接取消。重新產生本地化後通過語系檢查。 |
| Android 原生 | 21 項 Stories Robolectric 測試與 Android lint 通過。涵蓋時鐘偏移、期限邊界、深度休眠、provider 重建、系統 token 遺失、無效資料、容量、清理失敗、Activity 取消及描述符生命週期。牆上時鐘跳變由相對的檔案時間偏移重現。 |
| iOS 原生 | iOS 27.2 模擬器的 RunnerTests 為 540 項通過、5 項略過，其中 6 項為 Stories。 |
| iOS 封裝 | 核對 Debug、Profile、Release 的實際 Runner.app。一般版旗標停用，內部版開啟，皆與該次 Flutter 編譯設定一致。兩份無簽署 Release archive 各保留 production renderer 的 11 個匯出。Crashlytics 階段的本機行為檢查確認，一般 Release 仍會呼叫既有上傳程式，內部版略過。 |
| Android 封裝 | 六份 Debug、Profile、Release APK 的 provider 與到期 receiver 啟用值均符合該次建置。Provider 為 non-exported、採單一 URI grant，路徑只映射專用快取。APK、預設 AAB、universal APK 與 ABI split 均通過封裝及 16 KiB 對齊檢查。兩種 ABI 各保留 11 個 production renderer 匯出。 |
| Android 模擬器 | Android 17／API 37，Instagram 457.0.0.55.73。Debug 憑證簽署的內部 Release APK 成功將 9:16 作為全版背景、4:5 作為貼紙匯入。已實際拖移貼紙並捨棄測試內容。預設 Release APK 的同一份報告只顯示複製、儲存與系統分享。 |

Robolectric 使用本機的程序及授權替身。正式簽署的 DPIP 與 Instagram 在實機上
的延遲讀取、DPIP 程序死亡後的新開檔、裝置重開機與期限到達仍在發布驗收範圍。
GitHub 的 Android workflow 目前只接收以 `main` 為目標的 PR，本堆疊 PR 先保留
本機 Android 證據。

## 發布閘門

| 判定 | 條件與負責人 |
| --- | --- |
| 工程合併 | PR 2 為草稿並依賴 PR #728。合併前須確認 CI、程式碼審查及最終目標分支的驗證結果。 |
| 內部驗證 | **行動工程／QA**透過本頁的內部流程複測，由**簽署負責人**核對裝置可用的簽章。 |
| 公開啟用 HOLD・工程 | **Android QA**以一般帳號在實機複測兩種匯入與 URI 生命週期，包含程序重啟、深度休眠、重開機、到期拒絕新讀取及容量回收。**iOS QA**複測兩種匯入、剪貼簿隔離、舊版預查和 iOS 27+ 開啟回饋。**行動 QA**複驗 16:9 與預設停用版的複製、儲存及系統分享。 |
| 公開啟用 HOLD・簽署 | **簽署負責人**核對團隊核准的 iOS 簽署及 Android 最終分發簽章。**行動 QA**在正式簽署候選版複測裝置匯入，由**行動工程**核對分發封裝中的 production renderer ABI。 |
| 公開啟用 HOLD・行政 | **Meta App 擁有者／管理員**確認 App ID 歸屬與備援管理、iOS bundle ID、Android package 與適用的正式簽章設定，並核對發布、App Review 和 Business Verification 的適用性與完成狀態。證據齊備後由 **DPIP 發布負責人**核准公開啟用。 |
| 品牌資產 HOLD | 現行 UI 使用原有相機圖示。Instagram 圖示或字標須由**品牌負責人**先確認使用及再散布條件。 |
