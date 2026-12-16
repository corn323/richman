# Phase 0 審查報告（AUDIT）— 醜與無互動感的具體清單
> **歷史文件**：本報告產生於舊雙 Agent 工作階段（2026-12-16 上午），分工與部分數據已過期，僅供追溯。現行狀態、決策與驗收結果以 `docs/FINAL_ACCEPTANCE_REPORT.md`、`docs/DECISIONS.md`（D-024 起）為準。

> 日期：2026-11-04
> 範圍：Godot 4.7.2 .NET 移植版（`GodotProject/`）＋ `Richman.Core` 現況盤點；唯讀審查，未改任何程式碼。
> 證據：`artifacts/screens/*.png`（9 張）、`GodotProject/Scripts/*.cs`、`Assets/Scripts/Core/Runtime/**`。
> 本文件取代 2026-10-20 版 AUDIT 的「現況描述」部分；舊版的基準數據與 T1–T5 保護措施仍有效，見 §7。
> 每項問題標註建議負責代理：`rm-godot-ui`（Godot 場景/UI/動畫/本地化）、`rm-core-dev`（Core 規則）、`rm-qa-ops`（驗證）、`rm-architect`（規格/決策）。

---

## 1. 總評（一句話）

Core 的規則骨架與事件模型已經相當完整（見 §6），但 **Presentation 層停在「能動的灰盒子」**：畫面過曝、HUD 是純灰平面、地圖完全不可互動、所有回饋都只是左上角一行字。玩家感受不到「地產大亨」的對抗與決策，也感受不到「旅遊大亨」的地圖互動感。

---

## 2. 視覺問題清單（附截圖證據）

### V1. 海洋過曝的青色、地面純白無層次
- 現況證據：全部 9 張截圖。海洋是高飽和青色（約 `#3FE0DC`），島嶼地面是接近純白的 `#FFFFFF`，建築/樹木是淺黃淺綠，整體像「曝光過度的玩具」，沒有明暗對比、沒有環境光遮蔽（AO）、沒有陰影層次。
- 建議方向：降低海洋飽和度與明度（深青藍、帶漸層或低頻噪聲）；地面改為暖米白並加入 AO／接觸陰影；統一色票（見 V8）；加入輕微霧（Fog）增加縱深。→ `rm-godot-ui`（Phase 3）

### V2. 光照與陰影缺失
- 現況證據：`dice_roll.png`、`pawn_move.png`、`bankruptcy.png`。骰子、棋子、建築幾乎沒有可辨識的投影；`bankruptcy.png` 中建築只有單一方向的硬陰影，無環境光。
- 建議方向：DirectionalLight 角度調整＋陰影貼圖（2048）、WorldEnvironment 加 SSAO/Glow（低強度）、棋子與建築加接觸陰影（Decal 或 blob shadow）。→ `rm-godot-ui`（Phase 3）

### V3. 格子標籤不可讀
- 現況證據：`pawn_move.png`、`property_buy.png`、`bankruptcy.png`。`Label3D`（`GodotBoardView.cs:131-139`）FontSize 22 / PixelSize 0.003，深色 `#182b3b` 字壓在白色地面上，遠看只剩黑點；`NoDepthTest = true` 讓標籤穿透建築與棋子繪製，畫面更髒。
- 建議方向：標籤改為「近大遠小＋距離淡出」或僅在鏡頭接近/懸停時顯示；加描邊或底板（Label3D outline / 背景 quad）；取消 NoDepthTest 或改為僅對地面深度測試。→ `rm-godot-ui`（Phase 2/3）

### V4. HUD 面板：純灰、無圓角層級、無字級層級
- 現況證據：全部截圖。左上狀態面板、右側「旅人與資產」面板、底部按鈕列都是同一種深灰半透明 `PanelContainer`，無圓角、無邊框、無陰影、無強調色；字級幾乎全部相同（標題與內文同級）。
- 建議方向：建立 Godot Theme（`docs/GAME_DESIGN.md` §3 Phase 3）：面板三層（背景/卡片/浮層）、圓角 8–12px、1px 邊框＋柔和陰影、主色（深青）＋強調色（金/珊瑚）；字級至少四級（標題 28–32 / 區塊標題 18–20 / 內文 14–16 / 輔助 11–12）。→ `rm-godot-ui`（Phase 3）

### V5. 按鈕狀態不明（enabled / disabled / hover / pressed 無區分）
- 現況證據：`dice_roll.png`、`rent_paid.png`、`property_upgrade_result.png`。底部「擲骰／購買地產／交易／結束回合」四顆按鈕同色同形；disabled 只是略暗，hover/pressed 無回饋；`property_upgrade.png` 中「升級」動作甚至沒有獨立按鈕（見 I6）。
- 建議方向：Theme 定義 Button 的 normal/hover/pressed/disabled/focus 五態；主要動作（擲骰/確認）用強調色實心，次要動作（交易/取消）用外框，危險動作（結束回合確認）用中性；disabled 加 tooltip 說明原因（例如「現金不足」）。→ `rm-godot-ui`（Phase 2/3）

### V6. 棋子辨識度低、所有權標記弱
- 現況證據：`pawn_move.png`、`property_upgrade_result.png`。四個棋子都是「膠囊＋球＋圓錐帽」的同剪影，只靠顏色與 `P1..P4` 小字區分；`P1..P4` 標籤無底板、深色字壓在淺色棋子上，對比不足。所有權僅靠地塊底色 lerp（`GodotBoardView.cs:245`），遠看分不出誰的地。
- 建議方向：四種剪影差異化（帽型/背包/身高）；棋子底部加玩家色光環（ring mesh + emission）；所有權標記改為地塊邊框發光＋玩家色旗幟/帳篷模型；壟斷時加脈動特效（見 I4）。→ `rm-godot-ui`（Phase 2/3）

### V7. 建築等級辨識度低
- 現況證據：`property_upgrade_result.png`。升級後只多了一個小圓頂，Lv1→Lv2→Lv3 的差異（寬度/高度/層數）在遠景幾乎不可見；無升降動畫。
- 建議方向：Lv1 小屋 → Lv2 兩層樓 → Lv3 塔樓＋旗幟，剪影差異要大；升級時播放「建築升起」動畫（scale/position tween + 音效）；地塊上顯示等級 pips（1–3 個小點）。→ `rm-godot-ui`（Phase 2/3）

### V8. 色票不一致、district 缺色靜默 fallback
- 現況證據：`GodotBoardView.cs:241-249`（TileColor 色票缺 6 個 district，靜默 fallback 灰色）；`GodotBoardView.cs:153-162` 硬編碼 41/48 驗證；Unity `ToyCityPalette.cs` 與 Godot 兩套色票不一致（舊 AUDIT §5 仍有效）。
- 建議方向：單一色票來源（`docs/ART_PALETTE.md` 或 Godot Theme 資源），district→color 對照表補齊並加啟動時驗證（缺色即報錯，不靜默 fallback）。→ `rm-godot-ui`（Phase 3）＋ `rm-architect`（色票規格）

### V9. 資訊密度過高且截斷（「旅人與資產」面板）
- 現況證據：`dice_roll.png`、`property_buy.png`、`property_upgrade.png`、`bankruptcy.png`、`victory.png`。右側面板把「四位玩家現金＋地產數＋位置＋監獄狀態＋地產清單＋目前地格＋視角提示」全部塞進一欄；文字在「地／產」「監獄：剩／餘 3 次嘗試」「香港港口通行費／已破產」等處**逐字換行**；`property_buy.png` 底部「持有人：尚未有人持有｜升…」被面板邊緣**直接截斷**。
- 建議方向：拆成三個獨立元件——玩家列（頭像＋現金＋狀態，可點擊）、地產清單（可捲動）、目前地格卡（固定高度）；每列用固定欄寬＋省略號（ellipsis），禁止逐字換行；面板寬度 ≥ 300px；超出改捲動而非截斷。→ `rm-godot-ui`（Phase 2）

### V10. 勝利/破產畫面無戲劇性
- 現況證據：`victory.png`（灰底橫幅「遊戲結束｜玩家 2 獲勝／最後倖存的旅人」，無統計、無再來一局）、`bankruptcy.png`（左上角一行字「玩家 1 破產，名下地產已由銀行收回。」）。
- 建議方向：勝利＝全螢幕結算面板（勝者頭像、回合數、淨值、地產數、再來一局/回主選單按鈕、彩帶粒子）；破產＝該玩家棋子倒下/淡出動畫＋橫幅提示＋資產移交摘要。→ `rm-godot-ui`（Phase 2/3）

### V11. 骰子過大、遮擋棋盤
- 現況證據：`dice_roll.png`。兩顆骰子佔據畫面中央約 1/3 面積，落地後仍停留在鏡頭正前方，遮住棋子與地塊。
- 建議方向：骰子縮小至合理比例（約棋子高度 1.5 倍）、擲骰後自動移到畫面側邊或淡出；鏡頭在擲骰時短暫推近骰子再拉回棋子。→ `rm-godot-ui`（Phase 2）

### V12. 主選單/開局畫面無品牌感
- 現況證據：`main_menu_or_board.png`。只有「世界巡遊／開局準備」一行字＋四列角色/顏色下拉＋「開始世界巡遊」按鈕；無 Logo、無標題字、無背景焦點（棋盤被半透明面板蓋住且過曝）。
- 建議方向：標題字（遊戲名＋副標）、背景改為緩慢環繞的棋盤鏡頭（或靜態精選角度）、面板改為右側直欄或置中卡片、開始按鈕用強調色大尺寸。→ `rm-godot-ui`（Phase 3）

---

## 3. 互動問題清單（對照 GOAL Phase 2）

### I1. 地圖不可點擊：格子無懸停高亮、無點擊反應
- 現況證據：全部截圖；`GodotBoardView.cs` 無任何 `InputEvent`/`_Input`/碰撞拾取邏輯；格子是純靜態 MeshInstance3D。
- 建議方向：每格加 Area3D 或用 `Camera3D.ProjectRayOrigin/Normal` + 物理拾取；懸停＝地塊邊框發光＋標籤放大；點擊＝彈出地產卡（見 I2）。→ `rm-godot-ui`（Phase 2）

### I2. 無地產卡彈窗（價格/租金表/擁有者/建築等級）
- 現況證據：`property_buy.png`、`property_upgrade.png`。地產資訊只能從右側面板「目前地格」一欄擠出來，且會被截斷（V9）；沒有獨立的卡片式彈窗。
- 建議方向：點擊任一地產格 → 置中地產卡（名稱、區域色帶、價格、租金階梯表 Lv0–Lv3、擁有者、建築等級、抵押狀態）；購買決策時同卡顯示「購買後餘額」。→ `rm-godot-ui`（Phase 2）

### I3. 無鏡頭跟隨／決策聚焦／Tab 總覽
- 現況證據：`pawn_move.png`（鏡頭貼臉、棋盤失去全貌）、`bankruptcy.png`（鏡頭歪斜高角度）。`GodotCameraRig.cs` 只有右鍵旋轉＋滾輪縮放（HUD 有提示文字），無自動跟隨、無決策聚焦、無 Tab 總覽。
- 建議方向：棋子移動時鏡頭平滑跟隨（lerp）；決策（購買/升級/拍賣/交易）時鏡頭聚焦目標地塊；Tab 切換「總覽模式」（俯視全棋盤）；保留右鍵旋轉＋滾輪縮放。→ `rm-godot-ui`（Phase 2）

### I4. 無所有權標記特效／壟斷特效
- 現況證據：`property_upgrade_result.png`、`rent_paid.png`。所有權只有地塊底色微調；壟斷（集齊區域）無任何視覺提示（Core 已有 `CompleteDistrictRentBonusPercent` 與 `CompleteDistrictReward`，純粹沒呈現）。
- 建議方向：擁有者＝地塊邊框玩家色發光＋小旗；壟斷＝該區域所有地塊脈動光暈＋HUD 徽章「壟斷！租金 +50%」。→ `rm-godot-ui`（Phase 2）

### I5. 無建築升降動畫、無音效
- 現況證據：`property_upgrade_result.png`（建築瞬間出現）；全專案無 AudioStreamPlayer 使用（grep 無音效引用）。
- 建議方向：升級＝建築從地面升起＋落下塵土粒子＋音效；賣建築＝反向；音效接口先用 CC0 暫代（GOAL Phase 3），音量可調。→ `rm-godot-ui`（Phase 2/3）

### I6. 棋子逐格跳躍無擠壓回彈；升級決策無確認按鈕
- 現況證據：`pawn_move.png`（棋子瞬移/線性滑動，無跳躍感）；`property_upgrade.png`（決策列只顯示「濱海灣金沙步道 ＋升級 $65」，**沒有獨立的「升級」按鈕**，玩家只能按底部「結束回合」或猜測——實際上升級按鈕缺失，互動斷點）。
- 建議方向：逐格移動＝每格拋物線跳躍＋落地擠壓（scale y 0.8→1.1→1.0）＋音效；升級決策列必須有明確的「升級 $65」確認按鈕（含餘額預覽）。→ `rm-godot-ui`（Phase 2）

### I7. 無回合開始橫幅（頭像＋名稱）
- 現況證據：全部截圖。回合切換只在左上角文字「第 N 回合｜玩家 X」變更，無橫幅、無頭像、無音效。
- 建議方向：回合開始時全寬橫幅 1.2 秒（玩家色底＋頭像＋名稱＋「的回合」），可點擊跳過。→ `rm-godot-ui`（Phase 2）

### I8. 決策彈窗缺餘額預覽、金額不足無停用說明
- 現況證據：`property_buy.png`（「購買地產」按鈕無餘額預覽；現金不足時按鈕狀態不明）、`property_upgrade.png`（升級按鈕缺失）。
- 建議方向：所有花錢決策（購買/升級/贖回/保釋）按鈕上直接顯示「購買後餘額 $X」；不足時按鈕 disabled＋下方紅字「現金不足（差 $Y）」。→ `rm-godot-ui`（Phase 2）

### I9. 收租無金錢飛行／飄字回饋
- 現況證據：`rent_paid.png`。租金支付只在左上角一行字「玩家 2 支付租金 $16 給玩家 1」；無金幣飛行、無飄字、無音效。
- 建議方向：從付款者棋子飛出金幣粒子至收款者棋子＋雙方頭頂飄字「-$16」/「+$16」＋音效；大額（≥$200）加螢幕震動。→ `rm-godot-ui`（Phase 2）

### I10. 無拍賣／交易／抵押面板（交易有但陽春）
- 現況證據：`GodotGameplayHud.cs:311-360` 有交易表單（選對象/現金/地產，雙方確認），但：無拍賣（Core 也無）、無抵押/贖回（Core 也無）、無賣建築；交易表單是純 SpinBox＋下拉，無視覺化地產選擇。
- 建議方向：拍賣面板（出價/倒數/流拍）、抵押面板（選地產→顯示抵押金→確認）、交易面板改為雙欄資產對照＋確認摘要。→ `rm-godot-ui`（Phase 2）＋ `rm-core-dev`（Phase 1 規則）

### I11. 無事件紀錄（Event Log）
- 現況證據：全部截圖。只有左上角一行「下一步：…」與瞬時訊息；無可回溯的事件列表（Core 已有完整 `GameEvent` 序列，純粹沒呈現）。
- 建議方向：右下角可收合的事件紀錄（最近 8–10 筆，圖示＋文字，點擊可定位到相關地塊）；完整紀錄可捲動查看。→ `rm-godot-ui`（Phase 2）

### I12. 玩家面板不可點擊查看該玩家地產
- 現況證據：`dice_roll.png` 等。右側玩家列表是純文字 Label，點擊無反應。
- 建議方向：每位玩家列可點擊 → 彈出該玩家資產總覽（地產清單＋等級＋抵押狀態＋淨值）。→ `rm-godot-ui`（Phase 2）

### I13. 無快捷鍵（Space 擲骰 / Enter 確認 / Esc 取消）
- 現況證據：`GodotGameplayHud.cs` 無 `_Input`/`_UnhandledInput` 快捷鍵處理；所有操作必須滑鼠點按鈕。
- 建議方向：Space＝擲骰/確認主要動作、Enter＝確認、Esc＝取消/關閉彈窗、Tab＝總覽、1–4＝選擇決策選項。→ `rm-godot-ui`（Phase 2）

### I14. 無 Bot 對局入口、無 Bot 思考延遲
- 現況證據：`main_menu_or_board.png`（開局只有 4 位真人熱座選項）；Core 有 `SimpleBotStrategy` 與 `BotSimulation`，但 Godot 端無「加入 Bot」的 UI；Bot 行動無延遲（若接上會瞬間連打）。
- 建議方向：開局設定每位玩家可切換「真人/Bot（簡單/普通）」；Bot 回合加 0.8–1.5 秒思考延遲＋「思考中…」指示。→ `rm-godot-ui`（Phase 2）＋ `rm-core-dev`（Bot 難度，Phase 1 可選）

### I15. 無音效（全專案）
- 現況證據：grep `AudioStreamPlayer|AudioBus` 無結果；擲骰、移動、購買、收租、破產、勝利全部無聲。
- 建議方向：Phase 3 建立音效接口（AudioManager autoload + 音量設定），先用 CC0 暫代（擲骰、腳步、金幣、建築、破產、勝利）。→ `rm-godot-ui`（Phase 3）

---

## 4. 流程／規則缺口（對照 GOAL Phase 1）

> Core 現況：`TurnPhase`（AwaitingRoll/AwaitingAction/AwaitingEndTurn/Finished）＋ `TurnStage` 8 階段事件敘事已存在；`PendingAction` 只有 None/BuyProperty/UpgradeProperty/ChooseRoute；`GameEvent` 階層完整；兩階段交易（ProposeTrade/RespondTrade＋快照驗證）已實作；區域壟斷（`CompleteDistrictRentBonusPercent=50`、`CompleteDistrictReward=120`、`TryMarkDistrictRewardPaid`）已實作；監獄/法院/醫院流程已實作；機會/命運卡 8 張硬編碼於 `GameSession.cs:10-23`。

| # | GOAL Phase 1 需求 | Core 現況 | 缺口 |
|---|---|---|---|
| R1 | 回合狀態機（RollDice→Move→ResolveTile→Decision→EndTurn），非法操作回傳明確錯誤碼 | `TurnPhase` 4 態＋`TurnStage` 8 階段事件已存在；`CommandErrorCode` 16 碼已存在 | 狀態機語意需明文化並補測試；`PendingAction` 需擴充（見 R5/R6/R7）；錯誤碼需補 `AuctionInProgress`/`Mortgaged` 等 |
| R2 | 雙骰、同點再擲、連續三次同點入獄 | `DiceResult` 有 First/Second；同點僅用於監獄脫逃（`GameSession.cs:234`）；**無同點再擲、無連續同點計數、無三次同點入獄** | 全部缺。需 `ConsecutiveDoubles` 計數、再擲邏輯、第三次同點直接入獄（不移動） |
| R3 | 同區域壟斷租金加成 | 已實作（+50%、集齊獎勵 $120） | 需補：壟斷狀態查詢 API（供 UI 特效）、測試覆蓋、事件（`DistrictMonopolyAchieved`） |
| R4 | 均勻建造 | **未實作**（`UpgradePropertyCommand` 無均勻建造檢查） | 需在升級驗證加入「同區域內建築等級差 ≤ 1」規則與錯誤碼 `UnevenBuilding` |
| R5 | 升級／賣建築 | 升級已實作（`UpgradePropertyCommand`、`CanUpgradeOwnedProperty`）；**賣建築未實作** | 需 `SellBuildingCommand`（賣價＝升級費用 50%）、`PropertyBuildingSold` 事件、均勻拆除規則（先拆最高級） |
| R6 | 抵押與贖回 | **未實作** | 需 `MortgagePropertyCommand`（抵押金＝購買價 50%）、`RedeemPropertyCommand`（贖回＝抵押金 ×1.1 或 +10% 利息）、`PropertyState.IsMortgaged`、抵押中地產不可升級/收租為 0、`PropertyMortgaged`/`PropertyRedeemed` 事件 |
| R7 | 過起點薪水 | 已實作（`PassThroughTriggerKind.GrantStartSalary`、`SalaryCollected`、`StartBonus=200`） | 需補測試：經過 vs 停在起點都給薪；從監獄出獄經過起點是否給薪（規則需定） |
| R8 | 稅金格 | 已實作（`TaxAmount=100`，自動結算） | 需確認稅金格種類（所得稅/奢侈稅）是否要分兩種；破產順序見 R12 |
| R9 | 免費停車 | **未實作**（`BoardTileType` 無 FreeParking；無累積獎金池） | 需 `FreeParking` 格類型＋`FreeParkingJackpot` 累積池（稅金/罰金/卡牌罰款注入），停車即得 |
| R10 | 監獄／法院流程 | 已實作（`Detain`、`PrisonAttemptsRemaining`、`CourtRuled`、`LastCourtDiceResult`、保釋金 $100） | 需補：三次同點入獄（R2）、保釋/出獄卡、監獄中仍可收租/交易/抵押（規則需定）、法院罰金注入免費停車池（R9） |
| R11 | 機會／命運卡 ≥12 張、資料驅動、卡面用代碼 | 僅 8 張硬編碼於 `GameSession.cs:10-23`（4 機會＋4 命運），英文 title/description 寫死在 Core | 需 ≥12 張（建議 16：8 機會＋8 命運）、移到資料檔（`Content/cards.json` 或 `MapCard` 工廠）、卡面只留 `cardId`＋`effect`＋`amount`，文字全部走本地化 key |
| R12 | 購買或放棄 → 放棄後拍賣 | **未實作**（放棄＝直接結束，無拍賣） | 需 `AuctionState`（出價者/最高價/倒數）、`PlaceBidCommand`/`PassAuctionCommand`、流拍歸銀行、`AuctionStarted`/`AuctionBidPlaced`/`AuctionEnded` 事件；Bot 需會出價 |
| R13 | 交易（現金＋地產，雙方確認簡化版） | 已實作兩階段交易（`ProposeTradeCommand`/`RespondTradeCommand`＋快照驗證、`TradeProposalAlreadyPending` 等錯誤碼） | 需補：交易內容擴充（可含建築？建議不可，建築隨地產走）、交易 UI 雙欄對照（I10）、熱座雙方確認流程（見 GAME_DESIGN §4 風險） |
| R14 | 破產處理順序與資產移交 | 已實作（租金破產→地產移交債權人；稅金破產→地產回銀行；`PlayerBankrupt` 事件；破產地產等級重設已修） | 需補：破產時**先賣建築→再抵押→再移交**的順序（目前直接移交）；移交時抵押狀態處理（債權人繼承抵押或先贖回？規則需定）；破產玩家未回應的交易提案自動作廢（已有 `TradeProposalExpired`，需測試） |
| R15 | IEffect / ITurnHook 擴充點 | **未實作**（`PassThroughTriggerKind` 是寫死的 enum；無 Effect/Hook 介面） | 需 `IEffect`（OnLanded/OnPassThrough/OnTurnStart…）、`ITurnHook`（BeforeRoll/AfterMove/BeforeEndTurn…）、註冊表＋管線；Phase 3 卡牌/技能都掛這裡 |
| R16 | 非法操作回傳明確錯誤碼 | `CommandErrorCode` 16 碼已存在且 Core 把關 | 需補：`AuctionInProgress`、`PropertyMortgaged`、`UnevenBuilding`、`NotEnoughToRedeem`、`AuctionBidTooLow`、`AuctionNotActive`；所有新命令都要有對應錯誤碼與測試 |

**小結**：Phase 1 真正要從零做的是 R2、R4、R5（賣建築）、R6、R9、R11（擴充）、R12、R15；R1/R3/R7/R8/R10/R13/R14 是「已有骨架、需補規則細節＋測試＋事件」。

---

## 5. 本地化缺口

- Godot 端 **零本地化**：`GodotGameplayHud.cs` 約 60+ 處硬編碼繁中字串（開局設定、HUD 標籤、按鈕、決策列、交易表單、勝利畫面）；`GodotBoardView.cs:146-153` 格子類型標記（出發/監獄/醫院/法院/機會/命運/交通）也是硬編碼繁中；`RichmanMain.cs:32,60,75` 玩家名稱硬編碼。
- 無三語切換 UI（Unity 版有 `RichmanLocalization.cs` 三語 key-table，但 key-space 停在舊 Toy City 地圖，48 格新地圖/新 district/卡牌全無 key；且 Unity 已凍結，不應回頭補）。
- 無 `.po`/`.csv`/`TranslationServer` 資源；無語言保存（`user://` 設定）。
- Core 的 `LastEventMessage` 仍有中英混雜字串（舊 AUDIT §3.2 仍有效，標注 TODO(Phase4) 待退役）——新程式碼不得再依賴它，一律用 `GameEvent`＋本地化 key。
- 驗收：三語（繁中/EN/日）切換後無缺字、無溢出、無逐字換行（對照 V9）。→ `rm-godot-ui`（Phase 2/3）

---

## 6. 技術債與已知缺陷

### T-1. `BoardConstraintTests.Accepts_BranchTileWithoutDeclaredRejoinId` 失敗（已知，Phase 1 由 Core 處理）
- 現象：測試預期「分支格不宣告 `RejoinsAtId` 也能建構」（ADR-0002：`RejoinsAtId` 降級為佈局提示），但 `Board.cs` 的 `ValidateReachableFromStart`（一般圖 BFS 連通性驗證）會拒絕這份棋盤資料——因為測試 fixture 中 `branch` 格**沒有任何入邊**（start→rest→start 成環，branch 不可達），與「從 Start 可達所有格」的新規則矛盾。
- 根因：測試 fixture 與新驗證規則不一致，**不是** `ValidateReachableFromStart` 本身錯誤（連通性驗證是 ADR-0002 刻意保留的規則）。
- 建議修法（擇一，交 `rm-core-dev` 於 Phase 1 處理並記錄為刻意變更）：
  1. **（建議）修測試 fixture**：讓 `start` 或 `rest` 的 `next` 包含 `branch`（例如 `Tile("start", ..., next: new[] { "rest", "branch" })`），保留「不宣告 RejoinsAtId 也合法」的測試意圖；
  2. 或把該測試改為 `Rejects_...` 並改名，明確表達「不可達的分支格仍被拒絕」。
  - 不建議：放寬 `ValidateReachableFromStart`（會讓孤島格合法化，破壞一般圖驗證）。
- 驗證：`dotnet test Assets/Scripts/Core/Tests/Richman.Core.Tests.csproj --configuration Release` 全綠。

### T-2. 測試基準已過期
- 舊 AUDIT（2026-10-20）記錄 32/32 全綠；目前依任務回報有 1 個失敗（T-1）。實際數字需 `rm-qa-ops` 重跑確認並更新本文件。

### T-3. 模擬基準的平衡統計意義有限
- 舊基準：1000 局、avg 238.97 回合（`TurnLimit=240` 是**每位玩家**的回合計數，實際約 60 輪）、P1 27.8% vs P4 21.2%（先手優勢）、絕大多數對局靠淨值平手裁定。Phase 1 改規則後必須重跑並重新記錄（勝率、平均回合數、破產率），否則無法判斷新規則是否破壞平衡。→ `rm-qa-ops`

### T-4. 舊 AUDIT 仍有效的項目（未修）
- B1 確定性破口：`GameSession.cs:34` `_random = random ?? new SeededRandom(Environment.TickCount)`；Godot 端未注入 random（骰子固定 seed 928371、卡牌/法院用 TickCount）。Phase 1 必須修：Godot 端注入 `SeededRandom(seed)`，seed 由開局設定決定並顯示（可重播）。
- B2 組件邊界：Godot csproj 以 Compile Include 吸收 Core 原始碼，`internal` 全開（`GodotBoardView.cs:159` 曾用 `ContainsOrdinal`，現已改為自有 helper，但邊界仍無編譯器防護）。建議 Phase 1 改 `ProjectReference` 獨立組件。
- B3 無重播測試：現有測試大量斷言 `LastEventMessage` 文字；Phase 1 改規則時這些測試會整批失效，需先做 T3（斷言去字串化）。
- `async void` 無 try/finally：`RichmanMain.cs:119-159`，動畫途中拋例外會讓 `_busy` 永久鎖死。
- `GodotBoardView.cs:209-225`：建築節點 `QueueFree` 未先 `RemoveChild`，同名節點累積。
- `SeededRandom.NextInt` modulo bias（`Dice.cs:44`）。
- 監獄格 `EffectAmount=1` 被 `Imprison(3)` 忽略（資料與程式各說各話）。
- `TurnNumber` 每換人 +1 而非每輪 +1，`TurnLimit=240` 命名易誤讀。
- 停在自己地產可升級「任意」自有地產（`GameSession.cs:282`），是否刻意待產品確認。
- 破產收歸銀行未重設 UpgradeLevel：**已修**（`GameModel.cs:238` 註解確認重設），舊 AUDIT 此項可結案。
- 交易無對方同意：**已修**（兩階段交易＋快照驗證），舊 AUDIT 此項可結案。
- Command→Event 模型：**已建立**（`Events/GameEvent.cs` 完整階層＋`CommandResult.Events`），舊 AUDIT「差距：高」可降級為「已落地，待 Presentation 全面改用」。
- `GetLegalCommands`：**已建立**（`LegalCommands.cs`），但 HUD/Bot 是否已全面改用需 `rm-qa-ops` 確認。

### T-5. artifacts 目錄
- `artifacts/screens/` 已建立並有 9 張截圖（本次審查依據）。截圖工具（`GodotProject/Tools/ScreenshotRunner/`）存在，可重複產出。

### T-6. 內容管線缺失
- 無 `Content/` 目錄、無 schema、無 loader/validator；地圖（`Board.cs:381+`）、卡牌（`GameSession.cs:10-23`）、保釋金/罰金/法院門檻（`GameSession.cs:157-158,399,407`）全部硬編碼。Phase 1 R11 卡牌資料驅動化時一併建立 `Content/cards.json`＋載入器＋驗證器。

---

## 7. 驗收基準（2026-11-04 更新，Phase 1 最終基準；主控親自以 `--artifacts-path "$env:TEMP\..."` 重跑）

> 註：此機器 WDAC 會封鎖 repo bin 目錄 dll（0x800711C7），`dotnet test`/`dotnet run` 需加 `--artifacts-path` 指向 temp 目錄。

1. `dotnet test Assets/Scripts/Core/Tests/Richman.Core.Tests.csproj --configuration Release --artifacts-path "$env:TEMP\richman_artifacts"` — **133/133 通過**。
2. `dotnet build Tools/Simulation/Richman.Simulation.csproj --configuration Release --artifacts-path "$env:TEMP\richman_artifacts"` 後 `dotnet "$env:TEMP\richman_artifacts\bin\Richman.Simulation\release\Richman.Simulation.dll" 1000` — 1000 局完成、0 例外/死鎖、**平均 240 回合（觸 TurnLimit=240，命運由淨值裁定）**、**破產 4 次（0.4%）**、**冠軍平均淨值 4977**、**拍賣 964 次**、勝率 **P1 29.8% / P2 26.1% / P3 23.5% / P4 20.6%**、`SimulationResults.csv` 1001 行（含 bankruptCount、winnerNetWorth 欄位）。
3. `dotnet build GodotProject/Richman.Godot.csproj`（Debug 與 Release） — 0 警告 / 0 錯誤。
4. 截圖：`artifacts/screens/*.png`（Phase 0 產出 9 張；Phase 2 每完成一項互動需補新截圖）。

**平衡觀察（2026-11-04 R5 裁定後更新）**：使用者選擇「調整經濟參數」。自動變賣退款 50%→20%、抵押價值 50%→20%（DECISIONS.md）。最終：破產率 **0.4%**（4/1000）、測試 149/149、勝率 P1 29.8 / P2 26.1 / P3 23.5 / P4 20.6。1000/1000 局仍觸 TurnLimit=240（60 輪/局）。若要破產成為常態需調整薪水/起始金/租金/TurnLimit——較大平衡工程，待使用者另行裁定；Phase 2 破產演出以低起始金測試場景呈現。

---

## 8. 修改清單總表（依優先級）

| 優先 | 項目 | 負責 | Phase |
|---|---|---|---|
| P0 | T-1 失敗測試修復（fixture 或改名） | rm-core-dev | 1 |
| P0 | R2 雙骰/同點再擲/三次同點入獄 | rm-core-dev | 1 |
| P0 | R12 拍賣（購買放棄→拍賣） | rm-core-dev | 1 |
| P0 | R6 抵押與贖回 | rm-core-dev | 1 |
| P0 | R11 卡牌 ≥12 張資料驅動 | rm-core-dev | 1 |
| P0 | R15 IEffect/ITurnHook 擴充點 | rm-core-dev | 1 |
| P1 | I1 地圖懸停/點擊＋I2 地產卡 | rm-godot-ui | 2 |
| P1 | I6 升級確認按鈕＋I8 餘額預覽/不足停用 | rm-godot-ui | 2 |
| P1 | I3 鏡頭跟隨/聚焦/Tab 總覽 | rm-godot-ui | 2 |
| P1 | I9 收租金錢飛行＋I7 回合橫幅 | rm-godot-ui | 2 |
| P1 | I11 事件紀錄＋I12 玩家面板可點 | rm-godot-ui | 2 |
| P1 | I13 快捷鍵＋I14 Bot 入口與延遲 | rm-godot-ui | 2 |
| P1 | V9 右側面板重構（截斷/換行） | rm-godot-ui | 2 |
| P2 | V1/V2 光照陰影、V3 標籤、V4 Theme、V5 按鈕五態 | rm-godot-ui | 3 |
| P2 | V6 棋子剪影/光環、V7 建築等級、V10 勝利/破產演出 | rm-godot-ui | 3 |
| P2 | V8 色票統一、V11 骰子縮放、V12 主選單 | rm-godot-ui | 3 |
| P2 | I5/I15 音效接口（CC0） | rm-godot-ui | 3 |
| P2 | §5 本地化三語＋切換 UI | rm-godot-ui | 2/3 |
| P2 | T-4 B1 確定性（Godot 注入 seed）、B2 ProjectReference | rm-core-dev / rm-godot-ui | 1 |
