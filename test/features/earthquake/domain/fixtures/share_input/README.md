# 地震報告分享輸入 v2 離線樣本

兩份 ExpTech Core v2 原始報告（`exptech-modern.json`、`exptech-historical.json`）的
來源、SHA-256 與區域、測站對照見 [SOURCE.md](SOURCE.md)。測試直接使用本機檔案。
v3 的樣本在 [share_input_v3](../share_input_v3/README.md)。

`exptech-modern.v2.json` 以既有獨立核對的 ExpTech 報告金樣本為基礎，加上 v2 envelope
與已查證的區域／測站 scoped ID。由 Dart 測試逐位元組比對完整 envelope。Rust
`ShareRenderInputV2::parse` 應產生區域來源的最大震度 2，以及下列 canonical content
SHA-256。

```
6eac3077aae8b992e8c752c2c71a137a5601ad94e52c8d8952e7261b179c9e95
```

美濃樣本用來測試 v2 應拒絕的情形：未知或舊制量表，以及採 Core v2 量表時仍欠缺
適用於歷史快照的區域與測站身分。其他變體（例如明確 0、清單為空、缺座標證據與縣市
最大值衝突）為合成測試。
