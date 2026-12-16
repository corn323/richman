# MUSEBOT_ASSET_REQUEST — Richman「玩具城市」3D 素材正式需求書

> 使用方式：把以下 **「COPY FROM HERE」之後的全部內容** 直接交給 MuseBot。
> 這份需求書自成一體（含比例、命名、風格、批次與驗收）；不需另附其他文件即可開工。詳細的區域配色與尺寸表另見 `docs/ART_ASSET_SPEC.md`，如 MuseBot 可讀取多個檔案，請一併附上。
> 目前狀態（2026-12-16 更新）：**素材已收到並正式整合**（見下方「交付與整合狀態」）。以下需求書本文保留為原始規格紀錄；與現況不符的敘述以該節與 `docs/FINAL_ACCEPTANCE_REPORT.md` 為準。
>
> ## 交付與整合狀態（2026-12-16）
>
> - 已收到：`musebot/richman-asset-pack-v2/`（24 名職業角色＋動畫、設施／建築／卡片 GLB）與 `musebot/richman-map-models/`（v3 整盤與同批設施／建築）。正式副本已統一收進 `GodotProject/Assets/`（角色 `Assets/characters/`、棋盤零件 `Assets/musebot/board/`），逐資產對應與授權見 `GodotProject/Assets/manifest.json`（`character_map`）與 `docs/ASSET_LICENSES.md`；`musebot/` 現為來源封存區（工具、授權、未採用的整盤候選），不再存放正式模型的重複副本。
> - 驗證結果：`Tools/verify_musebot_assets.gd` 逐一確認 24 名角色可載入（32 骨架、`ual_Idle/Walk/Run/Victory/Defeat/DiceThrow/Special` 齊全，含角色專屬 Special）及 20 件棋盤 GLB 可載入、尺寸合理。
> - 未採用：完整棋盤 `board_scene`（v1）與 `board_scene_v3` 不進正式棋盤（正式棋盤為程序化 32 格＋零件 GLB，見 `docs/DECISIONS.md` D-027）；兩份整盤候選僅封存於 `musebot/`。
> - 已知限制：角色原始面數（約 12k–31k tris）高於本需求書預算（6k–12k），實測桌面效能仍達標（Forward Plus 平均 147.9 FPS，見最終驗收報告）；新遊戲角色頁僅列名稱／技能文字，模型於遊戲場景與選角預覽呈現。

--- COPY FROM HERE ---

# Asset Request: Richman — "Stylized Toy City" 3D Game Kit (Godot 4.x)

You are producing production-ready 3D assets for **Richman**, an offline single-player 3D Monopoly-style board game built with Godot 4.x (GDScript, Forward Plus renderer). Deliver clean, consistent, low-poly **glTF Binary (.glb)** assets that import into Godot 4.7 without manual fixes.

## 1. Art Direction

- **Style**: Stylized toy city / tabletop miniature feel — chunky beveled shapes, readable silhouettes, matte plastic & warm wood materials, friendly and bright but not neon or childish-sloppy. Think polished stylized board-game figurines.
- **Avoid**: photorealistic PBR, noisy AI textures, smooth hyperreal characters, horror/gore, weapons, brand logos, readable text on models, thin fragile geometry, transparent clutter.
- **Lighting context**: The board is viewed from a 3/4 isometric-ish camera at 8–20 m with HUD around it. Silhouettes and color blocks must read at that distance.
- **Palette (six districts)**: Harbor coral `#E8634A` + sand `#F2D7B6`; Old Town amber `#D9942E` + brick `#8A5A3B`; Tech cyan-blue `#2F8FD8` + silver `#B8C4D0`; Arts violet `#8B5FBF` + blush `#E8C7D8`; Green Hills green `#4FA65B` + cream `#F1EAD7`; Skyline gold `#E8B53A` + navy `#243B55`.

## 2. Technical Contract (applies to EVERY asset)

- Format: **.glb** only (glTF 2.0 binary). Embedded or relative textures; no external absolute paths.
- Units: 1 unit = 1 meter. No scaling hacks inside Godot.
- Axes: Godot/glTF right-handed, **+Y up**, model faces **-Z**. Root rotation (0,0,0), scale (1,1,1).
- Origin/pivot: **bottom center** at world `(0,0,0)` — feet bottom for characters, footprint center for buildings/props.
- Single root node named exactly as the **Asset ID** below. Named child nodes; no empty junk nodes, no embedded cameras/lights/scripts/physics.
- Naming: lowercase snake_case for files, nodes, meshes, materials, textures.
  - Mesh: `<AssetID>_<Part>` · Material: `M_<AssetID>_<Part>` · Texture: `<AssetID>_BaseColor.png` etc.
- Materials: glTF metallic-roughness PBR. Suggested non-metal roughness 0.55–0.85; metals metallic 0.6–0.9 / roughness 0.25–0.45. Max **4 material slots** per character, **3** per building, **4** per facility. Pure-color materials are welcome; texture budget: 1 base-color atlas (≤1024² PNG) per character/building, ≤512² for small props, power-of-two sizes. Glass/transparency allowed only for bank/hospital windows (single-layer alpha blend) and VFX textures.
- Triangle budgets: characters **6,000–12,000 tris**; Lv1 / Lv2 / Lv3 property buildings **300–800 / 800–1,500 / 1,500–3,000**; special facilities **500–3,000**; plane ≤2,500; tiles/props ≤500; district landmarks 1,000–3,000.
- File size: character ≤1.5 MB; building ≤500 KB; facility ≤1 MB; small prop/tile ≤150 KB; plane ≤800 KB; whole delivery ≤60 MB.
- No collision meshes required (Godot creates simple click/collision boxes). Do not include LOD unless optional (name `_LOD1`, `_LOD2` and note it).
- All characters share ONE rig (same bone names/hierarchy) and the SAME 7 clips, so Godot can reuse one animation setup. Static assets must have no skeleton/animation.

## 3. Game Board Reference (for scale and placement)

- 9×9 perimeter loop, 32 tiles, tile pitch **2.0 m**. Board center at world origin, ground y=0. Tile `(col,row)` center: `x=(col-4)*2.0`, `z=(row-4)*2.0`.
- Tile slab: **1.8 × 0.30 × 1.8 m**, pivot bottom center, top at y=0.30. Board base: 18.4 × 0.25 × 18.4 m (top y=0.25). Central plaza: 14 × 14 m at y=0.30.
- Characters stand with root at y=0.30 when placed on a tile. Buildings/props on tiles also sit at y=0.30 (their own pivot remains bottom center).
- Tile map (index: type):
  `0 Start`, `1 Harbor1`, `2 Harbor2`, `3 Chance`, `4 Harbor3`, `5 Airport`, `6 OldTown1`, `7 OldTown2`, `8 Bank`, `9 OldTown3`, `10 Tech1`, `11 Tech2`, `12 Destiny`, `13 Tech3`, `14 Merchant`, `15 Arts1`, `16 Jail`, `17 Arts2`, `18 Arts3`, `19 Chance`, `20 Green1`, `21 Hospital`, `22 Green2`, `23 Green3`, `24 Island`, `25 Skyline1`, `26 Skyline2`, `27 Tax`, `28 Skyline3`, `29 Rest`, `30 Chance`, `31 Destiny`.
- District clusters: Harbor `[1,2,4]`, OldTown `[6,7,9]`, Tech `[10,11,13]`, Arts `[15,17,18]`, Green `[20,22,23]`, Skyline `[25,26,28]`.

## 4. Deliverables & Folder Structure

Deliver a single zip containing:

```
characters/char_<nn>_<slug>.glb          (24 files)
board/board_base.glb
board/board_center_plaza.glb
tiles/tile_<type>.glb                    (12 files: property, chance, destiny, airport, bank, merchant, jail, hospital, tax, rest, island, start)
landmarks/prop_landmark_<district>.glb   (6 files)
buildings/bld_prop_t1_generic.glb, t2, t3 (+ optional district variants 18 files)
facilities/bld_fac_bank.glb, hospital, jail, island, airport, merchant, tax, rest, start
vehicles/vehicle_plane.glb
props/prod_dice_red.glb, prod_dice_blue.glb, prop_selection_ring.glb, prop_owner_flag.glb, prop_level_pip.glb, prop_card_chance.glb, prop_card_destiny.glb, decor props
vfx/vfx_coin.png, vfx_star.png, vfx_confetti.png
manifest.json                            (one entry per asset, schema below)
README.md                                (what was delivered, any deviations, license/source statement)
```

`manifest.json` entry fields: `asset_id`, `filename`, `category`, `dimensions_m {x,y,z}`, `origin`, `facing`, `materials[]`, `textures[]`, `animations[]`, `rig`, `collision`, `triangles`, `license_source`, `notes`.

## 5. Batch 1 (P0) — 24 Characters (base model, then animation)

### Shared character spec
- **Chibi toy-figurine style**: large head, short body, rounded bevels, distinct silhouette and profession prop. **Not** recolors of one figure — each must differ in headwear/hair/outfit/prop.
- Total height **1.6 m ±5%**; head ≈ 0.62 m (about 2.5 heads tall), torso ≈ 0.42 m, legs ≈ 0.48 m; shoulders 0.52–0.60 m wide; simplified mitten-like hands. A-pose rest (arms 25–35° from body, not T-pose), facing **-Z**, feet at origin.
- Each character carries at least one clearly readable **career prop**. Make held props a separate child node `Item_<Name>` parented to `Hand_R` (or `Chest`/`Hand_L` if two-handed/back-worn) so Godot can toggle them. No floating props.
- Friendly default expression; no facial morphs required. 6,000–12,000 tris.

| # | Asset ID | Character (Chinese) | Look / Outfit | Career Prop (Item node) |
|---|---|---|---|---|
| 01 | `char_01_agent` | 房仲 Real Estate Agent | sharp blazer, neat ponytail, coral-red tie, confident smile | golden house key `Item_Key` |
| 02 | `char_02_banker` | 銀行家 Banker | dark three-piece suit, round glasses, combed hair | money bag with coin emblem `Item_MoneyBag` |
| 03 | `char_03_vendor` | 夜市攤主 Night-Market Vendor | rolled headscarf, apron, warm orange shirt, lively grin | grilled skewer `Item_Skewer` |
| 04 | `char_04_investor` | 投資客 Investor | bright shirt, sunglasses pushed up on head, slick hair | stock-chart tablet `Item_Tablet` |
| 05 | `char_05_architect` | 建築師 Architect | work jacket, rolled plans under arm, small hard hat | unrolled blueprint `Item_Blueprint` |
| 06 | `char_06_plumber` | 水電師傅 Plumber/Handyman | work shirt, tool belt, sturdy boots, cap | large wrench `Item_Wrench` |
| 07 | `char_07_farmer` | 農夫 Farmer | straw hat, overalls, rolled sleeves, sun-tanned | hoe with harvest box `Item_Hoe` |
| 08 | `char_08_designer` | 室內設計師 Interior Designer | asymmetric hair, loose mustard knitwear, measuring tape | color swatch fan `Item_Swatches` |
| 09 | `char_09_pilot` | 飛行員 Pilot | peaked cap, scarf, bomber jacket, aviator grin | paper plane `Item_PaperPlane` |
| 10 | `char_10_taxi_driver` | 計程車司機 Taxi Driver | flat cap, yellow-and-black striped shirt, mustache optional | steering wheel `Item_SteeringWheel` |
| 11 | `char_11_postman` | 郵差 Postman | green cap, reflective vest, satchel strap | mail bag with envelopes `Item_MailBag` |
| 12 | `char_12_tour_guide` | 導遊 Tour Guide | sun hat, lanyard camera, bright blue vest | small tour flag on pole `Item_Flag` |
| 13 | `char_13_chef` | 廚師 Chef | tall chef hat or headscarf, apron, warm white uniform | frying pan `Item_Pan` |
| 14 | `char_14_musician` | 街頭音樂家 Street Musician | curly hair, worn jacket, burgundy accents | acoustic guitar `Item_Guitar` |
| 15 | `char_15_photographer` | 攝影師 Photographer | bucket hat, khaki vest, backpack with tripod | camera `Item_Camera` |
| 16 | `char_16_painter` | 畫家 Painter | beret, paint-splattered apron, colorful accents | palette + brush `Item_Palette` |
| 17 | `char_17_firefighter` | 消防員 Firefighter | turnout coat, helmet, hi-vis yellow trim | hose/nozzle (coiled) `Item_Hose` |
| 18 | `char_18_doctor` | 醫生 Doctor | white coat, head mirror optional, stethoscope | red-cross clipboard `Item_Clipboard` |
| 19 | `char_19_police` | 警察 Police Officer | uniform cap, reflective vest, navy uniform | baton + badge `Item_Baton` |
| 20 | `char_20_lawyer` | 律師 Lawyer | fitted suit, thin glasses, briefcase in off-hand | gavel + law book `Item_Gavel` |
| 21 | `char_21_magician` | 魔術師 Magician | slightly oversized tailcoat, purple/black, playful expression | wand + card fan `Item_Wand` |
| 22 | `char_22_fortune_teller` | 占卜師 Fortune Teller | layered shawl, head wrap with coin, indigo/purple | crystal ball `Item_CrystalBall` |
| 23 | `char_23_hacker` | 駭客 Hacker | hoodie, headphones, neon-green micro accents | laptop `Item_Laptop` |
| 24 | `char_24_thief` | 小偷 Thief | dark hoodie, sling pouch, sly grin (no mask needed) | loot bag `Item_LootBag` |

### Shared rig (all 24 characters, max 20–22 bones)

```text
Root (at ground origin)
└─ Hips
   ├─ Spine → Chest → Neck → Head
   │           ├─ Shoulder_L → UpperArm_L → LowerArm_L → Hand_L
   │           └─ Shoulder_R → UpperArm_R → LowerArm_R → Hand_R
   ├─ UpperLeg_L → LowerLeg_L → Foot_L
   └─ UpperLeg_R → LowerLeg_R → Foot_R
```

- A-pose bind pose; toward -Z; max 4 weights/vertex, normalized, no unweighted verts.
- Required clips (exact names, 30 fps, **in-place**, no root motion):
  - `Idle` 2.0 s loop · `Walk` 1.0 s loop · `Run` 0.7 s loop
  - `Victory` 1.5 s · `Defeat` 1.5 s · `DiceThrow` 1.0 s · `SpecialAction` 1.2 s
- `DiceThrow`: underhand/overhand throw forward with the dice hand, return to rest pose.
- `SpecialAction`: showcase the career prop (e.g., architect unrolls blueprint, pilot launches paper plane, magician flourishes wand, plumber raises wrench, hacker types on laptop). Non-held/two-handed props may be mimed if needed; clip name/length unchanged — note in manifest.
- If a character's prop makes a clip awkward, adapt the mime while keeping the clip name, duration and shared rig.
- Optional extra clips (`Select`, `Hit`) are welcome but must be listed in manifest.

## 6. Batch 2 (P0) — Board, Tiles, Landmarks, Core Facilities

### Board
- `board_base.glb`: 18.4 × 0.25 × 18.4 m, bottom at y=0, top at y=0.25; warm wood outer frame with bevels, light city-board surface, corner caps; **must not contain tiles or buildings** (Godot places them). Keep ≤3 materials; you may use one 1024² wood/board base-color texture.
- `board_center_plaza.glb`: 13.6 × 0.05 × 13.6 m (for cells col/row 1..7), sits on board at y=0.25 (top at y=0.30); light stone/grass zoning, subtle paths, 6 district landmark spots around the ring; no buildings baked in.

### Tile slabs (all 1.8 × 0.30 × 1.8 m, pivot bottom center, ≤500 tris each, ≤2 materials, one shared texture set allowed)
- `tile_property` — neutral cream slab, top edge color strip as separate material slot named **`Accent`** (Godot recolors per district), small price-card groove.
- `tile_chance` — warm yellow + chunky 3D question-mark symbol (no text).
- `tile_destiny` — indigo/blue + 3D star/compass symbol.
- `tile_airport` — slate blue + white runway stripes + mini control tower.
- `tile_bank` — stone color + classical column/pediment hint.
- `tile_merchant` — deep purple + tiny tent/stall symbol.
- `tile_jail` — cool gray + chunky bars.
- `tile_hospital` — white + red cross emblem.
- `tile_tax` — brown-gold + coin/receipt symbol.
- `tile_rest` — grass green + tiny tree/bench.
- `tile_island` — sand + tiny palm islet.
- `tile_start` — bright teal + chunky start arch/arrow emblem.

### District landmarks (6 files, 2.2 × 2.2 m footprint, 1.0–2.5 m tall, 1,000–3,000 tris)
- `prop_landmark_harbor.glb` — mini lighthouse, fishing boat/crates, red-white striped awning.
- `prop_landmark_oldtown.glb` — clock/bell tower, slate-roof houses, teapot sign (no text).
- `prop_landmark_tech.glb` — domed data tower, antennas, tiny robot.
- `prop_landmark_arts.glb` — geometric sculpture, tiny theater masks/frame.
- `prop_landmark_green.glb` — grassy hill, greenhouse, cute cottage.
- `prop_landmark_skyline.glb` — three stepped skyscrapers + observation orb.

### Core facilities (footprint ≤1.7×1.7 m, pivot bottom center, face -Z, 500–3,000 tris, ≤4 materials)
- `bld_fac_bank.glb` — stone columns, pediment, gold coin emblem, ~1.8 m tall (glass windows allowed, single-layer).
- `bld_fac_hospital.glb` — white walls, red cross, ambulance bay, ~1.7 m.
- `bld_fac_jail.glb` — gray block, bars, guard post, ~1.5 m.
- `bld_fac_island.glb` — sandbar, palm trees, wreck/barrels, ~1.4 m.
- `bld_fac_airport.glb` — terminal + control tower + runway extension, ~1.1 m (runway plane may extend 1.8 m to one side).
- `bld_fac_merchant.glb` — purple stall, lanterns, mystery chest, hooded merchant silhouette, ~1.7 m.
- `bld_fac_tax.glb` — small classical office, coin pile/cash register, ~1.5 m.
- `bld_fac_rest.glb` — bench, shady tree, parasol, ~1.0 m.
- `bld_fac_start.glb` — chunky start gate/arch with flags and arrow emblem (no text), ~1.5 m tall on grid 0.
- `prod_dice_red.glb`, `prod_dice_blue.glb` — rounded 0.36 m cubes, pips 1–6 via indent/color (not text), readable, ≤500 tris.
- `prop_selection_ring.glb` — 1.7 × 0.04 × 1.7 m soft glow ring (alpha), tintable material slot.
- `prop_owner_flag.glb` — 0.35 × 0.75 × 0.35 m wooden pole + tintable flag slot `FlagColor`.
- `prop_level_pip.glb` — small 0.16 m marker cube/star, tintable.
- `prop_card_chance.glb`, `prop_card_destiny.glb` — card stack/deck holders with symbol icons (no text).

## 7. Batch 3 (P1) — Property Buildings (3 tiers × 6 districts)

- **Tier 1** tiny shop/cottage: footprint ≤1.2 × 1.2 m, height **0.55–0.75 m**, 300–800 tris.
- **Tier 2** 3–4-storey building: footprint ≤1.25 × 1.25 m, height **1.0–1.3 m**, 800–1,500 tris.
- **Tier 3** landmark-style building: footprint ≤1.3 × 1.3 m, height **1.6–1.9 m**, 1,500–3,000 tris, strong rooftop silhouette.
- Required IDs: `bld_prop_t1_generic`, `bld_prop_t2_generic`, `bld_prop_t3_generic` (neutral, usable for all districts) — **deliver these first**.
- Then 18 district variants: `bld_prop_t{1,2,3}_{harbor,oldtown,tech,arts,green,skyline}`.
  - Harbor: fish-market stalls, lighthouse motifs, coral + sand, awnings.
  - Old Town: brick, pitched tile roofs, amber + brick brown, chimneys.
  - Tech: rounded modern blocks, cyan + silver, antennas/rooftop panels.
  - Arts: playful irregular geometry, violet + blush, murals/galleries.
  - Green: pitched-roof homes, greenhouses, gardens, green + cream.
  - Skyline: stepped towers, gold/navy, crown/observation decks.
- Root at footprint center, face -Z, base y=0; they sit on tile slabs at y=0.30.

## 8. Batch 4 (P1) — Character Rig + Animation (all 24)

Deliver rigged animated versions of all 24 characters (`characters/char_<nn>_<slug>.glb`, same IDs overwrite/upgrade base files): shared rig above, exact 7 clips (`Idle`, `Walk`, `Run`, `Victory`, `Defeat`, `DiceThrow`, `SpecialAction`), 30 fps, in-place, loop flags on Idle/Walk/Run. Character model still faces -Z, feet at origin, height 1.6 m. If you cannot animate a specific character's prop, adapt the mime and note it in manifest.

## 9. Batch 5 (P2) — Extras

- `vehicle_plane.glb`: wingspan ~2.6 m, length ~2.2 m, height ~0.8 m, nose -Z, origin at belly center; optional separate propeller node `Prop_Propeller`; ≤2,500 tris.
- `prop_merchant_item_escape_pass.glb`, `..._loaded_dice`, `..._teleport_ticket`, `..._shield_token`, `..._salary_coupon`, `..._lucky_charm` — small 0.25–0.45 m stylized props (optional; Godot can build placeholders).
- Decor (≤500 tris each): `prop_tree_a.glb`, `prop_tree_b.glb`, `prop_lamp.glb`, `prop_bench.glb`, `prop_fountain.glb`, `prop_bush.glb` — stylized, matte.
- VFX textures (128×128 PNG, alpha): `vfx_coin.png`, `vfx_star.png`, `vfx_confetti.png`.

## 10. Acceptance Checklist (must pass before delivery is accepted)

1. All files are `.glb`, import into Godot 4.7.2 without errors, at 1 m units, bottom-center origin, facing -Z, root rotation 0 / scale 1.
2. Character height 1.6 m ±5%, A-pose bind, shared bone names/hierarchy, ≤22 bones, 7 exact clips, in-place loops.
3. All 24 characters are visually distinguishable at board camera distance by silhouette **and** career prop; no two are mere recolors.
4. Triangle budgets, material/texture counts, and file sizes respected.
5. No text/logos/watermarks, no embedded cameras/lights/scripts, no missing external textures.
6. `manifest.json` complete with all required fields, including `license_source` and deviations.
7. Delivery zip organized in the exact folders above, ≤60 MB total.

Deliver in batches in the order above (Batch 1 → 2 → 3 → 4 → 5) so integration can start with characters and board. For any ambiguity, follow this document and state assumptions in the delivery README.

--- END COPY ---

## 交付後由本專案執行的驗收紀錄（Lead / SubQ 填寫）

| 批次 | 狀態 | 收到日期 | 驗收結果 | 備註 |
|---|---|---|---|---|
| Batch 1 角色基礎 | 未送出 | — | — | 目前僅有使用者既有 v8 GLB（unrigged, no anim） |
| Batch 2 棋盤/格台/地標/核心設施 | 未送出 | — | — | SubQ 先以程序 Placeholder |
| Batch 3 地產建築 | 未送出 | — | — | 先 generic 三級 |
| Batch 4 骨架/動畫 | 未送出 | — | — | 需 24×7 clips |
| Batch 5 其他 | 未送出 | — | — | 飛機/道具/裝飾/VFX |
