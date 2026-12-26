# dblog

**越獄裝置的除錯時間軸** — 把「我剛裝了什麼、刪了什麼、改了哪個設定」
排成一條可以搜尋的時間軸，出問題時快速回溯。

![iterator](assets/avatar.webp)

## 功能

- 📦 **套件紀錄**：解析 apt `history.log`（安裝／刪除／清除／升級／降級／重裝，
  含版本變化與觸發的指令），apt 紀錄缺失時退回解析 `dpkg.log`
- ⚙️ **設定修改紀錄**：iOS 沒有全域的設定變更日誌，所以 dblog 對
  preference plist 做快照，之後每次開啟比對出新增／修改／刪除的鍵。
  **只記錄鍵名與雜湊，不儲存、不顯示實際值**，避免 token 洩漏到匯出檔
- 🔍 依日期分組、關鍵字搜尋、類型篩選、事件詳情（含原始紀錄行）
- 📤 匯出目前篩選結果為純文字，方便貼到 issue / Discord 求助
- 🩺 「資料來源」頁顯示每個路徑是否可讀，權限問題一眼看懂

## 相容性

| 環境 | 狀態 |
| --- | --- |
| iOS 15–16，Dopamine（rootless） | 主要目標 |
| iOS 15–16，palera1n rootless | 同為 `/var/jb` 佈局，應可運作 |
| rootful 越獄 | 探測 `/` 佈局，CI 有 rootful build |
| 未越獄 / TrollStore only | 無法讀取系統路徑，時間軸會是空的 |

最低系統 iOS 15.0。App 需要 `platform-application` +
`com.apple.private.security.no-sandbox` entitlement 才能讀取
`/var/jb/var/log/...` 與其他 App 的 preference 目錄，這也是它只能以
越獄 `.deb` 形式安裝的原因。

讀取路徑（依序探測）：

- `/var/jb/var/log/apt/history.log`（含 `.1` 輪替檔）、`/var/log/apt/history.log`
- `/var/jb/var/log/dpkg.log`、`/var/log/dpkg.log`（僅作備援，避免與 apt 重複）
- `/var/mobile/Library/Preferences/*.plist` 等 preference 目錄

## 建置

需要 [Theos](https://theos.dev) 與 iOS SDK。

```sh
# Dopamine / rootless
make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless

# rootful
make package FINALPACKAGE=1
```

產出的 `.deb` 在 `packages/`，用 Sileo / Zebra / Filza 安裝。
GitHub Actions 會自動建 rootless + rootful 兩個版本（見 `.github/workflows/build.yml`）。

桌面上驗證解析器（不需裝置）：

```sh
python3 tools/parse_check.py Tests/Fixtures/history.log Tests/Fixtures/dpkg.log
```

## 已知限制

- 設定紀錄從**第一次開啟 dblog 建立基準**之後才開始累積，之前的修改只能
  看到 plist 的最後修改時間，無法還原改了哪個鍵
- `.gz` 輪替的 apt 紀錄尚未解析（只讀未壓縮的 `history.log` / `.1`）
- 尚未在實機驗證；CI build 與實機測試是下一步（見 `PROGRESS.md`）

## 授權

MIT
