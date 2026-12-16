# SUBQ_REPORT — 3D 呈現與 UI 工程師（SubQ Savant）
> **歷史文件**：本報告產生於舊雙 Agent 工作階段（2026-12-16 上午），分工與部分數據已過期，僅供追溯。現行狀態、決策與驗收結果以 `docs/FINAL_ACCEPTANCE_REPORT.md`、`docs/DECISIONS.md`（D-024 起）為準。

日期：2026-12-16（第二輪，接續同一工作階段）
範圍：`GodotProject` 的呈現層、場景、UI、本地化、資產整合、工具與截圖證據。
Core（`Scripts/core`、`Scripts/data`、`Scripts/ai`、`Data`、`Tests`）由 Muse 負責，本報告只做唯讀對接與差異紀錄。

---

## 1. 完成項目

- **Core 對接**：以 Muse 目前交付的 `GameData`／`GameSession`／`DataLoader`／`AiController` 實際驅動整個遊戲，未修改 Core 任何檔案。
- **完整對局驗證**：以真實規則 + AI 驅動 2 人對局到結束（338 個命令、60 回合、120 個玩家回合、`round_limit`），全程經過實際 UI／EventAnimator，無 crash。
- **修正整合錯誤**：`GameData` 是 RefCounted 物件而非 Dictionary，所有 `data.get(...)` 呼叫改走共用的 `DataAccess.field()`；修掉 `BoardView.setup_pawns` 的 Out of bounds。
- **專案設定**：為 `game_session.gd` 新增 `debug/gdscript/warnings/inference_on_variant=1`（原因見第 7 節）。
- **本地化**：補齊 5 個缺漏 key，三語（zh_TW／en／ja）各 649 個 key；新增缺 key 檢查工具。
- **資產 manifest**：`Assets/manifest.json` 76 項（24 個 legacy 角色 + 52 個程序 placeholder），來源與狀態誠實標記。
- **工具**：本地化檢查、資產量測、全自動對局探針、面板置中量測、存讀檔檢查。
- **截圖**：重新截取新版本關鍵畫面（見第 4 節），並清除 20 張舊 Unity 時代／已過期的截圖。
- **效能**：1080p、GL Compatibility 下實測平均 147 FPS。

## 2. 新增／修改檔案（本輪）

新增：
- `GodotProject/Scripts/presentation/data_access.gd`（Dictionary 或 GameData 物件皆可讀欄位）
- `GodotProject/Tools/check_localization.gd`
- `GodotProject/Tools/asset_audit.gd`
- `GodotProject/Tools/gen_manifest.py`
- `GodotProject/Tools/auto_play_probe.gd`
- `GodotProject/Tools/panel_probe.gd`
- `GodotProject/Assets/manifest.json`
- `artifacts/screens/asset_audit.json`

修改：
- `GodotProject/project.godot`：新增 `[debug] gdscript/warnings/inference_on_variant=1`。
- `GodotProject/Scripts/presentation/main.gd`：型別推斷修正；DataAccess；`--capture` 改為可驅動整局並截取關鍵畫面；`--benchmark` 改為在真實對局畫面量測、強制 1080p 視窗、加入 GPU／API／objects／video memory。
- `GodotProject/Scripts/presentation/event_animator.gd`：`play(events, instant)` 支援快速播放；棋子跳躍時間隨動畫速度縮放。
- `GodotProject/Scripts/visual/board_view.gd`、`Scripts/ui/panels.gd`：改用 `DataAccess.field()`。
- `GodotProject/Tools/save_load_check.gd`：修正 JSON int/float 比較；新增 pending 狀態 round-trip。
- `GodotProject/Tools/gen_localization.py` + `Localization/zh_TW.json`、`en.json`、`ja.json`（重新產生）。
- `docs/TASKS.md`：更新 `[SUBQ]` 列。

上一輪已存在、本輪沿用驗證：`Scenes/Main.tscn`、`Scripts/presentation/{localization,settings,ui_theme,save_manager}.gd`、`Scripts/visual/{mesh_factory,pawn_view,camera_rig,board_view}.gd`、`Scripts/ui/{main_menu,new_game_screen,hud,panels,pause_menu,game_over_screen}.gd`、`Themes/`（Theme 由程式建構）、`Tools/capture.gd`。

## 3. 實際走過的流程

一次 `godot --path GodotProject -- --capture` 實際渲染並依序完成：

1. 主選單（3D 玩具城市背景、慢速環繞鏡頭）。
2. 新遊戲設定（2–4 人、24 角色瀏覽、難度、seed）。
3. 設定面板：zh_TW → en → ja → zh_TW 即時切換（面板就地重建翻譯）。
4. 開始 2 人對局（agent vs banker，seed 20261216）。
5. 人類回合：真實擲骰、棋子逐格跳躍、事件紀錄、HUD 更新。
6. 手動開啟：地產詳情、銀行、存讀檔面板。
7. 之後以真實 `AiController` 驅動**所有座位**（含人類座位，屬自動示範）跑完整局：
   - `buy_property` 決策 → 購買／放棄 → 建物升級 → 抵押／贖回
   - 抽機會／命運卡（含 choice pending）
   - 機場選擇目的地 → 飛機弧線演出
   - 神秘商人 → 購買道具
   - 拘留（監獄／醫院／荒島）與逃脫
   - 交易提案（腳本強制一次合法提案）→ AI 對象回應
   - 跨起點薪水、租金、銀行貸款、破產檢查、回合上限結算
8. 遊戲結束畫面（名次、淨資產、現金、地產數）。
9. 讀取對局中自動寫入的 autosave（`GameSession.from_state` 重建棋盤／棋子／建築／HUD）。
10. 寫入損壞的 `slot_2.json` 後讀取：顯示本地化錯誤訊息、不 crash、不覆寫（之後刪除）。

另跑：
- `Tools/auto_play_probe.gd`（headless、純 Core+AI）：完整對局 338 命令、finished、winner=1、round_limit。
- `Tests/run_tests.gd`（Muse 交付）：`RESULT pass=9626 fail=0 skip=0`，其中 localization 群組 `data_keys=264 missing_data=0`。

## 4. 截圖清單（全部為 2026/12/16 產生的新檔）

位置：`artifacts/screens/`；解析度 1280×720（視窗覆寫值；邏輯畫布 1920×1080，`canvas_items` + `expand`）。

| 檔名 | 內容 |
|---|---|
| `main_menu.png` | 主選單 + 3D 城市背景 |
| `new_game.png` | 新遊戲設定／24 角色瀏覽 |
| `settings.png`／`settings_en.png`／`settings_ja.png` | 設定面板三語即時切換 |
| `gameplay_board.png` | 對局中的 3D 棋盤 + HUD |
| `after_roll.png` | 擲骰與棋子移動後 |
| `property_panel.png` | 地產詳情面板 |
| `bank.png` | 銀行面板 |
| `save_load.png` | 存讀檔面板 |
| `decision_buy.png` | 購買地產決策 |
| `card.png` | 機會／命運卡與選項 |
| `trade.png` | 交易提案（收到 AI 提案的接受／拒絕） |
| `detained.png` | 拘留面板（保釋／逃脫令／擲骰等） |
| `airport.png` | 機場目的地選擇 |
| `merchant.png` | 神秘商人商店 |
| `game_over.png` | 結算畫面 |
| `loaded_autosave.png` | 由 autosave 讀檔後重建的對局 |
| `save_error.png` | 損壞存檔的錯誤提示（不 crash） |
| `benchmark.json` | 效能數據 |
| `asset_audit.json` | 24 角色 GLB 量測結果 |

`artifacts/screens/` 內 2026/11/5 的舊 Unity 截圖與 3 張過期檔已移除，避免誤當證據。

面板置中檢查（`Tools/panel_probe.gd` 掃描截圖中線亮區）：trade／bank／game_over／decision_buy／merchant 面板中心皆為 x=640（畫面中心），無偏移。

## 5. 效能數據（`artifacts/screens/benchmark.json`）

- 環境：Windows、Godot 4.7.2-stable、GL Compatibility、AMD Radeon RX 9070 XT、OpenGL 3.3.0 Core Profile。
- 場景：真實對局（3D 棋盤 + HUD、2 人、AI 暫停），視窗與 framebuffer **1920×1080**。
- 取樣 5 秒（800 frames）：
  - **平均 147.0 FPS**（6.8 ms/frame），最低 52.0 FPS（起始瞬間尖峰）
  - draw calls 946、primitives 102,466、objects 1,038、節點 1,007
  - video memory 59.3 MB
- 目標 1080p 平均 60 FPS → 達成（約 2.4 倍）。draw calls 偏高（每格／每棟建築為多個小 MeshInstance3D），但實測 FPS 充足；若要再降可合併網格或使用 MultiMesh。

## 6. Localization 狀態

- 三語表各 **649 keys**（zh_TW 完整；en 完整；ja key 齊全但字串沿用 en fallback，符合 ARCHITECTURE 允許）。
- `Tools/check_localization.gd`：從 `Data/*.json` 的 `*_key`、程式中的 `L.t("...")` 與動態 key 家族（event／error／phase／panel／difficulty／detention／save…）共收集 **481 個引用 key**，zh_TW／en／ja 全部存在。
- 本輪補齊：`error.invalid_config`、`event.TradeDeclined`、`event.TurnEffectExpired`、`hud.no_actions`、`panel.buy`。
- Muse 的 localization 測試亦通過（264 個 Data key、0 missing）。
- 缺 key 時 `L.t()` fallback 顯示 key 並只 warning 一次。

## 7. Core API 整合與差異（需 Lead／Muse 注意）

1. **`GameData` 是 RefCounted 物件**：`data.get("board", [])` 會失敗（Object.get 只吃 1 個參數）。呈現層改以 `DataAccess.field(data, key, default)` 同時支援 Dictionary 與 GameData。建議 Muse 在 ARCHITECTURE 註明，或提供 `get_field()` 輔助。
2. **`game_session.gd:1656` 型別推斷**：Godot 4.7 把「`:=` 從 Variant 推斷型別」視為 error，導致 Core 無法載入。我在 `project.godot` 設 `debug/gdscript/warnings/inference_on_variant=1` 讓它降為 warning。建議 Muse 改成明確型別，之後即可移除此設定。Core 檔案本身未被修改。
3. **存檔數值型別**：JSON round-trip 後 int 變 float；`GameSession.from_state` 在實際讀取 autosave 時可接受（`loaded_autosave` 驗證通過），但比較 state 時需以 JSON 正規化（`Tools/save_load_check.gd` 已處理）。
4. **事件契約**：`EventAnimator` 覆蓋 ARCHITECTURE §2.2 全部事件；未知事件只 warning 不 crash。pending 型別 `buy_property`／`airport_flight`／`card_choice`／`trade_offer` 皆有對應 UI。
5. `AiController.choose_command(session, pid)`／`choose_trade(session, pid)` 與 `main.gd` 的呼叫一致。
6. 測試輸出中的 `GameSession.new_game invalid config: ...` 是 Muse 測試的負面案例，屬預期訊息。

## 8. 素材清單（manifest 摘要）

`Assets/manifest.json`：76 項
- **24 個角色 GLB**（`Assets/characters/char_01_agent.glb` … `char_24_thief.glb`）：使用者提供的 legacy 素材（`character/godot-characters-v8-all24.zip`），**不是** MuseBot 正式交付。
  - 實測：高度 1.744–1.969 m、8,172–12,948 tris、13–19 個材質、`rig=none`、`animations=[]`。
  - 呈現層在 1.6 m 高度正規化並以程序動畫（idle 呼吸、跳躍、施法、勝利／失敗、拘留）呈現；材質數偏高但同局最多 4 個棋子。
- **52 個程序 placeholder**（`MeshFactory`／`BoardView` 產生）：棋盤底座與中央廣場、12 種格台、6 個區域地標、3 級通用建築（六區配色變化）、9 個設施、飛機、骰子、旗幟、等級標記、抵押牌、選取環、樹／燈／長椅／噴泉／灌木、卡牌堆、棋子底座與色環、粒子。

## 9. 驗證指令與輸出重點

```powershell
godot --headless --editor --path GodotProject --import --quit   # 0 error
godot --headless --path GodotProject --quit-after 3             # 乾淨啟動
godot --headless --path GodotProject --script res://Tests/run_tests.gd
#   RESULT pass=9626 fail=0 skip=0
godot --headless --path GodotProject --script res://Tools/auto_play_probe.gd
#   PROBE: commands=338 ... phase=finished round=60 turns=120 winner=1 reason=round_limit
godot --headless --path GodotProject --script res://Tools/check_localization.gd
#   LOCALIZATION CHECK: ALL PASS (481 referenced keys)
godot --headless --path GodotProject --script res://Tools/save_load_check.gd
#   SAVE/LOAD CHECK: ALL PASS
godot --path GodotProject -- --capture                           # 19 張截圖
godot --path GodotProject -- --benchmark                         # avg 147 FPS @1080p
```

## 10. 未解問題／需配合事項

- **MuseBot 正式素材尚未交付**：角色無骨架／動畫、無正式建築與場景模型；目前全為 legacy GLB + 程序 placeholder。
- **音效未實作**：無可用授權音檔，未加入程序音效；設定中的主音量／音效音量目前只在 UI 與存檔層生效（不會發聲）。如需音效，請 Lead 提供授權素材或核准程序音方案。
- **離開時 ObjectDB leak warning**：`1 RID of type CanvasItem`、`2 ObjectDB instances`（截圖／對局後立即 quit）。不影響執行，未深入追。
- **draw calls 946**：效能仍遠超標，但若之後要行動裝置化需合併幾何。
- **ja 翻譯**：key 齊全但沿用英文字串（規格允許）。
- **舊 `.uid` 檔案**：Godot 4.7 自動產生，非手寫內容。
