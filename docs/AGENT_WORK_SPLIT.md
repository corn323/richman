# AGENT_WORK_SPLIT — 單一 Agent 工作模式（現行）

> 本文件取代舊版雙 Subagent（Muse／SubQ）分工。舊分工封存於 Git 歷史；決策見 `docs/DECISIONS.md` D-023 → D-024。`docs/MUSE_REPORT.md`、`docs/SUBQ_REPORT.md` 為歷史報告，不代表現行分工。

## 現行模式

- **單一 Agent 負責全部工作**：程式（Core／AI／Presentation／UI）、素材整合、測試、驗收與文件，由同一個 Agent 分階段完成，不再派工給子 Agent。
- 工作順序固定：**先檢查 → 再修改 → 逐項驗證**。每個階段留下可驗收的成果（指令輸出、截圖、報告），沒有證據不得宣稱完成。
- 模組邊界仍依 `docs/ARCHITECTURE.md`：`Scripts/core/`（規則唯一來源）與 Presentation 單向契約不變；單一 Agent 不得因此略過邊界或繞過 `GameSession`。
- 驗證門檻不降：改動後重跑匯入、核心測試、本地化、1000 場模擬、素材驗證與存讀檔檢查；視覺相關改動另跑桌面截圖。詳見 `docs/TEST_PLAN.md`、`AGENTS.md`。

## 建議階段劃分（同一 Agent 依序執行）

1. **盤點**：Git 狀態、專案結構、文件與程式一致性檢查；有未提交修改先備份，不覆蓋。
2. **結構清理**：移除的舊專案／重複素材先確認無引用（grep 程式與文件），再以一般 `git rm` / commit 進行；不改寫歷史、不 force push。
3. **規則與數據**：先對照 `GAME_DESIGN.md`／`ARCHITECTURE.md` 定義，再改 Core／Data／AI；數值調整須同步測試與本地化說明，並以模擬驗證。
4. **素材整合**：正式素材只放 `GodotProject/Assets/` 唯一目錄；以 `Tools/verify_musebot_assets.gd` 與 `Tools/build_manifest.py` 驗證與產出 manifest。
5. **呈現與 UI**：桌面截圖驗收主選單、新遊戲、HUD、主要面板與結算畫面。
6. **最終驗收**：彙總至 `docs/FINAL_ACCEPTANCE_REPORT.md`，列出已完成與未完成／已知限制，不虛報。

## 環境指令

- Godot：`godot`（PATH wrapper，4.7.2.stable）；專案路徑 `GodotProject`。
- Python 3.10、PowerShell 5.1。禁止破壞性 Git 指令（`reset --hard`、`clean -fdx`、force push）。
