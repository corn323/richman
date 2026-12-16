# PROJECT_CLEANUP_REPORT — 專案清理與素材整合紀錄

> 本版為 2026-12-16 本輪（單一 Agent）清理結果。上一輪（GDScript 重製初期）紀錄見 Git 歷史（`60f34a4` 之前）。

## 1. Phase 0 檢查結果（開始修改前）

- 分支 `master`，HEAD `60f34a4`，與 `origin/master` 一致（`git status -sb` 無 ahead/behind）；`git fetch` 後工作樹乾淨，無未提交修改、無 untracked（忽略規則外）。
- 備份確認存在，未覆寫：
  - Git 分支 `backup/pre-gdscript-remake`（舊 C#／Unity 時期）。
  - 本機備份 `C:\Users\User\AppData\Local\Temp\opencode\richman-backup-20261216\`。
- Godot 執行檔：`godot` = 4.7.2.stable.mono（純 GDScript 專案可執行）。
- 基準測試（清理前）：匯入 OK；核心測試 `pass=9626 fail=0 skip=0`；本地化三語各 481 keys 全過。
- Skills 盤點：`.opencode/skills/` 實際存在 20 個資料夾；其中僅 7 個（32 檔）曾被 Git 追蹤，其餘為本機未追蹤資料。依使用者決議，`.opencode/` 全數改為本機專用（見 §4），不進 Git。
- 重複素材盤點（SHA-256）：正式模型在三處重複存放——`GodotProject/Assets/characters/`（舊無骨架版）、`GodotProject/Assets/musebot/characters/`（新 MuseBot 版，與來源包逐檔雜湊一致）、`musebot/richman-asset-pack-v2/.../models_richman/`；棋盤零件另於 `musebot/richman-map-models/` 再存一份，另有兩份整包 zip。

## 2. 結構清理（Phase 1）

正式遊戲唯一專案為 `GodotProject/`。以下皆以一般 `git rm`（保留歷史、無 force 操作）移除 **Git 追蹤**；本機備份與 Git 歷史仍可回溯。本機工作樹中的忽略產物（`Library/`、`Temp/`、`.godot/`、`artifacts/`、舊 `bin/obj` 等）未納入本次刪除範圍，不影響 repo。

| 類別 | 移除內容 | 理由 |
|---|---|---|
| 舊 Unity 專案 | `Assets/`（162 檔）、`ProjectSettings/`、`Packages/`、`Assets.meta` | 正式遊戲已不引用任何 Unity 資產 |
| 舊 C# 核心與工具 | `Tools/Simulation/`（C# 模擬）、`Tools/*.py`＋`Tools/roles/`＋`__pycache__`（舊 chargen）、`Richman.Core.Standalone.csproj`、`Content/cards.json` | 規則唯一來源已是 GDScript `GameSession`；舊工具產物不再使用，原始碼可自 Git 歷史回溯 |
| 已被取代的參考素材 | `legacy/`（舊 archipelago 地圖）、`character/`（概念圖，授權未補登） | 不參與正式遊戲；技能定義已收編於 `Data/characters.json`＋本地化表 |
| MuseBot 重複副本 | 兩份來源 zip（約 80 MB）、64 個與正式副本雜湊相同的 GLB、242 個 `.import` 邊車／預覽圖／`*.pyc`、4 支展示影片 | 正式模型只保留 `GodotProject/Assets/` 一份權威副本 |
| GodotProject 內未用資產 | `board_scene_v3.glb` 及其約 120 個抽出貼圖、`Assets/musebot/map/*.scn`（14）、`Assets/musebot/docs/` 複本（5）、一次性工具 `Tools/_extract_map_assets.gd`、舊無骨架角色 GLB 與 `legacy_characters.json` | 整盤 GLB 不採用（D-027）；`.scn` 拆件無程式引用；舊角色已由 MuseBot 骨架版取代 |

保留並封存（歷史／參考價值）：

- `docs/legacy/`（舊版文件全套）、`docs/adr/`、`docs/AUDIT.md` 等歷史文件；`Introduction.md` 與 `profession-skills-24-v1.csv` 移入 `docs/legacy/`（未刪除內容）。
- `musebot/` 瘦身為**來源封存區**（共 41 檔）：製作工具（`build_board_assets.py`、`bake_richman_24.py`、`retarget_ual.py`、展示場景 `.gd/.tscn`）、授權與清單文件（`ASSET_MANIFEST_RICHMAN.md`、`SCORECARD_RICHMAN_V2.md`、`LICENSE_SOURCES.md`、`UAL2_LICENSE.txt`）、UAL 來源庫（`UAL1/UAL2_Standard.glb`）、未採用的整盤候選（`board_scene.glb`、`board_scene_v3.glb`）。目錄用途說明見 `musebot/README.md`。注意：展示場景原始碼引用已移出的 GLB，如需重跑展示須先自正式目錄複製對應模型。
- `GodotProject/Assets/musebot/board/` 的 48 張 GLB 抽出貼圖保留：由 Godot 匯入產生並被正式棋盤零件引用，非重複存放。

## 3. `.gitignore`（重寫並以 `git check-ignore -v` 驗證）

- 不再提交：`.godot/`、`GodotProject/build/`、`bin/`、`obj/`、`__pycache__/`、`*.pyc`、`artifacts/`、`SimulationResults.csv`、IDE／OS 暫存、`.env*`。
- Godot `.import` 邊車**維持追蹤**（CI 可重現匯入）。
- `.opencode/` 整體忽略（本地 Skills／agents 設定；見 §4）。
- 舊 Unity／C# 專屬規則（`*.csproj` 例外等）移除。

## 4. `.opencode/` 處理（使用者決議）

- 20 個 Skills 與 2 支 subagent 設定全部保留在本機，未刪除任何檔案。
- 先前被 Git 追蹤的 32 份 `.opencode` 檔案已自 HEAD 移除追蹤（一般 commit，無歷史改寫）；`git ls-files .opencode` 為 0，`git check-ignore` 確認 `.opencode/` 全數忽略。Git 歷史中仍可查到舊版，GitHub 遠端以本次 commit 同步移除可見檔案。

## 5. 清理後目錄結構

```text
richman/
  GodotProject/        正式遊戲（唯一 Godot 專案，純 GDScript，Forward Plus）
    Assets/characters/ 24 名 MuseBot 正式骨架角色（char_01..24）
    Assets/musebot/board/ 設施×6、建築 Lv1–Lv3 變體、機會／命運卡 GLB
    Scripts/{core,data,ai,presentation,ui,visual}/
    Data/  Localization/  Scenes/  Tests/  Tools/
  docs/                規格、架構、決策、測試計畫、驗收報告（legacy/ 為封存）
  musebot/             來源封存：工具、授權、UAL 來源、未採用整盤候選（非正式專案）
  .github/workflows/   CI（僅使用 GodotProject/）
  .opencode/           本機專用（不進 Git）
```

## 6. 尚未處理／注意事項

- 本機忽略產物（`Library/`、`Temp/`、`Logs/`、`UserSettings/`、舊 `bin/`、`obj/`、根目錄 `GOAL.md`、`SimulationResults.csv`）仍留在磁碟但不進 Git；如需釋放空間可另行由使用者刪除，本輪不代刪。
- `musebot/` 展示場景（`project.godot` 等）不得作為遊戲入口，正式入口唯一為 `GodotProject/project.godot`。

## 7. 第二輪：歷史/分支整理與 48 格 Blender 地圖（2026-12-16 補記）

- 歷史：master 49 筆 squash 為單一 root commit（`b33c1c8`，`--force-with-lease` 推送）；分支 `backup/pre-gdscript-remake`、`phase1/core-rework` 依使用者指示刪除（遠端 phase1 已刪），僅剩 `master`；不建立新 tag、不發布新 Release（既有 `v0.1.0` 未更動）。決策見 D-034。
- 本機整理：清除舊 Unity 殘留 `Library/`(1.76GB)、`Temp/`(2.02GB)、`Builds/`、`Logs/`、`UserSettings/`、`bin/`、`obj/`、根目錄 `Assets/`/`Tools/` 殘存與 `SimulationResults.csv`；根目錄現為 `.github/ .opencode/ artifacts/ docs/ GodotProject/ musebot/` 與主要文件，`git status` 乾淨。`artifacts/` 保留驗收截圖/模擬/效能輸出（不進 Git）；`GOAL.md`、`.opencode/`、`.godot/` 快取保留在本機。
- Blender 交付整合：整圖/設施/房屋 GLB 搬入 `GodotProject/Assets/{board,facilities,buildings}/`（雜湊驗證後刪除交付包重複副本與 zip）；`tools/build_blender_map.py` → `musebot/tools/`；預覽圖 → `musebot/previews/`；`board_dice_data.json` 經 `GodotProject/Tools/build_board48_data.py` 併入正式 Data（原始檔留 `musebot/richman-blender-map/` 備查）；`easter_eggs.json`、`INTEGRATION.md`、`GOAL_PROMPT.md`、`board_fork_data.json` 留在 `musebot/richman-blender-map/` 來源區並由文件引用。
- §6 第一項已於本輪處理完畢（見上）。
