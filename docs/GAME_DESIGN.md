# GAME_DESIGN — Richman 玩具城市大富翁 完整規則

版本：1.0（2026-12-16）
狀態：重製定案規格。Core（Muse）依此實作；Presentation（SubQ）只呈現狀態與事件；本文件的中文名稱僅為規格說明，所有玩家可見文字一律由 `GodotProject/Localization/*.json` 提供（key 制）。

---

## 1. 遊戲概覽

- 類型：3D 桌上玩具城市風格的輪流制地產交易遊戲。
- 模式：**離線單人對 AI**（主選單 → 新遊戲設定 → 對局 → 結果）。無網路多人、無熱座。
- 新遊戲設定：玩家數 2–4（id 0 為人類，其餘為 AI）、人類角色、AI 角色、AI 難度（easy / normal / hard）、可選 RNG seed（未指定則隨機）。
- 角色：24 位可選，每位有 1 被動 + 1 主動技能；同局不可重複，AI 自動分配剩餘角色。
- 起始現金：每位 **$1,500**。無起始地產。
- 勝利：其他玩家皆破產（剩 1 人）即勝（`reason:\"last_player_standing\"`）；或完成第 60 回合上限時，存活玩家中**淨資產最高者**勝（`reason:\"round_limit\"`；同分依現金高→地產數多→player id 小）。
- 棋盤：48 格分岔閉環（主環 36 格 0–35 + 支線 A：分岔 8 → 36–41 → 匯入 17；支線 B：分岔 26 → 42–47 → 匯入 0），6 區、35 塊地產（每區 5–6 塊）、13 互動格。詳見第 2 節。
- 淨資產 `net_worth = cash + 地產市值合計 - debt`。地產市值：未抵押 `price + upgrade_cost×level`；抵押中 `round_half_up(前一項 × 0.5)`。銀行家緊急貸款負債於計算淨資產時扣除未清 `amount_due`。

### 1.1 核心原則

1. `GameSession` 是唯一權威狀態；所有隨機（骰子、洗牌、小偷選物、商人庫存）使用同一可序列化 RNG（xorshift32，狀態存於 `state.rng_state`）。
2. Core 不依賴 Godot Node/Scene/UI，不輸出人類可讀文字；只輸出事件代碼、參數與錯誤代碼。
3. 金額皆為整數；四捨五入統一 `round_half_up(x) = floor(x + 0.5)`（用於非負值）。
4. 所有非自願付款走統一付款管線（第 6 節），確保防護盾、醫生防護、自動處分、破產與事件一致。
5. 任何非 `finished` 狀態都有合法命令可前進，不存在無合法命令的死鎖狀態。

---

## 2. 棋盤（48 格分岔閉環，2026-12-16 整合，資料來源 `board_dice_data.json`，經 `Tools/build_board48_data.py` 併入 `Data/board.json`）

拓撲（有向圖，無死路，每格可回到起點）：

- 主環：0–35（35→0）。
- 支線 A：分岔格 **8** → 36 銀行 → 37 雪梨港灣 → 38 奧克蘭海灣 → 39 醫院 → 40 檀香山海灘 → 41 墨爾本 → 匯入 17 國際機場。
- 支線 B：分岔格 **26** → 42 神秘商人 → 43 墨西哥城老城 → 44 監獄 → 45 無人島 → 46 太平洋機場 → 47 機會 → 匯入 0 起點。
- Graph 驗證：nodes=48、edges=50、forks=[8,26]、dead_ends=0（`GameData.validate()` 以 BFS 檢查可達性與可回起點）。
- 每格有 `position:[x,y,z]`（Godot 座標，整圖 GLB 原點即地圖原點；y 為地形高程）與 `stand_offsets`（4 站位：±0.42）。棋子站位 = position + stand_offsets[player_slot]（+圓盤面高差），4 人同格不重疊。呈現載入 `Assets/board/board_blender_map.glb`（編號圓盤、招牌、烘焙建築/設施皆在圖內）。

| idx | type | 名稱 | 區域 | 價格 | next |
|---|---|---|---|---|---|
| 0 | start | 起點 | harbor | — | [1] |
| 1 | property | 台北夜市 | harbor | $600 | [2] |
| 2 | property | 曼谷市集 | harbor | $700 | [3] |
| 3 | chance | 機會 | harbor | — | [4] |
| 4 | property | 首爾弘大 | harbor | $900 | [5] |
| 5 | property | 京都祇園 | harbor | $1000 | [6] |
| 6 | property | 胡志明市 | harbor | $800 | [7] |
| 7 | property | 吉隆坡 | harbor | $850 | [8] |
| 8 | property | 新德里市集 | oldtown | $900 | [9,36] |
| 9 | property | 杜拜老城 | oldtown | $1100 | [10] |
| 10 | tax | 稅金 | oldtown | $500 | [11] |
| 11 | property | 伊斯坦堡大巴扎 | oldtown | $1200 | [12] |
| 12 | property | 孟買 | oldtown | $1000 | [13] |
| 13 | property | 開羅尼羅河畔 | oldtown | $1100 | [14] |
| 14 | property | 奈洛比市集 | oldtown | $950 | [15] |
| 15 | property | 雅典衛城區 | arts | $1300 | [16] |
| 16 | property | 羅馬競技場區 | arts | $1500 | [17] |
| 17 | airport | 國際機場 | arts | — | [18] |
| 18 | property | 巴黎左岸 | arts | $1600 | [19] |
| 19 | property | 倫敦蘇活區 | arts | $1700 | [20] |
| 20 | property | 馬德里 | arts | $1500 | [21] |
| 21 | property | 柏林 | arts | $1550 | [22] |
| 22 | destiny | 命運 | arts | — | [23] |
| 23 | property | 維也納 | skyline | $1600 | [24] |
| 24 | property | 阿姆斯特丹 | skyline | $1650 | [25] |
| 25 | property | 斯德哥爾摩 | skyline | $1700 | [26] |
| 26 | property | 紐約布魯克林 | skyline | $1800 | [27,42] |
| 27 | property | 芝加哥 | skyline | $1750 | [28] |
| 28 | property | 舊金山 | skyline | $1850 | [29] |
| 29 | property | 溫哥華 | tech | $1700 | [30] |
| 30 | rest | 休息站 | tech | — | [31] |
| 31 | property | 多倫多港灣 | tech | $1750 | [32] |
| 32 | property | 洛杉磯市中心 | tech | $1900 | [33] |
| 33 | property | 里約海灘 | green | $1500 | [34] |
| 34 | property | 聖保羅 | green | $1450 | [35] |
| 35 | property | 布宜諾斯艾利斯 | green | $1400 | [0] |
| 36 | bank | 銀行 | tech | — | [37] |
| 37 | property | 雪梨港灣 | tech | $1800 | [38] |
| 38 | property | 奧克蘭海灣 | tech | $1600 | [39] |
| 39 | hospital | 醫院 | tech | — | [40] |
| 40 | property | 檀香山海灘 | tech | $1650 | [41] |
| 41 | property | 墨爾本 | green | $1550 | [17] |
| 42 | merchant | 神秘商人 | green | — | [43] |
| 43 | property | 墨西哥城老城 | green | $1400 | [44] |
| 44 | jail | 監獄/拘留所 | green | — | [45] |
| 45 | island | 無人島 | green | — | [46] |
| 46 | airport | 太平洋機場 | green | — | [47] |
| 47 | chance | 機會 | green | — | [0] |

### 2.1 格類型判定

- **property（land）**：35 格地產。**district（zone）**＝`harbor:[1,2,4,5,6,7]`、`oldtown:[8,9,11,12,13,14]`、`arts:[15,16,18,19,20,21]`、`skyline:[23,24,25,26,27,28]`、`tech:[29,31,32,37,38,40]`、`green:[33,34,35,41,43]`。同區全數持有且未抵押 → 整區租金 +50%（規則不變，分組改以 zone 計算）。
- **facility（設施格）**：`[17, 30, 36, 39, 42, 46]`（airport, rest, bank, hospital, merchant, airport）。
- **special（特殊格）**：所有非地產且 `idx != 0`（chance、destiny、airport、bank、merchant、jail、hospital、tax、rest、island）。
- **chance**：`[3, 47]`；**destiny**：`[22]`。
- 機場可飛往的地產入口格（各區首格）：`[1, 8, 15, 23, 29, 33]`。
- **分岔規則**：沿 `next` 邊逐步移動；當棋子站在分岔格（8 或 26）且尚有剩餘步數要離開時，核心建立 `fork_choice` pending（玩家選主環/支線，AI 依投影落點收益評估），選定後沿該邊走一格並繼續走完剩餘步數（可能再次遇分岔）。在分岔格停下（步數用完）不觸發選路，下次移動第一步才選。
- 地產價格 $600–$1,900（交付資料內含）；租金/升級/抵押公式與舊棋盤相同比例（3.1 節），起始現金與薪水等數值本輪未改（見第 11 節平衡紀錄）。


---

## 3. 地產、租金與建築

### 3.1 數值

- `base_rent = round_half_up(price × 0.10)`；`upgrade_cost = round_half_up(price × 0.50 / 5) × 5`。
- 租金等級 `rent_levels = [base, round_half_up(base×2.2), round_half_up(base×4.0), round_half_up(base×6.0)]`，index＝building level（0–3）。
- 升級：level 0→1→2→3，每次支付 `upgrade_cost`；最高 level 3（3 次升級，三級建築）。
- **升級解鎖（Richman 2.0，D-035）**：地產狀態新增 `upgrade_unlocked`（bool）。購買成功時恒為 `false`，**購買當次抵達不可升級**（一般升級與建築師免費升級皆然，錯誤碼 `upgrade_locked`，且不出現在合法命令中）。所有權人**再次以落點結算抵達**該地產（擁有者分支 `_resolve_property_tile`，含骰子步行/卡片移動/機場飛行/傳送券/技能移動等一切經落點結算的抵達）時設為 `true` 並發 `PropertyUpgradeUnlocked` 事件，之後可正常升級。交易轉讓與破產轉移時新地主的 `upgrade_unlocked` 重置為 `false`，須再次抵達。此旗標參與存檔序列化（舊存檔缺欄位時：等級 >0 者補為 `true`，其餘 `false`）。整區全持仍**不**作為升級前提（維持原規格，D-035）。
- 只有 level 0 且未抵押才可抵押；抵押得 `price×50%`，贖回付 `price×55%`，抵押中無租金且不可升級。
- 賣建築：level ≥1 降 1 級，得 `upgrade_cost×50%`。
- 整區加成：地主擁有同區 3 塊且 3 塊皆未抵押 → 該區每塊租金 +50%。
- 強制/破產轉移：地產 level 重置 0、mortgaged=false（第 8 節）。

| idx | 區域 | 規格名稱 | 價格 | 基本租金 | 升級費 | Lv1 | Lv2 | Lv3 | 抵押/贖回 | 賣建築/級 |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | harbor | 港灣碼頭 | 120 | 12 | 60 | 26 | 48 | 72 | 60 / 66 | 30 |
| 2 | harbor | 港灣市集 | 140 | 14 | 70 | 31 | 56 | 84 | 70 / 77 | 35 |
| 4 | harbor | 港灣燈塔 | 160 | 16 | 80 | 35 | 64 | 96 | 80 / 88 | 40 |
| 6 | oldtown | 舊城茶館 | 160 | 16 | 80 | 35 | 64 | 96 | 80 / 88 | 40 |
| 7 | oldtown | 舊城老街 | 180 | 18 | 90 | 40 | 72 | 108 | 90 / 99 | 45 |
| 9 | oldtown | 舊城鐘樓 | 200 | 20 | 100 | 44 | 80 | 120 | 100 / 110 | 50 |
| 10 | tech | 科技軟體園 | 200 | 20 | 100 | 44 | 80 | 120 | 100 / 110 | 50 |
| 11 | tech | 科技研發館 | 220 | 22 | 110 | 48 | 88 | 132 | 110 / 121 | 55 |
| 13 | tech | 科技資料塔 | 240 | 24 | 120 | 53 | 96 | 144 | 120 / 132 | 60 |
| 15 | arts | 藝文劇場 | 220 | 22 | 110 | 48 | 88 | 132 | 110 / 121 | 55 |
| 17 | arts | 藝文畫廊 | 240 | 24 | 120 | 53 | 96 | 144 | 120 / 132 | 60 |
| 18 | arts | 藝文廣場 | 260 | 26 | 130 | 57 | 104 | 156 | 130 / 143 | 65 |
| 20 | green | 綠丘公園 | 240 | 24 | 120 | 53 | 96 | 144 | 120 / 132 | 60 |
| 22 | green | 綠丘社區 | 260 | 26 | 130 | 57 | 104 | 156 | 130 / 143 | 65 |
| 23 | green | 綠丘莊園 | 280 | 28 | 140 | 62 | 112 | 168 | 140 / 154 | 70 |
| 25 | skyline | 天際辦公樓 | 280 | 28 | 140 | 62 | 112 | 168 | 140 / 154 | 70 |
| 26 | skyline | 天際酒店 | 300 | 30 | 150 | 66 | 120 | 180 | 150 / 165 | 75 |
| 28 | skyline | 天際觀景台 | 320 | 32 | 160 | 70 | 128 | 192 | 160 / 176 | 80 |

### 3.2 購買決策

- 落到無主地產且未被保護（`protected_turns <= 0`）→ pending `buy_property`。
- 售價 `price`（房仲被動：`round_half_up(price × 0.9)`）。
- `buy` 需現金 ≥ 售價；扣款、`owner_id=player`、`level=0`、`mortgaged=false`、`upgrade_unlocked=false`（D-035：首次抵達不可立即升級），事件 `PropertyPurchased`。現金不足回 `insufficient_cash`，只能 `decline`（事件 `PurchaseDeclined`）；不拍賣。
- 機場飛抵的地產同樣觸發購買；pending 一次只有一個，可有 `airport_flight` → `buy_property` 鏈。

### 3.3 租金公式（唯一順序）

1. `rent = rent_levels[level]`；無主/抵押中不收租。
2. 地主被拘留（jail/island/hospital）或已淘汰 → 不收租，事件 `RentWaived{reason:\"owner_detained\"}`（若地主淘汰無地產）。
3. 百分比加成（**加法堆疊**）：整區全持 +50%、室內設計師被動（level≥2）+15%、畫家被動 +10%、地產永久 `rent_bonus_pct`（設計師主動，每塊限一次 +20%）、地產暫時 `temporary_rent_bonus_pct`（畫家主動 +50%，3 回合）、該區 `district_boost_pct`（投資客主動 +40%，3 回合，含自己）。`rent = round_half_up(rent × (1 + total_pct/100))`。
4. 付款方減免（依序乘法）：導遊 `rent = round_half_up(rent × 0.9)`；醫生若此時 `rent > 0.30 × 付款前現金`（嚴格大於）→ `rent = round_half_up(rent × 0.8)`。
5. 定額加成：地主為夜市攤主且其主動生效 → +25；地主為廚師且其主動生效 → +30。
6. 應付 >0 走付款管線（involuntary=true, reason=`rent`, creditor=地主），事件 `RentPaid{from,to,property_id,amount,breakdown}`。地主實收＝付款管線實付。
7. 街頭音樂家被動：落到對手擁有的地產 → 銀行付音樂家 $10（每回合一次；即使地主被拘留免租仍觸發；自己地主不觸發），事件 `PassiveTriggered` + `MoneyGained{reason:\"musician_tip\"}`。

---

## 4. 回合流程與狀態機

### 4.1 階段

`phase ∈ { \"waiting_roll\", \"awaiting_decision\", \"awaiting_action\", \"finished\" }`

- `waiting_roll`：需要擲骰、使用替代移動技能/逃脫擲骰；也可使用銀行命令與允許於此階段的主動技/道具。
- `awaiting_decision`：`state.pending != null`，等 `resolve_decision`；決策者可能為當前玩家或交易對象。
- `awaiting_action`：完成本回合移動結算（或拘留回合不行走）；可執行行動、交易、商店、銀行、道具、主動技，最後 `end_turn`。
- `finished`：對局結束，拒絕所有命令（回 `game_finished`）。

### 4.2 回合開始（TurnStart）

1. 回合編號：每當輪次由最後一位存活玩家交棒回第一位存活玩家，`round_number += 1`（首回合為 1）。
2. `turn_count += 1`、`current_player_index` 指向該玩家、`player.turns_taken += 1`。
3. 重置每回合旗標：`used_item_this_turn=false`、`used_active_this_turn=false`、`trade_proposals_this_turn=0`、小偷/音樂家每回合旗標=false、`hospital_skip=false`。
4. **緊急貸款到期**：若 `emergency_loan` 存在且 `turns_taken >= due_turns_taken` → 付款管線付 `amount_due(345)`（reason=`emergency_loan`、involuntary=true、creditor=bank），清除貸款；事件 `EmergencyLoanDue`。若破產則淘汰，接續下一位玩家。
5. **拘留處理**：
   - **醫院**：`turns_left -= 1`。若 `<=0` → 清除拘留、事件 `Released{kind:\"hospital\", reason:\"served\"}`，phase=`waiting_roll`（正常行動）；若仍 >0 → `hospital_skip=true`，phase=`awaiting_action`，合法命令僅「能解除自己住院的主動技」（消防員）與 `end_turn`；不可擲骰、銀行以外的行動等。
   - **監獄/荒島**：phase=`waiting_roll`，合法命令僅逃脫相關（`roll_dice`、`pay_escape_fee`、`use_item(escape_pass)`、能解除拘留的主動技）與 `bank_loan`/`bank_repay`；不可 `end_turn`（除非已嘗試逃脫進入 afterward awaiting_action）。
   - 未拘留：phase=`waiting_roll`。
6. 事件 `TurnStarted{player_id, round_number, turn_count}`。

### 4.3 擲骰與移動（情況 A：正常擲骰）

在 `waiting_roll` 且未拘留、非醫院跳過時 `roll_dice{player_id}`：

1. 產生兩顆原始骰 1..6（`purpose:\"normal\"`）。
   - 占卜師主動 `advantage=true`：擲兩組取總和高者（平手取第一組）；消耗。
   - 幸運骰 `loaded_dice_active`：每顆 +1（上限 6）；消耗。
   - 攝影師目標減益 `move_penalty += 2`、音樂家自身減益 `move_penalty += 1`：最終 `total = max(1, dice_sum - move_penalty)`；消耗兩者。
   - 上述效果僅作用於 normal 擲骰，不用於逃脫擲骰。
2. 事件 `DiceRolled{player_id, dice:[a,b], total_move, raw_total, purpose:\"normal\"}`。計程車被動：原始骰總和 ≤5 → 得 $20（`PassiveTriggered` + `MoneyGained{reason:\"taxi_bonus\"}`）。
3. **雙骰**（最終兩顆骰值相同 `a==b`）：`consecutive_doubles += 1`。
   - 若達 3：不移動；送往監獄 `detained={kind:\"jail\",turns_left:2}`（消防員 −1 最低 1），事件 `Detained{kind:\"jail\", source:\"triple_doubles\"}`；`consecutive_doubles=0`；**立即執行 end_turn 流程**（不再詢問任何 decision）。
   - 否則：逐步移動（見下方 4.4）；抵達結算後若玩家存活、未被拘留/住院且未產生 pending → phase 回到 `waiting_roll`（可再擲或做其他行動；見 4.4 末）。
4. **非雙骰**：`consecutive_doubles=0`；逐步移動；結算完成後（存活未拘留、無 pending）phase=`awaiting_action`。

### 4.4 逐步移動與落點

- `move_steps(player_id, steps)`：沿棋盤 `next` 邊逐步移動，每步事件 `PawnStepped{player_id, from, to, step, total_steps}`；走到分岔格且尚有剩餘步數時建立 `fork_choice` pending（見 2.1），選路後繼續走完剩餘步數。
- 每步進入 idx 0（邊 35→0 或 47→0）：觸發過起點結算（6.1，含小偷被動瞬間？小偷被動於「移動經過對手位置」：每進入一格時檢查該格上是否有其他存活對手；若是小偷本人、目標為警察則跳過；每回合最多一次，偷 min(15, 對手現金)；事件 `PassiveTriggered{character:\"thief\"}` + `PaymentMade?` 用 `MoneyTransferred{from,to,amount,reason:\"thief_steal\"}`；若對手現金為 0 不觸發也不消耗次數。順序：先進入格→小偷檢查→若為起點(0)則發薪水；其實先後不影響，規格固定「先小偷、後起點薪水」）。敵人現金為 0 不偷。
- 走到最後一格 → 事件 `TileResolved{player_id, tile_index, tile_type}` → 依 4.5 結算。若卡片/移動造成連鎖移動或傳送，遞迴處理但每種 pending/卡片都要被解決才繼續。
- 落點結算後的回復：
  - 若玩家被淘汰 → 下一位（若遊戲結束則 finished）。
  - 若新入獄/住院（落到 Island/醫院或卡片）→ **立即結束回合**（跑 4.6 end_turn 流程，含清雙骰、倒數、換人）；醫院/島嶼等拘留回合數已設定好。
  - 若 pending 非 null → phase=`awaiting_decision`；解決後繼續完成同一落點（如機場→地產）。
  - 雙骰（本次為雙骰且未被第三雙骰送監、未入獄/住院）：phase=`waiting_roll`；此時合法命令＝`roll_dice` ＋所有 `awaiting_action` 命令（銀行、道具、主動、升級/交易/結束回合等）；若玩家執行任何非 `roll_dice` 命令，先將 phase 轉為 `awaiting_action`（放棄額外雙骰）再執行；pending 期間仍為 awaiting_decision。
  - 非雙骰：phase=`awaiting_action`。

### 4.5 落點結算（ResolveTile）

1. **property**：無主且未保護 → 提出 `buy_property` decision（3.2）。已擁有且為別人 → 租金（3.3）；若付款導致破產 → 破產流程（第 8 節）。自己的地 → 角色被動（攤主 +15、廚師 +20 等，見角色表）。音樂家打賞於此結算。
2. **start**：薪水已於步伐進入 0 時發放（起點落地不重複）；導遊/攝影師等設施被動不含 start；此格無基本效果。
3. **bank**：+$50 股息（`MoneyGained{reason:\"bank_dividend\"}`）；導遊 +25、攝影師 +35（facility）。
4. **airport**：導遊 +25、攝影師 +35；飛行員 +60 且機票免費。提出 pending `airport_flight`（決策者=當前玩家）：choice `{action:\"fly\", tile_index:t}`，t ∈ `[1,6,10,15,20,25]`，需現金 ≥60 或飛行員；或 `{action:\"skip\"}`。事件 `AirportFlightOffered`。fly：扣 60（自願付款，飛行員 0），事件 `PlayerFlew{from,to,fee}`；傳送到 t（不觸發過路薪水/小偷/中間格），事件 `TileResolved` → 結算該地產（可產生 `buy_property`）。skip：事件 `AirportFlightDeclined`。機場飛行落點只會是地產，不循環。
5. **merchant**：刷新 `merchant_stock` 每項為 2（事件 `MerchantStockRefreshed`、`MerchantVisited`）；導遊 +25、攝影師 +35。
6. **hospital**：設定 `detained={kind:\"hospital\",turns_left:2}`（消防員 −1 最低 1；已在醫院則不重複？若已在住院不會有此落點），位置保持 21，事件 `Detained`，立即結束回合。
7. **jail**：路過無效果（僅由卡片/效果送入才拘留並移到 16）。
8. **island**：`detained={kind:\"island\",turns_left:2}`（消防員 −1），事件 `Detained`，立即結束回合。
9. **tax**：付款 $100（reason=`tax`，involuntary=true，creditor=bank）走付款管線（防護盾/醫生防護/自動處分/破產）。事件 `TaxPaid`（由 PaymentMade 呈現；額外發 `TileEffect` 可省略，統一用 `PaymentMade{reason:\"tax\"}`）。
10. **rest**：無基本效果；飛行員 +60；導遊 +25（facility 含 rest）、攝影師 +35。
11. **chance / destiny**：抽牌結算（第 7 節）；可能產生 pending `card_choice` 或入獄/移動。

設施被動合計時可同時觸發多個（例如飛行員停機場：passive +60、機場 decision 仍開；導遊/攝影師停 airport 也得 facility 加成）。

### 4.6 拘留與逃脫

- 拘留玩家在回合開始 phase=`waiting_roll`（監獄/荒島）或醫院 skip 的 `awaiting_action`。
- 入獄/荒島原因：卡片、Island 格（落到 24）、第三雙骰；醫院：Hospital 格或卡片。消防員被動：所有 `turns_left` 設定時先 −1，最低 1（含卡片與落到格）。
- **監獄/荒島**（`waiting_roll`）可用：
  - `pay_escape_fee{player_id}`：需現金足夠（不允許自動處分；不足回 `insufficient_cash`）；保釋 $150、船費 $100；現金扣除（事件 `PaymentMade{reason:\"escape_fee\", involuntary:false}`）；清除拘留，事件 `EscapeSucceeded{via:\"pay\"}`、`Released{kind,reason:\"paid\"}`；phase 保持 `waiting_roll`，本回合可正常擲骰。
  - `use_item{item_id:\"escape_pass\"}`：消耗道具、清除拘留（醫院不可），事件 `EscapeSucceeded{via:\"item\"}`、`Released`；phase 保持 `waiting_roll` 可擲骰。
  - 可解除拘留的主動技（消防員）：清除拘留，事件 `EscapeSucceeded{via:\"skill\"}`、`Released`；phase→`waiting_roll` 可擲骰（醫院 skip 時同樣可用）。
  - `roll_dice{player_id}`：逃脫擲骰（purpose=\"escape\"，不受任何骰子/移動 buff、debuff 影響、不消耗它們）。雙骰 → 逃脫成功：清除拘留、事件 `EscapeSucceeded{via:\"dice\"}`、`Released{reason:\"escaped\"}`；非雙骰 → `turns_left -= 1`、事件 `EscapeFailed{turns_left}`；若 `turns_left <= 0` 清除拘留、`Released{reason:\"served\"}`。無論成敗，本回合不再移動也不能再擲骰：phase=`awaiting_action`。若已釋放（雙骰或 `turns_left` 歸零）→ 可正常行動/交易/銀行，最後 `end_turn`；若仍被拘留（失敗且 `turns_left>0`）→ 僅允許 `end_turn` 與銀行命令。
  - 拘留中不可 `end_turn`（尚未嘗試），逃脫擲骰後可 `end_turn`；不可用行動類技能/道具（除了 `roll_dice` 後的一般 awaiting_action 已釋放者）；銀行命令可用。拘留中 `use_item` 只允許 `escape_pass`；`use_active_skill` 只允許解除型。
- **醫院**：回合開始已扣 1 回合；若仍 `hospital_skip`，合法命令僅消防員解除技能與 `end_turn`。消防員解除 → 清拘留、`Released{reason:\"healed\"}`、`EscapeSucceeded?`（不需要）、phase=`waiting_roll`，本回合可正常行動。`end_turn` 不再扣住院次數。
- 解除拘留的玩家若返回到 waiting_roll，可正常 `roll_dice`（若由逃脫擲骰釋放則已在 awaiting_action，不可再 roll）。

### 4.7 結束回合（end_turn）

合法：`awaiting_action`（含雙骰後轉入或逃脫後）、雙骰等待 `waiting_roll`、醫院 skip；不可在 `pending != null`、拘留未逃脫、正常 `waiting_roll`（尚未擲骰）使用。

1. 若為醫院 skip：直接跳過倒數（已扣）。
2. 定時效果倒數（對當前玩家）：所有 `turns_left > 0` 且 `applied_turn < turn_count` 的計時效果 `turns_left -= 1`，歸零移除（地產暫時租金加成、區域加成、保護、移動減益、`active_blocked_turns`、`stall_bonus` 等）。施放當回合不扣。無主地產的保護（律師主動指定無主地）以施放者（caster）的回合倒數。
3. 主動冷卻：`active_cooldown = max(0, active_cooldown - 1)`（本回合使用所設定的冷卻也算一次，故 CD N 使用後需經 N−1 個完整自己回合，於第 N 個後續自己回合可再用）。
4. 重設 `consecutive_doubles = 0`。
5. 事件 `TurnEnded{player_id}`。
6. 檢查終局：存活 ≤1 → `GameFinished{winner_id, rankings, reason:\"last_player_standing\"}`；或剛完成第 60 回合最後一位存活玩家 → `reason:\"round_limit\"`（`round_number` 判斷：當 `round_number >= max_rounds` 且下一回合將回到第一位存活玩家時結束）。否則 TurnStart 下一位存活玩家（跳過淘汰者）。

---

## 5. 行動命令與合法時機

### 5.1 awaiting_action 命令表

| 命令 | 合法條件與效果 | 事件 |
|---|---|---|
| `upgrade_property{property_id}` | 自己擁有、`upgrade_unlocked=true`（D-035）、level<3、未抵押、非保護禁止升級、現金 ≥ 費用、未被拘留（正常 awaiting_action）。費用 `upgrade_cost`；建築師被動 ×0.8 四捨五入。自願付款不可自動處分；扣款後 level+=1。未解鎖回 `upgrade_locked`。 | `PropertyUpgraded` |
| `sell_building{property_id}` | 自己擁有、level≥1；level−1，得 `upgrade_cost×50%`。 | `BuildingSold` |
| `mortgage_property{property_id}` | 自己擁有、level==0、未抵押；得 `price×50%`，設 mortgaged=true。 | `PropertyMortgaged` |
| `redeem_property{property_id}` | 自己擁有、mortgaged=true、現金 ≥ `price×55%`；扣款、設 false。 | `PropertyRedeemed` |
| `bank_loan{amount}` | 任何自己回合 `waiting_roll`/`awaiting_action`、無 pending、非醫院 skip、未拘留也可（銀行命令隨時）。amount 正整數、≤ available_credit（公式見 6.3）。cash+=amount、debt+=amount。 | `BankLoanTaken` |
| `bank_repay{amount}` | 同上時機；0<amount≤min(cash,debt)；cash−=amount、debt−=amount。 | `BankRepaid` |
| `merchant_buy{item_id}` | `awaiting_action`、position==14（神秘商人）、未拘留、庫存>0、現金≥價格（自願，不可自動處分）、道具總數<4。扣款、庫存−1、加入道具。可連續多次。 | `ItemPurchased` |
| `use_item{item_id, params}` | 每回合最多一次（`used_item_this_turn=false`）；條件依第 9 節；部分道具有時機限制。 | `ItemUsed` + 效果事件 |
| `use_active_skill{params}` | 每回合最多一次、`active_cooldown==0`、`active_uses_left>0`、`active_blocked_turns==0`、未拘留（除消防員解除）；時機/參數依第 10 節。 | `ActiveSkillUsed` + 效果事件 |
| `propose_trade{...}` | `awaiting_action`、未拘留、`trade_proposals_this_turn==0`；詳 5.2。 | `TradeProposed` |
| `end_turn` | 4.7。 | `TurnEnded` |

- 自願消費（升級、贖回、商店、交易、還款、逃脫付款、機票）一律要求現金足夠，**不會**自動拆屋/抵押；現金不足回 `insufficient_cash`。
- `awaiting_decision` 時只接受對應決策者的 `resolve_decision`。
- 失敗命令不改變 state、不產生事件，回 `{ok:false,error:\"...\"}`。
- 穩定錯誤碼：`game_finished`、`unknown_command`、`not_your_turn`、`invalid_phase`、`pending_decision`、`no_pending_decision`、`wrong_decision_player`、`invalid_choice`、`decision_mismatch`、`insufficient_cash`、`insufficient_credit`、`invalid_property`、`not_owner`、`property_mortgaged`、`not_mortgaged`、`property_protected`、`property_has_building`、`max_level`、`no_building`、`item_not_owned`、`item_not_available`、`already_used_item`、`already_used_active`、`inventory_full`、`not_at_merchant`、`skill_on_cooldown`、`skill_no_uses`、`skill_blocked`、`skill_unavailable_here`、`invalid_target`、`invalid_params`、`not_detained`、`cannot_escape_hospital`、`cannot_end_turn`、`trade_invalid`、`no_pending_trade`、`emergency_loan_outstanding` 等（Muse 可增補但需列入 ARCHITECTURE）。

### 5.2 交易

- 提案：`{type:\"propose_trade\", target_id, offer:{cash, property_ids}, request:{cash, property_ids}}`。offer＝提案人給出的現金/地產；request＝提案人要求對方給出的現金/地產。
- 驗證：提案人=當前玩家、target 為其他存活玩家；現金為非負整數；offer.cash ≤ 提案人現金（提案時不扣款）；request.cash ≤ target 現金；property_ids 無重複、分屬正確一方、未抵押、未受保護（`protected_turns <= 0`）、level 不限；`trade_proposals_this_turn==0`（提案後設為 1）。
- 建立 pending：`{type:\"trade_offer\", decision_id, player_id:target_id, from_id:提案人, offer, request}`，phase=`awaiting_decision`。事件 `TradeProposed`。
- 回應：`resolve_decision{player_id:target_id, decision_id, choice:\"accept\"|\"decline\"}`（choice 也可為 `{decision:\"accept\"}`？規格統一字串 `\"accept\"`/`\"decline\"`）。
  - `decline`：事件 `TradeDeclined`、`TradeResolved{accepted:false}`；清 pending；phase 回到提案人的 `awaiting_action`（若提案人仍存活）。
  - `accept`：重新驗證雙方存活、地產所有權/未抵押/未受保護、現金足夠（offer.cash、request.cash）；若失效 → 視同 `decline` 且事件 `TradeResolved{accepted:false, reason:\"invalid\"}`。有效 → 交換現金與地產 owner_id（地產 level/永久加成/暫時狀態保留；`upgrade_unlocked` 重置為 false 由新地主再次抵達後解鎖（D-035）；成交後兩塊地產的 `protected` 不應存在因不可交易保護中；district boost 不受影響）；事件 `TradeResolved{accepted:true, from_id, target_id, ...}`。
- 交易後對雙方做 `debt > total_assets` 償付檢查（若有債務且資不抵債 → 破產至銀行，見第 8 節）；若破產影響當前玩家，流程需安全轉到下一存活玩家。
- AI 對 AI 的提案也走同一流程：AI 控制器負責呼叫 `resolve_decision`（決策者 target）模擬接受/拒絕。
- 破產與交易不觸發任何落點、租金、小偷。

---

## 6. 收入、付款、貸款

### 6.1 收入與過起點結算

- 統一收入 `gain(player, amount, reason)`：cash += amount；事件 `MoneyGained{player_id, amount, reason}`。無上限（除技能/卡片註明）。
- **過起點**（移動步伐由 35→0 或 47→0、或擲骰抵達 0）觸發 `PassPassStart` 結算（直接傳送/飛往/teleport 不觸發）：
  1. `lap_count += 1`（初始 0；每次過起點 +1，供占卜師每圈旗標比較）。
  2. 基本薪水 `base = 200`；若 `salary_double` 生效 → `base = 400` 並消耗；`cash += base`；事件 `SalaryCollected{player_id, base:200, amount:base, doubled:bool}`（MoneyGained 不重複發，SalaryCollected 即代表收入）。
  3. 角色加成（各自發 `PassiveTriggered` + `MoneyGained`）：
     - 投資客：`min(120, 12 × 擁有地產數)`（擁有即算，含抵押）
     - 農夫：`min(160, 20 × 擁有且 level≤1 的地產數)`
     - 郵差：+25
     - 銀行家：存款利息 `min(100, round_half_up(發薪前現金 × 0.05))`
  4. 債務利息：若 `debt > 0`：`rate = 0.05（銀行家）或 0.10`；`interest = round_half_up(debt × rate)`；`debt += interest`；事件 `InterestCharged{player_id, rate, interest, new_debt}`。若 `debt > total_assets` → 立即 `_bankrupt(player, -1, \"insolvent\")`（第 8 節）。
  5. 占卜師每圈旗標不需重置，靠 `lap_count` 比較。
- 其他收入：銀行股息 +50、計程車被動 +20、技能/卡片收入等各自處理。

### 6.2 統一付款管線 `pay(player_id, amount, reason, creditor_id=-1, involuntary=true)`

`involuntary=true`：rent、tax、card_loss、repair_fee、pay_each、emergency_loan。`involuntary=false`：保釋/船費、機票、商店、升級、贖回、還款、交易、逃脫等自願付款（呼叫前已檢查現金足夠，通常直接扣，不吃盾/醫生防護）。

流程：
1. `amount <= 0` → 完成。
2. 若 `involuntary` 且 `shield_active`：`saved = min(amount, 400)`；`amount -= saved`；消耗盾；事件 `ItemEffectTriggered{item_id:\"shield_token\", saved, player_id}`。若 amount==0 → 完成（仍需事件 `PaymentMade{amount:0, original_amount, reason}` 供呈現）。
3. 若 `cash >= amount`：扣現金；creditor 為玩家則 `cash += amount`；事件 `PaymentMade{from, to:creditor_id or -1, amount, original_amount, reason}`；完成。
4. 若 `involuntary` 且 `bankruptcy_protection_active` 且 `cash < amount`：消耗防護（`bankruptcy_protection_active=false`）；`paid = max(0, cash - 100)`；扣現金、creditor 收 paid；差額 absorbed；事件 `PassiveTriggered{player_id, character_id:\"doctor\", effect:\"bankruptcy_protection\", forgiven:amount-paid}` + `PaymentMade{amount:paid, original_amount:amount, absorbed:amount-paid, ...}`；不破產；完成。
5. 自動資產處分（依確定順序直到現金足夠或無資產可處分）：
   a. 賣建築：擁有且 level>0 的地產依 `tile_index` 升冪，每次降 1 級、得 `upgrade_cost×50%`；事件 `BuildingSold{forced:true,...}`。
   b. 抵押：擁有、level==0、未抵押的地產依 `tile_index` 升冪，得 `price×50%`、設 mortgaged=true；事件 `PropertyMortgaged{forced:true,...}`。
   （保護中的地產仍可被處分抵押/賣建築；不可被交易/收購。）
6. 再次 `cash >= amount` → 扣款給 creditor；事件 `PaymentMade`；完成。
7. 仍不足 → `_bankrupt(player_id, creditor_id, reason)`（第 8 節）；完成（玩家已淘汰）。

### 6.3 銀行貸款

- `total_assets = cash + Σ 地產市值`；地產市值：未抵押 `price + upgrade_cost×level`，抵押中 `round_half_up((price+upgrade_cost×level) × 0.5)`。
- `ratio = character==banker ? 0.5 : 0.4`；`available_credit = max(0, floor(total_assets × ratio) - debt)`。
- `bank_loan{amount}`：0<amount≤available_credit；cash+=amount、debt+=amount；事件 `BankLoanTaken{player_id, amount, debt, cash}`。
- `bank_repay{amount}`：0<amount≤min(cash,debt)；cash−=amount、debt−=amount；事件 `BankRepaid{...}`。還清 debt=0。
- debt 僅因貸款/利息增加；破產時消滅；交易不轉移 debt。

### 6.4 銀行家主動緊急貸款

- 使用時：+$300（`MoneyGained{reason:\"emergency_loan\", character:\"banker\"}`）；記錄 `emergency_loan={principal:300, amount_due:345, due_turns_taken: turns_taken+3}`；事件 `EmergencyLoanTaken`（或含於 `ActiveSkillUsed`）。未清時不可再用此技能（`emergency_loan_outstanding`）。
- 於 `turns_taken >= due_turns_taken` 的 TurnStart 付 $345（6.2：involuntary=true、reason=`emergency_loan`、creditor=bank），事件 `EmergencyLoanDue`；清除 `emergency_loan`。若付款後破產則淘汰。破產時 `emergency_loan` 一併清除。
- 淨資產計算扣除 `emergency_loan.amount_due`（若存在）。

---

## 7. 卡片（機會 / 命運）

### 7.1 牌堆與抽牌

- 機會 12 張、命運 12 張（資料在 `GodotProject/Data/cards.json`，文字欄僅 `title_key`/`desc_key`/選項 `title_key`）。每局開始各自 Fisher-Yates 洗牌（使用 session RNG）；`decks={chance:{draw_pile:[...], discard:[...]}, destiny:{...}}`。抽牌時若抽牌堆空，將 discard 洗牌為新抽牌堆（事件 `DeckReshuffled{deck}`）。
- 抽牌事件 `CardDrawn{player_id, deck, card_id}`。
- 處理順序：
  1. **占卜師被動**：若 `card.negative` 且玩家角色為 fortune_teller 且 `fortune_redo_used_lap != lap_count`：此卡進 discard（事件 `CardDiscarded{reason:\"fortune_redo\"}`），`fortune_redo_used_lap = lap_count`，再抽一張（**只重抽一次**）；重抽後不論正負直接進下一步。
  2. **幸運符**：若 `card.negative` 且 `lucky_charm_active`：消耗幸運符，卡進 discard，事件 `CardEffectNegated{source:\"lucky_charm\", card_id, player_id}`、`CardDiscarded{reason:\"lucky_charm\"}`；不執行效果，結束。
  3. 執行效果（7.2）；執行完成後卡片進 discard、事件 `CardResolved{player_id, deck, card_id, effect_type, details}`。`choice` 卡建立 pending `card_choice`（決策者=當前玩家，項目 `{options:[...], card_id, deck}`），待 `resolve_decision` 選擇後才執行並完成上述步驟。
- 所有卡片效果可能連鎖（例如移動到地產→購買 decision；送入醫院→立即結束回合）；Core 以 pending 鏈與流程旗標處理，確保不重複抽牌或漏結算。

### 7.2 效果型別

- `gain_money{amount}`：魔法師（card_gain +25%）→ `round_half_up(amount×1.25)`；`gain`（reason=`card`，附 card_id）。事件由 `CardResolved` + `MoneyGained` 呈現。
- `lose_money{amount}`：魔法師（card_loss −50%）→ `round_half_up(amount×0.5)`；付款管線 involuntary=true、reason=`card_loss`、creditor=bank。
- `move_forward{steps}`：以 `move_steps` 逐步前進並結算落點（可觸發過起點鈔票/小偷/購買/租金/拘留等）。若造成 pending（購買、卡牌等）需鏈式處理。移動完成且無 pending、未入獄/住院 → 流程回到 awaiting_action（若在雙骰獎勵中仍回 waiting_roll？規格統一：卡片移動後直接進入 awaiting_action 或依落點拘留結束回合；不保留額外雙骰）。
- `move_to_tile{tile_index}`：直接傳送（不領薪水、不觸發小偷）→ 結算落點（可連鎖）。目標若為機場會再開 airport_flight；目標為地產可購買。
- `go_to_jail`：移位置到 16、設 `detained={kind:\"jail\",turns_left:2}`（消防員 −1），事件 `PawnTeleported{reason:\"go_to_jail\"}`、`Detained{source:\"card\"}`；立即結束回合。
- `go_to_hospital`：移到 21、設 hospital 2（消防員 −1），事件 `PawnTeleported`、`Detained`；立即結束回合。
- `go_to_island`：移到 24、設 island 2（消防員 −1），事件 `PawnTeleported`、`Detained`；立即結束回合。
- `collect_from_each{amount}`：每位其他存活玩家付 `amount` 給抽卡者（依序付款管線 involuntary=true、reason=`card_toll`、creditor=抽卡者；魔法師收益 +25% 套用於每人實收基本額：`round_half_up(amount×1.25)`？規格：collect_from_each 的每人金額先套用魔法師 +25% 再收取）。
- `pay_each{amount}`：抽卡者付每位其他存活玩家 `amount`（每位各走付款管線 involuntary=true、reason=`card_split`、creditor=該玩家；魔法師損失 −50% 套用每人金額 `round_half_up(amount×0.5)`）；可能因此破產，後續玩家仍可收款？若抽卡者破產則破產流程後停止後續付款（文件化：依序支付，破產即停止並淘汰）。
- `repair_fee{per_level}`：總建築等級 `L = Σ 自己擁有地產的 level`；費用 `per_level × L`（水電師傅被動減半 → `round_half_up(×0.5)`；水電師傅 `repair_immune` 生效中 → 費用 0 並消耗；魔法師損失 −50% 亦作用（與水電乘法/加法？規格固定順序：先水電被動/免疫→魔法師 ×0.5→四捨五入）。付款管線 involuntary=true、reason=`repair_fee`、creditor=bank。若 L=0 則費用 0 無事件。
- `gain_item{item_id}`：`item_id` 為特定道具或 `\"random\"`（用 session RNG 從 6 種均勻抽）；若道具總數已 4 → 改為獲得 `$80`（`MoneyGained{reason:\"item_overflow\"}`）；否則加入道具、事件 `ItemAcquired{player_id,item_id,source:\"card\"}`。
- `choice{options:[{id, effect, title_key}]}`：pending `card_choice`：`resolve_decision` 的 choice 為 option id 字串；套用該 option 的 effect（可再遞迴效果型別，但不可再 choice），完成卡牌結算。
- 卡片負面判定 `card.negative` 為 true 者（lose_money、go_to_jail、go_to_island、go_to_hospital、repair_fee、pay_each 等）。choice 卡為非負面。

### 7.3 24 張卡表

**機會（chance，12 張）**

| id | 類型 | 參數 | negative | 說明（規格） |
|---|---|---|---|---|
| `chance_bank_dividend` | gain_money | 60 | false | 銀行派息 |
| `chance_street_performance` | gain_money | 40 | false | 街頭表演收入 |
| `chance_old_friend` | gain_money | 50 | false | 老朋友還錢 |
| `chance_charity` | lose_money | 50 | true | 慈善捐款 |
| `chance_tax_audit` | lose_money | 100 | true | 稅務審查 |
| `chance_court_summons` | go_to_jail | — | true | 法院傳票，入獄 2 回合 |
| `chance_shortcut` | move_forward | 3 | false | 抄近路前進 3 格 |
| `chance_detour` | move_forward | 2 | false | 改道前行 2 格 |
| `chance_house_repair` | repair_fee | 25 | true | 房屋維修，每建築等級 25 |
| `chance_dinner_split` | pay_each | 25 | true | 晚餐分攤：付每位對手 25 |
| `chance_mystery_gift` | gain_item | random | false | 神秘禮物：獲得隨機道具（滿 4 改 $80） |
| `chance_choice_tip` | choice | cash: gain_money 70；item: gain_item loaded_dice | false | 選擇：拿 $70 或獲得幸運骰 |

**命運（destiny，12 張）**

| id | 類型 | 參數 | negative | 說明（規格） |
|---|---|---|---|---|
| `destiny_payday` | gain_money | 100 | false | 額外獎金 |
| `destiny_found_wallet` | gain_money | 45 | false | 撿到錢包 |
| `destiny_community_award` | gain_money | 90 | false | 社區表揚 |
| `destiny_inheritance` | gain_money | 150 | false | 遠房遺產 |
| `destiny_poor_harvest` | lose_money | 80 | true | 投資失利 |
| `destiny_late_fee` | lose_money | 60 | true | 逾期罰款 |
| `destiny_shipwreck` | go_to_island | — | true | 船難荒島 2 回合 |
| `destiny_health_check` | go_to_hospital | — | true | 健康檢查住院 2 回合 |
| `destiny_road_repair` | repair_fee | 40 | true | 道路維修，每建築等級 40 |
| `destiny_street_fund` | pay_each | 30 | true | 街坊募款：付每位對手 30 |
| `destiny_lucky_detour` | move_forward | 4 | false | 幸運改道前進 4 格 |
| `destiny_choice_trip` | choice | travel: move_forward 5；stay: gain_money 40 | false | 選擇：前進 5 格或領 $40 |

（最終 JSON 由 Muse 建立，key 命名 `card.<id>.title` / `card.<id>.desc` / `card.<id>.choice.<opt>.title`。）

---

## 8. 貸款違約與破產

### 8.1 `_bankrupt(player_id, creditor_id, reason)`

觸發：付款管線步驟 7（現金+處分後仍不足）、過起點利息後 `debt > total_assets`、交易後償付能力檢查（`debt > total_assets`）、其他檢查點（貸款後不會，因現金與負債同增）。

1. 玩家設定 `eliminated=true`、關閉任何 pending（交易/卡牌選擇由呼叫端避免或一併清除）、清除 `detained`、`emergency_loan`、active buffs、道具（道具不轉移）、`shield_active` 等。
2. 若 creditor 為其他存活玩家：
   - 玩家現金 `cash` 全數轉給 creditor。
   - 賣出所有建築價值 `building_value = Σ round_half_up(upgrade_cost×level×0.5)`（即每級 50%）加入支付總額給 creditor；地產所有權全部轉給 creditor，`level=0`、`mortgaged=false`、清除暫時/永久租金加成？（規格：清除該地產 `temporary` 與 `rent_bonus_pct`、`protected`、owner-specific 效果；`rent_bonus_pct` 永久加成隨建築拆除重置 0），district boost 保留於 state 不變。
   - **律師被動「產權談判」**：若破產者角色為 lawyer 且 creditor 是玩家：對每塊被轉移地產，creditor 必須額外支付其**轉移前市值**（`price + upgrade_cost×level`）的 20%（四捨五入）作為強制收購成本，從 creditor 現金扣除並歸銀行（不給已破產的律師）；creditor 現金不足時扣至 0，不使其負債。事件 `PassiveTriggered{player_id:creditor, character:\"lawyer\", effect:\"forced_acquisition_surcharge\", amount:paid, waived:unpaid_total}`。creditor 為銀行時不適用。）
   - `debt` 消滅（銀行債務在破產中清除），`emergency_loan` 清除。
   - 事件 `PlayerBankrupt{player_id, creditor_id, reason, transferred_property_ids, cash_paid, building_value, surcharge}`。
3. 若 creditor 為銀行（-1）：
   - 玩家現金歸零；所有地產回到無主：`owner_id=-1`、`level=0`、`mortgaged=false`、清除加成/保護；`debt` 與 `emergency_loan` 清除。
   - 事件 `PlayerBankrupt{player_id, creditor_id:-1, reason, ...}`。
4. 玩家 `eliminated=true`、cash=0、debt=0、items=[]、properties 所有權已轉移/回無主；不可再被選為目標或成為 current player。
5. 檢查存活：若剩 1 人 → 立即 `GameFinished{winner_id, rankings, reason:\"last_player_standing\"}`，phase=`finished`；否則若淘汰的是當前玩家，流程跳至下一位存活玩家的 TurnStart（由呼叫端統一處理：所有造成破產的命令結束時執行 `_advance_if_current_eliminated()`）。回合上限剩餘排名依 net_worth 排序；被淘汰者排名在存活者之後（依淘汰順序，較早淘汰者較低；同一時間不可能同時淘汰）。
6. 排名 `rankings` 為玩家 id 由高到低，使用最終 net_worth（淘汰者現金/地產皆已轉移，net_worth 可能為 0 或負債已清 0）。

### 8.2 無力償還銀行債務（資不抵債）

- 任何交易/利息/還款/貸款流程後（以及過起點利息）檢查：存活玩家 `debt > total_assets` → `_bankrupt(player, -1, \"insolvent\")`。檢查需在所有 mutations 後執行，並避免重入（`eliminated` 後不再檢查）。
- 自願貸款不可能直接造成資不抵債（cash 與 debt 等額增加）；主要來自利息、卡片/付款導致資產減少與交易。
- 銀行貸款無擔保強制拍賣以外的機制；規格以本節為準。

---

## 9. 神秘商人與消耗品

- 落到神秘商人（14）：刷新 `merchant_stock`，6 種道具每種庫存 2（覆蓋為 2，不累加）。`merchant_buy` 只在 `awaiting_action` 且玩家 position==14、未拘留時可用；可連續買多次直到庫存/現金/背包滿。背包總容量 **4**（各道具堆疊合計；允許重複持有同種）。價格為固定售價，不可出售道具給商人。
- 每回合最多使用 1 次道具（`used_item_this_turn`）；道具使用後消耗（自動觸發型道具在啟動時已消耗，觸發不佔用當回合使用次數）。重複持有時 `item_id` 消耗 1 個。
- 「影響中」狀態不可重複啟動（`item_not_available`）：`loaded_dice_active`、`shield_active`、`salary_double`、`lucky_charm_active` 已為 true 時不能再使用同名道具。

| id | 規格名稱 | 售價 | 時機 | 效果 |
|---|---|---|---|---|
| `escape_pass` | 逃脫令 | 160 | `waiting_roll` 且被拘留 kind 為 jail/island | 消耗；清除拘留；事件 `ItemUsed`、`EscapeSucceeded{via:\"item\"}`、`Released`；之後 phase 保持 `waiting_roll` 可正常擲骰。醫院不可使用（`cannot_escape_hospital`）；未被拘留回 `not_detained`。 |
| `loaded_dice` | 幸運骰 | 120 | 自己回合 `waiting_roll`/`awaiting_action`，無 pending，非醫院 skip（拘留中不可） | 消耗；設 `loaded_dice_active=true`；下次 normal 擲骰每顆 +1（上限 6）後消耗；不作用於逃脫擲骰。 |
| `teleport_ticket` | 傳送券 | 150 | `awaiting_action`，未拘留，非醫院 skip | 參數 `tile_index` 必須為 18 個地產格之一；消耗；直接移動到該格（不領過起點薪水、不觸發小偷/中間格），事件 `PawnTeleported{reason:\"teleport_ticket\"}`、`ItemUsed` → 以一般 `ResolveTile` 結算（可購買/收租/角色被動、產生 pending）。 |
| `shield_token` | 防護盾 | 140 | 自己回合 `waiting_roll`/`awaiting_action`，無 pending，非醫院 skip（拘留中不可） | 消耗；設 `shield_active=true`；下次**非自願付款**減免 `min(amount, 400)`（付款管線步驟 2），觸發時事件 `ItemEffectTriggered` 並消耗狀態。 |
| `salary_coupon` | 加倍薪水券 | 130 | 同上 | 消耗；設 `salary_double=true`；下次過起點基本薪水 200→400，觸發後消耗。 |
| `lucky_charm` | 幸運符 | 110 | 同上 | 消耗；設 `lucky_charm_active=true`；下次抽到負面卡自動抵銷（第 7.1 節），觸發後消耗。 |

- 使用道具事件：`ItemUsed{player_id, item_id, params, remaining_count}`（`used_item_this_turn=true`），效果事件依上述順序在同一次 `execute` 的 events 陣列中回傳。失敗（條件不符）不扣道具、不設旗標。
- 逃脫令在 `waiting_roll` 使用時屬於該回合唯一的道具使用；逃脫後仍可正常擲骰。

---

## 10. 24 位角色

通用：被動自動生效；主動每回合最多一次、需 `active_cooldown==0`、`active_uses_left>0`、`active_blocked_turns==0`、未處於醫院 skip、參數合法。使用後 `active_uses_left-=1`、`active_cooldown = CD`（駭客被動：`max(3, CD-1)`）。冷卻於每個自己回合結束時 −1（施放當回合也算一次，故 CD5 使用後可於第 5 個後續自己回合再使用）。時機欄定義：
- **行動**：`awaiting_action`、未拘留（含雙骰後轉入行動時）。
- **待骰/行動**：自己回合 `waiting_roll` 或 `awaiting_action`，無 pending、非醫院 skip、未拘留（銀行家例外：拘留中可用）。
- **待骰移動**：僅 `waiting_roll`、未拘留、非醫院 skip；取代本回合擲骰（使用後直接結算移動，進入 `awaiting_action` 或依落點拘留結束）。
- **逃脫**：僅在被拘留（jail/island 的 `waiting_roll` 或 hospital skip 的 `awaiting_action`）時；解除後轉 `waiting_roll`。

| # | id | 角色（規格） | 被動 | 主動（名稱：效果；時機；CD/次數） |
|---|---|---|---|---|
| 1 | `agent` | 房仲 | 購買地產價格 −10%（`round_half_up(price×0.9)`）。 | 佣金結算：得 `min(200, 25 × 擁有地產數)`；行動；CD4/3。 |
| 2 | `banker` | 銀行家 | 貸款額度比例 50%、銀行貸款利率 5%；過起點另得存款利息 `min(100, round_half_up(現金×0.05))`。 | 緊急貸款：得 $300，3 個自己回合後（`turns_taken+3` 的回合開始）付 $345；未清時不可再用；待骰/行動（拘留中亦可用）；CD7/2。 |
| 3 | `vendor` | 夜市攤主 | 停在自己的地產或特殊格（非地產且 idx≠0，含角落/設施）得 $15。 | 攤位特調：3 回合內對手停自己的地產額外 +$25（定額租金加成）；行動；CD4/3。 |
| 4 | `investor` | 投資客 | 過起點得 `min(120, 12 × 擁有地產數)`。 | 區域炒作：指定 `district_id`，3 回合內該區所有地產租金 +40%（含自己）；行動；CD6/3。 |
| 5 | `architect` | 建築師 | 升級費用 ×0.8（四捨五入）。 | 免費藍圖：指定自己擁有的地產免費升 1 級（需 `upgrade_unlocked=true`、level<3、未抵押、不被保護；與一般升級同一把鎖，D-035）；行動；CD6/3。 |
| 6 | `plumber` | 水電師傅 | 維修類費用（repair_fee）×0.5（四捨五入）。 | 管線專家：得 `min(200, 20 × 總建築等級)`，並使下次維修費免疫（消耗，費用視為 0）；行動；CD5/3。 |
| 7 | `farmer` | 農夫 | 過起點得 `min(160, 20 × 擁有且 level≤1 的地產數)`。 | 收成：得 `min(200, 25 × 擁有且 level≤1 的地產數)`；行動；CD5/3。 |
| 8 | `designer` | 室內設計師 | 自己 level 2 或 3 的地產租金 +15%。 | 空間改造：指定自己擁有的地產，永久 `rent_bonus_pct += 20`（每塊限一次，已加過不可再選）；行動；CD6/3。 |
| 9 | `pilot` | 飛行員 | 停在 airport 或 rest 得 $60；機場飛行免機票（$0）。 | 自由航線：免費飛往任一 18 地產格並結算落點（不領薪水、不觸發小偷；可產生購買 decision）；待骰移動（參數 `tile_index`）；CD7/2。 |
| 10 | `taxi_driver` | 計程車司機 | normal 擲骰原始總和 ≤5 得 $20。 | 抄近路：指定 `steps` 1–3，逐步前進並結算落點（可觸發過起點薪水/小偷/購買等；不擲骰、不算雙骰）；待骰移動；CD4/3。 |
| 11 | `postman` | 郵差 | 過起點額外 $25；停在特殊格（非地產且 idx≠0）得 $10。 | 快遞獎金：得 $90；行動；CD5/3。 |
| 12 | `tour_guide` | 導遊 | 停在設施格（`[5,8,14,21,29]`）得 $25；支付租金 −10%（租金公式乘法減免）。 | 帶團：前進至前方最近的設施格（循環，不含當前格；途中可觸發過起點薪水/小偷），結算落點（可能開啟機場/商人/醫院等）；待骰移動；CD6/3。 |
| 13 | `chef` | 廚師 | 停在自己的地產得 $20。 | 私房料理：3 回合內對手停自己的地產額外 +$30（定額租金加成）；行動；CD6/3。 |
| 14 | `musician` | 街頭音樂家 | 停在對手擁有的地產時獲銀行打賞 $10（每回合一次；地主被拘留免租仍觸發；自己地主不觸發）。 | 街頭演出：每位其他存活玩家付 $25 給自己（依序付款管線 involuntary=true、reason=`performance`、creditor=自己；破產者即淘汰），自己下次 normal 擲骰移動 −1（下限 1）；行動；CD5/3。 |
| 15 | `photographer` | 攝影師 | 停在設施格得 $35。 | 快門：指定對手，其下次 normal 擲骰移動 −2（下限 1，可與音樂家減益疊加）；行動；CD6/3。警察免疫。 |
| 16 | `painter` | 畫家 | 自己擁有的地產租金 +10%。 | 傑作：指定自己擁有的地產，3 回合內租金 +50% 且不可被收購（不可交易/強制轉移；仍可購買? 已有主；不禁止升級/抵押/賣屋）；行動；CD6/3。 |
| 17 | `firefighter` | 消防員 | 所有入獄/荒島/住院天數 −1，最低 1（含卡片與落到格）。 | 搶救：解除自己的拘留或住院（jail/island 的 waiting_roll 或 hospital skip）；逃脫；CD5/3。 |
| 18 | `doctor` | 醫生 | 應付租金（減免前）> 付款前現金 30% 時，該次租金再 ×0.8（四捨五入）。 | 急診保險：設 `bankruptcy_protection_active=true`；下次非自願付款現金不足時觸發，保留 $100 現金、不處分資產、差額吸收不破產（付款管線步驟 4）；待骰/行動；CD7/2。 |
| 19 | `police` | 警察 | 免疫小偷被動、小偷主動、駭客主動、攝影師主動的干擾。 | 封鎖：指定對手，其下一回合不能使用主動技能（`active_blocked_turns=1`，目標回合結束清除）；行動；CD6/3。 |
| 20 | `lawyer` | 律師 | 產權談判：其破產時地產強制轉移給債權人玩家，債權人須額外支付每塊轉移前市值 20% 給銀行（現金不足扣至 0，不負債）；債權人為銀行不適用。 | 假處分：指定任一地產（自己的或無主的），3 回合內不可購買、不可交易/收購、不可升級；行動；CD6/3。 |
| 21 | `magician` | 魔術師 | 卡片金錢收益 +25%、卡片金錢損失 −50%（0.5 四捨五入；套用於 gain_money/lose_money/collect_from_each/pay_each/repair_fee）。 | 瞬間交換：指定另一存活且雙方皆未被拘留（含住院）的玩家，交換兩者位置（不結算落點、不發薪水、不觸發小偷）；行動；CD6/3。 |
| 22 | `fortune_teller` | 占卜師 | 每圈一次（`fortune_redo_used_lap != lap_count`）：抽到負面卡自動丟棄並重抽一張（只重抽一次）。 | 預知：下次 normal 擲骰優勢（擲兩組取總和高，平手取第一組）；待骰/行動；CD5/3。 |
| 23 | `hacker` | 駭客 | 自己主動技能冷卻 −1（最低 3）。 | 入侵：指定對手，其 `active_cooldown += 2`（實質額外等待 2 個自己回合）；行動；CD6/3。警察免疫。 |
| 24 | `thief` | 小偷 | 移動經過（進入）對手位置的格時（每回合一次），偷該對手 `min(15, 對手現金)`；只偷第一位現金>0 的非警察對手；以 `MoneyTransferred{from,to,amount,reason:\"thief_steal\"}` 呈現；對手現金 0 則略過。 | 扒手：指定對手，隨機（session RNG）偷 1 個道具；目標需有道具且非警察，自己背包總數 <4；事件 `ItemStolen`（加 `ItemAcquired` 呈現獲得）；行動；CD6/3。 |

### 10.1 技能參數與合法性

- `use_active_skill{params}` 的 `params` 欄位：
  - `agent`、`banker`、`vendor`、`plumber`、`farmer`、`postman`、`musician`、`doctor`、`firefighter`：無參數（`{}`）。
  - `investor`：`{district_id}` ∈ 六區。
  - `architect`、`designer`、`painter`：`{property_id}`（自己擁有的地產；architect 需可升級；designer 需未永久加成；painter 不需其他）。
  - `pilot`、`teleport_ticket`：`{tile_index}` ∈ 18 個地產格。
  - `taxi_driver`：`{steps}` ∈ {1,2,3}。
  - `photographer`、`police`、`hacker`、`thief`、`magician`：`{target_player_id}`（存活對手，非自己；thief 需目標有道具且自己未滿；magician 雙方未拘留；photographer/police/hacker 目標不可為警察）。
  - `lawyer`：`{property_id}`（任一 18 地產，自己的或無主的；已有 `protected_turns>0` 亦可覆蓋刷新？規格：可指定任何地產，刷新保護為 3 回合并設定 `protected_blocks_upgrade=true`；若指定自己的地產則保護期間也不能升級/交易，可接受）。
  - `tour_guide`：無參數，自動選前方最近設施格。
- 所有 timed 效果建立時記錄 `applied_turn = turn_count`，於受影響玩家（若無主則施放者）回合結束時當 `turn_count > applied_turn` 才倒數。多個效果同時存在時 `<效果類型>.turns_left` 各自倒數或合併取最新：規格採「後套用覆蓋前次同類效果」：攤主/廚師 stall bonus（各自獨立，不同角色才會有；同一玩家一次）；投資客 district_boost（同區覆蓋為 3）；攝影師/音樂家 move_penalty 各為獨立計數（`photo_penalty`、`musician_penalty`）；律師/畫家 property protection（`protected_turns` 覆蓋為 3，`protected_blocks_upgrade` 依最新套用者設定）。

---

## 11. 新遊戲設定與預設參數（`Data/config.json`）

| 參數 | 預設 | 說明 |
|---|---|---|
| `schema_version` | 1 | 存檔/資料版本 |
| `min_players` / `max_players` | 2 / 4 | 玩家數 |
| `starting_cash` | 1500 | 起始現金 |
| `salary` | 200 | 過起點基本薪水 |
| `max_rounds` | 60 | 回合上限 |
| `tax_amount` | 100 | 稅務局 |
| `bank_dividend` | 50 | 銀行格股息 |
| `jail_turns` / `jail_bail` | 2 / 150 | 監獄 |
| `island_turns` / `island_fee` | 2 / 100 | 荒島 |
| `hospital_turns` | 2 | 醫院 |
| `airport_fee` | 60 | 機場機票 |
| `loan_ratio_default` / `loan_ratio_banker` | 0.4 / 0.5 | 貸款額度比例 |
| `loan_rate_default` / `loan_rate_banker` | 0.1 / 0.05 | 貸款利率/圈 |
| `banker_savings_rate` / `banker_savings_cap` | 0.05 / 100 | 銀行家存款利息 |
| `emergency_loan_principal` / `emergency_loan_due` / `emergency_loan_turns` | 300 / 345 / 3 | 銀行家緊急貸款 |
| `full_district_bonus_pct` | 50 | 整區加成 |
| `mortgage_rate` / `redeem_rate` / `building_sell_rate` | 0.5 / 0.55 / 0.5 | 地產財務 |
| `inventory_capacity` | 4 | 道具上限 |
| `merchant_stock_per_item` | 2 | 商人刷新庫存 |
| `shield_cap` | 400 | 防護盾上限 |
| `default_character` | `agent` | 新遊戲預設人類角色 |

- 新遊戲命令由 Presentation 的 App 呼叫 `GameSession.new(config, data)`；`config` 欄位：`player_count`、`human_index=0`、`character_ids`（長度=player_count 的 Array[String] 或 int 1..24，正規化為字串 id）、`difficulty`（`easy`/`normal`/`hard`，每位 AI 共用或可選陣列；初始版本共用）、`seed`（int，未提供由 RandomNumberGenerator 產生並存入 state.seed）。無效 config 需回傳明確錯誤或拋出可測試的錯誤（由 `validate_config` 檢查）。
- 玩家初始化：id 0..N-1、`is_human = (id == human_index)`（本模式僅 id 0）、`cash=starting_cash`、`position=0`、`debt=0`、`items=[]`、`detained=null`、`active_cooldown=0`、`active_uses_left=active_uses`、`used_item_this_turn=false`、`used_active_this_turn=false`、`statuses` 依角色能力初始化（`bankruptcy_protection_active=false`、`advantage=false`、`shield_active=false`、`salary_double=false`、`lucky_charm_active=false`、`loaded_dice_active=false`、`repair_immune=false`、`photo_penalty=0`、`musician_penalty=0`、`active_blocked_turns=0`、`stall_bonus_turns=0`、`stall_bonus_amount=0`、`fortune_redo_used_lap=-1`、`turns_taken=0`、`emergency_loan=null`、`eliminated=false`、`last_tax...` 等）。
- 地產初始化：key 為 property_id（使用 `\"prop_<tile_index>\"` 或 tile_index 字串；規格採 `property_id = str(tile_index)` 或資料檔 id，Muse 於 ARCHITECTURE 定案，兩者擇一且全專案一致；本文以 tile_index 指涉，如 `\"1\"`）。狀態：`owner_id=-1`、`level=0`、`mortgaged=false`、`rent_bonus_pct=0`、`temporary_rent_bonus_pct=0`、`temporary_rent_turns=0`、`protected_turns=0`、`protected_blocks_upgrade=false`、`rent_boosted=false`。
- 遊戲開始事件：`GameStarted{seed, players:[...], ...}` → 第一位玩家 TurnStart。
- 回合開始次序：玩家 id 0 → 1 → ... → N-1 循環，跳過淘汰者。

## 12. AI、模擬與呈現需求（摘要；詳見 ARCHITECTURE / TEST_PLAN）

- AI 只透過 `session.get_legal_commands(player_id)`、`session.state` 與 `session.execute` 互動；不得直接修改 state；不得選非法命令；不得依賴非決定性隨機（可用 session-derived 決定性計算）。
- AI 必須處理：一般回合（roll/移動技能/行動序列/end_turn）、購買取捨、機場選擇、卡片選擇、交易提案與回應、道具購買與使用、主動技能與參數、拘留逃脫（付費/道具/技能/擲骰）、銀行借還款。
- 呈現只讀 state 與 events；中文/英文/日文文字僅存於 Localization 表；所有 UI 操作產生對應命令；動畫播放不阻塞核心（核心可一次 execute 回傳多事件，Presentation 以佇列演出，演出期間鎖 UI 輸入或允許略過）。
- 模擬 1,000 場與核心測試為出貨門檻；效能、截圖、實際桌面執行紀錄列入驗收報告。

