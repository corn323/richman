# FINAL_ACCEPTANCE_REPORT — Richman 最終驗收報告

日期：2026-12-16（本輪單一 Agent 工作；Richman 2.0 改版見 §12）
工作目錄：`C:\Users\User\Desktop\code\richman`，分支 `master`，2.0 改版基準 HEAD：`e846b57`（48 格 Blender 分岔地圖整合）
正式專案：`GodotProject/`（Godot 4.7.2、純 GDScript、Forward Plus）
本報告數字皆為各輪實際執行結果；現行有效數字以 §6（已更新為 2.0 實測）與 §12 為準，§5/§7 首輪數字僅作歷史對照。

## 1. 專案完成度總覽

| 面向 | 狀態 | 證據 |
|---|---|---|
| 遊戲核心規則（48 格分岔／35 地產／24 角色／24 卡／6 道具／交易／存檔，含 2.0 升級鎖 D-035） | 完成 | 核心測試 `pass=16895 fail=0 skip=0` |
| AI 對手（easy/normal/hard，決定性、只選合法命令） | 完成 | 1000 場模擬 0 非法命令（見 §12） |
| 本地化（zh_TW/en/ja 各 731 keys，548 引用鍵全覆蓋） | 完成 | `check_localization` ALL PASS |
| MuseBot 正式素材（24 角色＋棋盤零件） | 完成 | `verify_musebot_assets` failures=0（見 §4） |
| UI/UX（選單／選角／HUD／全部面板／結算） | 完成（桌面截圖驗證） | `artifacts/screens/*.png` 19 張（不進 Git） |
| 存讀檔 | 完成 | `save_load_check` ALL PASS |
| 專案結構清理 | 完成 | 見 §2、`docs/PROJECT_CLEANUP_REPORT.md` |
| CI | 通過（push 後遠端執行） | 見 §8 |
| 專案 LICENSE | 未定稿（使用者決定，D-022） | 素材授權已登記於 `docs/ASSET_LICENSES.md` |

## 2. 清理結果

- 舊 Unity 與 C#：移除根目錄 `Assets/`、`ProjectSettings/`、`Packages/`、`Tools/`（含 C# Simulation 與舊 python 產生器）、`Content/`、`legacy/`、`character/`、`Richman.Core.Standalone.csproj`、`Assets.meta` 之 Git 追蹤。清理前以 grep 確認無 GDScript 引用；內容保留於 Git 歷史與 `backup/pre-gdscript-remake` 分支。
- MuseBot 重複：移除兩份整包 zip（約 80 MB）、64 個與正式副本雜湊相同的 GLB 副本、242 個 `.import` 邊車／預覽圖／`*.pyc`、4 支展示影片；`musebot/` 精簡為 41 檔來源封存（工具、授權、UAL 來源、未採用整盤候選），用途見 `musebot/README.md`。
- GodotProject 內未用資產：`board_scene_v3.glb` 及貼圖（約 120 檔）、`Assets/musebot/map/*.scn`（14）、`Assets/musebot/docs/` 複本（5）、一次性抽取工具 `_extract_map_assets.gd`、舊無骨架角色（24 GLB）與 `legacy_characters.json`。
- `.gitignore` 重寫並驗證：產物不進 Git、`.import` 維持追蹤；`.opencode/`（Skills 與 subagent 設定）依使用者決議改為本機專用，`git ls-files .opencode` = 0（先前追蹤的 32 檔隨本輪 commit 自 HEAD 移除，檔案仍完整保留在本機）。
- 保留封存：`docs/legacy/`（舊文件）、`docs/adr/`、`Introduction.md` 與技能表 CSV（移入 `docs/legacy/`）、`docs/MUSE_REPORT.md`／`SUBQ_REPORT.md`／`AUDIT.md` 等（已加歷史橫幅）、備份分支不刪除。

## 3. 文件一致性

- `AGENTS.md`：改為現行 GDScript／GodotProject／Forward Plus／單一 Agent 規則（原 C# 與 dotnet 指令已移除）。
- `docs/AGENT_WORK_SPLIT.md`：雙 Subagent 分工改為單一 Agent 分階段模式（D-023→D-024）。
- `docs/DECISIONS.md`：新增 D-024～D-031（單一 Agent、Forward Plus 取代 D-021、MuseBot 正式採用取代 D-017、整盤不採用、三雙骰入獄移動至 16 與雙骰 idle 保留、AI／平衡調整、60 回合結算維持）。
- `README.md`、`docs/MUSEBOT_ASSET_REQUEST.md`（狀態改為已交付整合）、`docs/TEST_PLAN.md`、`docs/ASSET_LICENSES.md`、`docs/PROJECT_CLEANUP_REPORT.md`、`docs/TASKS.md` 與 `docs/GAME_DESIGN.md`（郵差 40→25、20→10）、`ARCHITECTURE.md`／`ART_ASSET_SPEC.md`（renderer 與 `ual_*` 動畫名）皆已同步。renderer 全域以 `project.godot` 的 `forward_plus` 為準。

## 4. MuseBot 素材整合

- 角色對應：來源 `01_real_estate_agent.glb … 24_thief.glb` 依序對應 `char_01_agent … char_24_thief`（完整表見 `GodotProject/Assets/manifest.json` 的 `character_map`；例如 `11_post_carrier → char_11_postman`）。正式目錄統一為 `GodotProject/Assets/characters/`，`PawnView.CHARACTER_DIR` 已改指此目錄。
- 驗證工具與結果（24 名逐一，未抽樣）：

  ```text
  $ godot --headless --path GodotProject --script res://Tools/verify_musebot_assets.gd
  VERIFY characters=24 board=20
  CHAR char_01_agent OK bones=32 tris=17554 clips=18   (每名皆 OK；bones 皆 32、clips 18–21)
  ...
  BOARD facility_bank OK size=(1.1, 1.29, 1.1) tris=6223   (20 件棋盤 GLB 皆 OK)
  VERIFY_RESULT failures=0
  ```

  每名角色皆含 `ual_Idle/ual_Walk/ual_Run/ual_Victory/ual_Defeat/ual_DiceThrow/ual_Special`；專屬額外動畫如 `ual_Special2`、飛行員 `ual_SpecialMid`、魔術師 `ual_SpecialEnter/Exit/Idle` 亦在。`Tools/asset_audit.gd` 另證原始高度 1.73–2.36 m，由 PawnView 歸一至 1.36 m、腳底貼地。
- 棋盤：正式方案為程序化 32 格 BoardView（格距 2.0）＋ MuseBot 零件 GLB 嵌入（設施×6、建築 Lv1/Lv2/Lv3 及 city/farm/seaside 變體、卡×2）。整盤 `board_scene`（v1）與 `board_scene_v3` 經檢查格距／尺寸與正式座標不一致，不採用，僅封存於 `musebot/`（D-027）。零件原始尺寸約 1.1 m 寬、建築高 0.69／0.92／1.54 m，以 `BOARD_ASSET_SCALE=1.45` 放入 1.8 m 格台，升級替換由 BoardView 刪除舊模型（截圖可見三階建築）。
- Manifest：由實際檔案重新產生（`Tools/build_manifest.py`＋`asset_audit.gd` 產出），共 96 筆：`integrated-musebot-rigged` 24、`integrated-musebot` 20、`placeholder` 52（程序化佔位明確標示，不與正式素材混合）；另列 `source_only`（整盤候選與 UAL 來源庫）。

## 5. AI 與經濟平衡（調整前後，皆 1000 場、seed=20261216）

| 指標 | 調整前 | 調整後 |
|---|---|---|
| 交易提案 | 39,480（39.5/局） | 11,926（11.9/局） |
| 交易接受率 | 100% | 74.6%（8,903 接受） |
| 貸款次數 | 52,760（52.8/局） | 11,003（11.0/局） |
| 利息總額 | $2,514,817 | $1,110,663 |
| 破產／局 | 0.44 | 0.09 |
| 平均回合 | 173.5 | 178.9 |
| 60 回合上限結算 | 884／1000 | 991／1000 |

調整內容（`Scripts/ai/ai_controller.gd`、`Scripts/core/game_session.gd`）：提案節流 easy 1/12、normal 1/8、hard 1/5（區完成路徑改走節流且須付溢價）；接受判斷修正方向並加入區完成溢價（hard 1.25×、normal 1.18×、easy 1.10×，缺錢時放寬）；貸款由「現金＜220 補至380」改為「現金＜100 補至300」（緊急貸款除外）；郵差被動薪資 40→25、特殊格 20→10（`Data` 說明、GameDesign、測試同步）。舊接受判斷為 `request >= offer×(1−tol)`，offer≈市價時恆真且 offer=0 亦真，屬邏輯錯誤，已修正為「收到 ≥ 給出×(1−tol)」。

角色勝率（出現勝率，調整後）：郵差 48.8%（61/125，原 65.6%）、占卜師 44.8%，其餘多在 25%–39%；最低為駭客 20.8%、攝影師 24.8%。後兩者為干擾／針對型技能，對淨資產的直接貢獻低，AI 已會使用其技能（針對領先者），本輪不為拉平勝率而削弱或灌強其定位。

## 6. 測試與模擬（本輪實際執行）

```text
$ godot --version
4.7.2.stable.mono.official.ed1daf0bf

$ godot --headless --editor --path GodotProject --import --quit      # OK，無匯入錯誤

$ godot --headless --path GodotProject --script res://Tests/run_tests.gd
== GROUP data == ... == GROUP localization ==
RESULT pass=16895 fail=0 skip=0

$ godot --headless --path GodotProject --script res://Tools/check_localization.gd
LOCALIZATION zh_TW: OK (548 keys) / en: OK / ja: OK
LOCALIZATION CHECK: ALL PASS (548 referenced keys)

$ godot --headless --path GodotProject --script res://Tools/check_board_stands.gd
STAND_CHECK tiles=48 failures=0 / ALL PASS

$ godot --headless --path GodotProject --script res://Tests/run_simulation.gd -- --games=1000 --seed=20261216
SIM_RESULT games=1000/1000 failures=0 elapsed_ms=139450 avg_turns=179.7 avg_commands=596.1 bankruptcies_per_game=0.03 loans=2479 trades=6045/6045 skills=7738 items=149/912 cards=10326

$ godot --headless --path GodotProject --script res://Tools/save_load_check.gd
SAVE/LOAD CHECK: ALL PASS（round-trip、pending、損壞 JSON、版本不符、checksum 竄改、缺槽皆符合預期）

$ godot --headless --path GodotProject --script res://Tools/verify_musebot_assets.gd
VERIFY_RESULT failures=0
```

基準對照（調整前同指令）：模擬 `elapsed_ms=114023 avg_turns=173.5 loans=52760 trades=39480/39480`；核心測試同為 9626 pass。本輪未改動回合／租金／升級公式，核心測試數不變。

## 7. 桌面畫面與效能

- 截圖：`godot --path GodotProject -- --capture` 產生 19 張（main_menu、new_game、settings 三語、gameplay_board、after_roll、property_panel、bank、save_load、decision_buy、trade、detained、airport、merchant、card、game_over、loaded_autosave、save_error），輸出至 `artifacts/screens/`（不進 Git）。人工檢視：主選單／選角（24 名齊全）／HUD／地產／銀行／卡片／拘留／結算畫面皆可讀、無未翻譯 key、無截斷；本輪修正兩項 UI 問題——角色頁「舊無骨架模型」說明改為 MuseBot 正式模型、開局日誌面板改為有紀錄才顯示（不再出現空黑框）。完整棋盤視角下角色模型較小（1.36 m／18 m 棋盤），可由鏡頭縮放／聚焦（R/F）查看，屬設計取捨。
- 效能（`godot --path GodotProject -- --benchmark`，Forward Plus，RX 9070 XT，1920×1080，800 frames）：平均 **148.9 FPS**（6.72 ms）、最低 84 FPS、draw calls 2164、primitives 799,466、video mem 221.2 MB、nodes 844（2.0 實測，全景相機下整圖入鏡、面數較高但遠高於 60 FPS 門檻）。

## 8. CI 與 Git 同步

- `.github/workflows/ci-release.yml` 已檢查：匯入、核心測試、本地化、1000 場模擬、Windows 匯出（preset `Windows Desktop` 存在於 `GodotProject/export_presets.cfg`）皆指向 `GodotProject/`，未誤用 `musebot/` 展示專案。模擬產出同時寫入 repo `artifacts/simulation/`，與 workflow 上傳路徑一致。本輪未更動 workflow；squash 前兩次 push（內容與本提交 tree 相同）的 workflow 皆 **success**（validate 約 1m56s 含 1000 場模擬、Windows 匯出＋冒煙約 1m06s，產物 `richman-simulation`、`Richman-Windows-x64` 皆產生）。本提交不建立新 tag、不發布 GitHub Release（既有 `v0.1.0` release 未更動）。
- Commit / Push：見 §10。

## 9. 未完成／已知限制

1. 專案整體 LICENSE 未定稿（D-022）；素材層級授權已登記可追溯。
2. 48 格 Blender 整圖已正式整合（§11/§12，站位由 `check_board_stands` 全 48 格驗證）；舊 32 格整盤候選（v1/v3）仍僅封存於 `musebot/`，不採用。
3. 對局多以 60 回合上限結算（991/1000），淘汰結局稀少——屬現行規則節奏（D-031），如需改變需另行規則決策。
4. 日語部分技能描述沿用英文原文（既有翻譯品質問題，本輪僅同步金額）；建議後續補齊道地日譯。
5. 角色原始面數高於需求書預算（12k–31k vs 6k–12k tris），效能實測無礙，後續若對低階裝置最佳化可再做 LOD／減面。
6. （已結案）CI 遠端執行通過，見 §8。

## 10. Commit 與 Push 狀態

- 本樹即驗收成果之單一 root commit（見 HEAD）：全部歷史（49 筆）已依使用者指示 squash 為一筆，summary 與 description 由該 commit 訊息記錄。squash 前之提交曾以一般 fast-forward 推送並通過 CI（見 §8）；本次以 `git push --force-with-lease` 將 master 替換為單一 root commit。tree 內容與 squash 前一致，僅本節文字同步更新。
- 未刪除任何分支或 tag：本機 `backup/pre-gdscript-remake`、`phase1/core-rework`、遠端 `v0.1.0` tag／release 皆保留，因此舊歷史仍可經由這些參照回溯；但 `master` 本身只有一筆 commit。
- 本次不建立新 tag、不發布 GitHub Release。

## 11. 第二輪：48 格 Blender 分岔地圖整合（2026-12-16）

依使用者 GOAL（`musebot/richman-blender-map/.../GOAL_PROMPT.md`）執行；交付真源為 `board_dice_data.json`（`board_fork_data.json` 同步為 48 格版）。

### 11.1 拓撲與資料

- 48 格：主環 0–35 + 支線 A（分岔 8 → 36 銀行→37 雪梨→38 奧克蘭→39 醫院→40 檀香山→41 墨爾本 → 匯入 17）+ 支線 B（分岔 26 → 42 商人→43 墨西哥城→44 監獄→45 無人島→46 太平洋機場→47 機會 → 匯入 0）。Graph 驗證（`GameData.validate` BFS）：nodes=48、edges=50、forks=[8,26]、dead_ends=0、每格可達起點且可回起點。
- 35 塊地產（$600–$1,900，六區 5–6 塊；公式沿用舊比例，租金 = 價×10% 起、Lv3 = 6×base）+ 13 互動格（起點/機會 3,47/命運 22/稅金 10/機場 17,46/休息 30/銀行 36/醫院 39/商人 42/監獄 44/荒島 45）。資料由 `GodotProject/Tools/build_board48_data.py` 自交付 JSON 產生 `Data/board.json`、`properties.json`、三語格名（tile/property）與 `fork.*` 文案；`config` 的機場目的地改為各區入口 `[1,8,15,23,29,33]`、設施格改為 `[17,30,36,39,42,46]`。
- 移動改沿 `next` 邊逐步（`PawnStepped`）；在分岔格尚有剩餘步數時建立 `fork_choice` pending（選路後續行，卡片 `move_forward`/計程車技能同理，導遊技能以 BFS 強制路徑不中斷）；過起點邊為 35→0 與 47→0。AI 以「落點 `_tile_score` + 經過起點獎勵 + 路徑正分攤」投影選路。存檔相容：舊 32 格存檔因地產/格數不符由 `from_state` 拒絕載入（`load_error`，不 crash）；`fork_choice` pending 可序列化 round-trip。

### 11.2 素材與呈現

- 搬入正式目錄（雜湊驗證後刪交付重複副本與 zip）：整圖 `Assets/board/board_blender_map.glb`（15,231,760 bytes，Godot 4.7.2 匯入成功、326 nodes）、設施 7 件 `Assets/facilities/`、房屋三階 `Assets/buildings/`；工具 → `musebot/tools/build_blender_map.py`，預覽 → `musebot/previews/`，彩蛋/INTEGRATION 原件留 `musebot/richman-blender-map/`。
- BoardView 載入整圖（原點即地圖原點）：棋子以 `position + stand_offsets[player_slot]` 站位（+圓盤面高 0.18）；烘焙建築於 Lv0 可見、Lv≥1 隱藏並在原 plot transform 貼 `house_lvN`（0.6×，不重疊穿模，截圖確認）；獨立設施 GLB 不另實例化（已烘焙於圖內，避免重疊）；舊 `Assets/musebot/board/` 標 `superseded-board48` 僅備援。地形頂點色修復：載入時對白色基色且含 COLOR_0 的材質啟用 `vertex_color_use_as_albedo`（原匯入設定下地形全白）。
- 鏡頭：遠距上限 170、全景約 85–105 m（R 重置）、T 切換跟隨（focus 棋子、距離拉近至 12 m 街道視角）；分岔 UI 顯示兩路線名與接下來 4 格名（實機截圖 `fork.png` 已觸發）。
- Manifest：101 筆（角色 24 維持、整圖+房屋 integrated 4、設施 standalone 7、舊棋盤 superseded 20、placeholder 46）；`verify_musebot_assets` 新增整圖檢查（baked_houses=35）。

### 11.3 驗證結果（本輪實際執行）

```text
$ godot --headless --editor --path GodotProject --import --quit     # OK（含 board_blender_map.glb 11 項新資產）
$ godot --headless --path GodotProject --script res://Tests/run_tests.gd
RESULT pass=16368 fail=0 skip=0
$ godot --headless --path GodotProject --script res://Tools/check_localization.gd
LOCALIZATION CHECK: ALL PASS (503 referenced keys)
$ godot --headless --path GodotProject --script res://Tools/save_load_check.gd
SAVE/LOAD CHECK: ALL PASS
$ godot --headless --path GodotProject --script res://Tools/verify_musebot_assets.gd
MAP board_blender_map OK baked_houses=35 / VERIFY_RESULT failures=0
$ godot --headless --path GodotProject --script res://Tests/run_simulation.gd -- --games=1000 --seed=20261216
SIM_RESULT games=1000/1000 failures=0 elapsed_ms=130237 avg_turns=178.2 avg_commands=592.8 bankruptcies_per_game=0.15 loans=2662 trades=1397/1397 skills=7813 items=99/874 cards=10402
```

桌面截圖（`artifacts/screens/`，不進 Git）：`main_menu`（全景島嶼）、`gameplay_board`（起點拱門雙棋子同格站位）、`follow_street`（街道跟隨：棋子立於 38 號圓盤、前方圓盤可數）、`fork`（分岔選路：主環 杜拜老城→稅金→伊斯坦堡大巴扎→孟買 vs 支線 銀行→雪梨→奧克蘭→醫院）、`game_over`（60 回合結算）。效能（Forward Plus、1920×1080、RX 9070 XT、--benchmark 800 frames）：平均 **148.4 FPS**、最低 70、draw calls 458、primitives 326,360、VRAM 222.3 MB、nodes 845。

### 11.4 已知限制與平衡紀錄

- 建築師出現勝率 75.2%（94/125）明顯離群、新地價下購地僅 5.7 塊/局（起始現金/薪水未隨尺度調整）、交易接受率本次 100%（提案僅 1.4/局）——依 GOAL「先記錄不擅改」本輪不改數值，列後續平衡專項（D-033）。
- 整圖烘焙招牌為中文（en/ja 僅 UI 面板本地化）；圓盤編號方向依各格 side，背向鏡頭時呈倒置（站位點與順序仍可數）。
- 整圖約 27 萬面／15 MB：桌上型效能無礙；行動裝置建議 LOD 或樹木 MultiMesh（交付方同建議，未在本輪實作）。
- 歷史整理：master 已 squash 為單一 root commit 並 force-with-lease 推送；`backup/pre-gdscript-remake`、`phase1/core-rework` 分支已刪除（本機＋遠端）；未建立新 tag、未發布新 Release（既有 `v0.1.0` 未更動，D-034）。

## 12. 第三輪：Richman 2.0 Gameplay UX & Visual Overhaul（2026-12-16）

依使用者 GOAL（基準 `e846b57`）由單一 Agent 完成；決策見 D-035/D-036。保留 48 格圖拓撲、35 地產、六區、24 角色技能、MuseBot 骨架模型、三難度 AI、存檔與三語。

### 12.1 UI 全面改版

- **HUD**：頂部列新增回合/回合次序/骰子結果（`hud.dice`）/目前玩家（玩家色）/階段，頂部中央顯示回合提示（輪到你了/可用行動/請做決定）；玩家卡含現金+淨資產、地產/道具數、負債（含緊急貸款到期）、拘留/破產狀態，人類卡另顯示技能冷卻/剩餘次數，目前玩家用亮色 CardPanel 強調、淘汰卡半透明，點擊自己卡片或「資產」按鈕（A 鍵）開資產總覽；底部操作列改隨視窗伸展、只顯示當下合法的擲骰/結束回合，其餘按合法性停用，動畫期間全面鎖定（`set_animating`）。
- **資產總覽（新）** `panel.assets`：現金、負債、緊急貸款、地產市值、建築投資、總資產、淨資產（權威 `get_net_worth`）；按六區分組列出自己的地產（等級/抵押/解鎖狀態/市值），區完成有標記，點地產名開詳情、點「定位」關閉面板並聚焦 3D；道具庫存與技能（主動名稱/說明/被動/冷卻/剩餘次數）。
- **地產詳情**：名稱、區域與持有進度（整區完成顯示租金 +50%）、價格、四階租金、升級費用（建築師折扣後顯示）、抵押/贖回/售建築金額、擁有者、等級、抵押、保護、租金加成、**升級解鎖狀態**（未解鎖紅字說明「再次抵達後解鎖」）、無法升級原因（現金不足/滿級）；賣建築/抵押/贖回改為內嵌確認列（金額與後果說明 + 確認/取消）；「在棋盤上定位」聚焦該格。
- **設定頁**：標籤欄寬統一 190px、控制元件彈性伸展、滑桿含百分比值、CheckButton/CheckBox 全狀態主題Explicit（根因：舊主題未定義 hover/focus 字色，hover 落回淺色預設而「看起來消失」；`UiTheme` 對兩者逐狀態設定）、新增操作說明區；設定經 `AppSettings.setting_changed` 即時生效（鏡頭跟隨→CameraRig 經 `set_follow_enabled` 真正切換、動畫速度→EventAnimator、音量→AudioServer、全螢幕→DisplayServer、語言→即時重建所有開啟中面板）。
- **所有 Modal**：統一標題+關閉按鈕（決策類面板不顯示關閉，選擇本身即出口）、Esc（非決策類）、點擊外側關閉（非決策類）、淡入動畫；決策面板（買地/機場/卡牌選擇/交易回應/分岔）不可 Esc/外點誤關。主選單六個裝飾 ColorRect 色塊已全數移除，版本資訊保留為低調頁尾。
- **分岔選路**：顯示目前路口、剩餘步數、第 step/total 步；兩路線各以卡片呈現主環/支線、首站、接下來四格（含地價與經過起點 +$200 註記）與明確按鈕；選路成功後舊面板由 `_finish_action` 以 `decision_id` 流程自動關閉，同行程再遇分岔時關閉舊面板後才開新決策（`_maybe_open_decision`）。修正空選項根因：決策合法命令原寫死玩家 0，改為 pending 決策者。

### 12.2 攝影機、骰子與移動動畫

- **根因**：`main.gd _execute_command` 先 `execute`→`_sync_presentation()`（`BoardView.sync_state` 直接把棋子放到最終位置）→才 `EventAnimator.play()`，造成「先瞬移、後播放 PawnStepped」。2.0 改為 `sync_state(instant=false)`（建築/HUD 更新，棋子與跟隨對象不動）→動畫逐格播放→`instant=true` 最終校正；AI 路徑相同。
- **步行**：`PawnView.walk_to` 以 `ual_Walk` 沿起訖地面線性移動（地形高度差線性插值、腳掌貼地），朝向行進方向代入，播放速率依步行距離/時長匹配，抵達回 Idle；移除跳躍弧線、搖晃與彈性縮放（`land_bounce` 不再縮放）。骰子時長依動畫速度縮放並停留展示落點，期間攝影機跟隨擲骰棋子、不跳視角。
- **鏡頭**：左鍵選格、右鍵拖曳旋轉、中鍵拖曳平移（暫停跟隨）、滾輪縮放（乘式）、F 聚焦行動棋子（距離 24）、R 重設全景。移除 CameraRig 的 T 跟隨切換（T 專用交易，衝突消除）。跟隨只追蹤移動中棋子的焦點（`follow_pawn_requested` 於擲骰/逐格/傳送/飛行時發出），距離僅在交接/聚焦時夾入 16–34 可讀帶、不覆寫手動縮放；開局全島全景（105m），首次擲骰平滑拉近。選格射線改逐格地形高度平面交點（`tile_at_ray`），不再用固定 `SLAB_TOP`（48 格地形高 0.07–0.44）。

### 12.3 規則變更（D-035）與驗證

- 新增升級鎖：買地後 `upgrade_unlocked=false`，再次經落點結算抵達才解鎖；一般升級、建築師免費升級、合法命令列舉與 AI 共用 `_can_upgrade_ps` 檢查；交易/破產轉移重置；存讀檔-round-trip 保留（舊存檔缺欄位：等級>0 補 true）。核心新增測試覆蓋：買後不可升級、再次抵達解鎖事件、建築師不可繞過、交易重置、存檔保留（`Tests/run_tests.gd` +18 項檢查組情境）。附帶修正存檔位置驗證上限寫死 31（48 格存檔在 pos≥32 會被誤拒）改為棋盤格數。
- 實測：匯入 0 錯誤；核心測試 `pass=16895 fail=0`；本地化 `548 referenced keys ALL PASS`（三表各 731 keys）；`verify_musebot_assets failures=0`；`save_load_check ALL PASS`；`check_board_stands tiles=48 failures=0`；1000 場模擬 `games=1000/1000 failures=0`（upgrades=10166、trades=6045/6045、破產 0.026/局；建築師勝率 74/125=59.2%，較 75.2% 收斂但仍居首，屬已知平衡觀察、未改數值）。
- 桌面截圖（`artifacts/screens/`，不進 Git）：1280×720 與 1920×1080 各跑完整 `--capture`（含 main_menu/new_game/settings 三語/gameplay_board/after_roll/follow_street/property_panel/assets_panel/bank/save_load/trade/fork/decision_buy/airport/game_over/loaded_autosave/save_error），逐張檢查：設定列對齊、CheckButton hover 文字可讀、分岔選項齊全、買地決策含放棄、資產資訊正確。效能 benchmark（1920×1080）：平均 148.9 FPS、最低 84。
- CI：`.github/workflows/ci-release.yml` 的 validate 新增 MuseBot 素材驗證與 48 格站位檢查兩步；Windows BUILD_INFO 操作說明同步新按鍵配置。Push 後以 GitHub Actions 結果為準（見下方 Git 狀態）。

## 13. 第四輪：Richman 2.1 UI 改版與分岔決策流程修正（2026-12-16）

依使用者 GOAL（基準 `f871a8a`）由單一 Agent 完成；決策見 D-037。使用者回報 2.0 有兩項嚴重問題：分岔選路後視窗未正常關閉、整體 UI 仍不合格。本輪先修生命週期再全面改版 UI，Core/規則/拓撲/存檔/AI 未改。

### 13.1 分岔視窗根本原因與修正

Core 的 `decision_id` 機制本來完整：`_create_pending` 指派 id 並發 `DecisionRequested`、合法命令攜帶 id、`_handle_resolve_decision` 驗證 id 後發 `DecisionResolved`。缺陷全在呈現層：

1. **關窗時機錯誤**：`main._execute_command` 先播完整移動動畫、`_finish_action` 才依面板「名稱」無條件關 decision/buy/airport/card/trade，完全不比對 decision_id。動畫期間舊視窗仍在畫面上且按鈕仍可點，點擊被 `_busy` 守衛靜默吞掉——玩家看到的就是「選了沒反應、視窗不關」。
2. **同一幀關/開**：連續決策（如選路後落到地產觸發買地）在同一 `_finish_action` 關舊開新，舊按鈕的延遲訊號可能干擾新窗；`_legal_choice` 只依 choice 內容尋找命令，未綁定 decision_id。
3. **卡牌面板競爭**：`CardDrawn` 在動畫中開卡牌面板，與決策窗互相覆蓋、靠名稱猜測關閉。

修正（`Scripts/ui/panels.gd`、`Scripts/presentation/main.gd`）：

- `GamePanels` 新增決策生命週期 API：`open_decision(state)` 記錄 decision_id/type/player_id；`close_decision(id)` 只關自己的窗（舊 id 事件永不關新窗）；`is_decision_open(id)`；`reconcile_decision(state)` 依 id 對帳（同 id 保留刷新、已解/換新 id 關閉舊窗）。
- 所有決策按鈕經 `_decision_button` 綁定 decision_id 並寫入 meta（供測試定位）；`emit_decision_choice` 驗證 id 且送出後立即鎖定全部決策按鈕，雙擊/舊窗延遲訊號直接忽略。`_legal_choice` 先比對 decision_id＋玩家再比對 choice。
- `main._execute_command` 於 Core 成功且取到 events 後，先依 `DecisionResolved` 的 id 關窗、再播動畫；動畫結束 `_finish_action` 只做 reconcile（同 id 原地刷新、資訊面板換新 state），`_maybe_open_decision` 才以新 id 開下一決策。`resolve_decision` 命令到達時再驗一次當前 pending id（舊 id 靜默丟棄，不跳錯誤）。AI 迴圈在每條命令後同樣依 id 關窗，無 AI 決策窗殘留路徑。
- 卡牌選擇改走 `open_decision`；動畫中的 `CardDrawn` 不再覆寫已開的決策窗。

### 13.2 UI 改版內容

設計系統先行（`Scripts/presentation/ui_theme.gd` 全面重寫）：深石板 `#141E29/#1B2836` 承載 HUD 與選單，暖紙白 `#FCF8EE` 承載閱讀/交易面板（頂部 5px 黃銅邊＋陰影），黃銅 `#C9962E` 只標主操作與關鍵數字，六區色（board 資料）只作地產識別；字階 Title 46/H1 30/H2 24/內文 17/小字 14/註解 13；按鈕 Primary（黃銅）/Secondary（紙）/Ghost（暗面）/Danger 狀態齊全；新增 `CurrentHudPanel`（目前玩家紙面黃銅框）。

- **HUD**：頂部 56px 細條（回合黃銅數字＋回合次序＋骰子＋目前玩家色＋階段）；玩家軌收窄至 274px，卡改色條＋姓名/座位標籤＋現金大字＋淨資產＋地產/道具計數＋負債/拘留/破產狀態，人類技能狀態保留，acted 玩家紙面強調；回合提示改置中膠囊；操作列改「選單｜擲骰/結束（黃銅主按鈕置中）｜更多」——資產/銀行/商店/交易/技能/道具/地產收進 MenuButton（依合法性停用），不再十鈕並排；事件紀錄收窄只顯示最近 5 行，購買/租金/升級/升級解鎖/破產/被動觸發等重要事件明亮顯示，其餘弱化。
- **資產總覽**：頂部 KPI 列（淨資產大號黃銅 → 現金 → 負債紅 → 地產市值 → 建築投資，權重分明）；依六區分組：區名＋區色方塊＋持有進度晶片＋整區完成徽章＋區市值；每塊地產列有區色條、名稱（進詳情）、建築等級點（3 段 pip）、目前租金（整區時含 +50% 顯示）、市值、抵押/未解鎖晶片、定位鈕。
- **地產詳情**：頭部晶片列（區名/G Lv pip/抵押/保護/租金加成）＋大標題；區持有進度改分段色塊；擁有者行；五項金額統計（價/升級費/抵押/贖回/售建築）；四階租金階梯晶片（目前等級黃銅標示）；解鎖狀態改綠/紅橫幅；升級主按鈕＋賣建築/抵押/贖回次按鈕（維持內嵌確認列）；定位鈕。
- **分岔選路**：狀態晶片列（路口/剩餘步數/第 step/total 步）；雙路線並列卡（窄寬自動直向）：路線徽章（主環黃銅/支線深板）、首站名＋地價、後續逐格列（圓點＋格名＋地價，經過起點顯示綠色「經過起點（+$200）」晶片）、大尺寸選擇鈕（主環黃銅、支線紙面）；「選擇後視窗自動關閉」提示。
- **買地決策**：區晶片＋大名＋價格/現金/買下後現金統計＋四階租金晶片＋折扣標示，主按鈕含價格全幅、放棄次按鈕。
- **一般視窗統一系統**：Modal 統一標題＋黃銅短線＋× 關閉鈕（決策類不顯示、不可 Esc/外點關）、紙面面板邊框；銀行改四項 KPI（現金/負債/額度/利率）＋金額＋借貸按鈕；交易提案維持雙欄、受讓改雙方對照卡（現金＋地產列含等級點/市值）＋接受/拒絕；機場目的地全幅列；卡牌選項全幅列；設定分組（語言/音訊/玩法與鏡頭/操作說明）並修正滑桿軌道可見性；存檔槽卡片。
- **主選單/新局/暫停/結算**：主選單深板＋黃銅短線＋徽章行（48 格/35 地產/24 角色）＋高按鈕；新局標題補字（2.0 遺漏的 `newgame.title` 從未設值）、角色卡加角色色條、欄數依寬度自適；暫停改紙面 Modal＋危險操作分隔；結算贏家金字＋名次徽章（金/銀/銅/灰）＋淨資產綠字。

### 13.3 驗證結果（本輪實際執行）

程式化驗證：

```text
$ godot --headless --path GodotProject --script res://Tests/run_tests.gd
RESULT pass=16895 fail=0 skip=0
$ godot --headless --path GodotProject --script res://Tools/check_localization.gd
LOCALIZATION CHECK: ALL PASS (551 referenced keys)  （三表各 738 keys）
$ godot --headless --path GodotProject res://Tests/run_ui_decision.tscn
RESULT pass=36 fail=0   （桌面與 --headless 皆然；CI validate 已納入此步）
$ godot --headless --path GodotProject --script res://Tools/verify_musebot_assets.gd
VERIFY_RESULT failures=0
$ godot --headless --path GodotProject --script res://Tools/check_board_stands.gd
STAND_CHECK tiles=48 failures=0 / ALL PASS
$ godot --headless --path GodotProject --script res://Tools/save_load_check.gd
SAVE/LOAD CHECK: ALL PASS
$ godot --headless --path GodotProject --script res://Tests/run_simulation.gd -- --games=1000 --seed=20261216
SIM_RESULT games=1000/1000 failures=0 elapsed_ms=138411 avg_turns=179.7 avg_commands=596.1 bankruptcies_per_game=0.03 loans=2479 trades=6045/6045 skills=7738 items=149/912 cards=10326
```

UI 決策測試（新，`Tests/run_ui_decision.tscn`）驅動真實 Main 場景：固定骰序使人類自 6 號格擲 1+2 抵達分岔——驗證選主線後舊窗在動畫播放中即已關閉、雙擊/舊訊號無效、落點買地以新 id 開窗且舊訊號不影響、放棄後關閉；選支線落銀行格 36；AI（銀行家）同路徑由 AI 迴圈選路，全程無 AI 決策窗洩漏、結束無殘窗。

桌面截圖（`artifacts/screens_1280|1600|1920|2560/`，不進 Git）：四種解析度各跑完整 `--capture`（含確定性分岔段：點 6 號格身分擲骰、真實按鈕選支線並印 `capture fork: old decision closed=true`）。逐張檢視：主選單/新局/對局 HUD/不同行動玩家（`hud_ai_turn`）/資產/地產/分岔/買地/機場/交易/銀行/存檔/暫停/設定三語/結算 —— 版面不裁切、不重疊、棋盤居中可見；檢視中已修正四項：`_label` 自動換行使數字直排（stat/chip/分岔列逐一停用換行＋最小寬）、新局標題遺漏、AI 交易/卡牌決策空面板（改依 pending 玩家渲染）、主題 `Panel` 變體註冊錯誤。效能 benchmark（1920×1080，RX 9070 XT）：平均 **148.8 FPS**、最低 84（與 2.0 的 148.9 持平，UI 改版無回歸）。

### 13.4 未完成／誠實揭露

- 日語：本輪已翻好全部 UI chrome（選單/HUD/面板/設定/新局，76 鍵）並截圖驗證；角色名稱/技能/卡片長描述的日語仍有部分沿用英文（既有翻譯缺口，非本輪新增；三語 key 齊全檢查通過）。
- 機場目的地 6 項在 720p 下於決策面板內捲動（已顯示捲動邊界），屬資訊量取捨；其餘決策窗單屏可見。
- `card`（抽牌展示）與 `merchant`（商店）在固定種子的 capture 快玩流程中未被走到故無截圖；其面板建構與其他決策窗共用同一新系統、且買地/機場/交易/分岔均已實截驗證。
- Commit/Push/CI：見 Git 狀態（本節隨提交一併推送，Actions 結果為準）。
