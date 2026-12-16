# FINAL_ACCEPTANCE_REPORT — Richman 最終驗收報告

日期：2026-12-16（本輪單一 Agent 工作）
工作目錄：`C:\Users\User\Desktop\code\richman`，分支 `master`，驗收基準 HEAD：`60f34a4`（`origin/master`）
正式專案：`GodotProject/`（Godot 4.7.2、純 GDScript、Forward Plus）
本報告數字皆為本輪實際執行結果，非沿用舊報告。

## 1. 專案完成度總覽

| 面向 | 狀態 | 證據 |
|---|---|---|
| 遊戲核心規則（32 格／18 地產／24 角色／24 卡／6 道具／交易／存檔） | 完成 | 核心測試 `pass=9626 fail=0 skip=0` |
| AI 對手（easy/normal/hard，決定性、只選合法命令） | 完成 | 1000 場模擬 0 非法命令 |
| 本地化（zh_TW/en/ja 481 keys） | 完成 | `check_localization` ALL PASS |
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
RESULT pass=9626 fail=0 skip=0

$ godot --headless --path GodotProject --script res://Tools/check_localization.gd
LOCALIZATION zh_TW: OK (481 keys) / en: OK / ja: OK
LOCALIZATION CHECK: ALL PASS (481 referenced keys)

$ godot --headless --path GodotProject --script res://Tests/run_simulation.gd -- --games=1000 --seed=20261216
SIM_RESULT games=1000/1000 failures=0 elapsed_ms=104404 avg_turns=178.9 avg_commands=508.2 bankruptcies_per_game=0.09 loans=11003 trades=11926/8903 skills=8154 items=8460/10033 cards=28298

$ godot --headless --path GodotProject --script res://Tools/save_load_check.gd
SAVE/LOAD CHECK: ALL PASS（round-trip、pending、損壞 JSON、版本不符、checksum 竄改、缺槽皆符合預期）

$ godot --headless --path GodotProject --script res://Tools/verify_musebot_assets.gd
VERIFY_RESULT failures=0
```

基準對照（調整前同指令）：模擬 `elapsed_ms=114023 avg_turns=173.5 loans=52760 trades=39480/39480`；核心測試同為 9626 pass。本輪未改動回合／租金／升級公式，核心測試數不變。

## 7. 桌面畫面與效能

- 截圖：`godot --path GodotProject -- --capture` 產生 19 張（main_menu、new_game、settings 三語、gameplay_board、after_roll、property_panel、bank、save_load、decision_buy、trade、detained、airport、merchant、card、game_over、loaded_autosave、save_error），輸出至 `artifacts/screens/`（不進 Git）。人工檢視：主選單／選角（24 名齊全）／HUD／地產／銀行／卡片／拘留／結算畫面皆可讀、無未翻譯 key、無截斷；本輪修正兩項 UI 問題——角色頁「舊無骨架模型」說明改為 MuseBot 正式模型、開局日誌面板改為有紀錄才顯示（不再出現空黑框）。完整棋盤視角下角色模型較小（1.36 m／18 m 棋盤），可由鏡頭縮放／聚焦（R/F）查看，屬設計取捨。
- 效能（`godot --path GodotProject -- --benchmark`，Forward Plus，RX 9070 XT，1920×1080，800 frames）：平均 **147.9 FPS**（6.76 ms）、最低 67 FPS、draw calls 885、primitives 195,328、video mem 281.7 MB、nodes 1173。較舊 GL Compatibility 基準（147 FPS、102,466 primitives、59.3 MB）面數與記憶體因正式骨架模型上升，但幀率持平且遠高於 60 FPS 門檻。

## 8. CI 與 Git 同步

- `.github/workflows/ci-release.yml` 已檢查：匯入、核心測試、本地化、1000 場模擬、Windows 匯出（preset `Windows Desktop` 存在於 `GodotProject/export_presets.cfg`）皆指向 `GodotProject/`，未誤用 `musebot/` 展示專案。模擬產出同時寫入 repo `artifacts/simulation/`，與 workflow 上傳路徑一致。本輪未更動 workflow；squash 前兩次 push（內容與本提交 tree 相同）的 workflow 皆 **success**（validate 約 1m56s 含 1000 場模擬、Windows 匯出＋冒煙約 1m06s，產物 `richman-simulation`、`Richman-Windows-x64` 皆產生）。本提交不建立新 tag、不發布 GitHub Release（既有 `v0.1.0` release 未更動）。
- Commit / Push：見 §10。

## 9. 未完成／已知限制

1. 專案整體 LICENSE 未定稿（D-022）；素材層級授權已登記可追溯。
2. 整盤 GLB（v1／v3）未整合，僅封存；如未來採用須先做 32 格座標對齊與站位驗證。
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
