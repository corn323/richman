# ART_ASSET_SPEC — Richman 3D 素材技術規格

版本：1.0（2026-12-16）
適用對象：SubQ（Godot 匯入與場景整合）、MuseBot（模型製作）、主 Agent（驗收）
所有正式素材以此文件為唯一技術契約；未符合規格者標記為 `needs_fix`，不得直接當成正式素材。

---

## 0. 遊戲與棋盤基準（所有模型共用）

- 引擎：Godot 4.x（本專案 4.7.2 stable），Forward Plus 渲染器，可同時在 Forward+ 匯入。
- 世界單位：1 unit = 1 公尺（glTF meters）。所有模型以真實比例輸出，不靠 Godot 匯入縮放修正。
- 座標系：Godot / glTF 右手座標，**+Y 向上**，**模型正面朝向 -Z**，+X 為模型自身右側。
- 棋盤基準：
  - 棋盤由 9×9 格的外圍環狀路線組成，共 32 格，格距（center-to-center）= **2.0 m**。
  - 棋盤中心為世界原點 `(0, 0, 0)`（地面 y=0）；格 `(col, row)`（col, row ∈ 0..8）中心座標：
    `x = (col - 4) * 2.0`，`z = (row - 4) * 2.0`。
  - 棋盤底座：18.4 × 0.25 × 18.4 m，底面 y=0，頂面 y=0.25。
  - 每個格台（tile slab）：1.8 × 0.30 × 1.8 m，pivot 在底面中心；放置後頂面 y=0.30 m。
  - 角色、建築、設施的**站立面**皆以格台頂面 y=0.30 m 為基準（模型自身 pivot 仍在 y=0 底面中心，Godot 場景中將 root 設在 y=0.30）。
  - 中央廣場：col/row 1..7（14 × 14 m），地面 y=0.30。
- 格位對應（index → col,row）：
  - 0:(0,8) 起點、1:(1,8) 港灣1、2:(2,8) 港灣2、3:(3,8) 機會、4:(4,8) 港灣3、5:(5,8) 機場、6:(6,8) 舊城1、7:(7,8) 舊城2、8:(8,8) 銀行
  - 9:(8,7) 舊城3、10:(8,6) 科技1、11:(8,5) 科技2、12:(8,4) 命運、13:(8,3) 科技3、14:(8,2) 神秘商人、15:(8,1) 藝文1
  - 16:(8,0) 監獄、17:(7,0) 藝文2、18:(6,0) 藝文3、19:(5,0) 機會、20:(4,0) 綠丘1、21:(3,0) 醫院、22:(2,0) 綠丘2、23:(1,0) 綠丘3
  - 24:(0,0) 荒島、25:(0,1) 天際1、26:(0,2) 天際2、27:(0,3) 稅務局、28:(0,4) 天際3、29:(0,5) 休息站、30:(0,6) 機會、31:(0,7) 命運
- 風格：**「桌上玩具城市 / Stylized Toy City」**——厚實倒角、簡化幾何、清楚剪影、啞光塑膠與手感木質、友善明亮但不刺眼；避開寫實 PBR 照片貼圖、恐怖、賽博霓虹、雜亂細節、文字/品牌 logo。
- 六區主色（用於屋頂/旗幟/地台識別，佔比與明度需區分）：
  - 港灣市集 Harbor：珊瑚紅 `#E8634A`、暖沙 `#F2D7B6`
  - 舊城街區 Old Town：琥珀 `#D9942E`、磚棕 `#8A5A3B`
  - 科技園區 Tech Park：青藍 `#2F8FD8`、銀灰 `#B8C4D0`
  - 藝文特區 Arts Quarter：紫羅蘭 `#8B5FBF`、粉膚 `#E8C7D8`
  - 綠丘住宅 Green Hills：草綠 `#4FA65B`、奶油白 `#F1EAD7`
  - 天際中心 Skyline：金黃 `#E8B53A`、深墨藍 `#243B55`

---

## 1. 通用模型規格

| 項目 | 規格 |
|---|---|
| 格式 | **.glb（glTF 2.0 binary）** 為唯一正式交付格式；可另附 .blend 原始檔（非必要）。不得交付 FBX/OBJ 作為正式版本。 |
| Godot 匯入 | 必須可由 Godot 4.7.2 直接匯入（不經任何腳本修正尺度）；glTF 內嵌材質/貼圖，或同資料夾相對路徑引用；不可引用外部絕對路徑。 |
| 單位/比例 | 1 unit = 1 m；尺寸見各分類表，誤差 ≤ ±5%。 |
| 座標/正面 | +Y up；正面 -Z；不可有旋轉殘留（root rotation = 0, scale = 1）。 |
| 原點/Pivot | 所有模型 root 原點位於**底面中心** `(0,0,0)`；角色為雙腳底部中心；建築/設施為佔地面中心。 |
| 根節點 | 單一 root，名稱即 Asset ID（例：`char_01_agent`）。不可有多個頂層 root 或隱藏 root。 |
| 節點層級 | root →（角色：`Armature`、`Mesh`、`Item_<Name>`；靜態：`Geo`、選用 `FX`）。動畫與網格從屬清楚；不可有無意義空節點（> 8 個 log 除外）。 |
| 命名規則 | 全部小寫 snake_case；Asset ID 前綴：角色 `char_<nn>_<slug>`、棋盤 `board_*`、格台 `tile_*`、地產建築 `bld_prop_*`、設施 `bld_fac_*`、道具 `prop_*`、飛機 `vehicle_plane`、粒子/特效 `vfx_*`。 |
| Mesh 命名 | `<AssetID>_<Part>`（例：`char_01_agent_Mesh`、`bld_fac_bank_Body`、`bld_fac_bank_Roof`）；同一角色若多材質可合併為單一 skinned mesh 的多個 primitive。 |
| Material 命名 | `M_<AssetID>_<用途>`（例：`M_char_01_agent_Coat`、`M_bld_fac_bank_Wall`）；共用材質加前綴 `M_shared_<名稱>`。名稱不得用 `Material.001`。 |
| Texture 命名 | `<AssetID>_BaseColor.png`、`<AssetID>_ORM.png`（R=AO、G=Roughness、B=Metallic）、`<AssetID>_Normal.png`、`<AssetID>_Emissive.png`（如有）。 |
| Texture 格式/尺寸 | PNG（8-bit，sRGB；normal map 需正確標記）。角色 base color ≤ 1024×1024（優先單張 atlas 或純色材質）；建築 ≤ 1024×1024；小型道具/格台 ≤ 512×512；粒子 ≤ 256×256。尺寸必須為 2 的次方。 |
| 貼圖數量限制 | 每角色 ≤ 2 張貼圖（1 張 base color atlas + 選用 1 張 ORM；無貼圖者可用純色 PBR 材質）；每建築/設施 ≤ 3 張；每道具 ≤ 1 張。 |
| Triangle 預算 | 角色 6,000–12,000 tris；Lv1 建築 300–800、Lv2 800–1,500、Lv3 1,500–3,000；設施 500–3,000；飛機 ≤ 2,500；格台/道具 ≤ 500；中央地標 1,000–3,000。實際以 Godot 匯入後 triangle 統計為準（三角化後）。 |
| PBR 材質 | 使用 glTF metallic-roughness PBR；建議 Metallic 0.0（非金屬）、Roughness 0.55–0.85（啞光玩具/木質）；金屬件（鑰匙、硬幣、徽章）Metallic 0.6–0.9、Roughness 0.25–0.45。不得使用未授權 HDRI/照片貼圖。 |
| 透明材質 | 僅允許：玻璃（銀行/醫院窗）Alpha Blend、VFX 粒子貼圖 Alpha。其他一律不透明。禁止大量重疊透明面造成排序問題；玻璃需為單層。粒子材質須用 `alpha` 與 `unshaded` 或標準受光皆可，但不得加載螢幕後製。 |
| 碰撞模型 | 模型本身**不需要**內嵌碰撞；Godot 以程式產生簡易 Box/Capsule（tile 1.8×0.3×1.8、建築 1.2×1.2、設施 2×2）。若提供碰撞需用簡單命名 `COL_*` 且 ≤ 12 tris。 |
| 骨架 | 只有角色需要骨架（見第 2 節）；靜態模型不得含骨骼/蒙皮。 |
| 動畫 | 只有角色需要動畫（見第 2 節）；靜態模型不得含動畫。 |
| LOD | 棋盤是固定中距離鏡頭，**不強制 LOD**。若提供，命名 `<MeshName>_LOD1`、`_LOD2`，三角數各減 50%/75%，於 manifest 記錄；Godot 端自行決定是否掛 LODGroup。不得讓主鏡頭看見明顯切換。 |
| 檔案大小 | 單一角色 GLB ≤ 1.5 MB；單一建築 ≤ 500 KB；單一設施 ≤ 1.0 MB；單一道具/格台 ≤ 150 KB；飛機 ≤ 800 KB。整包交付 ≤ 60 MB。 |
| 效能/Draw call | 每角色 ≤ 4 surfaces（材質槽）；每建築 ≤ 3；設施 ≤ 4；共用材質需確實共用（如所有 district accent 用可調色材質 `M_shared_Accent`）。整場景同時可見 surface 目標 ≤ 180。 |
| 禁止事項 | 不得含相機、燈光、Empty 動畫軌道、物理剛體、外部外掛、內嵌 base64 以外的外部 URL、商標/文字、可辨識真實品牌、武器/血腥/恐怖元素、AI 生成雜訊貼圖。 |

---

## 2. 角色模型規格（24 名）

### 2.1 統一風格與比例

- 風格：**Q 版玩具公仔 / Chibi Stylized**：大頭、短身、圓潤倒角、清楚職業剪影與辨識道具。不可只有換色——每位必須有獨立的頭飾/髮型/服裝/道具輪廓差異。
- 總高：**1.6 m**（±5%）。頭身比：**約 2.5 頭身**（頭高約 0.62–0.68 m，含頭飾不超過 0.85 m）。
- 身體比例（以總高 1.6 m 為準）：
  - 頭（含頸）：0.62 m；軀幹（肩到髖）：0.42 m；腿（髖到腳底）：0.48 m；手臂自然下垂手腕約在髖部。
  - 肩寬：0.52–0.60 m；腳掌長：0.20 m；手部做成簡化連指手套狀（不需分指，拇指可選）。
- 模型原點：雙腳腳底中心 `(0,0,0)`；面向 **-Z**；手臂休息姿勢採 **A-pose**（上臂與身體夾角 25–35°，前臂自然伸直），不可 T-pose 交叉穿模。
- 表情：以簡化五官或可替換臉部貼圖表現；預設友善/自信微笑。24 角色共用同一骨架與基礎身形，但頭型/髮型/鬍鬚/配件可不同。
- 辨識道具：每位角色至少 1 件**輪廓明確、與手部或身體相連**的職業道具（見 `docs/MUSEBOT_ASSET_REQUEST.md` 清單）。若道具是手持物，建議做成獨立 mesh/node `Item_<Name>`，掛在 `Hand_R`（若為雙手/背負則掛 `Chest` 或 `Hand_L`），方便 Godot 端隱藏/替換；不可完全浮空。
- 表情動畫：第一版以模型靜態臉為主，**不要求 morph target / blend shape**；若提供表情 morph，命名 `Blink`、`Happy`、`Angry`，可不做動畫，manifest 記錄即可。
- 獨立配件：頭飾、背包、道具、手持物需為可獨立命名節點或獨立材質槽；至少職業道具不可與身體網格焊死到無法辨識。

### 2.2 骨架（Rig）

- 骨架類型：簡化 Humanoid，**最多 20 根骨骼**，可接受 14–20 根；1 個 root bone（位於原點地面）。
- 建議骨名與層級（Godot Skeleton3D 匯入後保持可讀名稱）：

```text
Root
└─ Hips
   ├─ Spine
   │  └─ Chest
   │     ├─ Neck
   │     │  └─ Head
   │     ├─ Shoulder_L → UpperArm_L → LowerArm_L → Hand_L
   │     └─ Shoulder_R → UpperArm_R → LowerArm_R → Hand_R
   ├─ UpperLeg_L → LowerLeg_L → Foot_L
   └─ UpperLeg_R → LowerLeg_R → Foot_R
```

- 若道具需單獨動畫，可加 `Item_R` 掛在 `Hand_R` 下（不計入人形骨，仍 ≤ 22 骨）。
- 蒙皮：每頂點 ≤ 4 bone influences，權重已正規化；不可有未加權頂點（除非飾品剛性附著到單骨）。所有角色使用相同骨架與朝向，方便 Godot 共用播放器與替換。
- 角色比例差異可透過骨長微調，但骨名/層級不變。

### 2.3 動畫需求（每角色 7 個 clip，名稱與時間固定）

| Clip 名稱 | 類型 | 長度 | 播放 | 內容要求 |
|---|---|---|---|---|
| `Idle` | 待機 | 2.0 s | Loop | 呼吸起伏、頭部細微擺動；雙腳不離地。 |
| `Walk` | 行走 | 1.0 s | Loop | 原地（in-place）走路，髖部/手臂反向擺動；root 不位移。 |
| `Run` | 跑步 | 0.7 s | Loop | 原地小跑步，步幅較大、身體微前傾。 |
| `Victory` | 勝利 | 1.5 s | One-shot | 舉手或跳起歡呼，最後回到 Idle 姿勢。 |
| `Defeat` | 失敗 | 1.5 s | One-shot | 垂頭、膝蓋微彎、肩膀下沉。 |
| `DiceThrow` | 擲骰 | 1.0 s | One-shot | 右手（或雙手）向前下方擲出骰子再收回；root 不位移。 |
| `SpecialAction` | 職業主動技能 | 1.2 s | One-shot | 使用職業辨識道具演出（如建築師展開藍圖、飛行員舉紙飛機、魔法師揮魔杖）。 |

- 匯入設定：30 fps（或 24 fps 但不得快慢不一致）；clip 名稱**精確**如上（大小寫一致）；**in-place**，不帶 root motion；每個 clip 都要從該角色的共同站姿出發，結尾回到站姿或可自然接 Idle。
- 若某角色道具/體型不適合特定動作，同骨架下改用替代演出（例如廚師的 DiceThrow 以單手拋接煎鍋後同樣向前釋放；Firefighter 的 SpecialAction 以水管噴灑），但 clip 名稱與長度不變，並在交付清單備註。
- 額外 clip（可選）：`Select`、`Hit`、`Celebrate`，需在 manifest 列出，不得取代必要 clip。

### 2.4 角色交付清單（24）

| # | Asset ID | 角色 | 類別 | 主要辨識道具（Item_*） | 主色/材質提示 |
|---|---|---|---|---|---|
| 01 | `char_01_agent` | 房仲 | 經濟 | 金鑰匙 `Item_Key` | 寬版西裝外套、俐落馬尾、珊瑚紅領帶 |
| 02 | `char_02_banker` | 銀行家 | 經濟 | 錢袋 `Item_MoneyBag` | 深色三件式西裝、圓框眼鏡 |
| 03 | `char_03_vendor` | 夜市攤主 | 經濟 | 烤串 `Item_Skewer` | 圍裙、包頭巾、暖橘 |
| 04 | `char_04_investor` | 投資客 | 經濟 | 股票平板 `Item_Tablet` | 亮色襯衫、墨鏡推頭上 |
| 05 | `char_05_architect` | 建築師 | 建設 | 藍圖筒/展開藍圖 `Item_Blueprint` | 工裝外套、安全帽掛手 |
| 06 | `char_06_plumber` | 水電師傅 | 建設 | 大扳手 `Item_Wrench` | 工具腰帶、工作衫 |
| 07 | `char_07_farmer` | 農夫 | 建設 | 鋤頭/收成箱 `Item_Hoe` | 草帽、吊帶褲 |
| 08 | `char_08_designer` | 室內設計師 | 建設 | 色票扇 `Item_Swatches` | 不對稱髮型、寬鬆針織衫、芥黃 |
| 09 | `char_09_pilot` | 飛行員 | 移動 | 紙飛機 `Item_PaperPlane` | 制服帽、絲巾、飛行外套 |
| 10 | `char_10_taxi_driver` | 計程車司機 | 移動 | 方向盤/車鑰匙 `Item_SteeringWheel` | 鴨舌帽、黃黑條紋上衣 |
| 11 | `char_11_postman` | 郵差 | 移動 | 信封郵包 `Item_MailBag` | 郵差包、反光背心、深綠帽 |
| 12 | `char_12_tour_guide` | 導遊 | 移動 | 導遊旗 `Item_Flag` | 遮陽帽、相機掛繩、亮藍背心 |
| 13 | `char_13_chef` | 廚師 | 文化 | 煎鍋 `Item_Pan` | 廚師帽/頭巾、圍裙、暖白 |
| 14 | `char_14_musician` | 街頭音樂家 | 文化 | 吉他 `Item_Guitar` | 捲髮、舊夾克、酒紅 |
| 15 | `char_15_photographer` | 攝影師 | 文化 | 相機 `Item_Camera` | 漁夫帽、三腳架背包、卡其 |
| 16 | `char_16_painter` | 畫家 | 文化 | 調色盤+畫筆 `Item_Palette` | 貝雷帽、沾顏料圍裙、多色點綴 |
| 17 | `char_17_firefighter` | 消防員 | 公共 | 水管/斧 `Item_Hose` | 消防外套、安全帽、螢光黃 |
| 18 | `char_18_doctor` | 醫生 | 公共 | 紅十字病歷板 `Item_Clipboard` | 白袍、聽診器、淺藍 |
| 19 | `char_19_police` | 警察 | 公共 | 警棍+徽章 `Item_Baton` | 制服帽、反光背心、深藍 |
| 20 | `char_20_lawyer` | 律師 | 公共 | 法槌+法典 `Item_Gavel` | 合身西裝、公事包、細框眼鏡 |
| 21 | `char_21_magician` | 魔術師 | 特殊 | 魔杖+牌扇 `Item_Wand` | 不合身燕尾服、紫黑、俏皮表情 |
| 22 | `char_22_fortune_teller` | 占卜師 | 特殊 | 水晶球 `Item_CrystalBall` | 層次披肩、塔羅牌、靛紫 |
| 23 | `char_23_hacker` | 駭客 | 特殊 | 筆電 `Item_Laptop` | 連帽外套、耳機、螢光綠小點綴 |
| 24 | `char_24_thief` | 小偷 | 特殊 | 贓物袋 `Item_LootBag` | 深色帽 T、斜背小包、狡黠笑 |

> 詳細外觀、配件、每角色動畫備註見 `docs/MUSEBOT_ASSET_REQUEST.md`。

---

## 3. 場景模型規格

### 3.1 棋盤與格台

| Asset ID | 用途 | 尺寸（m，約） | Pivot | 材質/說明 |
|---|---|---|---|---|
| `board_base` | 棋盤底座（9×9 環狀） | 18.4 × 0.25 × 18.4，頂面 y=0.25 | 底面中心 | 木質外框 + 淺色城市底板；外框四邊倒角；不可含格台與建築 |
| `board_center_plaza` | 中央廣場底台（col/row 1..7） | 13.6 × 0.05 × 13.6，頂面 y=0.30 | 底面中心 | 淺米色石磚/草皮分區；預留 6 個 district landmark 插槽 |
| `tile_property` | 一般地產格台 | 1.8 × 0.30 × 1.8 | 底面中心 | 中性米白格台、上緣可換色條（material slot `Accent`）、左前角小凹槽放價格牌 |
| `tile_chance` | 機會格台 | 1.8 × 0.30 × 1.8 | 底面中心 | 暖黃 + 問號立體符號（不用文字） |
| `tile_destiny` | 命運格台 | 1.8 × 0.30 × 1.8 | 底面中心 | 藍紫 + 星星/羅盤符號 |
| `tile_airport` | 機場格台 | 1.8 × 0.30 × 1.8 | 底面中心 | 灰藍 + 跑道白線 + 小塔台 |
| `tile_bank` | 銀行格台（角落） | 1.8 × 0.30 × 1.8 | 底面中心 | 石色 + 立柱山牆符號 |
| `tile_merchant` | 神秘商人格台 | 1.8 × 0.30 × 1.8 | 底面中心 | 深紫 + 小帳棚符號 |
| `tile_jail` | 監獄格台（角落） | 1.8 × 0.30 × 1.8 | 底面中心 | 灰藍 + 鐵欄桿 |
| `tile_hospital` | 醫院格台 | 1.8 × 0.30 × 1.8 | 底面中心 | 白 + 紅十字（無文字） |
| `tile_tax` | 稅務局格台 | 1.8 × 0.30 × 1.8 | 底面中心 | 棕金 + 錢幣/收據符號 |
| `tile_rest` | 休息站格台 | 1.8 × 0.30 × 1.8 | 底面中心 | 草綠 + 小樹/長椅 |
| `tile_island` | 荒島格台（角落） | 1.8 × 0.30 × 1.8 | 底面中心 | 沙色 + 棕櫚樹小島 |
| `tile_start` | 起點格台（角落） | 1.8 × 0.30 × 1.8 | 底面中心 | 亮青 + 拱門/箭頭符號 |
| `prop_selection_ring` | 格位選取/目前格高亮 | 1.7 × 0.04 × 1.7 | 中心 | 發光環，Alpha，可改色 |
| `prop_owner_flag` | 地產持有人旗幟 | 0.35 × 0.75 × 0.35 | 底面中心 | 可改色旗面（`FlagColor`）、木桿 |
| `prop_level_pip` | 建築等級標記（可重複 3 個） | 0.16 × 0.16 × 0.05 | 中心 | 小方塊/星，依 owner 色上色 |

### 3.2 六區中央地標（玩家一眼辨識區域）

| Asset ID | 區域 | 尺寸（m，約） | 內容 |
|---|---|---|---|
| `prop_landmark_harbor` | 港灣市集 | 2.2×2.2×1.8 | 小燈塔 + 漁船/魚貨箱 + 紅白條紋棚 |
| `prop_landmark_oldtown` | 舊城街區 | 2.2×2.2×1.8 | 鐘樓 + 石板小屋 + 茶壺招牌（無文字） |
| `prop_landmark_tech` | 科技園區 | 2.2×2.2×2.2 | 圓頂資料塔 + 天線 + 小機器人 |
| `prop_landmark_arts` | 藝文特區 | 2.2×2.2×1.8 | 幾何雕塑 + 小劇場面具/畫框 |
| `prop_landmark_green` | 綠丘住宅 | 2.2×2.2×1.6 | 小山丘 + 溫室 + 可愛房屋 |
| `prop_landmark_skyline` | 天際中心 | 2.2×2.2×2.4 | 三棟高低錯落摩天樓 + 觀景球 |

- 六個 landmark 放在中央廣場外圈（col/row 2..6 區域），不遮擋外圍路線；顏色與區域主色一致。

### 3.3 地產建築（0–3 級）

- **Level 0**：無建築（空地上只有 `prop_owner_flag` 與格台）；不需要模型。
- **Level 1**：1–2 層小店舖/小屋，佔地 ≤ 1.2×1.2 m，高 0.55–0.75 m，300–800 tris。
- **Level 2**：3–4 層中型建築，佔地 ≤ 1.25×1.25 m，高 1.0–1.3 m，800–1,500 tris。
- **Level 3**：地標級建築，佔地 ≤ 1.3×1.3 m，高 1.6–1.9 m，1,500–3,000 tris，需有清楚天際線/屋頂特徵。
- Pivot：底面中心；正面 -Z；放在格台中心（格台 y=0.30）。
- 必須有 6 區風格差異（優先順序：先 generic 三級 → 再各區變體）。
  - 必要通用款：`bld_prop_t1_generic`、`bld_prop_t2_generic`、`bld_prop_t3_generic`
  - 區域變體（18 個，第二波）：`bld_prop_t{1,2,3}_{harbor,oldtown,tech,arts,green,skyline}`
  - 區域風味：港灣＝漁市棚/燈塔風、舊城＝磚瓦斜頂、科技＝現代玻璃/圓角方塊、藝文＝不規則幾何/彩繪牆、綠丘＝斜屋頂/溫室、天際＝摩天樓/金色頂。
- 不使用透明玻璃大量堆疊；每棟 ≤ 3 materials。

### 3.4 特殊設施與大型場景物件

| Asset ID | 用途 | 尺寸（m，約） | Pivot/方向 | 內容/碰撞 |
|---|---|---|---|---|
| `bld_fac_bank` | 銀行建築（格 8） | 1.5×1.5×1.8 | 底面中心，正面 -Z 朝格內 | 石柱、山牆、金幣招牌（無文字）；Lv 不需變化 |
| `bld_fac_hospital` | 醫院（格 21） | 1.5×1.5×1.7 | 同上 | 白牆、紅十字、救護車棚 |
| `bld_fac_jail` | 監獄（格 16） | 1.5×1.5×1.5 | 同上 | 鐵欄、崗哨、灰色 |
| `bld_fac_island` | 荒島（格 24） | 1.6×1.6×1.4 | 同上 | 沙丘、棕櫚樹、破船/木桶；可含小瀑布 |
| `bld_fac_airport` | 機場航廈（格 5） | 1.6×1.6×1.1 + 跑道延伸 1.8×0.05 | 同上 | 塔台、跑道、風向袋 |
| `vehicle_plane` | 飛機（機場飛行演出） | 翼展 2.6、長 2.2、高 0.8 | 機頭朝 -Z，原點在機腹中心 | 螺旋槳可獨立命名 `Prop_Propeller`（可選）；≤ 2,500 tris |
| `bld_fac_merchant` | 神秘商人攤位（格 14） | 1.7×1.5×1.7 | 正面 -Z | 紫色棚子、燈籠、神祕寶箱、商人剪影（不取代 24 角色） |
| `bld_fac_tax` | 稅務局（格 27） | 1.4×1.4×1.5 | 正面 -Z | 收銀機/硬幣山、古典小樓 |
| `bld_fac_rest` | 休息站（格 29） | 1.5×1.5×1.0 | 正面 -Z | 長椅、小樹、遮陽傘 |
| `bld_fac_start` | 起點拱門（格 0） | 1.7×0.4×1.5 | 正面 -Z | 拱門、旗幟、箭頭符號（無文字） |
| `prod_dice_red` / `prod_dice_blue` | 3D 骰子 | 0.36×0.36×0.36 | 幾何中心 | 圓角立方體，點數 1–6 以凹點/顏色表示（非貼圖文字），需可讀；≤ 500 tris |
| `prop_card_chance` / `prop_card_destiny` | 卡牌堆/抽牌座 | 0.9×0.2×0.6 | 底面中心 | 對應色卡背，符號辨識（不用文字） |
| `prop_merchant_item_*` | 商店道具立體小圖示（可選） | 0.25–0.45 | 底面中心 | 逃脫令、幸運骰、傳送券、護盾、加倍券、幸運符；可用 Godot 程序模型替代 |
| `prop_tree_a/b`、`prop_lamp`、`prop_bench`、`prop_fountain`、`prop_bush` | 中央廣場與街角裝飾 | 0.5–2.0 | 底面中心 | 低多邊形、與 toy city 一致；總數 ≤ 40 個 instance |
| `vfx_coin`、`vfx_star`、`vfx_confetti` | 粒子貼圖（2D） | 128×128 PNG | — | Alpha 透明，無文字 |

### 3.5 場景整合相容性

- 正式素材未到齊前，SubQ 以**程式生成 Placeholder**（簡潔幾何 + 主色），並在 `GodotProject/Assets/manifest.json` 標記 `source: "placeholder"`、`status: "placeholder"`；正式 GLB 交付後以相同 Asset ID 替換並改為 `status: "integrated"`。
- 使用者提供的 `character/godot-characters-v8-all24.zip` 角色（未綁骨、無動畫）可用於 24 角色辨識，manifest 標記 `source: "user-provided:character/godot-characters-v8-all24.zip"`、`status: "integrated-legacy-unrigged"`，不視為符合本規格的正式 MuseBot 交付。
- Godot 端不得依賴模型內嵌腳本；動畫、材質覆寫、owner 顏色、碰撞均由 Presentation 控制。

---

## 4. 驗收規格（每個素材必填）

每個交付素材必須在 `asset_manifest` 提供以下欄位，缺一項即退回補件：

| 欄位 | 說明 |
|---|---|
| `asset_id` | 本文件定義的 Asset ID（必須完全一致） |
| `filename` | 相對 `GodotProject/Assets/` 的檔案路徑，例 `characters/char_01_agent.glb` |
| `category` | character / board / tile / building / facility / vehicle / prop / vfx / landmark |
| `format` | `glb` / `png` / `gltf`（主格式 glb） |
| `dimensions_m` | 匯入 Godot 後 bounding box `{x, y, z}`，地面模型 y 從 0 起算 |
| `origin` | `bottom_center`（或明確描述） |
| `facing` | 模型正面方向（固定 `-Z`；若有例外需說明） |
| `materials` | material 名稱清單與數量 |
| `textures` | 貼圖檔名、尺寸、格式、色彩空間 |
| `animations` | clip 名稱清單與長度（靜態模型為 `[]`） |
| `rig` | 角色：骨骼數與命名方案；靜態：`none` |
| `collision` | `none`（由 Godot 程式產生）或 `COL_*` 說明 |
| `triangles` | 實際三角數（Godot 匯入後） |
| `godot_import` | `ok` / `failed` / `warning:<原因>`（由匯入者實測填寫） |
| `license_source` | 授權與來源（MuseBot 生成、使用者提供、CC0 等），不得空白 |
| `status` | `integrated` / `integrated-legacy-unrigged` / `placeholder` / `needs_fix` / `missing` |
| `used_in` | 使用場景/腳本（例：`presentation/board_view.gd`） |

### 4.1 匯入檢查清單（Godot 4.7.2）

1. `godot --headless --editor --path GodotProject --import --quit` 無匯入錯誤。
2. 匯入後 bounding box 符合尺寸（誤差 ≤ ±5%）；原點在底面中心；正面 -Z；scale = 1。
3. 角色：Skeleton3D 骨骼數 ≤ 20、AnimationPlayer 含 7 個必要 clip、Idle/Walk/Run 循環、in-place。
4. 材質/貼圖：無 missing texture、無外部路徑；透明材質僅允許清單內。
5. 三角數與檔案大小在預算內。
6. 實際在棋盤鏡頭與 HUD 下檢視：24 角色在縮放後剪影可辨識、不互相遮擋、不穿地；道具與職業可辨識；六區建築色調可區分。
7. 效能：整場景同時可見 surface ≤ 180，無超出預算的貼圖/材質；記入效能報告。

### 4.2 批次優先順序（MuseBot 參考）

1. **Batch 1（P0）**：24 名角色基礎模型（可先不含動畫，需有辨識道具與一致比例）。
2. **Batch 2（P0）**：棋盤底座、格台套件、六區地標、起點/機場/銀行/醫院/監獄/荒島/商人核心設施、3D 骰子。
3. **Batch 3（P1）**：三級通用建築 + 六區地產建築變體（18）。
4. **Batch 4（P1）**：24 名角色骨架與 7 段動畫（`Idle`/`Walk`/`Run`/`Victory`/`Defeat`/`DiceThrow`/`SpecialAction`）。
5. **Batch 5（P2）**：飛機、卡牌、商店道具、裝飾物、粒子貼圖、LOD 與 polish。

（更完整、可直接貼給 MuseBot 的製作指令見 `docs/MUSEBOT_ASSET_REQUEST.md`。）
