# TASKS — Richman 看板（GDScript 現行版）

> 規則見 `AGENTS.md`、`docs/GAME_DESIGN.md`、`docs/ARCHITECTURE.md`、`docs/TEST_PLAN.md`、`docs/AGENT_WORK_SPLIT.md`（現行：單一 Agent）。
> 舊雙 Subagent 看板封存於 Git 歷史；`docs/MUSE_REPORT.md`、`docs/SUBQ_REPORT.md` 為歷史報告。
> 狀態：`[ ]` 未開始、`[~]` 進行中、`[x]` 完成、`[!]` 阻塞／待修。

## 現行主線（Godot 4.7.2 純 GDScript）

- [x] 核心：`GameSession`/`GameData`（資料驗證、回合／移動／地產／租金／貸款／卡片／道具／24 角色／交易／付款管線／破產／存檔序列化）→ `GodotProject/Scripts/core/`
- [x] AI：easy/normal/hard 決定性控制器，只選合法命令 → `Scripts/ai/ai_controller.gd`
- [x] 呈現：3D 棋盤（程序化 32 格＋MuseBot 設施／建築／卡片 GLB）、PawnView 骨架動畫、鏡頭／骰子／飛機、全部面板與 HUD → `Scripts/{presentation,ui,visual}/`
- [x] 本地化：zh_TW／en／ja 共 481 keys，`Tools/check_localization.gd` 全過
- [x] MuseBot 正式素材整合：24 名骨架角色（`Assets/characters/`）＋棋盤零件（`Assets/musebot/board/`），`Tools/verify_musebot_assets.gd` 全過，manifest 由實際檔案產生

## 本輪（2026-12-16）清理與驗收

- [x] Phase 0 盤點：Git 狀態、備份分支與本機備份確認、基準測試（9626 pass）
- [x] Phase 1 結構清理：移除舊 Unity／C#、MuseBot 重複副本與未用整盤資產；`.gitignore` 重寫；`.opencode/` 改為本機專用不進 Git → `docs/PROJECT_CLEANUP_REPORT.md`
- [x] Phase 2 文件：`AGENTS.md`、`README.md`、AGENT_WORK_SPLIT／DECISIONS／MUSEBOT_ASSET_REQUEST／TEST_PLAN／ASSET_LICENSES 同步（Forward Plus、D-024～D-031）
- [x] Phase 3 素材：角色統一目錄與對應表、24 名角色動畫驗證、manifest 重產
- [x] Phase 4 平衡：AI 交易節流／溢價、貸款門檻、郵差被動調整；1000 場模擬複驗
- [x] Phase 5/6 驗收：桌面截圖 19 張、存讀檔檢查、Forward Plus 效能複測 → `docs/FINAL_ACCEPTANCE_REPORT.md`
- [x] CI 遠端執行通過（兩次 push 皆 success，含 Windows 匯出冒煙測試）

## 已知限制（非待修錯誤）

- 完整棋盤 GLB（v1／v3）未採用，僅封存於 `musebot/`（D-027）。
- 對局節奏：絕大多數以 60 回合上限結算，屬現行規則特性（D-031）。
- 專案整體 LICENSE 尚未定稿（D-022）；`musebot/` 展示場景非正式入口。
