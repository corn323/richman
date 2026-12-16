# 資產授權登記（ASSET_LICENSES）

> 本檔為商業發行的授權舉證依據。任何外部／生成資產加入專案前，必須先在此登記來源與授權狀態；整合後的逐資產記錄見 `GodotProject/Assets/manifest.json`。

## 登記表

| 資產 | 路徑 | 來源 | 授權狀態 | 商業使用 | 備註 |
|---|---|---|---|---|---|
| 24 名職業角色 GLB（正式） | `GodotProject/Assets/characters/char_*.glb` | MuseBot `richman-asset-pack-v2`（`models_richman/*.glb` 改名對應，見 manifest `character_map`） | 底模源自 Quaternius Ultimate Animated Character Pack（CC0 1.0）＋ UAL 動畫（CC0）；MuseBot 重綁「ual_*」動畫 | 可（CC0，隨附來源說明） | 32 骨架、18–21 clips；以 `Tools/verify_musebot_assets.gd` 驗證 |
| 棋盤設施 ×6、建築 Lv1–Lv3（12 變體）、機會／命運卡 ×2（正式） | `GodotProject/Assets/musebot/board/*.glb` | MuseBot `richman-asset-pack-v2` `assets_board/` | MuseBot 生成資產；隨包 `ASSET_MANIFEST_RICHMAN.md`、`docs/LICENSE_SOURCES.md`（封存於 `musebot/`） | 依 MuseBot 交付說明 | `MeshFactory.glb_asset` 載入；整盤 `board_scene*.glb` 未正式採用（來源封存於 `musebot/`） |
| UAL 動畫來源庫（封存，非正式資產） | `musebot/**/anim_sources/UAL*.glb` | Quaternius UAL1／UAL2（itch.io） | CC0 1.0（UAL2 授權另見同目錄 `UAL2_LICENSE.txt`） | 可 | 僅供來源追溯與重綁工具（`tools/retarget_ual.py`）使用 |
| 程序化佔位模型（棋盤底座、廣場、地標、骰子、飛機、裝飾等） | `Scripts/visual/mesh_factory.gd`、`board_view.gd` | 本專案程式生成 | 原創 | 可 | manifest 中標 `placeholder: true`，與 MuseBot 正式素材區分 |
| 舊版角色概念圖等（已自正式根目錄移除） | Git 歷史／`backup/pre-gdscript-remake` 分支 | AI 生圖（專案擁有者生成）與舊 Unity 專案資產 | 生成工具條款未補登 | 待確認 | 不再參與正式遊戲；如需重新使用須先補登授權 |

| Blender 整圖（48 格分岔島嶼） | `GodotProject/Assets/board/board_blender_map.glb` | MuseBot `richman-blender-map`（Blender 程序化建模，`musebot/tools/build_blender_map.py` 可重建） | 原創程序化模型；招牌字體 Noto Sans CJK（SIL OFL） | 可（據交付說明） | 含地形頂點色材質（BoardView 載入時啟用 vertex_color_as_albedo）；磁碟招牌文字為烘焙中文（en/ja 僅 UI 面板本地化） |
| 設施獨立 GLB ×7（bank/hospital/prison/merchant/island/airport/rest） | `GodotProject/Assets/facilities/bld_fac_*.glb` | MuseBot `richman-blender-map`（自整圖烘焙物件獨立匯出） | 同上（原創程序化） | 可 | 已烘焙於整圖，獨立檔保留備用、不另行實例化（避免與烘焙設施重疊） |
| 房屋三階 GLB ×3 | `GodotProject/Assets/buildings/house_lv1/2/3.glb` | MuseBot `richman-blender-map`（各 tier 代表建築獨立匯出） | 同上 | 可 | 升級時於烘焙 plot 位置以 0.6 倍替換烘焙建築（見 BoardView） |

## 待辦

- [ ] 若未來引入 Poly Haven／Sketchfab／Poly Pizza 或其他生成資產，匯入當下即在本表登記，含作者、授權證別與 CC-BY 署名要求。
- [ ] 商業發行前確認專案整體 LICENSE 並補登於根目錄（目前尚未定稿）。
