# Richman 資產包 v2 評分表（2026-12-16）

對照基準：市面休閒棋盤手遊（LINE 旅遊大亨／地產大亨類公開畫面印象，不複製美術）。
合格線：加權總分 ≥ 8.0/10（80%）。自評不灌水：每項附證據與扣分原因。

| # | 項目 | 權重 | v1 | v2 | 證據 | 主要扣分 |
|---|---|---|---|---|---|---|
| 1 | 角色精緻度 | 20% | 6.2 | **6.8** | preview_richman_24_v2.png、richman_check/closeup6_v2.png | Quaternius chunky 西式低多邊形天花板；無手繪貼圖、服裝褶皺/頭髮層次靠幾何；24 位共用頭身比例；臉為覆蓋幾何非 blendshape；少數道具弱（導遊旗、廚師煎鍋、吉他遮擋） |
| 2 | 動畫合理性與豐富度 | 15% | 6.8 | **7.5** | richman_check/grid_video_v2.mp4、common_video_v2.mp4 | UAL 專業片段像人、坐姿/手機已修；手指不動（無手指骨）、數位共用 Interact、車/桌顯隱 pop、DiceThrow 彎腰深、無臉部動畫 |
| 3 | 棋盤場景完成度 | 20% | 6.5 | **7.0** | assets_board/preview_overview_v2.png、preview_board_v2.png（實機） | 六地區/地標/環境動畫/粒子齊全；Kenney chunky 精緻度不及手繪風、後排格面字小、無 AO/烘焙、中央密度不均 |
| 4 | 特殊設施辨識度 | 10% | 6.8 | **7.5** | assets_board/preview_facilities_v2.png | 一眼辨識、招牌清楚、scale=1 上格；商人角色粗糙、監獄招牌微遮、細節密度低於市面 |
| 5 | 房屋三階與地區風格 | 10% | 6.5 | **7.0** | assets_board/preview_houses_v2.png、preview_variants_v2.png | 高度差 0.68/0.93/1.54、三地區變體；變體共用本體（配色+道具）、造型偏通用 |
| 6 | 材質光影 | 10% | 5.8 | **6.8** | preview_board_v2.png、preview_overview_v2.png | Sky 環境光/暖陽冷補/飽和校準/霧/陰影；純色塊材質無法線/AO 細節、無輝光後製、水面光束簡單 |
| 7 | UI/展示 | 10% | 6.0 | **7.2** | preview_select_v2.png、preview_board_v2.png | 選角卡+3D 預覽、HUD/按鈕/鏡頭旋轉縮放；無角色頭像圖、無卡面 UI、HUD 仍偏工具感 |
| 8 | 技術交付 | 5% | 7.5 | **8.5** | 本清單、headless 測試 | GLB 統一規格、清單/授權/動畫齊全、遊戲已切換新資產並整局驗證；無 LOD 分級檔、棋盤面數偏高 |

**加權總分：7.16/10（71.6%）— 未達 80% 合格線，不宣稱合格。**

## 差距量化（差 0.84 分）
- 最大缺口：角色精緻度（-1.2，權重 20% → 拖累 0.24）、棋盤（-1.0 → 0.20）、材質光影（-1.2 → 0.12）、房屋（-1.0 → 0.10）。
- 根源：免費 CC0 底模（Quaternius/Kenney chunky 色塊）+ 程序化招牌的客觀天花板。市面手遊的差距在「手繪貼圖、客製建模、AO/光影烘焙、角色表情與手指」，不是再調參數能補的；v2 已把免費路線能做的（專業動畫片段、坐姿道具、統一規格、環境動畫、光影校準、遊戲整合）做完。

## 付費／委託選項（2026-12-16 查證，未購買）
1. **Fab Low Poly Japanese Town NPCs Vol.2**：US$14.99，12 位 rigged+animated 工人、GLB+Godot 4 範例。日式職業感較強，但只有 12 位、風格與現棋盤需再統一。https://www.fab.com/listings/80729d76-78a5-4015-91e5-6291e3c79124
2. **Synty POLYGON MINI City**（角色 37 位+城市包）：Unity 格式為主、無動畫需另配；Synty Pass 訂閱約 US$30/月（年繳）或單包買斷（價格依商店）。品質高於 Kenney，但轉 Godot 需 FBX 匯出工。授權：商用遊戲可用、不可再散布資產本身。
3. **委託美術師**：stylized rigged 角色市價約 US$400–1,000/位（標準級，含貼圖+骨架+基本動畫），24 位全客製約 US$9,600–24,000；只委託 6 位主打+其餘換裝可降至約 US$2,400–6,000。棋盤場景客製另計。來源：https://www.meshy.ai/blog/3d-character-modeling-services 、https://www.gamedevoutsourcing.com/blog/game-art-outsourcing-costs-and-studios
4. **維持免費路線**：接受 71.6% 作為可玩原型品質，先驗證玩法/平衡，美術待有預算再升級；或縮小範圍（12 位主打角色精修）把單點品質拉到 8 分。

## v2 已修（v1 缺點清單）
- 計程車加玩具車、駭客加桌椅筆電（烘進 GLB，Special 才顯示）；投資客手機綁右手。
- 設施/房屋/卡片統一格上尺寸（底座 1.10×1.10，scale=1 直接放）。
- 遊戲程式切換 models_richman + board_scene（ambient 動畫+粒子）；技能播 ual_Special、擲骰 ual_DiceThrow、移動 ual_Walk、勝敗 ual_Victory/Defeat；房屋升級顯示 Lv1/2/3 模型+擁有者色環；鏡頭右鍵拖曳旋轉/滾輪縮放。
- 驗證：MAP_GRAPH_OK、SKILL_TEST_OK cast=24/24、BOARD_TEST_OK（headless 整局+額外兩局）；實機截圖 preview_board_v2.png / preview_select_v2.png 已逐張檢查。
- 手指不動：骨架無手指骨，已扣分明列，不硬做假手指。
