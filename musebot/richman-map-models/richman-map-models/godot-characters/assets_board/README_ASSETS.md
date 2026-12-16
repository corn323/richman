# Richman 棋盤場景 + 特殊設施 + 三階房屋 資產清單（v2）

明亮活潑 stylized cartoon / 玩具模型風，Godot 4.x 可直接匯入的 GLB（glTF 2.0，貼圖內嵌）。
座標：Y-up、正面 +Z、原點在底座中心地面（y=0）。棋盤格距沿用 `board.gd`：
格子 1.22（分岔格 1.34）、角色模型 1.76m 以 0.52 縮放站格（高約 0.92）。

## v2 統一規格（重要，取代 v1 的縮放建議）

- **所有設施 / 房屋 / 卡片 GLB 本體即「格上尺寸」**：底座寬深 **≤1.10**、原點底座中心
  地面、正面 +Z，匯入後 **scale=1 直接放在格子中心**（格面 y≈0.33），不需再縮 0.4–0.7。
- 建築靠後半部、前庭低矮：角色站**前庭中心（格中心 z+0.30）**不被遮擋
  （見 `preview_closeup_v2.png`）。
- 展示尺寸：若要做事件演出/特寫放大，建議等比放大 1.8–2.2 倍（約 v1 展示大小），
  角色比例對照以 scale=1 為準。
- 棋盤場景內建的小屋/卡片是**縮小示意**（0.52 / 0.50，置於格後角以保留格面名稱），
  正式買地升級請用獨立房屋 GLB scale=1 放格中心取代示意。

## 資產清單（實測尺寸）

| 檔案 | 用途 | 尺寸 (寬x高x深) | 大小 | 動畫 |
|---|---|---|---|---|
| `board_scene.glb` | 完整 32 格分岔封閉棋盤（道路/箭頭/格面名稱價格/六地區地標/起點拱門/格上示意） | 19.60 x 6.54 x 14.36（島面 y≈0.19，格面 y≈0.33；高含雲朵） | 3.9 MB | `ambient` 26 通道 |
| `facility_bank.glb` | 銀行（柱廊山牆、銀行 BANK 招牌、旋轉金幣、ATM、錢袋） | 1.10 x 1.29 x 1.10 | 307 KB | 金幣旋轉 |
| `facility_hospital.glb` | 醫院（紅十字塔、醫院 HOSPITAL 招牌、急診雨棚、救護車） | 1.10 x 1.42 x 1.10 | 320 KB | — |
| `facility_prison.glb` | 監獄（牢房鐵窗、敞開鐵門、雙瞭望塔、監獄 PRISON 招牌、鐵球鎖鏈） | 1.10 x 1.28 x 1.10 | 154 KB | — |
| `facility_island.glb` | 無人島（海水盤、沙灘、棕櫚、寶箱、遮陽傘、無人島木牌） | 1.10 x 1.16 x 1.10 | 142 KB | — |
| `facility_airport.glb` | 機場（航廈、機場 AIRPORT 招牌、管制塔、玩具飛機、跑道標線、風向袋） | 1.10 x 1.29 x 1.10 | 283 KB | 信標/風向袋 |
| `facility_merchant.glb` | 神秘商人（條紋棚攤位、藥水/寶石/金幣、燈籠掛旗、商人角色、水晶球） | 1.10 x 1.29 x 1.10 | 240 KB | 掛旗/水晶球 |
| `card_chance.glb` | 機會卡 3D 模型（金邊卡身、卡面/卡背、底座、星星） | 1.02 x 1.14 x 0.54 | 123 KB | 懸浮 |
| `card_fate.glb` | 命運卡 3D 模型（紫色命運主題） | 1.02 x 1.14 x 0.54 | 116 KB | 懸浮 |
| `house_lv1.glb` | Lv1 小型住宅（單層屋、煙囪、花圃、信箱） | 1.10 x 0.68 x 1.10 | 132 KB | — |
| `house_lv2.glb` | Lv2 中型建築（雙層屋、陽台、雨棚、車道小車、路燈） | 1.10 x 0.93 x 1.10 | 185 KB | — |
| `house_lv3.glb` | Lv3 高級建築（塔樓、金色門廊紅毯、噴泉、旗幟、屋頂花園+停機坪） | 1.10 x 1.54 x 1.10 | 281 KB | 旗幟/噴泉 |
| `house_lv{1,2,3}_seaside.glb` | 海濱變體（藍屋頂、沙灘底座、棕櫚、遮陽傘、沙灘球） | 同三階 | 163–310 KB | Lv3 同上 |
| `house_lv{1,2,3}_city.glb` | 城市變體（薰衣草/藍屋頂、灰底座、路燈、長椅） | 同三階 | 146–295 KB | Lv3 同上 |
| `house_lv{1,2,3}_farm.glb` | 農業變體（紅/黃屋頂、木邊底座、南瓜胡蘿蔔、圍欄、乾草捆） | 同三階 | 149–298 KB | Lv3 同上 |

房屋三階高度差：0.68 / 0.93 / 1.54（角色 0.92 約等於 Lv2），升級辨識明確。

## 環境動畫（場景活起來）

- GLB 內建單一循環動畫 **`ambient`**（關鍵幀首尾同姿勢，線性循環無跳動）：
  - `board_scene.glb`：摩天輪輪體旋轉+車廂保持直立繞行（24s/圈）、旋轉木馬（10s）、
    風車葉片（7s）、燈塔半透明光束掃射（9s）、雲朵漂移、中央噴泉水花旋轉、
    文化區旗幟搖擺、氣球浮沉、小船浮沉。
  - 設施/房屋/卡片：銀行金幣旋轉、機場信標與風向袋、商人掛旗與水晶球漂浮、
    Lv3 旗幟與噴泉、卡片懸浮與星星搖擺。
- **觸發方式（擇一）**：
  1. 直接 instance **`board_scene_ambient.tscn`**（`board_ambient.gd`）：自動播放
     `ambient` 循環 + 附加粒子（中央噴泉水花 56 顆、公園/花園落葉各 30 顆；
     `particles_enabled=false` 可關）。資產包開箱即用，推薦。
  2. 手動：instance GLB 後找 `AnimationPlayer`，把 `ambient` 的 `loop_mode`
     設 `Animation.LOOP_LINEAR` 再 `play("ambient")`（glTF 本身不帶 loop 旗標）。
- 粒子效能：合計約 116 顆 GPU 粒子，低階裝置可整組關閉不影響動畫。

## 棋盤場景內容

- 路線骨架 = `board.gd` 的 32 格座標 / `NEXT_EDGES` 分岔封閉圖（無死路），道路沿邊繪製，
  含彩色虛線與方向箭頭；分岔格（4 / 16 / 25）有「分岔」小旗。
- 每格格面貼圖（512px）含名稱與價格，字級放大+描邊；特殊格有圖示
  （起點★ / 事件？ / 稅金$ / 機場✈ / 休息站♥ / 拘留所▦）。
- 六大地區以加深色塊 + 放大指示牌 + 地標區分，裝飾密度 v2 再加強：
  商業街（市集攤、燈籠、燈串、貨箱）、現代城市（摩天樓、車流、紅綠燈、斑馬線、
  廣告看板、公車亭）、文化藝術（博物館、石柱、旗幟、樹籬花壇）、
  娛樂觀光（摩天輪、旋轉木馬、馬戲帳、氣球）、海濱（燈塔、棕櫚、沙灘傘、
  木棧道、衝浪板、救生圈、小船）、農業（穀倉、筒倉、風車、作物、圍欄、
  稻草人、乾草捆、向日葵）；中央噴泉花園與公園池塘填補內圈。
- 裝飾皆避開格子中心，角色站格不被遮擋（見 `preview_overview_v2.png`，6 位角色站格）。

## 材質 / 光影建議（展示場景已套用）

- 主光 `DirectionalLight3D`：暖白 (1.0, 0.94, 0.84)、能量 1.02、旋轉 (-52°, -34°)、
  陰影開啟、blur 1.6；冷色補光 (0.78, 0.88, 1.0) 能量 0.24、無陰影。
- `WorldEnvironment`：ProceduralSky（天頂 #4D9EEB、地平 #D1E8F5、地面改水藍
  避免俯視時背景變綠）、環境光來源 Sky 能量 0.55、反射來源 Sky。
- 色彩調整：飽和 1.16、對比 1.05、亮度 1.0（避免過曝蒼白；v2 資產底色已加深，
  招牌貼圖加漸層+深色描邊，格面名稱/價格深色字+白描邊）。
- 材質：PBR、metallic 0、roughness 約 0.8–0.85（玩具塑膠感）；燈塔光束為
  alpha blend 半透明材質。MSAA 8x 開啟時邊緣最乾淨。

## 展示場景與預覽圖

- `board_asset_showcase.tscn` / `.gd`：
  `--shot=overview|closeup|facilities|houses|variants`，加 `--capture` 存圖
  （`--wait=秒數` 控制截圖前動畫時間）。
  例：`godot --path . res://assets_board/board_asset_showcase.tscn -- --shot=closeup --capture`
- v2 預覽：`preview_overview_v2.png`（全景+角色站格+粒子）、
  `preview_closeup_v2.png`（scale=1 上格+角色前庭）、`preview_facilities_v2.png`
  （六設施+雙卡，各站 1.22 格面）、`preview_houses_v2.png`（三階+角色比例）、
  `preview_variants_v2.png`（海濱/城市/農業 × 三階）。
- 對照：`preview_*_v1.png` 為 v1 預覽（設施/房屋為展示尺寸、需縮放上格）；
  無後綴 `preview_overview/facilities/houses.png` 亦為 v1 原圖，保留未覆蓋。

## 來源與授權

- 建築 / 樹木 / 道路道具底模：**Kenney** CC0 資產包（商用免費、免標註）：
  - City Kit (Commercial) 2.1、City Kit (Suburban) 2.0、City Kit (Roads) 2.2、Nature Kit 2.1
  - 下載自 OpenGameArt（kenney.nl 官方下載流程需互動，改用 OGA 鏡像）：
    `opengameart.org/content/city-kit-commercial` 等；每包 `License.txt` 均標示
    Creative Commons Zero (CC0) `http://creativecommons.org/publicdomain/zero/1.0/`（2026-12-15 查證）。
  - 底模經換色（圖集色相重映射做出地區配色）與縮放改造後併入本專案資產。
- 其餘（棋盤地形/道路/格面、招牌文字貼圖、摩天輪、旋轉木馬、燈塔、風車、飛機、
  救護車、攤位、商人角色、卡片、噴泉、動畫關鍵幀等）為本專案程序化建模
  （`build_board_assets.py`，trimesh + PIL），招牌字型 Noto Sans CJK Bold
  （SIL OFL，僅渲染為貼圖）。
- 神秘商人角色為程序化玩具風角色（職業角色 GLB 為骨骼模型，靜態擷取會是 T-pose，
  故不直接併入；展示場景另以真角色驗證比例）。
- 建置：`~/workspace/.venv-3d/bin/python build_board_assets.py`（Kenney 原始包位於
  `~/workspace/board-assets-work/kenney`，不隨資產包交付；腳本會自動尋找）。

## Godot 匯入注意事項

- GLB 貼圖內嵌，可直接拖入 Godot 4.x；本專案 `.glb.import` 為預設設定
  （`gltf/embedded_image_handling=1` 會在同目錄產生 `*_N.png` 抽取貼圖，屬正常匯入產物；
  勿改為 2/3，實測 4.2.2 下會造成部分資產消失）。
- 棋盤場景約 43.4 萬三角面 / 1450 節點，桌面與中高階手機可順暢；低階裝置建議開啟
  Godot 匯入的 LOD 生成（預設已開）或以本場景為美術基準再做合併批次優化。
  匯入時 Godot 對少數程序化 prism 幾何印出 `generate_lods` 索引越界警告，
  實測渲染正常（v1 亦有），不影響使用。
- 場景無碰撞體；遊戲邏輯（格子座標、移動、買地升級）仍由 `board.gd` 驅動，
  本場景格子座標與其完全對齊，可直接疊加使用（角色站格 y≈0.33）。

## 已知限制

- 招牌中文在全景遠景仍小（物理尺寸限制），近景與設施特寫可讀；格面名稱/價格
  在全景前排可辨認、後排需放大鏡頭。
- 監獄招牌兩側被瞭望塔部分遮擋（正面仍可讀「監獄 PRISON」）。
- 動畫為程序化關鍵幀（等速旋轉/正弦搖擺），無緩動曲線與事件觸發；
  車廂/旗幟等以節點動畫實現，低階裝置可不播放 `ambient` 降負載。
- 無 LOD 分級模型檔（靠 Godot 匯入自動 LOD）；無夜間/燈光烘焙版本；
  房屋變體為配色+道具差異，建築本體造型三地區共用。

## v3 超大地圖規格（2026-12-16 新增，取代 v2 棋盤場景；設施/房屋 GLB 沿用）

使用者回饋「地圖不夠精緻、可以接受超大地圖」後重建：不是放大舊圖，六地區
各自做成完整小場景（街區建築群/海濱碼頭/商店排屋/農田/博物館廣場/樂園），
加河流+四座橋、地區平台高低差、程序化地面紋理（草紋/沙粒/磚縫/石板/柏油/
田壟/水波，非純色塊）、道路人行道+標線+箭頭+斑馬線。維持免費 CC0
（Kenney + 程序化），未花錢、未複製其他遊戲美術。

### 整合規格（遊戲端依此接程式）

- **格座標**：`TILE_POS_V3 = board.gd TILE_POS 每座標 ×2.6`（32 格分岔封閉
  邏輯、格名、價格、類型不變；`NEXT_EDGES` 不變）。
  例：格0 起點 (-16.12, 9.36)、格10 國際機場 (15.86, 0.52)、
  格16 休息站 (-0.26, -8.84)、格25 奈洛比市集 (3.12, 2.34)。
- **格面**：每格 plate **3.0×3.0**，頂面 **y=0.55**；格面貼圖 1024px
  （後緣地區色帶+類型標籤、中央圖示徽章、名稱放大於前緣、價格金牌）。
- **站位**：角色站格前半部（格中心 **z+0.55**，`models_richman` 以
  **scale 0.92**，高約 1.62）；房屋放後半部（格中心 **z-0.72**，房屋 GLB 以
  **scale 1.65**，佔地約 1.82×1.82，Lv1/2/3 高約 1.12/1.53/2.54）。
  設施 GLB 同理 scale 1.65 放 z-0.72；機會/命運卡 scale 1.65 放格後角或懸浮格中心。
  裝飾避開格面中央與前半部，角色不被遮擋（見 `preview_closeup_v3.png`）。
- **整體尺寸**：`board_scene_v3.glb` 約 59.8 × 16.8 × 43.0（含海面/雲/摩天輪；
  島嶼本體約 50×35，島面 y≈0.18、地區平台 y≈0.22–0.34、道路面 y≈0.36）。
  檔案約 7.8 MB、4135 節點、90 張內嵌貼圖。
- **鏡頭建議**：全景距離約 50–55（fov 46，俯角約 48°）；跟隨角色時距離
  14–20 可看清格面名稱/價格與地區場景。陰影距離需 ≥120。

### v3 檔案

| 檔案 | 用途 |
|---|---|
| `board_scene_v3.glb` | 超大地圖本體（內建 `ambient` 循環動畫 85 通道：摩天輪+車廂、旋轉木馬、風車、燈塔光束、雲漂移、雙噴泉水花、旗幟/橫幅、氣球、雙船浮沉、水紋縮放、機場信標） |
| `board_scene_v3_ambient.tscn` + `board_ambient_v3.gd` | 自動播 ambient + 粒子（中央/文化噴泉水花、公園/花園/農田落葉、海濱浪花；`particles_enabled=false` 可關） |
| `tools/build_board_v3.py`（專案根目錄 `tools/`） | v3 生成器，可重跑產出 `board_scene_v3.glb`，不覆蓋 v2 資產；底層沿用 `build_board_assets.py` 的 Builder/Kenney 載入/動畫注入 |
| `board_asset_showcase_v3.tscn` / `.gd` | 展示截圖：`--shot=overview\|region_city\|region_seaside\|region_shopping\|region_farm\|region_culture\|region_entertainment\|closeup --capture`，輸出 `preview_<shot>_v3.png`（1920×1200） |

### v3 預覽圖

- `preview_overview_v3.png` 全景（房屋上格+角色站格）、
  `preview_region_{city,seaside,shopping,farm,culture,entertainment}_v3.png` 六地區近景、
  `preview_closeup_v3.png` 格上比例（house_lv2 scale1.65 後半 + 角色 scale0.92 前半）。

### v3 已知限制（誠實說明）

- 4135 節點未做合併批次，桌面順暢；低階手機建議開 Godot 匯入 LOD 或後續合併靜態裝飾。
- Kenney CC0 底模為平面色塊圖集（無手繪貼圖/AO），近看建築窗戶招牌靠程序化
  招牌/雨棚/屋頂道具補細節；與市面手遊的差距主要在貼圖精緻度與光影烘焙。
- 匯入時 `generate_lods` 索引越界警告同 v2（程序化 prism），實測渲染正常。
- 動畫為程序化關鍵幀（等速/正弦），無緩動曲線；車輛為靜態停放（未做行駛動畫）。
