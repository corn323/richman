# Richman 最終規則集＋互動清單＋Phase 1~3 任務與驗收條件

> 日期：2026-11-04
> 依據：GOAL.md（Phase 1/2/3 完整需求）、docs/AUDIT.md（現況缺口）、Core 現有 API（`GameSession`、`GameCommand`、`GameEvent`、`GameState`、`TurnStage`、`PendingDecision`、`LegalCommands`）。
> 讀者：rm-core-dev（Phase 1 實作）、rm-godot-ui（Phase 2/3 實作）、rm-qa-ops（驗證）、rm-architect（審查）。
> 慣例：規則與事件代碼、欄位名稱一律英文；說明文字繁體中文；卡面/事件文字一律用代碼，不寫死文案。

---

## 1. 最終規則集（明確到可實作）

### 1.0 共通約定

- **權威來源**：`Richman.Core`。Presentation 只呈現狀態與事件，不自行計算規則。
- **命令模式**：`GameSession.Execute(GameCommand) → CommandResult`。失敗時 `Succeeded=false`、`ErrorCode` 為明確錯誤碼、**不產生任何事件、不改變任何狀態**。
- **事件模式**：每次成功的 `Execute` 產生有序 `GameEvent` 序列（`CommandResult.Events`）。事件只帶結構化資料（id/數字/enum），不帶顯示字串。
- **回合狀態機兩層**：
  - `TurnPhase`（對外，4 態，語意與時機不可變，黃金雜湊依賴）：`AwaitingRoll → AwaitingAction → AwaitingEndTurn → Finished`。
  - `TurnStage`（事件敘事，8 階段，已存在於 `Events/GameEvent.cs`）：`TurnStart → PreRoll → Roll → Move → Land → ResolveTile → PostAction → TurnEnd`。
- **隨機**：所有亂數走 `IGameRandom`（`SeededRandom`），由呼叫端注入；禁止 `Environment.TickCount` fallback（AUDIT T-4 B1）。
- **金額**：整數。除法一律無條件捨去（`Math.Floor`），贖回利息無條件進位（`Math.Ceiling`）。
- **錯誤碼**：見 §1.16 總表。新增錯誤碼只能純新增，不得改變既有數值。

---

### 1.1 回合狀態機（RollDice → Move → ResolveTile → Decision → EndTurn）

**流程**

1. `TurnStart`：觸發 `ITurnHook.OnTurnStart`。若玩家 `DetainedTurnsRemaining > 0`（監獄/醫院）→ 進入 §1.10 流程，**不進入 PreRoll**。
2. `PreRoll`：觸發 `ITurnHook.OnPreRoll`。檢查可擲骰（監獄中需先脫逃或付保釋，見 §1.10）。
3. `Roll`：`RollDiceCommand` → `DiceRolled { first, second, total, purpose }`。
4. **同點判定**（§1.2）：`First == Second` → `ConsecutiveDoubles++`，否則歸零。`ConsecutiveDoubles == 3` → 不移動，直接入獄（`PlayerDetained { reason = ThreeDoubles }`），跳到 `TurnEnd`。
5. `Move`：依點數逐格移動（`MovementResolver`）。每格 `PawnStepped { tileIndex, tileId }`；經過/停在起點 → `SalaryCollected`（§1.7）；機場 → `PlayerTeleported`（不給薪）。
6. `Land`：`PawnLanded { tileIndex, tileId }`。
7. `ResolveTile`：依格子類型結算（§1.7–§1.12）。若產生決策 → `DecisionRequested`，`Phase = AwaitingAction`，等待 `ResolveDecisionCommand`。
8. `PostAction`：決策解決（`DecisionResolved`）後：
   - 若同點、未入獄、未破產、未被送入監獄 → 回到 `PreRoll`（再擲，§1.2）。
   - 否則 `Phase = AwaitingEndTurn`。
9. `TurnEnd`：`EndTurnCommand` → `TurnEnded`；檢查勝利（§1.14）；換下一位 Active 玩家；`TurnNumber++`（每換人 +1，語意維持現狀，見 §4 決策點 6）。

**邊界條件**

- 動畫進行中（Presentation busy）由 Presentation 擋重複送出；Core 不感知動畫。
- 任何階段送出不符 `Phase` 的命令 → `InvalidPhase`。
- 非當前玩家送出命令 → `WrongTurn`（`RespondTradeCommand` 例外：目標玩家可隨時回應，見 §1.13）。
- 破產玩家送出任何命令 → `PlayerEliminated`。
- 遊戲結束後送出任何命令 → `GameFinished`。

**錯誤碼**：`InvalidPhase`、`WrongTurn`、`PlayerEliminated`、`GameFinished`（皆已存在）。

---

### 1.2 雙骰與同點再擲、三次同點入獄

**規則**

- `DiceResult.First`、`DiceResult.Second` ∈ [1, 6]。
- 同點（`First == Second`）且玩家未被拘留：
  - `PlayerState.ConsecutiveDoubles`（新增欄位，`internal set`）+1。
  - 移動結算完成後，若未破產、未入獄、未被卡牌拘留 → 可再擲一次（`Phase` 回到 `AwaitingRoll`，`TurnStage = PreRoll`）。
  - 再擲不限於一次，但**連續第三次同點**：擲骰後**不移動**，直接入獄（`Detain(reason: "ThreeDoubles", turns: 3)`），`ConsecutiveDoubles` 歸零，`PlayerDetained { reason = ThreeDoubles }`。
- 非同點：`ConsecutiveDoubles = 0`。
- 監獄脫逃的同點（`DiceRollPurpose.PrisonEscape`）**不計入** `ConsecutiveDoubles`，也不觸發再擲。
- 醫院中不能擲骰（跳過回合，§1.10）。

**邊界條件**

- 同點再擲後停在稅金格付不起 → 破產，不再擲。
- 同點再擲後被命運卡送入監獄 → 不再擲。
- 同點再擲後停在無主地產並購買 → 購買後仍可再擲（購買是 PostAction 的一部分）。
- 同點再擲後停在免費停車格 → 領獎後仍可再擲。
- 一回合最多擲 3 次（第三次同點即入獄）。

**錯誤碼**：無新增（狀態機自然處理）。在 `AwaitingAction` 送 `RollDiceCommand` → `InvalidPhase`。

**測試要點**：同點再擲、非同點歸零、三次同點入獄且不移動、監獄同點不計數、同點後破產不再擲。

---

### 1.3 同區域壟斷租金加成

**規則**（已實作，明文化＋補事件）

- 玩家擁有某 `districtId` 的**全部**地產（`GetDistrictPropertyCount(districtId) > 1` 且 `OwnsCompleteDistrict`）→ 該區域所有地產租金 × `(1 + CompleteDistrictRentBonusPercent / 100)`，預設 **+50%**。
- 首次集齊瞬間：一次性獎勵 `CompleteDistrictReward`（預設 **$120**），`TryMarkDistrictRewardPaid` 防重複發放。
- **抵押中的地產計入壟斷**（所有權未變），但抵押中的地產租金 = 0（§1.6）。
- 交易獲得地產**觸發**壟斷檢查（集齊就是集齊）；失去地產則失去壟斷加成（已發放的獎勵不追回）。
- 賣建築不影響壟斷。

**需補**

- 事件 `DistrictMonopolyAchieved { playerId, districtId }`（目前只有 `MoneyChanged(DistrictReward)`）。
- 查詢 API：`GameState.GetDistrictOwnership(districtId) → (ownedCount, totalCount, isMonopoly)`，供 UI 顯示壟斷進度與特效。

**邊界條件**

- 區域只有 1 塊地產 → 不觸發壟斷獎勵（現有程式碼已判斷 `> 1`）。
- 集齊後又失去一塊 → 加成立即失效；再集齊 → 加成恢復，但 `CompleteDistrictReward` **不再重複發放**（`TryMarkDistrictRewardPaid` 已記錄）。

**錯誤碼**：無。

---

### 1.4 均勻建造

**規則**（新增）

- 同一 `districtId` 內，任一地產的 `UpgradeLevel` 不得超過該區域內**最低等級 + 1**。
- 升級前檢查：`target.UpgradeLevel < districtMinLevel + 1`，否則拒絕。
- **均勻拆除**（賣建築，§1.5）：賣建築時，目標地產等級必須 == 區域內**最高等級**，否則拒絕。
- 區域內只有一塊地產 → 無限制。
- 抵押中的地產等級仍計入最低/最高計算（它還是你的）。
- 新買的 Lv0 地產會拉低區域最低等級 → 可能暫時不能升級其他地產，直到補齊。

**錯誤碼**：`UnevenBuilding`（升級違反）、`UnevenBuildingSale`（賣建築違反）。

**測試要點**：跨區域不受限、新買 Lv0 後不能升級 Lv2、賣建築必須先賣最高級、抵押中地產計入計算。

---

### 1.5 升級／賣建築

**升級**（已實作，補均勻建造）

- 命令：`UpgradePropertyCommand(playerId, propertyId?)`（`propertyId` 空＝目前格，相容語法糖）。
- 條件：擁有該地產、**未抵押**、`UpgradeLevel < rentLevels.Length - 1`（目前 Lv0–Lv3）、現金 ≥ `UpgradeCost`、均勻建造（§1.4）。
- 效果：`Money -= UpgradeCost`；`UpgradeLevel++`；`PropertyUpgraded { playerId, propertyId, newLevel, cost }`。
- **起點獎勵升級**（現有行為，明文化）：經過起點時，若玩家擁有至少一塊未滿級且未抵押的地產，可選擇**免費升級一塊**（不付 `UpgradeCost`）。`CanUpgradeOwnedProperty` 為 true 時，`PendingDecision` 提供 `upgrade` 選項（cost = 0）。

**賣建築**（新增）

- 命令：`SellBuildingCommand(playerId, propertyId)`。
- 條件：擁有該地產、`UpgradeLevel > 0`、均勻拆除（§1.4）。
- 效果：`UpgradeLevel--`；`Money += UpgradeCost / 2`（無條件捨去）；`PropertyBuildingSold { playerId, propertyId, newLevel, refund }`。
- 用途：破產前籌錢（§1.14 自動變賣）、主動調整。
- 抵押中的地產必然無建築（§1.6 抵押需 Lv0），故「抵押中賣建築」不適用。

**錯誤碼**：`PropertyAlreadyMaxLevel`（已有）、`UnevenBuilding`、`UnevenBuildingSale`、`PropertyMortgaged`（抵押中不能升級）。

---

### 1.6 抵押與贖回

**抵押**（新增）

- 命令：`MortgagePropertyCommand(playerId, propertyId)`。
- 條件：擁有該地產、未抵押、**`UpgradeLevel == 0`**（有建築必須先賣建築）。
- 效果：`IsMortgaged = true`；`Money += PurchasePrice × 20%`（抵押金，無條件捨去 — **2026-11-04 R5 平衡裁定改為 20%**，原 50% 偏離本節，以 DECISIONS.md 為準）；`PropertyMortgaged { playerId, propertyId, mortgageValue }`。
- 抵押中：
  - 租金 = 0（停在該地產不收租）。
  - 不能升級（`PropertyMortgaged`）。
  - 計入壟斷（§1.3）。
  - 可以交易（受讓方繼承抵押狀態與贖回義務）。
  - 可以被破產移交（§1.14）。

**贖回**（新增）

- 命令：`RedeemPropertyCommand(playerId, propertyId)`。
- 條件：擁有該地產、已抵押、現金 ≥ 贖回金。
- 贖回金 = `mortgageValue + ceil(mortgageValue × 0.1)`（10% 利息，無條件進位）。
- 效果：`IsMortgaged = false`；`Money -= redeemCost`；`PropertyRedeemed { playerId, propertyId, redeemCost }`。

**錯誤碼**：`PropertyMortgaged`（對已抵押地產再抵押/升級）、`NotMortgaged`（贖回未抵押地產）、`NotEnoughToRedeem`、`BuildingOnMortgagedProperty`（有建築不能抵押）。

**測試要點**：抵押金計算、贖回金含 10% 利息進位、抵押中租金為 0、有建築不能抵押、交易繼承抵押。

---

### 1.7 過起點薪水

**規則**（已實作，明文化）

- 經過或停在起點 → `SalaryCollected { playerId, amount = StartBonus }`（預設 **$200**）。
- 同一次移動只給一次（經過＋停在起點不重複）。
- 從監獄/醫院出來後的第一次移動經過起點 → 給薪。
- **機場傳送不給薪**（傳送不是移動）。
- 卡牌「前進到起點」→ 給薪（卡牌資料 `grantsSalary: true`，§1.11）。
- 一回合內多次移動（同點再擲）各自給薪。

**邊界條件**

- 起點格本身是 `PassThroughTriggerKind.GrantStartSalary`；任何格都可結構上掛 pass-through 觸發（Phase 3 Effect 接手）。

**錯誤碼**：無。

---

### 1.8 稅金格

**規則**（已實作，明文化）

- 停在稅金格 → 自動支付給銀行；`MoneyChanged { reason = Tax }`。稅金分兩種格子類型：
  - **所得稅（Income Tax）**：固定 **$100**
  - **奢侈稅（Luxury Tax）**：固定 **$150**
  - 實作建議：`BoardTileDefinition` 以 `TaxKind`（`Income` / `Luxury`）區分，或以兩個 `BoardTileType` 值；金額由 mode config 提供（預設值如上）。
- 稅金**注入免費停車池**（§1.9）。
- 現金不足 → 破產流程（§1.14），稅金視為欠銀行。
- 稅金格種類：**分所得稅與奢侈稅兩種**（2026-11-04 使用者定案，決策點 7 關閉）。所得稅固定 $100；奢侈稅固定 $150；皆為固定值，暫不做比例稅。兩者都注入免費停車池。

**錯誤碼**：無（自動結算）。

---

### 1.9 免費停車

**規則**（新增）

- 新增 `BoardTileType.FreeParking`（或 `Special` + `effectAmount`，建議新增 enum 值）。
- **免費停車池**（`GameState.FreeParkingJackpot`，初始 0）：所有「進入銀行」的錢注入：
  - 稅金（§1.8）
  - 卡牌罰款（`PayBank`）
  - 法院罰金（§1.10）
  - 監獄保釋金（§1.10）
  - **不含**：破產移交的錢、交易的錢、拍賣流拍（流拍無錢進銀行）。
- 停在免費停車格 → 獲得池中全部金額，池歸零；`FreeParkingJackpotAwarded { playerId, amount }`。
- 池為 0 → 無事發生（不報錯）。

**邊界條件**

- 破產玩家的錢不注入池。
- 同點再擲後停在免費停車格 → 領獎後仍可再擲。

**錯誤碼**：無。

---

### 1.10 監獄／法院流程

**入獄原因**

- (a) 三次同點（§1.2）。
- (b) 命運卡「法院傳票」（`Imprison`）。
- 停在監獄格**不入獄**（探監，無效果）。

**入獄效果**

- `Detain(reason, turns: 3)`；`DetainedTurnsRemaining = 3`。
- 玩家跳過接下來 3 個回合的**移動**，但**可以**：收租、交易、抵押/贖回、賣建築、升級（非移動行為）。

**脫逃方式**（每回合開始時選一）

1. **擲同點** → 立即脫逃並移動該次點數（已實作）。脫逃的同點不計入 `ConsecutiveDoubles`、不觸發再擲。
2. **支付保釋金 $100** → 立即脫逃，本回合即可擲骰移動。保釋金注入免費停車池。
3. **使用出獄卡**（`GetOutOfPrisonFree`，§1.11）→ 立即脫逃，不付保釋金。
4. **三次嘗試失敗**（`PrisonAttemptsRemaining` 歸零）→ 強制支付保釋金 $100 脫逃；付不起 → 破產（已實作）。

**醫院**

- `Hospitalize(turns)` → 跳過 N 回合，不能擲骰，可以做非移動的事；無脫逃機制（純跳過）。

**法院**（停在法院格）

- 擲兩顆骰子判決（`DiceRollPurpose.CourtJudgment`）：
  - 同點 → 無罪釋放：`CourtRuled { ruling = NotGuilty }`。
  - 非同點 → 罰金 **$50**（`CourtFine`，注入免費停車池）；現金不足 → 破產。
- 法院判決不移動棋子。

**監獄/醫院中的回合**

- `TurnStart` 時若 `DetainedTurnsRemaining > 0` → 不進入 `PreRoll`；進入脫逃決策（監獄）或直接跳過（醫院）；`ServeDetainedTurn()` 遞減。
- 監獄中可以被交易（別人可以買你的地產）。

**需補**

- 保釋金 $100、法院罰金 $50、法院門檻移到 `GameModeConfig`（目前硬編碼於 `GameSession.cs:157-158,399,407`）。
- 監獄格 `EffectAmount=1` 與 `Imprison(3)` 不一致（AUDIT T-4）→ 統一由 `GameModeConfig.PrisonTurns = 3` 決定。

**錯誤碼**：無新增（`InsufficientFunds` 用於保釋金不足→破產，不是錯誤路徑）。

---

### 1.11 機會／命運卡（≥12 張、資料驅動、卡面用代碼）

**資料驅動**

- 卡牌定義移到 `Content/cards.json`（Godot 與 Simulation 共用）。
- **Core 不讀檔案**（保持純 C# 無 IO）：Core 定義 `CardDefinition` DTO＋驗證器（`CardCatalog.Validate`）；JSON 解析在 Godot/Simulation 端（`System.Text.Json`），解析後注入 `MapCard[]` 給 `GameSession`。
- `MapCard` 只保留：`id`、`deckId`、`effect`（enum）、`amount`、`grantsSalary`（bool，預設 false）。**移除 `title`/`description` 字串**。
- 卡面文字全部走本地化 key：`card.<id>.title`、`card.<id>.description`（Godot 本地化表）。

**`MapCardEffect` enum**（現有＋擴充）

```
ReceiveMoney, PayBank, Hospitalize, Imprison,
MoveToTile,            // amount = 0；目標 tileId 由卡牌資料指定（新增欄位 targetTileId）
GetOutOfPrisonFree,    // 存入玩家手牌
PayEachPlayer,         // amount = 每位玩家支付額
ReceiveFromEachPlayer  // amount = 每位玩家收取額
```

**建議 16 張**（8 機會＋8 命運）

| id | deck | effect | amount | grantsSalary |
|---|---|---|---|---|
| chance-festival-grant | chance | ReceiveMoney | 80 | false |
| chance-canal-repairs | chance | PayBank | 50 | false |
| chance-public-art | chance | ReceiveMoney | 100 | false |
| chance-late-fee | chance | PayBank | 75 | false |
| chance-advance-to-start | chance | MoveToTile (start-singapore) | 0 | **true** |
| chance-get-out-of-prison | chance | GetOutOfPrisonFree | 0 | false |
| chance-dinner-party | chance | PayEachPlayer | 25 | false |
| chance-birthday-gifts | chance | ReceiveFromEachPlayer | 25 | false |
| destiny-inheritance | destiny | ReceiveMoney | 120 | false |
| destiny-tax-audit | destiny | PayBank | 100 | false |
| destiny-hospital | destiny | Hospitalize | 2 | false |
| destiny-court-summons | destiny | Imprison | 3 | false |
| destiny-medical-bill | destiny | PayBank | 150 | false |
| destiny-tax-refund | destiny | ReceiveMoney | 50 | false |
| destiny-get-out-of-prison | destiny | GetOutOfPrisonFree | 0 | false |
| destiny-advance-to-start | destiny | MoveToTile (start-singapore) | 0 | **true** |

**卡牌流程**

1. 停在機會/命運格 → 抽牌（`CardDeck` 洗牌，`SeededRandom`）。
2. `CardDrawn { cardId, deckId }`。
3. 套用效果 → `CardEffectApplied { cardId, effect, amount }`。
4. 若效果需決策（如出獄卡是否使用）→ `PendingDecision`。
5. 牌堆抽完 → 棄牌堆洗回（現有 `CardDeck` 已實作）。

**出獄卡**

- 存入 `PlayerState.GetOutOfPrisonCards`（計數）；監獄中可選擇使用（§1.10 脫逃方式 3）。
- 破產時出獄卡消失。

**邊界條件**

- 卡牌效果導致破產 → 破產流程（§1.14）。
- `MoveToTile` 經過起點 → 依 `grantsSalary` 決定是否給薪。
- `PayEachPlayer` / `ReceiveFromEachPlayer`：對所有其他 Active 玩家結算；任一方付不起 → 該方破產（§1.14）。

**錯誤碼**：無新增。

---

### 1.12 購買或放棄 → 拍賣

**購買決策**

1. 停在無主地產 → `PendingDecision(BuyProperty)`，選項：`buy`（購買）、`decline`（放棄）。
2. `buy`：現金 ≥ 價格 → 購買（`PropertyPurchased { playerId, propertyId, price }`）；現金不足 → Core 回傳 `InsufficientFunds`（UI 層應 disabled 並說明）。
3. `decline` → **進入拍賣**（不是直接結束回合）。

**拍賣規則**（新增）

- `AuctionState`（`GameState.Auction`，一次只能有一場）：`propertyId`、`highestBid`（初始 0）、`highestBidderId`（初始 null）、`currentBidderIndex`、`passedPlayerIds`。
- 起拍價 = **0**。
- 從下一位 Active 玩家開始，依回合順序輪流：**出價**（必須 > `highestBid`，且 ≤ 現金）或 **pass**。
- 出價：`PlaceBidCommand(playerId, amount)` → `AuctionBidPlaced { playerId, propertyId, amount }`。
- Pass：`PassAuctionCommand(playerId)` → `AuctionPassed { playerId, propertyId }`。
- 所有其他玩家都 pass → 最高價者得標：支付 `highestBid`，獲得地產（`PropertyPurchased { price = highestBid }`）；`AuctionEnded { propertyId, winnerId, finalPrice }`。
- 無人出價（第一輪全部 pass）→ 流拍，地產歸銀行（維持無主）；`AuctionEnded { propertyId, winnerId = null, finalPrice = 0 }`。
- 得標後回到 `PostAction`（若同點可再擲，§1.2）。
- 拍賣期間 `Phase = AwaitingAction`，`PendingDecision = Auction`；不能做其他事。

**Bot**

- `SimpleBotStrategy` 擴充：估值 = `PurchasePrice × 0.8`；出價 = `min(highestBid + 10, 估值)`；估值 < `highestBid + 10` → pass。

**邊界條件**

- 出價時驗證現金 ≥ 出價額（否則 `InsufficientFunds`）。
- 已 pass 的玩家不能再出價（`AuctionAlreadyPassed`）。
- 非該玩家出價回合 → `NotAuctionTurn`。
- 拍賣中玩家破產：不會發生（出價時已驗證現金）。
- 拍賣得標後立即擁有，本回合內可升級（PostAction）。

**錯誤碼**：`AuctionNotActive`、`AuctionBidTooLow`、`AuctionAlreadyPassed`、`NotAuctionTurn`、`InsufficientFunds`（已有）。

**事件**：`AuctionStarted { propertyId, startingBid }`、`AuctionBidPlaced`、`AuctionPassed`、`AuctionEnded`。

---

### 1.13 交易（現金＋地產，雙方確認簡化版）

**規則**（已實作兩階段交易，明文化）

- 發起方（當前玩家）提出：`offeredMoney` + `offeredPropertyId`（可空）↔ `requestedMoney` + `requestedPropertyId`（可空）。
- 驗證：雙方皆 Active、目標不是自己、發起方現金 ≥ `offeredMoney`、發起方擁有 `offeredPropertyId`、目標擁有 `requestedPropertyId`、目標現金 ≥ `requestedMoney`、同一回合最多 `MaxTradeProposalsPerTurn = 3` 次提案、同時只能有一筆 pending。
- 提案建立後**不立即異動**；目標玩家（不論是否輪到他）可 `RespondTradeCommand(proposalId, accept)`。
- `accept` 時驗證快照（雙方資產未變）→ 執行交換（`TradeExecuted`）；快照失效 → `TradeProposalExpired { reason = SnapshotStale }`，無異動。
- `reject` → `TradeRejected`。
- **回合結束時未回應的提案自動作廢**（`TradeProposalExpired { reason = TurnEnded }`）。
- 交易內容限制：只能現金＋地產（各最多一塊）；建築隨地產走（不能單獨交易建築）；**抵押中的地產可以交易**（受讓方繼承抵押狀態與贖回義務）。
- 交易獲得地產**觸發壟斷檢查**（§1.3）。
- 交易的錢不注入免費停車池。

**熱座雙方確認**

- 同一螢幕：發起方提出 → 目標玩家（另一位真人）看到確認彈窗（顯示雙方資產對照）→ 確認/拒絕。
- 目標是 Bot → Bot 自動回應（估值比較：收到的總值 ≥ 付出的總值 × 1.1 → accept，否則 reject）。

**錯誤碼**（已有）：`InvalidTrade`、`TradeProposalAlreadyPending`、`TradeProposalLimitReached`、`TradeProposalNotFound`、`NotTradeProposalTarget`、`InvalidDecisionOption`。

---

### 1.14 破產順序與資產移交

**觸發**：任何支付（租金/稅金/罰金/保釋金/卡牌/拍賣得標/贖回）現金不足。

**破產處理順序（強制）**

1. **自動變賣**（Phase 1 簡化，Bot 友善）：
   - 依序賣建築（最高級優先，每次賣一棟，`SellBuildingCommand` 邏輯），直到現金足夠或無建築可賣。
   - 仍不足 → 依序抵押無建築的地產（每次一塊，`MortgagePropertyCommand` 邏輯），直到現金足夠或無地產可抵押。
   - 自動變賣的收益用於支付欠款。
2. 自動變賣後仍不足 → **破產**：
   - **欠債權人**（租金/罰金給玩家）：剩餘現金 + 所有地產（含抵押中的）移交債權人；抵押中的地產由債權人繼承抵押狀態（贖回規則不變）。
   - **欠銀行**（稅金/罰金/保釋金/卡牌）：剩餘現金歸銀行；所有地產回銀行（`OwnerId = null`、`UpgradeLevel = 0`、`IsMortgaged = false`——已修）。
   - 破產玩家 `Status = Bankrupt`，退出遊戲。
3. 移交後檢查勝利：場上只剩一位 Active → `Winner`（`GameFinished { winnerId, reason = LastStanding }`）。

**回合上限**

- `TurnLimit = 240`（每位玩家回合計數，實際約 60 輪）→ 到達時以**淨值**（現金 + 地產購買價 + 建築價值）最高者勝（`VictoryReason.NetWorthAtTurnLimit`）；平手 → 現金多者勝；再平手 → 先手者勝（記錄為決策點，§4 決策點 6）。

**事件**：`PlayerBankrupt { playerId, creditorId?, reason }`、`GameFinished { winnerId, reason }`。

**邊界條件**

- 破產玩家未回應的交易提案 → 自動作廢（`TradeProposalExpired`）。
- 破產玩家是交易目標 → 提案作廢。
- 破產玩家的出獄卡 → 消失。
- 破產玩家的地產移交時，`UpgradeLevel` **一律重設為 0**（2026-11-04 使用者定案，決策點 8 關閉）——債權人/銀行皆不繼承建築；抵押狀態由債權人繼承。

**錯誤碼**：無（流程自動）。

---

### 1.15 IEffect / ITurnHook 擴充點

**IEffect**（格子/卡牌效果的統一抽象）

```csharp
public interface IEffect
{
    string EffectId { get; }   // e.g. "salary", "tax", "card:chance-festival-grant"
    void Apply(GameSessionContext ctx, EffectTarget target);
}
```

**ITurnHook**（回合生命週期掛鉤）

```csharp
public interface ITurnHook
{
    void OnTurnStart(GameSessionContext ctx, PlayerState player);
    void OnPreRoll(GameSessionContext ctx, PlayerState player);
    void OnPostMove(GameSessionContext ctx, PlayerState player, DiceResult dice);
    void OnPostAction(GameSessionContext ctx, PlayerState player);
    void OnTurnEnd(GameSessionContext ctx, PlayerState player);
}
```

**GameSessionContext**：暴露 `State`（唯讀）、`Emit(GameEvent)`、`Rng`（`IGameRandom`）、`Mode`（`GameModeConfig`）。

**註冊**

- `GameSession` 建構時注入 `IEnumerable<ITurnHook>`（預設空）。
- Effect 由 `BoardTileDefinition.EffectId` / `MapCard.Effect` 解析到 `IEffect` 註冊表（`EffectRegistry`）。

**Phase 1 範圍**

- 建立介面＋註冊表＋`GameSessionContext`。
- 把現有硬編碼效果（Salary / Tax / Bonus / Card 各 effect）遷移為 `IEffect` 實作。
- `ITurnHook` 先只有空實作＋一個範例（「起點獎勵升級」掛 `OnPostMove`）。

**Phase 3 用途**：角色技能、Steam 成就、統計。

**邊界條件**

- Hook 拋例外 → **傳播**（Hook 是 Core 內部程式碼，例外代表 bug，不應靜默吞掉）。

---

### 1.16 錯誤碼總表

| 錯誤碼 | 意義 | 狀態 |
|---|---|---|
| None | 成功 | 已有 |
| InvalidCommand | 命令格式錯誤 | 已有 |
| GameFinished | 遊戲已結束 | 已有 |
| PlayerNotFound | 玩家不存在 | 已有 |
| WrongTurn | 非當前玩家 | 已有 |
| InvalidPhase | 命令與 Phase 不符 | 已有 |
| PlayerEliminated | 破產玩家 | 已有 |
| PropertyUnavailable | 地產不可購買/升級 | 已有 |
| InsufficientFunds | 現金不足 | 已有 |
| PropertyAlreadyMaxLevel | 建築已滿級 | 已有 |
| InvalidRouteChoice | 路線選擇無效 | 已有 |
| InvalidTrade | 交易內容無效 | 已有 |
| InvalidDecisionOption | 決策選項無效 | 已有 |
| TradeProposalAlreadyPending | 已有待回應提案 | 已有 |
| TradeProposalLimitReached | 本回合提案次數用盡 | 已有 |
| TradeProposalNotFound | 提案不存在 | 已有 |
| NotTradeProposalTarget | 非提案目標玩家 | 已有 |
| UnevenBuilding | 升級違反均勻建造 | 已實作（Phase 1, 0135756+fix） |
| UnevenBuildingSale | 賣建築違反均勻拆除 | 已實作（Phase 1, 0135756+fix） |
| PropertyMortgaged | 對抵押中地產執行需未抵押的操作 | 已實作（Phase 1, 0135756+fix） |
| NotMortgaged | 贖回未抵押地產 | 已實作（Phase 1, 0135756+fix） |
| NotEnoughToRedeem | 現金不足贖回 | 已實作（Phase 1, 0135756+fix） |
| BuildingOnMortgagedProperty | 有建築不能抵押 | 已實作（Phase 1, 0135756+fix） |
| AuctionNotActive | 無進行中的拍賣 | 已實作（Phase 1, 0135756+fix） |
| AuctionBidTooLow | 出價 ≤ 目前最高價 | 已實作（Phase 1, 0135756+fix） |
| AuctionAlreadyPassed | 已 pass 後又出價 | 已實作（Phase 1, 0135756+fix） |
| NotAuctionTurn | 非該玩家出價回合 | 已實作（Phase 1, 0135756+fix） |

---

## 2. 互動清單（對照 GOAL Phase 2）

> 每項附驗收方式。截圖放 `artifacts/screens/`，命名 `phase2_<item>.png`。負責：rm-godot-ui 實作，rm-architect 看圖審查，rm-qa-ops 驗證。

| # | 互動 | 描述 | 驗收方式 |
|---|---|---|---|
| 1 | 格子懸停高亮 | 滑鼠移到格子上：地塊邊框發光＋標籤放大＋游標變 pointer | 截圖 hover 狀態（`phase2_hover.png`） |
| 2 | 點擊地產卡 | 點任一地產格 → 置中卡片：名稱、區域色帶、價格、租金階梯 Lv0–Lv3、擁有者、建築等級、抵押狀態 | 截圖卡片（`phase2_property_card.png`） |
| 3 | 所有權標記 | 地塊邊框玩家色發光＋小旗；壟斷時該區域脈動光暈＋HUD 徽章「壟斷！租金 +50%」 | 截圖壟斷狀態（`phase2_monopoly.png`） |
| 4 | 建築升降動畫＋音效 | 升級：建築從地面升起＋落下塵土粒子＋音效；賣建築：反向 | 操作說明＋截圖序列（`phase2_build_anim.png`） |
| 5 | 棋子逐格跳躍 | 每格拋物線跳躍＋落地擠壓（scale y 0.8→1.1→1.0）＋腳步音效 | 操作說明（錄影或逐格截圖） |
| 6 | 鏡頭跟隨／聚焦／總覽 | 移動時平滑跟隨棋子；決策時聚焦目標地塊；Tab 切換俯視總覽；保留右鍵旋轉＋滾輪縮放 | 操作說明＋截圖（`phase2_camera_follow.png`、`phase2_camera_overview.png`） |
| 7 | 回合開始橫幅 | 全寬橫幅 1.2 秒：玩家色底＋頭像＋名稱＋「的回合」；可點擊跳過 | 截圖（`phase2_turn_banner.png`） |
| 8 | 決策彈窗（餘額預覽） | 購買/放棄/升級彈窗顯示「購買後餘額 $X」；現金不足時按鈕 disabled＋紅字「現金不足（差 $Y）」 | 截圖含不足狀態（`phase2_decision_disabled.png`） |
| 9 | 收租金錢飛行＋飄字 | 金幣粒子從付款者飛到收款者＋雙方頭頂飄字「-$16」/「+$16」＋音效；≥$200 加螢幕震動 | 截圖/操作說明（`phase2_rent_fly.png`） |
| 10 | 拍賣面板 | 出價（+10/+50/+100 快捷）/pass/目前最高價/出價者/流拍結果 | 截圖（`phase2_auction.png`） |
| 11 | 交易面板 | 雙欄資產對照（我付出 ↔ 我收到）＋確認摘要；雙方確認後才執行 | 截圖（`phase2_trade.png`） |
| 12 | 抵押／贖回面板 | 選地產 → 顯示抵押金/贖回金（含 10% 利息）→ 確認 | 截圖（`phase2_mortgage.png`） |
| 13 | 事件紀錄 | 右下可收合面板，最近 8–10 筆（圖示＋文字）；點擊可定位到相關地塊；完整紀錄可捲動 | 截圖（`phase2_event_log.png`） |
| 14 | 玩家面板可點 | 點玩家列 → 彈出該玩家資產總覽（地產清單＋等級＋抵押＋淨值） | 截圖（`phase2_player_panel.png`） |
| 15 | 快捷鍵 | Space＝擲骰/確認主要動作、Enter＝確認、Esc＝取消/關閉、Tab＝總覽、1–4＝選擇決策選項 | 操作說明（逐鍵列出） |
| 16 | Bot 入口＋思考延遲 | 開局每位玩家可切換「真人/Bot」；Bot 回合 0.8–1.5 秒延遲＋「思考中…」指示 | 操作說明＋截圖（`phase2_bot_setup.png`） |
| 17 | 三語切換 | 繁中/EN/日即時切換並保存（`user://`）；無缺字、無溢出、無逐字換行 | 三語截圖各一（`phase2_lang_zh.png`、`phase2_lang_en.png`、`phase2_lang_ja.png`） |
| 18 | 勝利／破產演出 | 勝利：全螢幕結算面板（勝者頭像、回合數、淨值、地產數、再來一局/回主選單、彩帶粒子）；破產：棋子倒下/淡出＋橫幅＋資產移交摘要 | 截圖（`phase2_victory.png`、`phase2_bankruptcy.png`） |

**Phase 2 驗收總條件**：18 項逐項可操作且有佐證；三語無缺字無溢出；`rm-architect` 看過全部截圖並簽核。

---

## 3. Phase 1 / 2 / 3 任務拆解與驗收條件

### Phase 1：完整的基本遊戲（Core 優先）

負責：rm-core-dev 實作，rm-architect 規格，rm-qa-ops 驗證。

| 任務 | 內容 | 對應規則 | 驗收 |
|---|---|---|---|
| P1-1 | 回合狀態機明文化：`TurnStage` 事件補齊、`PendingAction` 擴充（Auction/BankruptcyResolution）、錯誤碼擴充（§1.16） | R1/R16 | 狀態機測試：每個 Phase 的合法/非法命令 |
| P1-2 | 雙骰、同點再擲、三次同點入獄、`ConsecutiveDoubles` | R2 | NUnit：同點再擲、歸零、三次入獄不移動、監獄同點不計數 |
| P1-3 | 均勻建造＋賣建築（`SellBuildingCommand`、`PropertyBuildingSold`） | R4/R5 | NUnit：均勻建造拒絕、均勻拆除、賣建築退款 50% |
| P1-4 | 抵押與贖回（`MortgagePropertyCommand`/`RedeemPropertyCommand`、`IsMortgaged`、抵押中租金 0） | R6 | NUnit：抵押金/贖回金計算、抵押中租金 0、有建築不能抵押 |
| P1-5 | 免費停車（`BoardTileType.FreeParking`、`FreeParkingJackpot`、稅金/罰金/保釋金注入） | R8/R9 | NUnit：池累積、停車領獎、池歸零、破產錢不注入 |
| P1-6 | 卡牌 ≥12 張資料驅動：`Content/cards.json`＋`CardDefinition` DTO＋`CardCatalog.Validate`；`MapCard` 移除 title/description；16 張卡 | R11 | NUnit：載入/驗證/抽牌/效果；JSON schema 驗證 |
| P1-7 | 拍賣（`AuctionState`、`PlaceBidCommand`/`PassAuctionCommand`、`AuctionStarted/BidPlaced/Passed/Ended`）；Bot 會出價 | R12 | NUnit：出價/pass/流拍/得標/Bot 估值 |
| P1-8 | 破產順序：自動變賣（賣建築→抵押）→ 移交（債權人/銀行）；`PlayerBankrupt` 事件 | R14 | NUnit：自動變賣順序、移交債權人、移交銀行、等級重設 |
| P1-9 | `IEffect`/`ITurnHook`/`GameSessionContext`/`EffectRegistry`；現有效果遷移為 IEffect | R15 | NUnit：註冊/解析/Hook 觸發順序 |
| P1-10 | 壟斷事件 `DistrictMonopolyAchieved`＋查詢 API `GetDistrictOwnership` | R3 | NUnit：集齊觸發、失去失效、獎勵不重複 |
| P1-11 | 監獄/法院規則定稿：保釋金/罰金/門檻移到 `GameModeConfig`；監獄格 `EffectAmount` 統一 | R10 | NUnit：三次同點入獄、保釋、出獄卡、法院判決 |
| P1-12 | 交易補測試（兩階段、快照失效、回合結束作廢、抵押地產交易） | R13 | NUnit：accept/reject/快照失效/作廢 |
| P1-13 | T-1 失敗測試修復（AUDIT T-1：修 fixture 或改名，不放寬 `ValidateReachableFromStart`） | — | `dotnet test` 全綠 |
| P1-14 | B1 確定性：Godot 端注入 `SeededRandom(seed)`，seed 由開局設定決定並顯示 | — | 同 seed 兩次對局事件序列逐字元相同 |

**Phase 1 驗收條件（全部必須）**

1. 每個新規則 ≥ 3 個 NUnit 測試（正常/邊界/錯誤碼）。
2. `dotnet test Assets/Scripts/Core/Tests/Richman.Core.Tests.csproj --configuration Release` **全綠**。
3. `dotnet run --project Tools/Simulation/Richman.Simulation.csproj -- 1000`：**0 例外、0 死鎖、1000/1000 完成**。
4. 模擬輸出：4 玩家勝率、平均回合數、破產率、平均淨值；與 2026-10-20 基準（avg 238.97、P1 27.8%）對比並記錄於 `docs/AUDIT.md` §7。
5. 黃金重播測試（T1）不變，或顯式更新並記錄原因。
6. `rm-qa-ops` 貼出測試/模擬/建置輸出；`rm-architect` 對照本文件逐項打勾。

### Phase 2：互動體驗（重點）

負責：rm-godot-ui 實作，rm-architect 看圖審查，rm-qa-ops 驗證。

- 任務 = §2 互動清單 1–18，每項獨立可驗收。
- 建議順序：I1/I2（地圖互動）→ I8/I6（決策彈窗）→ I3（鏡頭）→ I7/I9（橫幅/收租）→ I10/I11/I12（面板）→ I13/I14（快捷鍵/Bot）→ I17（本地化）→ I18（演出）。
- 每完成一項，`rm-godot-ui` 截圖到 `artifacts/screens/phase2_*.png`，`rm-architect` 看圖給修改清單。

**Phase 2 驗收條件**：§2 總條件（18 項逐項可操作＋佐證＋三語無缺字無溢出＋rm-architect 簽核）。

### Phase 3：視覺與質感

負責：rm-godot-ui 實作，rm-architect 看圖給最終修改清單。

| 任務 | 內容 | 驗收 |
|---|---|---|
| P3-1 | 統一 Godot Theme：面板三層（背景/卡片/浮層）、圓角 8–12px、邊框＋陰影、主色（深青）＋強調色（金/珊瑚）、字級四級 | 截圖：HUD 全貌 |
| P3-2 | 光照/陰影/景深：DirectionalLight 角度＋2048 陰影、WorldEnvironment SSAO/Glow、棋子/建築接觸陰影、輕微 Fog | 截圖：同一場景前後對比 |
| P3-3 | 格子分區配色：district→color 對照表補齊、缺色啟動時報錯（不靜默 fallback）、色票單一來源 | 截圖：全棋盤俯視 |
| P3-4 | 棋子可區分：四種剪影差異化＋玩家色光環（emission） | 截圖：四棋子並排 |
| P3-5 | 音效接口：AudioManager autoload＋音量設定（可調）；CC0 暫代（擲骰/腳步/金幣/建築/破產/勝利） | 操作說明＋音量截圖 |
| P3-6 | 效能：維持目標幀率（60 FPS）；`_Process` 無配置；Label3D 數量控制 | `rm-qa-ops` 幀率報告 |
| P3-7 | 主選單/開局畫面：標題字＋背景棋盤鏡頭＋開始按鈕強調色 | 截圖 |
| P3-8 | 骰子縮放至合理比例＋擲骰後移至側邊/淡出 | 截圖 |

**Phase 3 驗收條件**：`rm-architect` 看圖給最終修改清單並簽核；`rm-qa-ops` 幀率報告；三語無缺字無溢出（複驗）。

---

## 4. 風險與決策點

| # | 風險／決策點 | 建議 | 負責 |
|---|---|---|---|
| 1 | **拍賣出價 UI 簡化**：熱座輪流出價 vs 同時出價？ | 輪流出價（簡單、公平、Bot 友善）；UI 提供 +10/+50/+100 快捷＋自訂金額 | rm-architect 定案，rm-godot-ui 實作 |
| 2 | **交易雙方確認如何在熱座實作**：同一螢幕，目標玩家看到確認彈窗；Bot 目標自動回應 | 發起方提出 → 目標玩家（真人）看到雙欄對照彈窗 → 確認/拒絕；Bot 目標：收到總值 ≥ 付出總值 × 1.1 → accept | rm-godot-ui 實作，rm-core-dev 提供 Bot 估值 |
| 3 | **卡牌資料放哪**：Core 不讀檔案（保持純 C# 無 IO） | `Content/cards.json`；Core 定義 `CardDefinition` DTO＋`CardCatalog.Validate`；JSON 解析在 Godot/Simulation 端（`System.Text.Json`），注入 `MapCard[]` | rm-core-dev |
| 4 | **既有失敗測試** `Accepts_BranchTileWithoutDeclaredRejoinId`：fixture 與 `ValidateReachableFromStart` 矛盾 | 修 fixture（讓 branch 可達）或改名 `Rejects_...`；**不放寬**連通性驗證（AUDIT T-1） | rm-core-dev |
| 5 | **破產自動變賣 vs 手動選擇**：自動（Bot 友善、實作簡單）vs 手動（玩家有感） | Phase 1 自動（賣建築→抵押→破產）；Phase 2 UI 顯示「自動變賣中…」摘要；Phase 3 可加手動模式 | rm-core-dev / rm-godot-ui |
| 6 | **TurnLimit 語意**：`TurnNumber` 每換人 +1，`TurnLimit=240` 實為 60 輪；黃金雜湊依賴 `TurnNumber` | Phase 1 維持現狀（不改語意，避免破壞黃金測試）；改名 `MaxPlayerTurns` 並在文件註明；未來若改每輪計數需顯式更新黃金測試 | rm-core-dev |
| 7 | **稅金格種類**：單一固定 $100 vs 所得稅（10% 現金，上限 200）＋奢侈稅（固定 100） | **已定案（2026-11-04 使用者）**：分所得稅與奢侈稅兩種固定值 — 所得稅 $100、奢侈稅 $150；暫不做比例稅，Phase 3 可擴充 `TaxKind` | 已關閉 |
| 8 | **破產移交時建築等級**：欠債權人時是否保留建築？ | **已定案（2026-11-04 使用者）**：一律重設為 0（債權人/銀行皆不繼承建築）；抵押狀態由債權人繼承 | 已關閉 |
| 9 | **抵押中地產交易**：受讓方繼承抵押 | 繼承（贖回規則不變）；交易 UI 顯示「抵押中」標記 | rm-core-dev / rm-godot-ui |
| 10 | **交易獲得地產是否觸發壟斷獎勵** | 觸發（集齊就是集齊）；`TryMarkDistrictRewardPaid` 防重複 | rm-core-dev |
| 11 | **免費停車池是否含保釋金** | 含（所有進銀行的錢）；破產移交的錢不含 | rm-core-dev |
| 12 | **卡牌「前進到起點」給薪** | `grantsSalary: true` 欄位；一般傳送（機場）不給薪 | rm-core-dev |
| 13 | **三次同點入獄 vs 同點再擲上限** | 最多再擲兩次（第三次同點即入獄，不移動） | rm-core-dev |
| 14 | **監獄中可否升級/賣建築/抵押** | 可以（非移動行為）；只有移動被禁止 | rm-core-dev |
| 15 | **`LastEventMessage` 退役**：Core 仍有中英混雜字串，新程式碼不得依賴 | Phase 1 新事件一律走 `GameEvent`；`LastEventMessage` 標注 `[Obsolete]`，Phase 4 移除 | rm-core-dev |
| 16 | **組件邊界（B2）**：Godot csproj Compile Include 吸收 Core 原始碼 | Phase 1 改 `ProjectReference` 獨立組件（`Richman.Core.csproj`），終結 `internal` 全開 | rm-core-dev / rm-godot-ui |
| 17 | **黃金重播測試（T1）在規則變更後失效** | Phase 1 動工前先跑 T1 建立新基準；規則變更導致雜湊改變時，顯式更新快照並記錄原因 | rm-qa-ops / rm-core-dev |
| 18 | **模擬平衡**：新規則（拍賣/抵押/均勻建造）可能改變勝率與回合數 | Phase 1 完成後重跑 1000 局，記錄勝率/平均回合數/破產率；若先手優勢擴大，考慮調整 `StartBonus` 或 `CompleteDistrictReward` | rm-qa-ops / rm-architect |

---

## 5. 附錄：Core 現有 API 對照（實作時勿重造）

| 概念 | 現有型別/成員 | 位置 |
|---|---|---|
| 命令 | `GameCommand`、`RollDiceCommand`、`BuyPropertyCommand`、`UpgradePropertyCommand`、`ChooseRouteCommand`、`ResolveDecisionCommand`、`EndTurnCommand`、`ProposeTradeCommand`、`RespondTradeCommand` | `GameCommands.cs` |
| 錯誤碼 | `CommandErrorCode`（16 碼，§1.16 擴充） | `GameCommands.cs` |
| 結果 | `CommandResult`（`Succeeded`/`ErrorCode`/`Events`/`PathTileIndices`） | `GameCommands.cs` |
| 狀態 | `GameState`、`PlayerState`、`PropertyState`、`GameModeConfig`、`TradeProposal` | `GameModel.cs` |
| 階段 | `TurnPhase`（4 態）、`PendingAction`（None/BuyProperty/UpgradeProperty/ChooseRoute，需擴充 Auction/BankruptcyResolution） | `GameModel.cs` |
| 事件 | `GameEvent` 階層（30+ 事件）、`TurnStage`（8 階段）、`MoneyChangeReason`、`DiceRollPurpose`、`DetentionKind`、`CourtRuling` | `Events/GameEvent.cs` |
| 決策 | `PendingDecision`、`DecisionKind`、`DecisionOption` | `PendingDecision.cs` |
| 合法命令 | `LegalCommands`、`LegalCommandKind`、`LegalCommandOption` | `LegalCommands.cs` |
| 棋盤 | `BoardDefinition`、`BoardTileDefinition`、`BoardTileType`、`BoardEdgeDefinition`、`PassThroughTriggerKind`、`PrototypeBoardFactory` | `Board.cs` |
| 卡牌 | `MapCard`、`MapCardEffect`、`CardDeck`（private in GameSession） | `MapCard.cs`、`GameSession.cs` |
| 骰子 | `DiceResult`、`IDiceRoller`、`IGameRandom`、`SeededRandom`、`SeededDiceRoller` | `Dice.cs` |
| Bot | `IBotStrategy`、`SimpleBotStrategy`、`BotSimulation` | `Bots.cs`、`BotSimulation.cs` |
| 移動 | `MovementResolver` | `MovementResolver.cs` |
| 佈局 | `BoardLayoutPlanner`（橢圓＋Bezier，規則路徑不依賴座標） | `BoardLayoutPlanner.cs` |
