# dblog 進度

> 這份檔案就是進度板：每完成一步就更新一行，不用翻聊天紀錄。

- [x] 2026-12-26 專案骨架：Theos application、control、entitlements、Info.plist
- [x] 2026-12-26 apt `history.log` 解析器（安裝/刪除/清除/升級/降級/重裝）
- [x] 2026-12-26 `dpkg.log` 備援解析器
- [x] 2026-12-26 設定快照比對（只記鍵名+雜湊，不存值）
- [x] 2026-12-26 SwiftUI 時間軸：搜尋、篩選、詳情、匯出、資料來源診斷
- [x] 2026-12-26 桌面解析器測試（`tools/parse_check.py` + fixtures）
- [x] 2026-12-26 GitHub Actions：rootless + rootful 自動建置
- [x] push 到 GitHub：iteratorNotHuman/dblog（原始碼 + build Action；空 repo 無法 fork/PR，使用者自行 merge 進 Watermelon-1234/dblog）
- [x] CI build passing (rootless + rootful); manual trigger publishes .deb to GitHub Release
- [ ] 實機（iOS 16.1.2 + Dopamine）安裝測試，確認路徑與權限
- [ ] 解析 `.gz` 輪替的 apt 紀錄
- [ ] App 圖示（目前用 iterator 頭貼佔位）
