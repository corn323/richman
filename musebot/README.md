# musebot/ — MuseBot 素材來源封存區（非正式遊戲專案）

本目錄保存 MuseBot 交付素材的**來源與製作工具**，供追溯與重新產生使用。正式遊戲只使用 `GodotProject/Assets/` 中的模型副本；本目錄的 `project.godot` 與展示場景**不是**遊戲入口，正式入口為 `GodotProject/project.godot`。

## 內容

- `richman-asset-pack-v2/`：24 名職業角色與動畫的交付包
  - `godot-characters/tools/`：重綁／烘焙工具（`retarget_ual.py` 等）
  - `godot-characters/anim_sources/`：Quaternius UAL1／UAL2 來源庫與其授權（CC0）
  - `godot-characters/assets_board/`：棋盤零件建置工具（`build_board_assets.py`）與未採用的整盤候選 `board_scene.glb`
  - `ASSET_MANIFEST_RICHMAN.md`、`SCORECARD_RICHMAN_V2.md`：交付清單與自評（歷史紀錄）
- `richman-map-models/`：v3 大型棋盤交付
  - `.../assets_board/board_scene_v3.glb`：未採用的整盤候選（格距與正式 32 格邏輯不一致，決策見 `docs/DECISIONS.md` D-027）
  - `.../tools/build_board_v3.py`：建置工具
- `richman-blender-map/`：Blender 整圖交付（48 格分岔版，正式副本已搬入 `GodotProject/Assets/{board,facilities,buildings}/`）
  - `richman-v3/fork-sample/INTEGRATION.md`、`GOAL_PROMPT.md`：整合說明與本輪 goal（歷史紀錄）
  - `richman-v3/fork-sample/board_fork_data.json`、`blender-map/board_dice_data.json`：48 格資料真源（經 `GodotProject/Tools/build_board48_data.py` 併入正式 Data）
  - `blender-map/easter_eggs.json`、`build_stats.json`、`manifest.json`：彩蛋座標與建置統計
- `tools/build_blender_map.py`：Blender 整圖重建腳本（唯一權威副本）
- `previews/`：交付預覽圖（全景/第一人稱/彩蛋近景，不進遊戲）

## 與正式專案的關係

- 正式模型權威副本：角色 → `GodotProject/Assets/characters/`（`char_01..24`，對應表見 `GodotProject/Assets/manifest.json` 的 `character_map`）；棋盤 → `GodotProject/Assets/board/board_blender_map.glb`（設施/房屋獨立 GLB 分置 `Assets/facilities/`、`Assets/buildings/`；舊 `Assets/musebot/board/` 已標 superseded）。
- 本目錄不再存放與正式副本相同內容的 GLB（已清理雜湊相同副本與整包 zip，歷史見 `docs/PROJECT_CLEANUP_REPORT.md`）。
- 展示用 `.gd/.tscn` 引用已移出的 GLB，如需重跑展示，須自正式目錄複製對應模型。

授權登記見 `docs/ASSET_LICENSES.md`。
