# archive

不再使用、但留著可以查的檔案。這裡的東西不參與建置、分析、測試與 CI，也不會打包進 App。

放進來之前先確認三件事：從 `lib/main.dart` 與各進入點沿著 import 走不到、`tool/`、CI 與測試沒有用到（包含用變數組出檔名的呼叫）、原生程式與設定檔沒有提到。
只是暫時用不到、或還有測試在比對的檔案不算，留在原位。

| 檔案 | 原本的位置 | 為什麼不用了 |
|---|---|---|
| `tool/asset_diff.py` | `tool/gen/asset_diff.py` | 天氣貼圖換成自製版本時，用來並排比較新舊圖。替換已經完成。 |
| `tool/report_picture_v2.json` | `tool/qa/fixtures/report_picture_v2.json` | 報告圖片 v2 輸入的合成樣本。QA 改用 `test/features/earthquake/domain/fixtures/share_input/` 的真實報告。 |
| `docs/widget_accessibility_migration.md` | `ios/WidgetFixture/PHASE_2B.md` | 小工具無障礙測試從 XCTest 移到 XCUITest 的對照表。移轉已經完成。 |

要拿回來用，`git mv` 回原位並從上表刪掉那一列。
