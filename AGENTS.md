# Richman 專案共用規則

## 技術（現行正式版）
- 正式遊戲：`GodotProject/`，Godot **4.7.2**、純 GDScript（不使用 Godot .NET / C#）。
- 渲染：**Forward Plus**（`project.godot` 的 `renderer/rendering_method="forward_plus"`，與 CI／桌面實測一致；舊文件記載的 GL Compatibility 已過期，見 `docs/DECISIONS.md` D-025）。
- 執行檔：`godot`（PATH wrapper；無 wrapper 時請用 Godot 4.7.2 執行檔完整路徑）。
- 離線單人 vs AI。`.opencode/`（Skills、subagent 設定）為本機專用，**不進 Git**（使用者決議，見 `.gitignore`）。
- 舊 Unity / C# 專案（已自正式根目錄移除，歷史見 Git 與 `backup/pre-gdscript-remake` 分支）不是正式遊戲，不得再引用。

## 架構鐵則
1. `GodotProject/Scripts/core/`（`GameSession`／`GameData`，純 RefCounted）是遊戲狀態與規則唯一來源，不依賴 Node／Scene／網路／FileAccess。
2. Presentation（`Scripts/presentation/`、`Scripts/ui/`、`Scripts/visual/`）只讀 Core 的 state／events 並送出 commands；不得用 Transform 位置或 UI 狀態取代遊戲狀態，不得繞過 `GameSession` 自訂規則。
3. Core 只輸出事件代碼與參數（例如 `RentPaid{from,to,amount}`），不輸出給玩家看的文字。
4. 所有玩家可見文字走本地化表（`GodotProject/Localization/{zh_TW,en,ja}.json`），禁止寫死字串；三語 key 必須齊全。

## 驗證指令
- 匯入：`godot --headless --editor --path GodotProject --import --quit`
- 核心測試：`godot --headless --path GodotProject --script res://Tests/run_tests.gd`
- 本地化：`godot --headless --path GodotProject --script res://Tools/check_localization.gd`
- 1000 場模擬：`godot --headless --path GodotProject --script res://Tests/run_simulation.gd -- --games=1000 --seed=20261216`
- 素材驗證：`godot --headless --path GodotProject --script res://Tools/verify_musebot_assets.gd`
- 存讀檔：`godot --headless --path GodotProject --script res://Tools/save_load_check.gd`
- 桌面截圖／效能（需顯示器）：`godot --path GodotProject -- --capture`、`godot --path GodotProject -- --benchmark`

## 工作模式
- 單一 Agent 分階段工作（先檢查、再修改、逐項驗證）；`docs/AGENT_WORK_SPLIT.md` 為現行流程，舊雙 Subagent 分工已封存為歷史（D-023 → D-024）。沒有驗證證據不得宣稱完成。

## 協作規則
- 共用資訊只寫在 `docs/`：`TASKS.md`、`DECISIONS.md`、`GAME_DESIGN.md`、`ARCHITECTURE.md`、`TEST_PLAN.md`、`PROJECT_CLEANUP_REPORT.md`、`FINAL_ACCEPTANCE_REPORT.md`。
- 回報要短：做了什麼、改了哪些檔、驗證結果（貼指令輸出重點）、未解決問題。不要貼整份檔案。
- 不引入授權不明素材；素材來源與授權見 `docs/ASSET_LICENSES.md` 與 `GodotProject/Assets/manifest.json`。
- 不提交 `.godot/`、`artifacts/`、Build 輸出、`Library/`／`Temp/` 等產物；`.opencode/` 不進 Git。
