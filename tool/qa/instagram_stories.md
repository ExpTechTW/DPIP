# 地震報告分享至 Instagram 限時動態

[PR #731](https://github.com/ExpTechTW/DPIP/pull/731) 接續 [#728](https://github.com/ExpTechTW/DPIP/pull/728)，
已合併至 main 並通過合併後工程驗證。iPhone 12 已通過快照 `26w52a` 一般版回歸測試。
當時 Stories 預設關閉。Meta App `1623967455663952` 已切換至 Live Mode。
先前兩端本機 Release 建置及 production renderer 驗證已通過，歷史結果保留於下方。

## [PR #762](https://github.com/ExpTechTW/DPIP/pull/762) 合併前驗收

**暫緩合併。** Android 實機仍待驗收，GitHub 尚缺一份核准。完成後仍須團隊明確核准合併。

| 項目 | 複核結果 |
| --- | --- |
| GitHub（`dbc9584b`） | 必要檢查 Android、iOS、build 全數通過，7 筆提交簽章有效，5 則審查討論皆已解決。正式核准 1/2。 |
| 團隊 AI 程式碼審查 | 開發者確認已通過。GitHub 正式核准數另計。 |
| iOS 實機 | 開發者確認驗收通過。 |
| Android 模擬器 | 已使用實際 Instagram App 驗收通過。現代與歷史報告的 9:16 背景和 4:5 可移動貼紙均成功匯入，測試內容已捨棄。 |
| Android 實機 | **待驗收**。仍須依下方清單驗證實機交接及 URI 生命週期。 |
| Meta 政策與品牌、資料授權與再散布權利 | 開發者確認兩項均已審查通過。 |

上述人工結果依開發者回報記錄，未逐項對應至特定建置或最終分發套件。
下方保留各時期測試結果與驗收要求。取消獨立的內部 TestFlight 驗收發行，
改由此 PR 的確切 commit 在本機建置 Release，直接驗收兩端實機。
不另配 App Store Connect 建置號碼、不上傳商店。下方舊紀錄中的「預設停用」
和「內部啟用」描述當時的版本。

## 啟用方式

iOS 與 Android 的 `production` 在 Debug、Profile、Release 都啟用。
Flutter 讀取 `appFlavor`，iOS 只為 `com.exptech.dpip.dpip` 註冊通道。
Android 的 `production`（`com.exptech.dpip`）同時啟用私有 provider 及到期
receiver，MainActivity 依 provider 註冊通道。`storyqa` 維持停用。
不再使用獨立的 Dart define 或 plist 開關。
`tool/dev/instagram_stories_internal.sh` 固定選用 production。為避免把本機驗收版
的 dSYM 上傳到正式 Crashlytics，只有 `ios`（預設 Release）及 `run --release`
的 Release 建置會在子程序套用 `InstagramStoriesInternal.xcconfig`。
設定僅影響 Xcode 的上傳階段。Debug、Profile 原本就略過上傳，Android 建置
不需要此設定。一般 iOS Release 仍會上傳。不要用 `run` 進行安裝前檢查。

`--config-only` 不會把這個環境變數留給下一個指令。分開執行 `xcodebuild`
時，必須像下方範例一樣只對該次建置指定設定檔，請勿在 shell 全域匯出。

## 本機 Release 建置與安裝前檢查

只用既有開發簽署。以下指令從 repo 根目錄執行，僅建置及查核。
先保留共用輸出路徑中的既有候選，記錄 PR SHA、套件雜湊、簽章和裝置版本。
**安裝、覆蓋、移除或清除資料都要另取得該裝置和操作的明確核准。**
無法確認安裝來源、簽章、資料保留或回復路徑時停止。

```sh
git rev-parse HEAD
eval "$(tool/release/version.sh)"
export DPIP_LABEL
source tool/internal/report_picture_native.sh
args=("--build-name=$DPIP_TRAIN" "--build-number=$DPIP_CODE"
      "--dart-define=DPIP_EQR_REVISION=$eqr_revision"
      "--dart-define=DPIP_EQR_MANIFEST_SHA256=$eqr_production_manifest")
```

### iOS

只查核指定的 iPhone 12，排除 iPhone 17。使用通用 iOS 目的地建置，
不接 LLDB，不加 `-allowProvisioningUpdates`。缺少既有憑證或描述檔即停止。

```sh
xcrun devicectl list devices
xcrun devicectl device info apps --device '<iPhone 12 UDID>' --include-default-apps \
  --include-app-group-identifiers --bundle-id com.exptech.dpip.dpip
tool/dev/instagram_stories_internal.sh ios --release --config-only "${args[@]}"
out="$PWD/build/instagram-stories-local"
XCODE_XCCONFIG_FILE="$PWD/ios/Flutter/InstagramStoriesInternal.xcconfig" \
  xcodebuild build -workspace ios/Runner.xcworkspace -scheme production \
    -configuration Release -destination 'generic/platform=iOS' \
    -clonedSourcePackagesDirPath "$PWD/build/ios/SourcePackages" -derivedDataPath "$out"
app="$out/Build/Products/Release-iphoneos/Runner.app"
link_map="$(find "$out/Build/Intermediates.noindex" -path '*/Release-iphoneos/Runner.build/Runner-LinkMap-normal-arm64.txt' -print -quit)"
tool/dev/verify_report_picture_package.sh ios "$app" native/eq_report_pic/production "$link_map"
codesign --verify --deep --strict "$app"
codesign -d --entitlements - "$app"
```

- 既有 TestFlight 安裝和本機版共用 bundle ID，不能並存。版本號無法證明
  可安全覆蓋。逐一核對主程式與三個 extension 的簽章、描述檔有效期、裝置、
  Team、App ID 前綴及 `group.com.exptech.dpip.dpip.widgets`。
  同一群組可能改寫 Widget、通知服務及即時動態共用資料。
- 先確認偏好設定、資料庫與共用快照可回復。Keychain 的裝置限定項目依賴
  [存取群組與 App ID 前綴](https://developer.apple.com/library/archive/qa/qa1726/_index.html)，
  不可假設換簽、重裝或回退後仍可讀取。不要讀取或記錄密鑰、推播 token。
- 以簽署後的 [APNs 環境](https://developer.apple.com/documentation/bundleresources/entitlements/aps-environment)
  為準。開發版可能使用 sandbox，TestFlight 使用 production。啟動就可能改寫
  token 和後端通知、定位或即時動態註冊。先確認測試期間可承受通知中斷，
  原 TestFlight 版本仍可取回，且有經核准的回復及重新註冊計畫。
  回退後複查權限、註冊、Widget 和即時動態，勿以真實警報驗證。
- 核准後才用 Xcode 的裝置管理工具將已驗證的 `Runner.app` 裝到指定裝置，
  從主畫面開啟。若被拒絕，保留原安裝。

### Android

```sh
adb devices -l
tool/dev/instagram_stories_internal.sh android "${args[@]}"
apk="$PWD/build/app/outputs/flutter-apk/app-production-release.apk"
apksigner verify --print-certs "$apk"
tool/dev/verify_report_picture_package.sh android "$apk" native/eq_report_pic/production "$(command -v zipalign)"
adb -s '<authorized serial>' shell pm path com.exptech.dpip
adb -s '<authorized serial>' shell dumpsys package com.exptech.dpip | grep versionCode
```

`apksigner` 與 `zipalign` 位於 Android SDK 的 `build-tools`。缺少
`android/key.properties` 時 Release 沿用本機 Debug key。確認是獲准的實機，
逐一確認使用者設定檔與既有安裝。若已安裝，取出 `pm path` 所列的 `base.apk`
至私有暫存目錄，以 `apksigner verify --print-certs` 比對 SHA-256 和
[更新條件](https://developer.android.com/google/play/app-updates)（套件名稱、簽章及版本碼）。
簽章不符、需降版或狀態不明即停止，不移除舊版。核准全新安裝後才用
`adb -s '<authorized serial>' install -R "$apk"` 禁止替換，從主畫面開啟。
既有安裝需另核准覆蓋及回復方案。

## 裝置驗收清單

1. 兩端實機用現代與歷史地震報告各驗一次。確認預設 9:16、站點地圖、
   沿用 DPIP 主題。三種格式都要在產圖完成後驗證複製、儲存及分享。
   - 9:16 與 4:5：限時動態可用時，點「分享」開啟選單。選「Instagram 限時動態」
     進入編輯器，確認淺色和深色的 9:16 全版背景（1080×1920）及 4:5 可移動貼紙
     （1080×1350）均與預覽相符並保留 DPIP 品牌。另選「其他分享方式」確認
     開啟系統分享面板。若 DPIP 已判定限時動態無法使用，點「分享」應直接開啟系統分享面板。
   - 16:9 橫圖：點「分享」應直接開啟原生系統分享面板，不顯示 DPIP 分享選單或
     「Instagram 限時動態」選項。
2. 用無 App Role 的一般帳號驗收，另以測試角色對照。記錄 OS、Instagram
   版本、簽章、帳號類型、匯入結果和錯誤。只驗到編輯器，捨棄草稿，不發佈。
3. 選用 9:16 或 4:5，依序點「複製」→「分享」→「Instagram 限時動態」，
   返回後再點「複製」，確認新複製結果可用。iOS 刻意讓開啟失敗，
   接著立刻複製其他內容，等到期後驗證該份內容仍可貼上。舊版 iOS 驗證未安裝
   時的可用性預查。iOS 27+ 驗證點擊後才得到開啟結果。
4. Android 連續分享、切到背景後延遲讀取、結束 DPIP 程序並重開，驗證未到期且
   接收 Activity 仍有授權的 URI 可用，以及到期拒絕新讀取。既有已開啟的檔案
   描述符可由接收端讀完。容量飽和時確認仍在匯入的圖保留，並於到期後可再分享。
5. 比對安裝前後的通知權限、註冊、Widget 資料和即時動態狀態。
   不觸發真實警報，未能安全確認的項目保持待驗。

## Meta 文件與責任歸屬

- Meta 的 Stories 文件要求使用發送端的 Meta App ID，並記載 Android
  `source_application`、iOS URL scheme、背景及貼紙資料欄位。實作沿用既有
  的 App ID，透過原生交接開啟編輯器。Meta 的背景最低尺寸為 720×1280，
  貼紙尺寸屬建議值。DPIP 對自己產出的兩種格式採精確尺寸檢查。
  [Sharing to Stories](https://developers.facebook.com/documentation/instagram-platform/sharing-to-stories/)
- Meta 的發布文件把發布定義為開放給沒有 App Role 的帳號，並分別描述 use
  case 的 Go live、App Type 的 Live mode、App Review、進階存取與 Business
  Verification。Stories 文件沒有列出這個原生交接在現有 App ID 上的專屬審查
  項目。實際 App Type／use case、平台設定、審查及驗證要求，由
  **Meta App 管理員**在 Dashboard 確認。由 **行動 QA** 用一般帳號驗證。
  [Meta Publish](https://developers.facebook.com/documentation/development/release/)
- **Meta App 擁有者**應確認 App ID 的所有權，指定可信任的備援管理員，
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

## 最後工程複核

### iOS PNG 驗證

在 Apple M5、macOS 27.2.1、Xcode 27.2、iPhone 18 Pro／iOS 27.2
模擬器，以最佳化編譯的測量程式，在主執行緒執行原始驗證函式。計時涵蓋
PNG 結構和每個 chunk 的 CRC、ImageIO 建立來源及確認單張、立即解碼和檢查
解碼狀態。讀取 fixture、Flutter 通道解碼與 UIKit 交接在計時範圍外。

正常素材使用 renderer 的 `genuine-east-{9x16,4x5}-stations-light.png`。
上限樣本保留原圖 IDAT，於 IEND 前加入帶有效 CRC 的私有輔助 chunk，使檔案達到
16 MiB。多 chunk 樣本使用相同的 9:16 圖與總大小，分成約 138 萬個輔助 chunk。

| 素材 | 位元組 | 首次 ms | 暖機 p50／p95 ms |
| --- | ---: | ---: | ---: |
| 9:16 renderer | 238,218 | 52.74 | 8.95／9.90 |
| 4:5 renderer | 90,567 | 4.70 | 4.45／4.65 |
| 9:16 上限 | 16,777,216 | 9.60 | 9.28／12.02 |
| 4:5 上限 | 16,777,216 | 5.70 | 5.08／5.97 |
| 9:16 上限、多 chunk | 16,777,216 | 78.21 | 70.01／76.34 |

每組暖機後量測 40 次，多 chunk 組 12 次。各組首次值依表定順序取得，
首筆 9:16 包含該程序第一次建立 ImageIO source。一般圖的主要成本是像素解碼。
多 chunk 樣本的 p50 分別為 CRC 與掃描 5.13 ms、來源建立 56.46 ms、
像素解碼 8.67 ms。解碼後 row stride × 高度分別為 8,294,400 與
5,832,000 bytes。Flutter 的 iOS 標準 codec 在平台主執行緒上以
`subdataWithRange:` 取出 typed data。插件以 `Data.withUnsafeBytes` 掃描，
未額外建立完整的 encoded PNG 緩衝區。ImageIO、Foundation 橋接與剪貼簿傳輸
的實際複製次數和記憶體峰值未量測。

驗證現於背景執行。Flutter 取得一次性 token 後會確認畫面、報告、PNG 世代
及前景生命週期，再要求原生端開啟；面板關閉、報告換代或切離前景時捨棄
token。原始 PNG 由主 actor 寫入剪貼簿，並由該 actor 開啟 Instagram。
改動後的原生測試涵蓋背景驗證、引擎解除登錄、重疊請求、過期回呼、token
重播、非前景交接與 16 MiB 原始位元組。實機仍需驗證匯入與操作感受。

- [Flutter iOS 標準 codec](https://github.com/flutter/flutter/blob/8f89a71e053b014bf8b7c19d19a4de35ea10ddbd/engine/src/flutter/shell/platform/darwin/common/framework/Source/FlutterStandardCodec.mm#L411-L426)
- [Apple ImageIO](https://developer.apple.com/documentation/imageio/cgimagesource)
- [ImageIO 立即解碼選項](https://developer.apple.com/documentation/imageio/kcgimagesourceshouldcacheimmediately)
- [WWDC25 Swift concurrency](https://developer.apple.com/videos/play/wwdc2025/268/)

### Android 到期與清理

- Token 查詢使用同一套件下的明確 receiver、request code、UUID data URI，
  並搭配 `FLAG_IMMUTABLE`／`FLAG_ONE_SHOT`。讀取與復原一律加
  `FLAG_NO_CREATE`。系統移除 alarm 後，仍可能查到有效 token。Provider
  以包含深度休眠時間的 `elapsedRealtime()` 獨立執行五分鐘限制，在開檔前後
  檢查。Robolectric 回歸測試保留 token 並單獨取消 alarm，確認五分鐘內可讀，
  到期拒絕新開檔，隨後的快取掃描可回收容量。
- 正常 alarm 以不喚醒的方式安排清理，Doze 或休眠可延後刪檔。應用程式程序
  重建若保有系統 token，仍須符合時限與 URI 授權。裝置重開機或系統端
  token 遺失時會拒絕存取。Android 15 起，強制停止會取消 PendingIntent。
  套件更新及舊版系統的保留狀態依平台而異，原先的授權、系統 token、檔案與期限
  必須全部有效。系統服務重啟與 OEM 的實際行為仍須裝置驗證。
- 寫入時先完成暫存目錄，再建立並排程 token，最後以原子移動發布。原子移動前
  中斷只會留下私有暫存資料與可能的孤立 alarm。Activity 重建或寫入新素材
  時會掃描並清除暫存檔。Alarm 只清查發布目錄中的對應名稱。
  清理後，已開檔的描述符仍可讀完。
  新讀取只接受授權的唯讀 PNG URI。容量八份，每份至多 16 MiB。
- Worker 由 Android 程序共用，Activity 解除登錄仍需讓到期 receiver 使用。
  清理失敗會安排重試。配額飽和時回報失敗，保留仍有效的素材。

- [Android PendingIntent](https://developer.android.com/reference/android/app/PendingIntent)
- [Android AlarmManager](https://developer.android.com/reference/android/app/AlarmManager)
- [Android 強制停止行為](https://developer.android.com/about/versions/15/behavior-changes-all#package-stopped-state)
- [AOSP PendingIntentController](https://android.googlesource.com/platform/frameworks/base/+/master/services/core/java/com/android/server/am/PendingIntentController.java)
- [AOSP AlarmManagerService](https://android.googlesource.com/platform/frameworks/base/+/4896c9224b21cbf882474abcff6ad5c6981d2db0/apex/jobscheduler/service/java/com/android/server/alarm/AlarmManagerService.java)

## 合併與發佈閘門

| 判定 | 條件與負責人 |
| --- | --- |
| 啟用 PR 暫緩合併 | 最新 commit 的 CI、審查與下列實機、政策、授權驗收皆通過，並取得團隊明確核准。合併至 main 可能產生公開快照。 |
| 實機驗收 | **行動 QA** 完成上列清單，記錄兩端一般帳號結果。Android 另驗程序重啟、深度休眠、重開機、強制停止、套件更新、到期拒讀與容量回收。iOS 另驗剪貼簿隔離、舊版預查及 iOS 27+ 開啟回饋。需要改動裝置狀態的項目先取得個別授權。 |
| Meta 政策與品牌 | **Meta App 管理員與品牌負責人** 釐清 [Developer Policies](https://developers.facebook.com/devpolicy/) §2.6(a) 對 PNG 內 DPIP 標誌與字標的限制、§2.6(b) 歸屬標示條款適用性。保留現有品牌及相機圖示。核對平台識別碼、適用的 Android Key Hash、App Review、Business Verification 與資產使用權。Live Mode 和匯入成功均不足以解除此項。 |
| 資料授權 | **資料與授權負責人** 確認 ExpTech 資料、中央氣象署歷史地震資料及行政區底圖的來源、版本、授權、標示要求，以及獨立 PNG 對外分享與再散布權限。 |
| 正式發佈前 | **發佈負責人** 依正常流程核對 iOS 最終分發簽章、描述檔、production APNs、三個 extension，以及 Android Play App Signing 憑證和實際分發套件。**行動工程與 QA** 驗證最終 IPA、AAB 及安裝用 APK 的 renderer ABI、資產與適用的 16 KiB 對齊，再做實機匯入、通知、Widget、即時動態及更新回歸。開發簽署結果只供本機驗收。 |
