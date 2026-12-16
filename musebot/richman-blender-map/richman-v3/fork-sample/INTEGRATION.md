# Richman 分岔地圖樣品 — 整合說明（給下一輪整合 agent）

基準 repo：`corn323/richman` master `0773ea4`。本樣品把**原本 32 格分岔封閉拓撲**
（主環 0–23 + 3 條匯回支線，分岔 4 首爾弘大 / 16 休息站 / 25 奈洛比市集）
用 v3 清晰道路帶重做成有機島嶼地圖。**這不是直接覆蓋就能用的素材**：
正式專案目前是 9×9 外圈單環，採用分岔拓撲需要改 board 資料與移動邏輯（見 §3、§4）。
先給使用者確認樣品方向，再整合。

## 1. 檔案對應（樣品 → repo 路徑）

| 樣品檔案 | 放到 repo | 說明 |
|---|---|---|
| `board_fork_sample.glb`（12.4 MB，110,564 tris） | `GodotProject/Assets/board/board_fork_sample.glb` | 組裝版整圖：島嶼地形+道路帶+32 格+房屋/設施/地標/招牌。節點名：`terrain_island`、`roads`、`tiles`、`house_<idx>_lv<tier>`、`facility_*`、`landmark_*`、`tile_signs`（含文字，可隱藏）、`pawn_*`（比例示意，整合時刪除或隱藏） |
| `GodotProject/Assets/facilities/bld_fac_prison.glb` | `GodotProject/Assets/facilities/bld_fac_prison.glb` | **補齊缺檔**：v3 規格版 facilities 只有 `bld_fac_jail.glb`，無 prison。本檔與 jail 同模型（make_facility('jail')）、asset_id=`bld_fac_prison`。若團隊決定統一用 jail 命名，此檔可不放，但 manifest 要註明 |
| `board_fork_data.json` | 不直接放進專案；內容併入 `GodotProject/Data/board.json`（見 §3） | 32 格 index/name/type/price/zone/position[x,y,z]/next[]，座標與 GLB 完全一致（1 unit = 1 m，y = 地形高程） |
| `tools/build_fork_map.py` | 建議 `GodotProject/Tools/build_fork_map.py`（或 repo `Tools/`） | 重建腳本，import v3 的 `board_builder.py`/`board_assets.py`；改座標/拓撲後重跑即可再生 GLB+data |
| `previews/*.png` | 不進專案（或 `docs/` 附圖） | 全景/第一人稱/分岔近景驗收圖 |
| `preview_project/` | 不進專案 | 獨立預覽工程，勿與正式專案合併 |

座標系：GLB 原點在島嶼中心地面（y=0 為草地頂面），格子中心座標見
`board_fork_data.json` 的 `position`，範圍約 x −21.5…21.2、z −12.5…13.4、
y 0.25…1.55（高程）。角色站位 = position + (0, 0.14, 0)（路面頂）。

## 2. Manifest 合併方式

`GodotProject/Assets/manifest.json` 是合併版（92 筆），**不要整檔覆蓋**。
在 `assets` 陣列新增 2 筆（欄位格式比照既有條目）：

```json
{"asset_id":"board_fork_sample","filename":"board/board_fork_sample.glb","category":"board",
 "format":"glb","dimensions_m":{"x":57,"y":4.5,"z":37},"origin":"island_center_ground",
 "facing":"per-tile signs face road","materials":["M_board_fork_sample_Matte","M_board_fork_sample_Satin",
 "M_board_fork_sample_Metal","M_board_fork_sample_Water","M_board_fork_sample_Emissive",
 "M_board_fork_sample_Glass","M_board_fork_sample_SignTex"],
 "textures":["board_fork_sample_SignAtlas (embedded, tile name/price signs)"],
 "animations":[],"rig":"none","collision":"none","triangles":110564,
 "godot_import":"ok (verified Godot 4.2.2 headless import; re-verify 4.7.2)",
 "license_source":"Original procedural models (build_fork_map.py + v3 board_builder/board_assets); sign atlas Noto Sans CJK (SIL OFL)",
 "status":"sample_pending_approval","used_in":"presentation board view (proposed, replaces 9x9 board_scene_v3)",
 "notes":"Original 32-tile branching topology on organic island. tile_signs node contains text, hideable. pawn_* nodes are scale reference, hide/delete on integration."}
{"asset_id":"bld_fac_prison","filename":"facilities/bld_fac_prison.glb","category":"facility",
 "format":"glb","origin":"bottom_center","facing":"-Z","animations":[],"rig":"none",
 "collision":"none","triangles":668,"status":"integrated",
 "notes":"Same model as bld_fac_jail; fills missing prison spec asset."}
```

## 3. Board 資料要改哪裡（`GodotProject/Data/board.json`）

現行每格欄位：`index/type/col/row/district/property_id`，另有
`districts[]`、`airport_destinations[]`。分岔拓撲需要的改動：

1. **每格新增 `position:[x,y,z]` 與 `next:[...]`**，值直接抄
   `board_fork_data.json` 的同 index 條目。`col/row` 可保留相容或刪除，
   但 presentation 不能再用 col/row 公式算座標（見 §4）。
2. **分岔格**：`4.next=[5,24]`、`16.next=[17,27]`、`25.next=[26,30]`；
   其餘每格 `next` 單一。Graph 驗證（樣品已跑）：
   `MAP_GRAPH_OK nodes=32 edges=35 forks=3 dead_ends=0`，全圖可達且可回起點。
3. **type 對應**（舊拓撲 type → repo type）：`land→property`、`event→chance/destiny`
   （樣品事件格 3/8/19/30 交替 chance/destiny 卡）、`airport/rest/jail/start/tax` 同名。
   ⚠️ **決策點**：舊拓撲有 20 塊 land、2 機場、4 事件、3 稅金、1 休息站、1 拘留所，
   **沒有 bank/hospital/island/merchant 格**——這四個設施在樣品裡是路邊地標建築
   （銀行在北岸 13 號格旁、醫院北岸西、神秘商人中央農場旁、無人島西岸外海），
   有招牌但不觸發格子效果。若要保留 repo 現行機制（銀行貸款/醫院/荒島/商人購物），
   建議把 4 個事件/稅金格改 type：例 `8 事件→bank`、`19 事件→hospital`、
   `30 事件→merchant`、`14 稅金→island`（或團隊另定），圖上把對應設施模型移到該格
   plot 即可（重跑 build_fork_map.py 改 FACILITY_SPOTS / tile_fac）。
4. **properties**：20 塊 land vs 現行 `Data/properties.json` 18 塊（6 區×3）。
   樣品六區（舊色組）：harbor[1,2,4]、oldtown[6,7,24,25]、green[9,11]、
   tech[12,13,15]、arts[17,18,20]、skyline[21,23,27,28,29]。
   採用舊格名/價格（台北夜市 $600 … 洛杉磯 $1900）需同步改
   `properties.json`（新增 2 塊、改名/改價）與 `Localization/zh_TW.json` 等三語系
   的地產名稱 key；或保留 repo 經濟數值只換拓撲/座標，格名招牌需重生（改
   build_fork_map.py 的 TILES 後重跑）。
5. **`districts[].tiles/entry_tile`** 改為上列六區格號；`landmark_asset_id` 不變。
6. **`airport_destinations`**：舊拓撲機場在 10 與 26，建議改 `[10,26]`
   或保留現行六個目的地格號（需確認目的地格在新拓撲的合理性）。

## 4. 腳本/場景引用要改哪裡

| 檔案 | 改什麼 |
|---|---|
| `GodotProject/Scripts/core/game_data.gd` | board 驗證：col/row 範圍檢查改為 position/next 檢查（每格 next 非空、index 合法、graph 全可達/無死路，驗證邏輯可抄 build_fork_map.py 的 validate_graph） |
| `GodotProject/Scripts/core/game_session.gd` | 移動：`(pos+steps) % 32` 改沿 `next` 邊走；走到分岔格（next 長度 2）且還有剩餘步數時，進入「選路線」狀態（玩家 UI 選 / AI 決策），選完繼續走。經過起點判定改為「經過 index 0」而非取模 |
| `GodotProject/Scripts/ai/ai_controller.gd` | 新增分岔路線評估（投影落點收益，舊試玩包 board.gd 有現成 heuristic 可參考）；模擬勝率會變，平衡需重跑 |
| `GodotProject/Scripts/presentation/main.gd`（及 board view 相關） | 載入 `Assets/board/board_fork_sample.glb` 取代 9×9 `board_scene_v3.glb`；格子世界座標改讀 board.json `position`（不再用 col/row×2.0 公式）；房屋/設施 plot 偏移改沿格子 side 方向（樣品 GLB 已烘焙示意房屋，正式版應改為依擁有者/等級動態放置，偏移 = position + side×2.35，side 規則見 build_fork_map.py `side_dir`）；鏡頭範圍放大（島約 57×37，全景 cam 約 (0,42,40)、far ≥ 160）；第一人稱/跟隨鏡頭沿 next 邊插值、y 跟地形高程 |
| `GodotProject/Scripts/presentation/event_animator.gd` | 移動動畫路徑改沿邊插值（含高程 y 與轉向），分岔停頓選路 |
| `GodotProject/Scenes/Main.tscn` | 若棋盤場景是子節點引用，換 GLB 路徑；其餘不動 |
| `GodotProject/Localization/*.json` | 若改格名/新增分岔選單文案（「沿主環走/切入支線」），三語系同步加 key |

## 5. 舊檔案去留

- **可刪（確認切換後）**：`GodotProject/Assets/board/board_scene_v3.glb`（9×9 組裝版）、
  `board_base.glb`、`board_center_plaza.glb`（新圖已含地形/廣場概念）、
  `GodotProject/Assets/musebot/board/*` 中舊超大地圖的 board_scene_v3 相關檔
  （刪除前 grep 引用，確認 presentation 不再 load）。
- **保留**：`Assets/characters/*`、`Assets/buildings/*`（房屋三階六區變體）、
  `Assets/facilities/*`、`Assets/landmarks/*`、`Assets/tiles/*`、`Assets/props/*`、
  `Assets/vehicles/*`、`Assets/vfx/*`——新圖的房屋/設施/地標就是用這些同源模型組裝，
  動態放置仍需要它們。
- **新增**：`Assets/board/board_fork_sample.glb`、`Assets/facilities/bld_fac_prison.glb`。

## 6. 整合後驗證步驟

```bash
# 1. 匯入（Godot 4.7.2）
godot --headless --editor --path GodotProject --import --quit
# 2. 核心測試（需新增分岔移動/選路測試案例後跑）
godot --headless --path GodotProject --script res://Tests/run_tests.gd
# 3. AI 模擬（分岔會改變勝率分布，至少跑 1000 場看是否崩壞）
godot --headless --path GodotProject --script res://Tests/run_simulation.gd -- --games=1000
# 4. 手動驗收：開遊戲看全景路線/分岔箭頭、第一人稱跟隨過分岔與橋/隧道、
#    銀行/機場×2/監獄/無人島/醫院/神秘商人六設施可辨識、房屋三階顯示正確
```

## 7. 已知限制（樣品階段）

- GLB 10.1 MB / 78,922 tris，未做 LOD/合併批次；桌面順暢，低階手機需優化。
- 招牌含文字（`tile_signs` 節點可隱藏）；正式版建議改本地化 Label3D。
- 設施 bank/hospital/island/merchant 是地標非格子（見 §3 決策點）。
- 僅以 Godot 4.2.2 驗證 import/渲染，4.7.2 需整合端複驗。
- 授權：原創程序化模型 + Noto Sans CJK（SIL OFL）招牌字體，免費 CC0 路線未花錢。


## 7. 道路重做（連續 ribbon）+ Blender 完整建模樣品

使用者批評舊道路「一塊一塊的板子」與整圖「方塊拼湊感」。本輪已改：

- **道路**：`tools/build_fork_map.py` 改為 Catmull-Rom 中心線連續 ribbon mesh
  （主環閉合 spline + 3 條支線 spline，分岔/匯合處路口扇形圓盤合併），
  橫斷面一體成型：柏油（色差+輪跡）/邊線（支線青綠）/路緣石/人行道，
  中央虛線與方向箭頭沿弧長均勻貼合路面，橋樑欄杆沿曲線、隧道口加寬，
  高程平滑、路基邊坡接地。格子改路邊地塊+立牌+人行道站位環，
  不再用整塊板子當格面。檔案路徑/節點名不變（`roads`/`tiles` 節點保留），
  拓撲與 `board_fork_data.json` 不變，graph 驗證仍
  `MAP_GRAPH_OK nodes=32 edges=35 forks=3 dead_ends=0`。
- **Blender 樣品**（`blender-sample/`）：Blender 4.2.9 LTS portable
  （`~/workspace/tools/blender-4.2.9-linux-x64/`，官方鏡像下載）建模的
  一段街道：銀行（柱廊）/住宅 Lv2/商店（雨棚招牌）/醫院（紅十字）/
  住宅 Lv1，每棟是單一合併網格（bevel 倒角+weighted normals、窗框窗台
  門階簷口整合、材質分區），地形為置換網格、道路連續 ribbon。
  `tools/build_blender_sample.py` 可重建；`sample_street.glb`（2.1 MB）
  已驗證 Godot 4.2.2 import 渲染（`render_godot.png`），Blender Cycles
  渲染 `render_blender.png`。樣品核可後，整圖（32 格分岔+全部設施）
  以同方法在 Blender 重建，匯出路徑比照 §1（`GodotProject/Assets/board/`、
  設施 `GodotProject/Assets/facilities/bld_fac_*.glb`）。
  注意：本機無 libEGL，Blender Eevee 無法 headless，渲染用 Cycles CPU；
  材質色需 sRGB->linear 轉換才與 Godot 一致（腳本已處理）。

## 8. Blender 整圖重建（2026-12-16，取代 §7 的拼湊版 fork map）

整張地圖已用 Blender 4.2.9 完整建模重建：單一地形網格（不規則島嶼海岸/緩坡/河流/海灘）、
連續 ribbon 道路（主環+3 支線、分岔路口合併、人行道/路緣/標線/方向箭頭整合、橋樑/隧道口）、
每棟建築/設施/地標為單一合併網格（bevel + weighted normals + 材質分區 + 招牌整合），
無方塊拼湊/懸浮零件。每塊地產建築依城市加國家特色（台北夜市燈籠攤棚、曼谷尖頂金飾、
首爾韓式屋簷霓虹、新德里拱門圓頂、杜拜風塔、伊斯坦堡圓頂拱廊、雅典白牆藍頂柱式、
羅馬拱窗陶瓦、巴黎曼薩爾屋頂陽台鐵欄、倫敦紅磚煙囪、紐約褐石消防梯、墨西哥彩牆殖民拱廊、
里約鮮色海灘傘、多倫多楓葉玻璃帷幕、洛杉磯棕櫚招牌、開羅金字塔方尖碑、奈洛比茅草織紋、
雪梨歌劇院帆形、奧克蘭毛利紋飾、檀香山茅草扶桑）。

### 放到專案哪裡

| 包內路徑 | 放到 repo |
|---|---|
| `blender-map/GodotProject/Assets/board/board_blender_map.glb` | `GodotProject/Assets/board/board_blender_map.glb`（整圖，取代舊 fork map 顯示） |
| `blender-map/GodotProject/Assets/facilities/bld_fac_*.glb` | `GodotProject/Assets/facilities/`（bank/hospital/prison/merchant/island/airport/rest 獨立檔） |
| `blender-map/GodotProject/Assets/buildings/house_lv1/2/3.glb` | `GodotProject/Assets/buildings/`（房屋三階，升級替換用） |
| `board_fork_data.json` | 沿用 §1–6：32 格分岔拓撲/格名/價格/座標（Godot 座標，y=高度） |
| `blender-map/easter_eggs.json` | 彩蛋清單與 Godot 座標（見下） |
| `tools/build_blender_map.py` | 重建腳本：`blender -b --python tools/build_blender_map.py`（FAST=1 只渲全景） |

場景接法：整圖 GLB 原點即地圖原點，直接 instance 在原點即可；棋子站位用
`board_fork_data.json` 的 position。房屋升級時在地塊 plot 位置換 house_lvN（原點在建築底中心）。
銀行/醫院/神秘商人/無人島目前是路邊地標（原拓撲無對應格，決策點同 §6）。

### 彩蛋（與 Richman 主題相關，共 6 個）

巨型金鑰匙紀念碑（起點西南，房仲象徵）、骰子雕塑（中央廣場東側，5+3）、
24 職業名人堂（西側弧形雕像牆，六大類配色）、技能冷卻時鐘塔（北側內圈，鐘面=冷卻回合點）、
銀行金庫門（銀行旁石牆）、職業技能圖示地磚（中央噴泉周圍六角地磚）。座標見 easter_eggs.json。

### 驗證

- Graph：`nodes=32 edges=35 forks=[4,16,25] dead_ends=0 can_return_to_start=32/32`
- Godot 4.2.2 匯入整圖 GLB 成功（296 nodes），全景/第一人稱/彩蛋近景渲染見 `blender-map/previews/`；
  repo 為 4.7.2，整合輪需再驗一次匯入。
- 效能：整圖約 247k polygons、297 物件、GLB 約 12.6 MB。桌面可直接跑；
  行動裝置建議開 Godot LOD（import 產生）或把樹木/路燈改 MultiMesh instancing，
  並考慮把招牌文字改貼圖以減面數。

## 9. 48 格擴充版（2026-12-16，取代 §8 的 32 格）

使用者回饋後擴充：地圖放大不擠（島面約 84×57、建築相對縮小、樹木減量至 52、
中央留白、整體降飽和）、重疊修復（建築改放內側不懸出海岸、遮路物件移開）、
地產大幅增加、每格地面編號圓盤+4 站位點（擲骰數格）。

### 格子組成（共 48 格）

| 類別 | 格數 | 明細 |
|---|---|---|
| 可購買地產 land | 35 | 六地區：harbor 6、oldtown 6、arts 6、skyline 6、tech 6、green 5 |
| 互動格 | 13 | 起點1、機會/命運3、稅金1、機場2、休息站1、銀行1、醫院1、神秘商人1、監獄1、無人島1 |

拓撲：主環 36 格（0–35）+ 支線 A（分岔 8 → 銀行36→雪梨37→奧克蘭38→醫院39→檀香山40→墨爾本41 → 匯入機場17）
+ 支線 B（分岔 26 → 神秘商人42→墨西哥城43→監獄44→無人島45→太平洋機場46→機會47 → 匯入起點0）。
Graph：nodes=48 edges=50 forks=[8,26] dead_ends=0 每格可回起點。
格距：min 4.6 / mean 6.08 / max 8.18（單位 m），編號圓盤直徑約 2m，4 站位點偏移 ±0.42。
銀行/醫院/神秘商人/無人島已是正式互動格（§6 決策點解除）。

### 佈置（repo 本機結構）

repo 根目錄：`.git/ .github/ .opencode/ artifacts/ docs/ GodotProject/ musebot/ AGENTS.md GOAL.md README.md`。
交付包先放 `musebot/`，下一輪整合依 `GOAL_PROMPT.md`（佈置用 goal prompt，可直接貼給整合 agent）搬移：
整圖/設施/房屋 GLB → `GodotProject/Assets/board|facilities|buildings/`，
board 資料併入既有 board 資料、文件 → `docs/` 或 `musebot/`、預覽圖 → `artifacts/`。
對 repo 邏輯影響：格數 32→48、地產 20→35（或舊 9×9 的 18→35）、新增 bank/hospital/merchant/island
格觸發、分岔選路（格 8/26）、同區集滿以 zone 計算、存檔需容納新格索引。
效能：整圖約 27 萬 polygons、GLB 約 13MB；行動裝置建議 LOD / 樹木 MultiMesh。
