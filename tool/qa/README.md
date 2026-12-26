# 地震分享圖 QA

一般 DPIP 建置直接使用 `native/eq_report_pic/production` 內的正式函式庫。
`assets/fonts/report` 存放 Flutter 共用字型及授權聲明。Android 與 iOS 建置會驗證
核准 manifest、原生檔案和資產雜湊。開發或發行只需 DPIP checkout 與各平台既有
工具鏈。QA variant 是本機 Debug 專用，使用獨立函式庫及 App ID。

分享至 Instagram 限時動態的建置、驗收與發佈條件見
[instagram_stories.md](instagram_stories.md)。

## 從一般地震報告詳情頁操作

```sh
report_route=/data/earthquake/115000-2026-1124-161135
tool/dev/run_report_sharing.sh ios production "$ios_device_id" --no-pub --route "$report_route"
tool/dev/run_report_sharing.sh android production "$android_device_id" --no-pub --route "$report_route"
```

只有本機 QA variant 需要 Rust checkout 及該版的外部套件。啟動器以固定 Git tree
和獨立核准的 manifest SHA-256 驗證套件，再建立新 staging 目錄。此流程需要
Xcode 與 Android NDK `28.2.13676358`。Flutter Hot Reload 沿用該次建置的函式庫。

```sh
rust_checkout="$(cd ../eq-report-pic && pwd -P)"
export DPIP_EQR_BUILD="$rust_checkout/target/native-$(python3 tool/internal/verify_report_picture_package.py identity | cut -d' ' -f1)"

tool/dev/run_report_sharing.sh ios qa "$ios_device_id" "$rust_checkout" \
  "$DPIP_EQR_BUILD/packages/qa" "$DPIP_EQR_BUILD/trusted/qa.json" --no-pub --route "$report_route"
tool/dev/run_report_sharing.sh android qa "$android_device_id" "$rust_checkout" \
  "$DPIP_EQR_BUILD/packages/qa" "$DPIP_EQR_BUILD/trusted/qa.json" --no-pub --route "$report_route"
```

首次安裝會先顯示初次設定。選擇繁體中文（臺灣）後，重新執行上方指令可直接開啟
指定報告。點地圖右上角、地圖設定左邊的分享按鈕。詳情展開時，也可從
標頭右側開啟分享面板。修改 Flutter 元件後，可在仍在執行的終端機按 `r`。
UI 的修改入口在
[earthquake_share_sheet.dart](../../lib/features/earthquake/presentation/widgets/earthquake_share_sheet.dart)
的 `EarthquakeShareSheet` 和
[report_detail_page.dart](../../lib/features/earthquake/presentation/pages/report_detail_page.dart)
的 `_openShare`。調整介面文案時編輯 `lib/l10n/app_*.arb`，執行
`tool/dev/l10n.sh` 後再 Hot Reload。

| 版型 | 尺寸 | 地圖模式 | 主題 | 組數 |
|---|---|---|---|---:|
| 16:9 | 1920 × 1080 | 群集、測站、鄉鎮 | 淺色、深色 | 6 |
| 4:5 | 1080 × 1350 | 版型固定 | 淺色、深色 | 2 |
| 9:16 | 1080 × 1920 | 群集、測站、鄉鎮 | 淺色、深色 | 6 |

切換選項時，應保留上一張預覽。複製、儲存和分享固定在底部，待所選圖片解碼完成後
可操作。切回已產圖的組合時，快取命中不會顯示載入動畫。從不同地圖模式回到 4:5
應選到同一張資訊卡。關閉分享面板再開啟時應重新產圖。改選報告時確認舊結果無法匯出。
以 `115000-2026-0422-111524` 開啟臺東縣近海樣本時，應顯示 ML 3.9、深度
43.5 km、臺東縣震度 2 與花蓮縣震度 1。v3 使用與詳情相同的原始本文和快照內身分。
開啟 `105006-2016-0206-035726` 美濃樣本，核對舊制最大震度 7 級、臺南市 7 級、
雲林縣 6 級與測站圖例。另驗集集與 2009 花蓮快照的最大震度分別為 7 級與 3 級。
以 Core 詳情快照為準，地名、測站和數值可能與當年公告有差異。
歷史原始震度 7、8 或資料不一致時，仍可閱讀原本可顯示的詳情，分享面板應顯示不支援。
另檢查非臺灣繁體中文顯示的語言狀態。
[現代與歷史樣本清單](../../test/features/earthquake/domain/fixtures/share_input_v3/corpus.json)

選一張圖，依序複製、儲存和分享，確認接收方讀到相同尺寸及 SHA-256。先關閉分享
對話框，再到支援貼上圖片的 App 貼上。iOS 以 `public.png` 存入系統剪貼簿。
Android 用獨立的私有目錄提供唯讀 URI，最多保留四張、每張上限 16 MiB，滿一小時
後在程序存活期間清理，或於下次初始化時清理。Android 13 以上由系統提示複製成功。
以兩個獨立接收 App 驗證對話框關閉後貼上。iOS 26.5 讀回 1080 × 1350，
Android 17 讀回 1080 × 1920，兩者皆以 PNG 解碼並逐張與 Rust 輸出核對 SHA-256。

另在 iOS 拒絕新增照片後確認仍可複製，再從設定授權並測試儲存。Android API 29
以上透過 MediaStore 寫入，API 26–28 需另驗證舊版儲存授權。iPad 的系統分享視窗
應錨定至發送按鈕。

## 歷史 iOS 詳情底部面板量測

三個隔離 Debug 建置固定 Flutter 3.50.1，Framework
`ae9b586f34a8443573f82ef57c3bf914a908cbf7`，Engine
`4d35714800b9266b6693a58e1225ecd7e9e45ed7`。同一台 iPhone 17 Pro／iOS 26.5
模擬器開啟相同報告，面板先展開，再各執行十次下拉與十次上拉。
`FrameTiming` 記錄擷取期間的 Flutter build 和 raster 時間。

| 建置 | 警告數 | 取樣幀數 | Build p95 | Raster p95 | 任一階段超過 16.67 ms |
|---|---:|---:|---:|---:|---:|
| main `77f8049a` | 30 | 650 | 4.71 ms | 3.16 ms | 3 |
| PR #681 `708b1fe0` | 48 | 1,696 | 3.46 ms | 1.55 ms | 4 |
| 整合檢查點 `1ca3b4eb` | 33 | 753 | 4.12 ms | 2.61 ms | 5 |

Flutter 的 iOS 觸控分支用單調時鐘的當下時間推算目標，display link 則以其 frame
時間推算。兩條路徑的目標逆序時，`BeginFrame` 將時間戳夾回上一值，因此三個版本
都能觸發同一項警告。PR #681 與整合版另錄製 DevTools 的 VM timeline，兩者皆有
平台視圖合成、面板 extent 更新與 layout，但未觀察到 `BaseMap`、`MapLibreMap`
或完整詳情內容跟著每次拖曳重建。下拉跨過門檻時才會重設捲動位置，分享圖僅在
按下按鈕後產生。這組 Debug 取樣同時有少數慢幀，現有證據不足以定位為此次整合的
掉幀回歸。這次未修改面板。參見 [Flutter #197370](https://github.com/flutter/flutter/issues/197370)、
[Flutter #191444](https://github.com/flutter/flutter/pull/191444)。

實機可使用上方的 production 啟動指令並加上 `--profile`。
在 DevTools Performance 錄製相同拖曳，分別記錄 UI、raster 與卡頓時的 timeline，
供上游修正釋出後以同一手法比對。

## 歷史分享圖快取量測

Android 17 Pixel 10 Pro 模擬器的 Debug QA 建置使用固定 Rust 修訂與已驗證的臺東
報告，在兩個冷啟動程序中各依序選取十四種組合，再重跑同一輪。時間從提交選項量到
PNG 可供預覽及匯出，使用離線報告 fixture，未包含網路或面板合成時間。

| 量測 | 檢查點 `1ca3b4eb` | 加入快取 |
|---|---:|---:|
| 第一輪 FFI 呼叫 | 14 | 14 |
| 第二輪 FFI 呼叫 | 14 | 0 |
| 第二輪 PNG 就緒時間中位數 | 842 ms | 1.35 ms |
| 第二輪程序 RSS 中位數 | 549 MiB | 555 MiB |
| 整次程序 RSS 峰值 | 626 MiB | 601 MiB |
| 快取內壓縮 PNG | 0 | 14 張，共 2.90 MiB |

兩輪每張圖的 SHA-256 逐一相同。上限維持 8 MiB 與 14 筆，依最近使用順序淘汰，
記憶體壓力時釋出快取，目前預覽與進行中的匯出保有原圖。RSS 為單次模擬器程序
取樣，包含 Flutter 引擎及原生渲染期間的配置。

## 離線煙霧測試與矩陣

```sh
tool/dev/qa_report_picture.sh "$device_id" --smoke
tool/dev/qa_report_picture.sh "$ios_device_id" --smoke-4x5
tool/dev/qa_report_picture.sh "$ios_device_id" --smoke-story
tool/dev/qa_report_picture.sh "$android_device_id" --smoke-4x5
tool/dev/qa_report_picture.sh "$android_device_id" --smoke-story
tool/dev/qa_report_picture.sh "$device_id" --smoke-matrix
tool/dev/qa_report_picture.sh "$device_id" --smoke-story --qa
tool/dev/qa_report_picture.sh "$device_id" --smoke-matrix --qa
```

`--smoke` 測 16:9。煙霧測試驗證 v3 臺東與美濃樣本、支援的版型、原生符號及遮罩，以及工作 isolate 排隊、原生錯誤、重試與釋放。
矩陣另逐幅解碼十四張圖，記錄尺寸、SHA-256、產圖耗時及程序 RSS。兩個工具 target
只用於 QA。在 iOS 的 App 沙盒 `Documents/report-picture-matrix`，或 Android 的
`run-as com.exptech.dpip`（production）或
`run-as com.exptech.dpip.storyqa`（QA）下的 `app_flutter/report-picture-matrix`，
可以取得原始 PNG 和 `matrix.json`。完成後再啟動上方的一般詳情頁流程。

主機矩陣從 DPIP corpus 取六份新制與三份舊制報告，每份驗證十四種格式、模式及主題組合。
每個 profile 比對 126 張核准 PNG，含新制 84 張、舊制 42 張。
請從核准版本的 Rust 測試 `render_complete_v3_corpus` 產生對應 profile 的
`EQR_V3_PNG_DIR`，分別設為下方的 `production_reference` 和 `qa_reference`。
QA 參考目錄的六張 `-before-v2.png` 屬於歷史比較。
`qa_host_library` 須指向以相同核准來源和 `qa-story-ffi` 建置的 macOS 函式庫。

```sh
ulimit -Sn 65536
matrix_test=test/shared/seismic/report_picture_v3_matrix_test.dart
DPIP_EQR_MATRIX_PROFILE=production \
  DPIP_EQR_MATRIX_REFERENCE="$production_reference" \
  DPIP_EQR_MATRIX_LIBRARY="$DPIP_EQR_BUILD/target-host/release/libeq_report_pic.dylib" \
  tool/dev/test.sh "$matrix_test"
DPIP_EQR_MATRIX_PROFILE=qa \
  DPIP_EQR_MATRIX_REFERENCE="$qa_reference" \
  DPIP_EQR_MATRIX_LIBRARY="$qa_host_library" \
  tool/dev/test.sh "$matrix_test"
```

## 最終套件查核與發行限制

```sh
production=native/eq_report_pic/production
python3 tool/internal/verify_report_picture_package.py vendored
tool/dev/verify_report_picture_package.sh ios "$app_bundle" "$production" "$link_map"
tool/release/verify_android_report_picture.sh "$apk" "$aab" "$production" "$zipalign"
```

iOS 請使用同次建置的 `Runner-LinkMap-normal-arm64.txt`。未簽名的 App 可用
`ios-unsigned` 驗證連結、匯出與資產。正式發行使用 `ios` 驗證裝置 archive
及解出的 IPA。Android 驗證獨立 APK、AAB，以及 bundletool 產生的通用 APK
與 arm64-v8a／x86_64 分割 APK。QA 查核以服務啟動器產生的 `qa` 目錄取代
`production`，Android QA 僅驗證獨立 APK。

正式清單固定在 [approved.json](../../native/eq_report_pic/approved.json)。
清單包含來源 revision、Git tree、內嵌底圖、函式庫、字型及授權聲明的雜湊。
ABI 為 1.4，production 遮罩為 `0x2f1f`、匯出 11 個符號，QA 遮罩為
`0x3f1f`、匯出 13 個符號。兩者都用 `eqr_render_share_png_v3` 提供三種版型。
缺少 bit 13（`EQR_CAP_SHARE_INPUT_V3_CWA_LEGACY`）時，舊制分享應停用，
新制仍可使用已支援的版型。三種版型請核對「採用舊制8級震度分級」或
「採用109年新制10級震度分級」。
在 DPIP 的 Debug info 裡，`eq-report-pic` 顯示載入的 `eqr_version()`。
目前正式套件版本是 `0.1.0`。同一頁的 `Copy all` 會帶上這一列。

16:9 或 9:16 地圖視窗超出已驗證範圍時會拒絕產圖，可用同一份報告切換到 4:5。
底圖由 ExpTech z8 圖磚烘製。
公開發行仍需補齊上游資料集與適用授權／顯名紀錄，驗收地理覆蓋，並在實體
裝置驗證商店簽署版本及獨立 App 接收分享圖。

## 手動更新原生函式庫

1. 選定並核准 Rust commit 與 tree。使用該版的 Rust 工具鏈及原生建置腳本產出
   production 套件與獨立 manifest。DPIP 的 `tool/dev/build_report_picture.sh`
   可重建目前固定的版本。
2. 以該版上游驗證器核對兩種 Android ELF、16 KiB 對齊、iOS device／simulator
   切片、ABI、能力及匯出符號。核對字型與第三方授權。
3. 更新 `native/eq_report_pic/production` 內的原生檔、header、工具鏈紀錄和
   原始 manifest，並更新 `approved.json` 的固定值。字型及兩份 Rust 授權聲明
   保留在 `assets/fonts/report`。若內容變動，同步更新 Dart 字型雜湊、
   底圖固定值及 iOS linker roots／Strip 清單。更新後重跑 `vendored` 查核。
4. 啟動 DPIP，確認 Debug info 與複製文字的 `eq-report-pic` 值等於
   該版原生函式庫的 `eqr_version()`。
5. 驗證 16:9、4:5、9:16，並跑受影響的 Flutter 相容性測試、平台建置及最終
   封裝查核。QA 如有同步更新，另檢查 Debug variant 和正式套件的隔離。
6. 提交 DPIP PR 供審查，附上 Rust revision、產物驗證及平台結果。
