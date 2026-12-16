# GOAL：Richman Blender 整圖佈置與 48 格分岔棋盤整合

你接手的是 Richman（Godot 4.7.2 GDScript 技能大富翁）repo。根目錄結構：
`.git/ .github/ .opencode/ artifacts/ docs/ GodotProject/ musebot/ .gitignore AGENTS.md GOAL.md README.md`。
新地圖交付包已放在 `musebot/`（richman-blender-map.zip 解壓內容）。你的任務是把 Blender
整圖與新棋盤資料正式佈置進專案，讓遊戲在新地圖上可玩。先讀 `AGENTS.md`、`GOAL.md`、
`docs/ART_ASSET_SPEC.md`、`docs/MUSEBOT_ASSET_REQUEST.md` 與 musebot 內的 `INTEGRATION.md`。

## 目標

1. 遊戲棋盤改用新 48 格分岔閉環拓撲（主環 36 格 + 支線 A：分岔格 8 → 36–41 → 匯入 17；
   支線 B：分岔格 26 → 42–47 → 匯入 0），無死路。
2. 可購買地產 35 塊（六地區），互動格 13 格各自成格觸發：起點(0)、機會(3,47)、命運(22)、
   稅金(10)、國際機場(17)、休息站(30)、銀行(36)、雪梨/奧克蘭/檀香山/墨爾本等地產、
   醫院(39)、神秘商人(42)、監獄/拘留所(44)、無人島(45)、太平洋機場(46)。
3. 擲骰移動一步一格數格：每格地面有編號圓盤標記（0–47）與 4 個站位點，
   4 名玩家同格以 stand_offsets 偏移站位，不互擋。
4. 第三視角全景可讀路線與格位；第一人稱/跟隨鏡頭沿路移動可數格。

## 檔案搬移（musebot/ → 專案）

| 交付包路徑 | 搬到 |
|---|---|
| `blender-map/GodotProject/Assets/board/board_blender_map.glb` | `GodotProject/Assets/board/board_blender_map.glb` |
| `blender-map/GodotProject/Assets/facilities/bld_fac_*.glb`（bank/hospital/prison/merchant/island/airport/rest） | `GodotProject/Assets/facilities/` |
| `blender-map/GodotProject/Assets/buildings/house_lv1.glb`、`house_lv2.glb`、`house_lv3.glb` | `GodotProject/Assets/buildings/` |
| `board_fork_data.json`、`blender-map/board_dice_data.json` | 併入專案既有 board 資料（見下），原始檔留 `musebot/` 備查 |
| `blender-map/easter_eggs.json` | `docs/` 或 `musebot/`（彩蛋座標清單，Godot 座標） |
| `tools/build_blender_map.py` | `musebot/tools/`（重建地圖用，勿放進 GodotProject） |
| `previews/`、`blender-map/previews/` | `artifacts/` 或 `musebot/previews/`（驗收圖，不進遊戲） |
| `INTEGRATION.md`、`GOAL_PROMPT.md`（本檔） | `docs/` 或留 `musebot/` |

## Board 資料併入

- 以 `board_dice_data.json` 為準：48 格，欄位 index/name/type/price/zone/next/position/
  stand_offsets。position 是 Godot 座標（x, 高度 y, z），整圖 GLB 原點即地圖原點，
  棋子直接用 position + stand_offsets[player_slot] 站位。
- type 集合：land(35)、event(3，機會/命運)、tax、airport(2)、rest、bank、hospital、
  merchant、jail、island、start。既有邏輯若缺 bank/hospital/merchant/island 觸發，
  補上對應效果（銀行貸款、醫院治療/停留、商人交易、無人島停留回合），沿用既有數值設計。
- 舊 9×9 32 格 board 資料與舊地圖顯示路徑停用但先保留檔案，確認新圖可玩後再依
  `docs/PROJECT_CLEANUP_REPORT.md` 慣例清理，不要直接刪。
- 地產價格已含在資料（600–1900）；地區 zone：harbor/oldtown/arts/skyline/tech/green，
  同區集滿加成若有既有規則，改以 zone 分組計算（每區 5–6 塊）。

## 腳本改動

- 移動：沿 `next` 邊一步一格走（每步播 walk 動畫/位移補間到下一格 position），
  步數 = 骰子點數；經過起點（邊 47→0 或 35→0）觸發過起點獎勵。
- 分岔選路：走到分岔格 8 或 26 且還有剩餘步數時，跳出選路 UI，顯示兩條路
  （主環下一格名稱 vs 支線下一格名稱，並提示各路線接下來幾格的格名），
  玩家選定後繼續走；AI 以既有評估邏輯選路（投影落點收益），不可卡死。
- 鏡頭：第三視角全景（可旋轉/縮放/俯瞰，涵蓋約 84×57 地圖範圍）+
  跟隨/第一人稱街道視角（鏡頭在棋子後上方沿路看，格位編號圓盤可讀）。
- 房屋升級：地塊建築已烘在整圖 GLB 內（依價格分 Lv1/2/3 外觀）；
  玩家升級時在地塊 plot 位置疊放/替換 `house_lvN.glb`（原點在建築底中心），
  或以既有升級顯示方式處理，但不可與整圖建築重疊穿模——先實測再定。
- Manifest：把新 GLB 條目併入既有 asset manifest（路徑/用途/尺寸），
  標記舊地圖條目為 superseded，不要覆蓋角色資產條目。

## 不要動

- 24 角色資產與技能邏輯、平衡數值（除非新格數造成明顯失衡，先記錄不擅改）、
  存檔格式若需遷移要寫相容處理、`.github/` CI 設定。
- 不要把 previews、重建腳本放進 `GodotProject/`；不要改 GLB 檔名。

## 驗證與完成標準

1. Godot 4.7.2 匯入 `board_blender_map.glb` 成功（交付方以 4.2.2 驗過 326 nodes，
   你要在 4.7.2 再驗一次），場景開啟無錯誤、無穿模/懸浮。
2. Graph 驗證：nodes=48、edges=50、forks=[8,26]、dead_ends=0、每格可回到起點。
3. 實玩一局：擲骰一步一格移動正確、分岔選路 UI 與 AI 選路正常、35 塊地產可買/升級/收租、
   13 互動格觸發正確、4 人同格站位不重疊、過起點獎勵正確。
4. 全景截圖：48 格編號圓盤可見、路線清楚不被建築/樹木遮擋；第一人稱截圖可數格。
5. CI 通過；更新 `docs/` 相關文件（格數/地產數/拓撲變化）與 manifest。
6. 回報：改了哪些檔、驗證結果、截圖、已知限制（整圖約 27 萬面/GLB 約 13MB，
   行動裝置建議開 LOD 或樹木 MultiMesh）。
