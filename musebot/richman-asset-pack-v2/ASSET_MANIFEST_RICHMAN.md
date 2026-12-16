# Richman 3D 資產包清單（2026-12-16）

## 內容
| 路徑 | 用途 | 備註 |
|---|---|---|
| godot-characters/models_richman/*.glb (24) | 24 位職業角色（含道具/底座） | 每位 18–21 支動畫：ual_Idle/Walk/Run/Victory/Defeat/DiceThrow/Special + 原包 idle/hop/win/lose/cast 等 |
| godot-characters/assets_board/board_scene.glb | 32 格分岔封閉棋盤場景 | 19.6x6.3x14.2，六地區地標，座標對齊 board.gd |
| godot-characters/assets_board/facility_*.glb (6) | 銀行/醫院/監獄/無人島/機場/神秘商人 | 上棋盤建議縮放 0.55–0.7 |
| godot-characters/assets_board/house_lv1/2/3.glb | 三階房屋 | 外觀明顯不同，上格建議縮放 0.4 |
| godot-characters/assets_board/card_chance/fate.glb | 機會/命運卡 3D 模型 | |
| godot-characters/anim_sources/ | UAL1/UAL2 來源片段（CC0） | 重烘用，.gdignore 不匯入 |
| godot-characters/tools/retarget_ual.py, bake_richman_24.py | 動畫重定向/批次烘焙工具 | |
| godot-characters/README_RICHMAN_ANIM.md | 角色動畫對應表 | |
| godot-characters/assets_board/README_ASSETS.md | 棋盤資產清單/匯入注意 | |
| godot-characters/docs/LICENSE_SOURCES.md | 授權來源紀錄 | Quaternius/Kenney CC0 |
| skill-actions-sample6-ual.mp4 | 6 位樣品動作影片 | |
| godot-characters/richman_check/grid_video.mp4 | 24 位 Special 動作影片 | |
| godot-characters/assets_board/preview_*.png | 棋盤/設施/房屋預覽 | |

## Godot 匯入注意
- Godot 4.x 直接匯入 GLB；動畫名 _Loop 後綴會被吃掉（已改名避開）。
- 循環動畫在 AnimationPlayer 設 loop_mode=LOOP_LINEAR。
- assets_board 的 .glb.import 保持預設 embedded_image_handling=1。
- 遊戲程式目前仍指向 models_pro，切換 models_richman 需改 professions.gd 模型路徑。

## 已知缺漏/限制
- 美術為明亮玩具 diorama + chunky 角色，未達 LINE 旅遊大亨商業手遊精修度（無手繪貼圖/光影烘焙）。
- 計程車/駭客 Special 為坐姿（無車椅）；投資客手機不在手上；手指不動（無手指骨）。
- 神秘商人為程序化玩具角色；設施/房屋上棋盤需縮放；棋盤無碰撞/動畫，邏輯由 board.gd 驅動。
- 角色仍為歐美 chunky 風，非日式建模。
