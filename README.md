# Richman — 玩具城市大富翁（Godot 4.x / GDScript 重製版）

原創 3D Low-Poly「桌上玩具城市」地產桌遊：在微縮城市擲骰、移動、買地、升級建築、收租、抽卡、交易、使用角色技能與道具，成為最後贏家。**離線單人對 AI**，繁體中文優先（English / 日本語可切換）。

> 正式遊戲為 **Godot 4.7.2 + 純 GDScript**（`GodotProject/`，Forward Plus 渲染）。舊 Unity／C# 專案已自根目錄移除，僅存於 Git 歷史與 `backup/pre-gdscript-remake` 分支。遊戲規則、架構與素材規格以 `docs/GAME_DESIGN.md`、`docs/ARCHITECTURE.md`、`docs/ART_ASSET_SPEC.md` 為準；完成度與驗收證據見 `docs/FINAL_ACCEPTANCE_REPORT.md`。

## 快速開始

需求：Godot **4.7.2**（純 GDScript 專案，不需要 .NET SDK；使用 Mono 版 Godot 也可執行；渲染器 Forward Plus）。

```powershell
# 匯入資源（首次或替換素材後）
godot --headless --editor --path GodotProject --import --quit

# 核心測試（GDScript）
godot --headless --path GodotProject --script res://Tests/run_tests.gd

# 1,000 場 AI 模擬（固定 seed）
godot --headless --path GodotProject --script res://Tests/run_simulation.gd -- --games=1000

# 直接開啟遊戲
godot --path GodotProject
```

（`godot` 若不在 PATH，請以 Godot 4.7.2 執行檔完整路徑取代；Windows 安裝說明見 `docs/PROJECT_CLEANUP_REPORT.md`。）

## 目前功能

- 48 格分岔閉環棋盤（主環 36 格＋支線 A/B 兩分岔岔路，MuseBot Blender 整圖含編號圓盤）、6 大區域、35 塊可購買地產；個別購買、3 級升級、租金、整區加成、抵押/贖回/賣建築；分岔選路 UI 與 AI 選路。
- 機會/命運卡（24 張）、監獄、荒島、醫院、機場航線、銀行貸款與還款、緊急貸款、稅務、休息站、神秘商人（6 種消耗品）。
- 24 位可選角色，各有被動與主動技能（冷卻/次數/限制），含交易系統與破產/勝負判定。
- 桌上 3D 棋盤、六區地標、3 級建築、24 名 MuseBot 正式骨架角色模型（`Assets/characters/`，含 Idle/Walk/擲骰/技能/勝利/敗北動畫）、設施與機會/命運卡 GLB、骰子/棋子/鏡頭/特效；HUD 與所有面板走本地化表。
- AI 控制器（簡單/普通/困難）與 1,000 場 headless 迴歸模擬。
- 存檔/讀檔（JSON + 版本與完整性驗證）、設定（語言/音量/畫質/動畫速度/AI 難度/玩家數）。

> 實際完成狀態、測試數據與已知缺口見 `docs/FINAL_ACCEPTANCE_REPORT.md`（完稿後更新）。素材需求見 `docs/MUSEBOT_ASSET_REQUEST.md`。

## 專案結構

```text
GodotProject/                 正式遊戲：Godot 4.7.2 純 GDScript（唯一 Godot 專案）
  Scripts/core/               GameSession、規則、狀態（不依賴 Node/Godot）
  Scripts/data/               資料載入與驗證
  Scripts/ai/                 AI 與模擬用控制器
  Scripts/presentation/       3D 棋盤、鏡頭、模型、動畫、App 流程
  Scripts/ui/                 HUD、選單、面板、Theme
  Scenes/                     Main.tscn 等
  Data/                       board / properties / characters / items / cards / config JSON
  Localization/               zh_TW / en / ja 本地化表（共 481 keys）
  Assets/characters/          24 名 MuseBot 正式骨架角色 GLB（char_01..24 對應表見 Assets/manifest.json）
  Assets/board/               Blender 整圖 GLB（48 格分岔地圖，含圓盤/招牌/烘焙建築與設施）
  Assets/facilities/          設施獨立 GLB（已烘焙於整圖，另存備用）
  Assets/buildings/           房屋 Lv1–Lv3 GLB（升級時於 plot 替換烘焙建築）
  Assets/musebot/board/       舊 32 格棋盤零件 GLB（superseded，僅備援顯示）
  Assets/manifest.json        逐資產來源/授權/狀態（正式 vs 程序化佔位明確分開）
  Tests/                      核心測試與模擬
  Tools/                      素材驗證、截圖、效能、存讀檔檢查等工具
docs/                         規格、架構、素材、決策、測試計畫、清理與驗收報告
  legacy/                     舊版文件封存（含舊介紹與技能表 CSV）
musebot/                      MuseBot 來源封存（製作工具、授權文件、UAL 來源庫、未採用的整盤候選）；非正式遊戲專案，正式模型副本只在 GodotProject/Assets/
.opencode/                   本機 OpenCode 設定與 Skills（本地專用，不進 Git）
artifacts/                    截圖與模擬輸出（不提交）
```

## 重要文件

| 文件 | 內容 |
|---|---|
| `docs/PROJECT_CLEANUP_REPORT.md` | Phase 0 檢查、備份、保留/替換清單、素材與授權盤點 |
| `docs/GAME_DESIGN.md` | 完整遊戲規則與數值 |
| `docs/ARCHITECTURE.md` | 核心/呈現邊界、資料格式、命令與事件契約、存檔 |
| `docs/ART_ASSET_SPEC.md` | 3D 模型/骨架/動畫/貼圖/命名/驗收規格 |
| `docs/MUSEBOT_ASSET_REQUEST.md` | 可直接交給 MuseBot 的素材需求書 |
| `docs/AGENT_WORK_SPLIT.md` | 現行單一 Agent 工作模式（舊雙 Subagent 分工已封存為歷史，見 D-023→D-024） |
| `docs/TEST_PLAN.md` | 核心測試、1,000 場模擬、效能、截圖與驗收門檻 |
| `docs/DECISIONS.md` | 重製以來的決策紀錄 |
| `docs/FINAL_ACCEPTANCE_REPORT.md` | 最終驗收（完成後填寫） |

## 授權

授權尚未定稿（根目錄目前無 LICENSE 檔），請勿在未確認前對外散布；素材來源與待確認項目見 `docs/PROJECT_CLEANUP_REPORT.md`。
