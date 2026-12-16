# ARCHITECTURE — Richman Godot 4.x 純 GDScript 架構

版本：1.0（2026-12-16）
對象：Lead（整合與驗收）、Muse（`Scripts/core/**`、`Scripts/data/**`、`Scripts/ai/**`、`Data/**`、`Tests/**`）、SubQ（`project.godot` 以外之呈現、場景、UI、資產、本地化、工具；見分工表）

---

## 1. 架構邊界

```text
Input / UI (SubQ)                     AI Controller (Muse)
      │ 命令                                  │ 命令
      ▼                                       ▼
┌─────────────────────────────────────────────────────┐
│ GameSession (Scripts/core, 純 RefCounted, 無 Node)  │
│  - 唯一權威 state（JSON 可序列化 Dictionary）        │
│  - execute(command) -> {ok, error, events[]}        │
│  - get_legal_commands(player_id)                    │
│  - serialize() / from_state()                       │
└─────────────────────────────────────────────────────┘
      │ state + events[]（僅資料，無本地化文字）
      ▼
Presentation (SubQ)：BoardView / PawnView / Hud / Modals / Localization / Audio
```

**鐵則**
1. `Scripts/core/**`、`Scripts/data/game_data.gd` 不 `preload`/引用任何 `Node`、Scene、UI、`FileAccess`、`res://`、`OS`、`Engine`、`Input`。核心可用 `Math`、`RefCounted`、`Dictionary`、`Array`、GDScript 內建。
2. Core 不輸出玩家可見文字；`name_key` 等本地化 key 可存放於 Data，事件只帶 id/key/數值。事件中的 key 僅供 Lookup，不得含自然語言。
3. Presentation 不以 Transform 位置、動畫完成與否決定規則狀態；只讀 `session.state` 與事件呈現。動畫結束後才接受下一批輸入，但規則結算已在 `execute` 內完成。
4. AI 只透過 `session.get_legal_commands`、`session.state`（唯讀）與 `session.execute`；不得直接改 state；不得產生非法命令。
5. 每個 `execute` 呼叫要麼完全成功（state 更新、回傳 `ok:true` 與 events），要麼完全失敗（state 不變、`ok:false,error`、events=[]）。Muse 需以「先驗證、後套用」或 state 快照還原確保交易性。

### 1.1 目錄與檔案所有權

| 路徑 | 擁有者 | 說明 |
|---|---|---|
| `GodotProject/project.godot`、`icon.svg`（如新增）、`export_presets.cfg` | Lead（與 SubQ 協調） | 專案設定、autoload、input map、顯示/渲染設定 |
| `GodotProject/Scenes/**`、`Scripts/presentation/**`、`Scripts/ui/**`、`Scripts/visual/**`、`Scripts/audio/**` | SubQ | Main.tscn、3D 場景、HUD、選單、動畫、音效、App 狀態機、Localization autoload（`Scripts/presentation/localization.gd` 或 `Scripts/ui/`） |
| `GodotProject/Assets/**`、`Localization/**`、`Themes/**`、`Shaders/**` | SubQ | 模型、貼圖、字型、主題、本地化表、manifest |
| `GodotProject/Tools/**` | SubQ | 截圖、效能量測腳本（可執行） |
| `GodotProject/Scripts/core/**`、`Scripts/ai/**`、`Scripts/data/**` | Muse | 規則核心、資料載入/驗證、AI 控制器 |
| `GodotProject/Data/*.json` | Muse（Lead 先建初稿） | board/properties/characters/items/cards/config |
| `GodotProject/Tests/**` | Muse | 核心測試、1000 場模擬、結構驗證（可讀 Data/Localization 檢查 key 完整性） |
| `docs/MUSE_REPORT.md`、`docs/SUBQ_REPORT.md` | 各自 | 完成報告（不可編輯他人報告） |
| `docs/TASKS.md` | 共用（各自附加/更新自己任務列） | 任務看板 |
| `docs/` 其他、`README.md`、`.opencode/agents/**` | Lead | 主文件與代理設定 |

- 跨邊界需求（例如 Core 需要新資料欄位、SubQ 需要新事件）由提出方在自己的 `docs/*_REPORT.md`、`docs/TASKS.md` 記錄並通知 Lead；不得直接改他人的檔案。SubQ 可唯讀 `Scripts/core/**` 與 `Data/**`；Muse 可唯讀 `Localization/**` 以核對 key（不可改）。
- `project.godot` 的 autoload 與 input map 由 SubQ 提出需求或透過 Lead 修改；SubQ 不得修改 Core 腳本以繞過問題。

---

## 2. 核心資料模型（`GameSession.state`）

state 為純 Dictionary（JSON 可序列化：只使用 Dictionary、Array、String、int、float、bool、null）。必要公開欄位如下（`*` 為 Presentation/AI 可依賴；其餘 `_` 開頭為核心內部流程欄位，儲存但呈現不應依賴）：

```gdscript
state = {
  "schema_version": 1,
  "config": {
    "player_count": 2..4, "human_index": 0,
    "character_ids": ["agent", "banker", ...],   # 長度=player_count, 不可重複
    "difficulty": "normal", "seed": int
  },
  "seed": int,                 # 本局 seed（若 config 未給，new() 以亂數產生後寫入）
  "rng_state": int,            # xorshift32 狀態（非 0）
  "phase": "waiting_roll" | "awaiting_decision" | "awaiting_action" | "finished",  # *
  "round_number": int,         # * 初始 1
  "turn_count": int,           # * 累計玩家回合
  "lap_count": int,            # * 過起點次數（占卜師用）
  "current_player_index": int, # * 玩家 id
  "players": [                 # * 依 id 排序
    {
      "id": int, "is_human": bool, "character_id": String, "name_key": "character.<id>.name",
      "cash": int, "debt": int, "items": [String, ...],   # 陣列可重複，總數 <= 4
      "position": int,        # 0..31
      "detained": null | {"kind": "jail"|"island"|"hospital", "turns_left": int}, # *
      "eliminated": bool,
      "turns_taken": int,
      "active_cooldown": int, "active_uses_left": int,     # *
      "used_item_this_turn": bool, "used_active_this_turn": bool, # *
      "trade_proposals_this_turn": int,
      "consecutive_doubles": int,
      "active_blocked_turns": int,
      "emergency_loan": null | {"principal": 300, "amount_due": 345, "due_turns_taken": int},
      "statuses": {            # 全部 bool/int，初始值見下
        "shield_active": false, "salary_double": false, "lucky_charm_active": false,
        "loaded_dice_active": false, "advantage": false, "repair_immune": false,
        "bankruptcy_protection_active": false,
        "photo_penalty_turns": 0, "musician_penalty_turns": 0,   # 各含 turns_left + applied_turn
        "photo_penalty_applied": 0, "musician_penalty_applied": 0,
        "active_blocked_applied": 0,
        "stall_bonus": null | {"amount": 25|30, "turns_left": int, "applied_turn": int},
        "fortune_redo_used_lap": -1,
        "thief_stolen_this_turn": false, "musician_tip_this_turn": false,
        "action_taken_this_turn": false, ...
      },
      "stats": { "rents_paid": 0, "rents_collected": 0, "properties_bought": 0, ... } # 可選，模擬用
    }
  ],
  "properties": {              # * key = property_id（= str(tile_index)，如 "1"）
    "<property_id>": {
      "tile_index": int, "owner_id": -1, "level": 0, "mortgaged": false,
      "upgrade_unlocked": false,   # D-035：購買後為 false，再次抵達（落點結算）才解鎖升級
      "rent_bonus_pct": 0, "temporary_rent_bonus_pct": 0, "temporary_rent_turns": 0,
      "temporary_rent_applied_turn": 0, "temporary_rent_owner_id": -1,
      "protected_turns": 0, "protected_blocks_upgrade": false, "protected_applied_turn": 0,
      "protected_caster_id": -1, "rent_boosted": false
    }
  },
  "district_boosts": { "<district_id>": null | {"pct": 40, "turns_left": 3, "applied_turn": int, "owner_player_id": int} },
  "merchant_stock": { "escape_pass": 2, "loaded_dice": 2, ... },   # 初始 0 或全 2 皆可；落地刷新為 2
  "decks": {
    "chance":  {"draw_pile": [card_id...], "discard": [card_id...]},
    "destiny": {"draw_pile": [card_id...], "discard": [card_id...]}
  },
  "pending": null | { ...見 2.1 },   # *
  "hospital_skip": false,            # * 僅在醫院回合 skip 的 awaiting_action 為 true
  "must_end_turn": false,            # 內部：拘留失敗/成功後之 awaiting_action 限制
  "winner_id": -1,                   # * finished 時有效
  "finish_reason": "",               # * "last_player_standing" | "round_limit" | ""
  "rankings": [],                    # * finished 時 player id 由高到低
  "last_dice": [0, 0], "last_move_total": 0, "last_roll_purpose": "", # 呈現輔助（可選）
  "flow": { ... }                    # 核心內部（pending 解決後續、本次移動是否雙骰、落點鏈等），可序列化
}
```

- `statuses` 中任何有 `*_turns` 的計時效果欄位需同時記錄 `applied_turn`（施放/施加時的 `turn_count`），作為 `end_turn` 倒數判斷（`turn_count > applied_turn` 才扣）。Muse 可合併成 `{"photo_penalty":{"turns":0,"applied":0}}` 等，但 `serialize`/`from_state` 必須完整保存；文件與程式註解需對齊。上方結構為最小需求，新增欄位要更新本節與 `docs/MUSE_REPORT.md`。
- `phase == "awaiting_decision"` 必然 `pending != null`；反之亦然。`finished` 時 `pending == null`、`rankings` 非空、`winner_id` 合法。

### 2.1 `pending` 結構（決策契約）

所有 pending 都有：`type`、`decision_id`（整數遞增或 UUID 字串，唯一）、`player_id`（必須回應的決策者 id）。

| type | 額外欄位 | 合法 choice（`resolve_decision`） | 決策者 |
|---|---|---|---|
| `buy_property` | `tile_index`, `property_id`, `price`（已含房仲折扣）, `discounted`: bool | `"buy"`（需現金≥price）、`"decline"` | 當前玩家 |
| `airport_flight` | `tile_index`（機場格）, `fee`: 60, `destinations`: `[1,8,15,23,29,33]`, `free`: bool（飛行員） | `{"action":"skip"}` 或 `{"action":"fly","tile_index":t}`（t ∈ destinations；現金≥fee 或 free） | 當前玩家 |
| `card_choice` | `deck`, `card_id`, `options`: `[{"id": option_id, "title_key": "card.<id>.choice.<opt>.title"}, ...]` | option id 字串 | 當前玩家 |
| `trade_offer` | `from_id`, `offer`: `{cash:int, property_ids:[...]}`, `request`: `{cash:int, property_ids:[...]}` | `"accept"`, `"decline"` | 交易對象（target） |
| `fork_choice` | `tile_index`（分岔格 8/26）, `options`: `[{next_index, preview:[...]}]`, `remaining_steps`, `step_index`, `total_steps`, `is_double`, `from_card` | `{"action":"take_route","next_index":t}`（t ∈ options） | 當前玩家（或該回合 AI） |

- `get_legal_commands(player_id)` 在 `awaiting_decision` 只對 `pending.player_id` 回傳 `resolve_decision` 命令清單（每個合法 choice 一筆，含 `decision_id`）。對其他玩家回傳 `[]`。
- `resolve_decision` 驗證 `player_id == pending.player_id`、`decision_id == pending.decision_id`、choice 合法；否則回傳錯誤且不變更 state。
- pending 解決後核心清除 pending、更新 `flow`，繼續同一落點鏈或恢復 `awaiting_action` / `waiting_roll`（雙骰）。事件序列包含 `DecisionResolved{player_id, decision_id, decision_type, choice}` 之後的效果事件。

### 2.2 事件（events）

`execute` 回傳的 events 為 `Array[Dictionary]`，每個含 `"type": String` 與該事件參數；順序即時間順序（動畫佇列依序播放）。至少包含以下類型（Muse 可增補；最終清單與欄位寫入 `docs/MUSE_REPORT.md`）：

| 類型 | 必要參數 |
|---|---|
| `GameStarted` | `seed, player_count, human_index, difficulty, player_ids, character_ids` |
| `TurnStarted` | `player_id, round_number, turn_count` |
| `TurnEnded` | `player_id` |
| `TurnSkipped` | `player_id, reason` |
| `DiceRolled` | `player_id, dice:[a,b], raw_total, total_move, purpose:"normal"|"escape"` |
| `PawnStepped` | `player_id, from, to, step, total_steps` |
| `PawnTeleported` | `player_id, from, to, reason`（airport、teleport_ticket、card、go_to_*、pilot、guide? guide 為步行可發 PawnStepped；teleport 類用此事件） |
| `SalaryCollected` | `player_id, base, amount, doubled` |
| `InterestCharged` | `player_id, rate, interest, new_debt` |
| `TileResolved` | `player_id, tile_index, tile_type` |
| `PropertyPurchased` | `player_id, property_id, tile_index, price` |
| `PurchaseDeclined` | `player_id, property_id` |
| `PurchaseUnavailable` | `player_id, property_id, price`（可選提示） |
| `PropertyUpgraded` | `player_id, property_id, level, cost, free:bool` |
| `PropertyUpgradeUnlocked` | `player_id, property_id, tile_index`（再次抵達時由 false→true） |
| `ForkRouteChosen` | `player_id, from_tile, to_tile` |
| `BuildingSold` | `player_id, property_id, level, amount, forced:bool` |
| `PropertyMortgaged` | `player_id, property_id, amount, forced:bool` |
| `PropertyRedeemed` | `player_id, property_id, cost` |
| `RentWaived` | `player_id (owner), tenant_id, property_id, reason` |
| `RentPaid` | `from, to, property_id, amount, breakdown:{base, pct_total, after_bonus, discount, flat, payer_id, ...}` |
| `PaymentMade` | `from, to (-1=bank), amount, original_amount, reason, absorbed(可選)` |
| `MoneyGained` | `player_id, amount, reason, card_id(可選)` |
| `MoneyTransferred` | `from, to, amount, reason`（小偷被動/演出） |
| `PlayerBankrupt` | `player_id, creditor_id, reason, transferred_property_ids, cash_paid, building_value, surcharge(可選)` |
| `CardDrawn` | `player_id, deck, card_id` |
| `CardResolved` | `player_id, deck, card_id, effect_type, details:Dictionary` |
| `CardDiscarded` | `deck, card_id, reason` |
| `CardEffectNegated` | `player_id, card_id, source` |
| `DeckReshuffled` | `deck` |
| `DecisionRequested` | `decision_id, decision_type, player_id, ...pending 公開欄位` |
| `DecisionResolved` | `decision_id, decision_type, player_id, choice` |
| `ItemPurchased` | `player_id, item_id, price, stock_left, inventory_count` |
| `ItemUsed` | `player_id, item_id, params, remaining_count` |
| `ItemEffectTriggered` | `player_id, item_id, ...`（防護盾/幸運符/等被動觸發） |
| `ItemAcquired` | `player_id, item_id, source` |
| `ItemStolen` | `from, to, item_id` |
| `ActiveSkillUsed` | `player_id, character_id, skill_id, params, uses_left, cooldown` |
| `PassiveTriggered` | `player_id, character_id, effect, ...details`（可含 amount、target 等） |
| `Detained` | `player_id, kind, turns_left, source` |
| `Released` | `player_id, kind, reason` |
| `EscapeSucceeded` | `player_id, via:"pay"|"item"|"dice"|"skill"` |
| `EscapeFailed` | `player_id, turns_left` |
| `AirportFlightOffered` | `player_id, fee, destinations, free` |
| `AirportFlightDeclined` | `player_id` |
| `PlayerFlew` | `player_id, from, to, fee` |
| `MerchantStockRefreshed` / `MerchantVisited` | `player_id, stock` |
| `BankLoanTaken` | `player_id, amount, debt, cash` |
| `BankRepaid` | `player_id, amount, debt, cash` |
| `EmergencyLoanTaken` | `player_id, principal, amount_due, due_turns_taken` |
| `EmergencyLoanDue` | `player_id, amount` |
| `TradeProposed` | `from_id, target_id, offer, request, decision_id` |
| `TradeResolved` | `accepted, from_id, target_id, offer, request, reason(可選)`（decline 也用此） |
| `GameFinished` | `winner_id, rankings, reason, net_worths:{player_id: int}` |
| `TurnEffectExpired`（可選） | `player_id, effect` |

- 金錢收入若已由專屬事件代表（`SalaryCollected`）則不再重複發 `MoneyGained`；其餘現金增加（卡片、技能、股息、被動）需能由事件序列唯一重建現金變化。Muse 必須在測試中做「事件套用 vs state 一致」或至少檢查關鍵事件參數與 state。
- 事件參數不得包含本地化文字；若要給 UI 顯示原因，用 `reason`/`effect` 等穩定的英文代碼，Localization 以 `event.<type>.<reason>` 等 key 對應。

---

## 3. 公開 API

### 3.1 `GameData`（`res://Scripts/core/game_data.gd`，純資料類別）

- `class_name` 避免與 Godot 內建衝突；Muse 可決定是否設 `class_name GameData`（建議設，方便 Presentation 型別標註；因核心可獨立 test 以 `preload` 路徑引用更穩）。
- 建構：`GameData.from_dicts(board: Dictionary, properties: Dictionary, characters: Dictionary, items: Dictionary, cards: Dictionary, config: Dictionary)` → 回傳 `GameData` 實例，含：
  - `config: Dictionary`（合併 config.json 預設值）
  - `board: Array`（32 個 tile dict，index 對齊 0..31；每項 `{index, type, col, row, district, property_id}`）
  - `board_by_index`、`district_tiles: {district_id: [tile_index...]}`、`districts: Array`、`airport_destinations: Array[int]`、`facility_tile_indices`、`property_tile_indices`、`construction` 等
  - `properties: Dictionary`（property_id → 規格：`{id, tile_index, district_id, price, base_rent, upgrade_cost, rent_levels, mortgage_value, redeem_cost, building_sell_value, name_key}`；`GameData` 建構時可重算/驗證公式）
  - `characters: Dictionary`（id → 角色定義，含 passive/active、cooldown、uses、timing、model_asset_id 等）
  - `items: Dictionary`、`cards: Dictionary`、`card_ids_by_deck: {chance:[...], destiny:[...]}`
  - `errors: Array[String]`（驗證錯誤；`validate()` 靜態方法回傳 `Array[String]`）
- `Scripts/data/data_loader.gd`（Godot 層，可用 FileAccess）：`static func load_game_data(base_dir := "res://Data") -> GameData` 讀取 6 個 JSON 並呼叫 `GameData.from_dicts`；缺檔/JSON 解析錯誤/驗證錯誤需清楚回報（`push_error` 並保留 errors；載入失敗時 `GameData.errors` 非空）。測試與模擬用此 Loader 或直接 `GameData.from_dicts`。
- Data 驗證（Loader/GameData 與測試皆檢查）：棋盤為 48 格有向圖（index 0..47 無重複、每格 `next` 非空且合法、每格自起點可達且可回起點、無死路；分岔格 8/26 各有 2 條 next）、6 區各 5–6 塊（district tiles 與格上 zone 一致）、共 35 地產（與 property 格數一致，每塊地產有對應 tile_index 且公式正確）；機場目的地為合法不重複格號；cards 共 24（12+12），id 唯一；characters 24 個 id 唯一且 active timing/cooldown/uses 合理；items 6 種；config 齊全。舊 32 格存檔因地產 id/格數不符將被 `from_state` 拒絕（load_error，不 crash）。Localization key 存在性由測試核對（Core 不直接讀 Localization）。

### 3.2 `GameSession`（`res://Scripts/core/game_session.gd`）

```gdscript
extends RefCounted

static func new_game(config: Dictionary, data: GameData) -> GameSession
    # config: player_count:int(2..4), human_index:int=0, character_ids:Array[String] (或 int 1..24),
    #         difficulty:String="normal", seed:int(可省略)
    # 驗證失敗：session.state["phase"]="finished" 不合適；定義 static validate_config(config, data) -> Array[String]
    # 無效 config 時 new_game 回傳 session 並設 load_error 非空、state 為空？改為拋出 push_error + assert？GDScript 無例外；
    # 規格：new_game 先以 GameData.validate_new_game_config(config) 驗證，若不合法回傳 null 並 push_error（呼叫端需檢查 null）。
static func from_state(state: Dictionary, data: GameData) -> GameSession
    # 回傳新 session；成功時 session.load_error == ""；失敗時 session.load_error 非空、session.state 仍為傳入值但不可用。
    # 驗證：schema_version、必要欄位型別、phase 合法、players 數量/角色/現金非負、pending 結構、rng_state != 0、properties 對齊、decks 卡片存在等。
static func validate_config(config: Dictionary, data: GameData) -> Array[String]
var state: Dictionary
var data: GameData
var load_error: String
func execute(command: Dictionary) -> Dictionary
    # 回傳 {"ok": bool, "error": "", "events": Array[Dictionary]}
    # 只接受 Dictionary 且含 type:String；不修改傳入 command/state 以外的東西。
func get_legal_commands(player_id: int) -> Array[Dictionary]
func serialize() -> Dictionary            # deep duplicate of state（JSON 安全）
func get_net_worth(player_id: int) -> int
func get_available_credit(player_id: int) -> int
func get_property_id_for_tile(tile_index: int) -> String  # "" if none
# 可提供唯讀查詢輔助（get_legal_commands / state 已足夠）。
```

#### `get_legal_commands(player_id)` 格式

- 回傳可執行的命令字典清單；若 `player_id` 不是目前應行動者回傳 `[]`。
- 目前應行動者：`state.pending != null` → `pending.player_id`；否則 `current_player_index`（若 finished 回 `[]`）。
- 無參數命令直接是完整命令：`{"type":"roll_dice","player_id":pid}`、`{"type":"pay_escape_fee","player_id":pid}`、`{"type":"end_turn","player_id":pid}`、`{"type":"use_item","player_id":pid,"item_id":"escape_pass"}`、`{"type":"use_item","player_id":pid,"item_id":"shield_token"}` 等。
- 參數化命令：
  - `resolve_decision`：每個合法 choice 一筆 `{"type":"resolve_decision","player_id":decision_player,"decision_id":id,"choice":choice}`（`choice` 可為字串或字典，如機場 `{"action":"fly","tile_index":1}`）。
  - `upgrade_property`/`sell_building`/`mortgage_property`/`redeem_property`：每個合法地產一筆 `{"type":"...","player_id":pid,"property_id":pid_str}`。
  - `use_active_skill`：每個合法參數組合各一筆（如投資客 6 個區、攝影師每個合法目標、律師每個合法地產、計程車 3 個 steps、飛行員 18 個地產格、無參數技能一筆）。
  - `use_item`：每個可用道具一筆；`teleport_ticket` 若可用，每個合法地產格各一筆並含 `"params":{"tile_index":t}`。
  - `merchant_buy`：每個可買道具各一筆。
  - `bank_loan`：`{"type":"bank_loan","player_id":pid,"min":1,"max":available_credit}`（可執行任一 `amount` ∈ [min,max]；若 max<1 則不出現）；`bank_repay` 同理 `min:1,max:min(cash,debt)`。
  - `propose_trade`：`{"type":"propose_trade","player_id":pid,"target_ids":[...],"template":true}`（無法枚舉；AI 自行建構完整命令，session 驗證）。
- **AI 需能直接取用**：除 `bank_loan/bank_repay/propose_trade` 外，清單內每筆皆可直接傳入 `execute`。`resolve_decision` 清單直接來自 pending。
- 合法性需與 `execute` 完全一致（測試：對隨機狀態檢查 legal 命令皆能成功、非 legal 命令失敗或至少不破壞 state；玩家參數錯誤的錯誤碼正確）。

### 3.3 `AiController`（`res://Scripts/ai/ai_controller.gd`，`class_name AiController` 或 preload）

```gdscript
static func choose_command(session: GameSession, player_id: int) -> Dictionary
static func choose_trade(session: GameSession, player_id: int) -> Dictionary  # {} 表示不提議
```

- `choose_command` 必須回傳合法命令（含 `resolve_decision` 與所有必要參數）；若無合法命令回傳 `{}`（正常狀態不應發生，測試視為失敗）。
- 支援難度：`easy` / `normal` / `hard`（讀 `session.state.config.difficulty` 與 data）。即使簡單模式也必須完成所有流程並避免自殺式破產（破產可以發生但不得非法）。
- 使用 session 提供的資訊（`state`、`get_legal_commands`、`get_available_credit`、`data`）；不得使用 `randi()`/`RandomNumberGenerator` 等非決定性 API；如需權重/隨機選擇，用 `session.state.rng_state` 或 state 中的 seed + turn_count + decision_id 做穩定 hash 當偽隨機（不得改 state）。
- 交易提案/回應：`get_legal_commands` 在 awaiting_decision 提供 accept/decline；AI 直接選。提議交易由 `choose_trade(session, pid)` 產生完整 `propose_trade` 命令或 `{}`；模擬/呈現的 AI 驅動器在可提議時詢問（每回合最多一次，且僅在 awaiting_action 或雙骰待骰轉行動時）。
- `Scripts/ai/ai_driver.gd`（可選）：封裝單一玩家 AI 的迴圈，一次回傳下一個命令；模擬器與呈現皆可用 `AiController.choose_command`。

---

## 4. Data JSON 規格（`GodotProject/Data/`）

所有檔案 UTF-8 JSON；不得含自然語言（只含 `*_key` 本地化 key、id、數值）。

- **board.json**
```json
{
  "tiles": [
    {"index":0,"type":"start","col":0,"row":8,"district":"","property_id":""},
    {"index":1,"type":"property","col":1,"row":8,"district":"harbor","property_id":"1"},
    ...
  ],
  "districts": [
    {"id":"harbor","name_key":"district.harbor.name","color":"#E8634A","tiles":[1,2,4],
     "entry_tile":1,"landmark_asset_id":"prop_landmark_harbor"}
  ],
  "airport_destinations": [1,6,10,15,20,25]
}
```
- **properties.json**：`{"properties":[{"id":"1","tile_index":1,"district_id":"harbor","name_key":"property.1.name","price":120,"base_rent":12,"upgrade_cost":60,"rent_levels":[12,26,48,72],"mortgage_value":60,"redeem_cost":66,"building_sell_value":30}, ...]}`（id 採 `str(tile_index)`；全部 18 筆；數值與 GAME_DESIGN 3.1 表一致）。
- **characters.json**：`{"characters":[{"id":"agent","number":1,"name_key":"character.agent.name","title_key":"character.agent.title","desc_key":"character.agent.desc","passive":{"id":"agent_buy_discount","desc_key":"skill.agent.passive.desc"},"active":{"id":"agent_commission","name_key":"skill.agent.active.name","desc_key":"skill.agent.active.desc","cooldown":4,"uses":3,"timing":"action","requires_params":[]},"model_asset_id":"char_01_agent","color":"#E8634A"}, ...]}`（24 筆；timing ∈ `"action"|"idle"|"idle_detained"|"waiting_roll_move"|"release"`；`requires_params` 例：`["district_id"]`、`["property_id"]`、`["tile_index"]`、`["steps"]`、`["target_player_id"]`、`["own_property_id"]`、`[]`）。
- **items.json**：`{"items":[{"id":"escape_pass","name_key":"item.escape_pass.name","desc_key":"item.escape_pass.desc","price":160,"timing":"detained_escape","asset_id":"prop_item_escape_pass"}, ...]}`（6 筆）。
- **cards.json**：`{"cards":[{"id":"chance_bank_dividend","deck":"chance","negative":false,"title_key":"card.chance_bank_dividend.title","desc_key":"card.chance_bank_dividend.desc","effect":{"type":"gain_money","amount":60}}, {"id":"chance_choice_tip",...,"effect":{"type":"choice","options":[{"id":"cash","title_key":"card.chance_choice_tip.choice.cash.title","effect":{"type":"gain_money","amount":70}},{"id":"item","title_key":"...","effect":{"type":"gain_item","item_id":"loaded_dice"}}]}}]}`（24 筆，12+12）。
- **config.json**：GAME_DESIGN 第 11 節全部參數；另加 `"characters":`? 不放；`"ai": {"trade_value_thresholds": ...}` 可放 AI 調參（非玩家可見文字）。
- 本地化 key 清單（SubQ 需全部提供 zh_TW/en/ja；ja 可先 fallback en，但不得缺 key）：
  - `tile.<index>.name`（48 格，可含 corner 與特殊格）、`district.<id>.name`（6）
  - `property.<id>.name`（35）、`property.<id>.desc`（可選）
  - `character.<id>.name/.title/.desc`（24）
  - `skill.<id>.passive.name/.desc`、`skill.<id>.active.name/.desc`（24×2）
  - `item.<id>.name/.desc`（6）
  - `card.<id>.title/.desc`（24）與 choice option `card.<id>.choice.<opt>.title`（2 張 choice 卡各 2 選項）
  - `event.<type>.<reason>` 與通用事件文字、`ui.*`、`hud.*`、`menu.*`、`panel.*`、`decision.*`、`error.*`（錯誤碼對應）、`reason.*`、`difficulty.*`、`ai.*`、`settings.*`、`save.*`、`gameover.*`、`character.effect.*` 等；`Localization` 缺失時 fallback 到 key 本身以便抓漏。
  - 測試 `Tests/test_localization_keys.gd`（Muse 寫，讀 Localization/zh_TW.json 與 Data）：所有 Data 引用的 key 必須存在；SubQ 需確保補齊（key 以 GAME_DESIGN 的規格名稱或英文翻譯皆可，重點是存在且三語齊全）。

---

## 5. 存檔 / 讀檔

- Core 只負責 `serialize()`（deep copy，JSON 安全）與 `from_state()`（完整驗證）。`from_state` 必須拒絕：schema_version 不支援、缺必要欄位/型別錯、玩家數/角色不合法、phase 非法、pending 不合法、properties 不齊、rng_state==0、deck 含未知 card、回合/現金/地產/道具數值範圍錯、current_player_index 指向淘汰者等。失敗時 `session.load_error` 為穩定錯誤字串（`invalid_json`/`unsupported_version`/`invalid_state:<detail>`/`checksum_mismatch` 由 SaveManager 判斷）。
- Presentation `Scripts/presentation/save_manager.gd`（SubQ）：
  - 目錄 `user://saves/`；檔案 `slot_1.json`、`slot_2.json`、`slot_3.json`、`autosave.json`。
  - 檔案格式：
```json
{
  "format_version": 1,
  "app_version": "0.1.0",
  "saved_at_unix": 1765...,
  "meta": {"human_character":"agent","player_count":4,"round_number":12,"turn_count":37,"difficulty":"normal","seed":12345,"phase":"awaiting_action"},
  "checksum": "<sha256 hex of canonical JSON of state>",
  "state": { ...GameSession.serialize()... }
}
```
  - canonical JSON：`JSON.stringify(state, "", true)`（Godot 4 內建排序？`JSON.stringify` 依字典插入序；存檔與讀檔比對使用同一份文字：寫入時 `var state_text = JSON.stringify(session.serialize(), "", true)`，計算 `state_text.sha256_text()`，讀取時 `JSON.stringify(parsed["state"], "", true).sha256_text()` 需一致？JSON 解析後 key 順序通常保留但風險高；改用 `checksum = JSON.stringify(parsed_state, "", true).sha256_text()` 與儲存字串比對，若 Godot Dictionary 順序不穩則以遞迴排序 key 字串（SaveManager 提供 `_canonical(value)`）。規格：checksum 以遞迴 key 排序、無多餘空白的 canonical JSON 字串計算 SHA256。）
  - 讀檔流程：解析外層 JSON → 檢查 format_version → checksum → `GameSession.from_state` → 重建 UI/場景/表演佇列（不重播舊事件，直接以 state 重建棋子/建築/金錢/角色/HUD；若 pending 存在則顯示對應決策畫面）。任何錯誤顯示本地化錯誤（`save.error.corrupt` 等），不 crash、不覆寫現有存檔。
  - 自動存檔：每次完成一組人類命令的事件演出且無動畫、且非 `finished` 時寫入 `autosave.json`（或在 TurnStarted/TurnEnded 後寫入，不得在未完成 pending 的半套動畫中寫入）。主選單「繼續遊戲」讀 autosave；另提供手動 3 槽存/讀（Esc 選單與主選單），存檔時包含進行中 pending 也可（若動畫進行中，待演出完成才存；或暫停時先完成核心結算再存）。設定（語言、音量、動畫速度、全螢幕/視窗、鏡頭反轉等）另存 `user://settings.json`（與存檔分離）。
  - 測試（SubQ 以 headless script 或 Muse 核心測試模擬）：寫入→讀取 round-trip state 一致 → 續玩命令仍合法；損壞 JSON、缺欄位、壞 checksum、版本過新皆優雅失敗。詳細測試指令列於 `docs/TEST_PLAN.md`。

---

## 6. Presentation 架構要求（SubQ）

- **Main.tscn** 根 `Control` 或 `Node`（`Scenes/Main.tscn`）掛 `Scripts/presentation/main.gd`；`project.godot` 主場景指向它；`run/main_scene`；本專案不用 C#/csproj/Solution。
- App 狀態：`MENU`（3D 玩具城市背景 + 主選單：新遊戲/繼續/讀檔/設定/離開）、`NEW_GAME`（玩家數 2–4、人類角色選擇、AI 角色自動/手動、難度、seed 進階選項、開始）、`PLAYING`（3D 棋盤 + HUD + 面板/彈窗 + 鏡頭）、`PAUSED`（暫停選單：繼續/存檔/讀檔/設定/回主選單）、`GAME_OVER`（勝者/排名/淨資產/重新開始/主選單）。所有文字走 Localization（zh_TW 預設，en/ja 可切換並立即套用）。
- `GameData`/`GameSession` 由 Presentation 建立（`GameData` 用 DataLoader；`new_game` 用 UI config；`from_state` 用存檔）。AI 回合由 Presentation 驅動：等待動畫佇列為空後，呼叫 `AiController.choose_command(session, decision_maker)`（或 `choose_trade`），執行並播放事件；以 await/計時器控制節奏，不可阻塞主執行緒（每次只跑一個 AI 命令後 await 動畫/短暫停，避免一次 while 跑完整局凍結畫面）。人類回合：UI 依 `get_legal_commands(player_id=0)` 與 `state.phase/pending` 啟用按鈕，所有按鈕 emit 命令 → `session.execute` → 播放事件 → 更新 UI。
- 事件播放器：`EventAnimator` 佇列，逐一處理事件（骰子 tween、PawnStepped 逐格移動、PawnTeleported 弧線、MoneyGained/PaymentMade 金錢浮動、RentPaid 轉帳線/數字、PropertyPurchased/Upgraded/BuildingSold 建築模型切換、CardDrawn/CardResolved 卡牌翻面與效果、Detained/Released 欄杆/島/醫院演出、AirportFlightOffered/PlayerFlew 飛機飛行、MerchantVisited 商店、GameFinished 結果）；每個事件有合理時長（可被動畫速度設定縮放），動畫期間鎖輸入（避免與 state 不同步）；未知事件 type 記 warning 但不 crash；`GameFinished` 後切 GAME_OVER。
- HUD：頂部回合/階段/目前玩家；玩家面板（角色圖示/名稱、現金、淨資產、負債、地產數、道具、拘留狀態、目前回合高亮）；當前玩家行動列（擲骰、結束回合、銀行、商店、交易、技能、道具、地圖/地產）；事件紀錄/訊息 toast；地產詳情面板（點擊棋盤格或地產列表：名稱、區域、價格、租金表、等級、擁有者、抵押、升級/賣屋/抵押/贖回按鈕，依合法命令顯示）；銀行面板（現金/負債/額度/利率/借還款按鈕/還清）；商店面板（6 道具價格/庫存/背包數）；交易面板（選對象、雙邊現金與地產勾選、提案；收到提案時接受/拒絕彈窗）；技能/道具面板（冷卻/剩餘次數/參數選擇，例如目標玩家、地產、區域、步數、機場目的地）；決策彈窗（買地/機場/卡牌選擇/交易）；拘留面板（保釋金/船費/逃脫令/逃脫擲骰/消防員技能）；遊戲結果排名。
- 3D：棋盤為 Blender 整圖 GLB（48 格分岔島嶼：主環＋支線 A/B、編號圓盤＋招牌＋烘焙建築/設施，`Assets/board/board_blender_map.glb`）；格台/格位高亮；棋子（24 角色 GLB，有 AnimationPlayer 時播放 ual_Idle/ual_Walk/ual_Run/ual_DiceThrow/ual_Victory/ual_Defeat/ual_Special；2.0 起移動改 `ual_Walk` 沿格間地面線性步行、腳掌貼地、朝向行進方向，不再用跳躍弧線與彈性縮放）；地產建築模型（level 0–3 與六區風格；Placeholder 需美觀、有主色與清楚造型）；所有者旗幟可上色；六區地塊建築（烘焙於整圖，升級時以 `Assets/buildings/house_lvN.glb` 於原 plot 替換，不與烘焙建築重疊）；設施（機場飛機飛行、銀行、醫院、監獄、荒島、商人、稅務、休息站、起點拱門）；3D 骰子（滾動/結果顯示）；鏡頭（2.0：左鍵選格、右鍵拖曳旋轉、中鍵拖曳平移、滾輪縮放、F 聚焦行動玩家、R 重設全景；跟隨僅追蹤焦點且距離只夾入 16–34 可讀帶、不覆寫手動縮放，T 專用於交易；主選單展示鏡頭）；環境光/霧/背景不依賴外部下載素材；Forward Plus 設定。事件演出時序（2.0）：Core 先結算，Presentation 於動畫期間不呼叫會瞬移棋子的即時同步（`BoardView.sync_state(state, data, instant=false)`），棋子依 `PawnStepped` 自原位逐格步行、攝影機跟隨移動中棋子，演出結束後才以 `instant=true` 做最終校正（`main.gd _execute_command` / AI loop）。選格射線以每格地形高度作平面交點（`tile_at_ray`），不使用固定平面。
- 本地化：`Localization` autoload 或靜態單例（`Scripts/presentation/localization.gd`）：`tr_key(key, args={}) -> String`，支援 `{placeholder}` 插值；語言 `zh_TW`（預設）、`en`、`ja`；`Localization/zh_TW.json`、`en.json`、`ja.json` 必須包含所有 Data key、事件/錯誤/UI key；缺 key fallback（顯示 key 或 en 並 `push_warning` 一次）。切換語言即時更新整個 UI（重新套用所有文字）。
- 音效可選（無授權素材則用程序音或無音效；不得引入授權不明音檔）；設定音量控制存在與否需在報告說明。
- 效能：board 匯入使用共用材質、限制多餘光源（≤3 個 Directional/Omni + 環境光），避免每幀重建節點/材質；UI 用 Theme 統一。遊戲執行中 recording FPS / draw calls（`Tools/benchmark.gd` 或內建 `--benchmark`）寫入 `artifacts/screens/` 與報告。

---

## 7. 測試與模擬命令

```powershell
# 匯入（舊 .godot 快取清除後第一次必跑；修改 Assets 後重跑）
godot --headless --editor --path GodotProject --import --quit

# 全部核心測試（Muse 實作 run_tests.gd 逐一執行 Tests/test_*.gd；失敗 exit code != 0）
godot --headless --path GodotProject --script res://Tests/run_tests.gd

# 1,000 場 headless 模擬（固定 seed 可重現；輸出摘要與 CSV 至 artifacts/simulation/）
godot --headless --path GodotProject --script res://Tests/run_simulation.gd -- --games=1000 --seed=20261216

# 單一測試（可選）
godot --headless --path GodotProject --script res://Tests/run_tests.gd -- --filter=<name>
```

- 測試腳本需能在純 headless 下載入 `res://Data/*.json`（FileAccess 在 headless 正常），腳本以 `extends SceneTree` 或 `MainLoop` 的 `_initialize()` 執行；結束以 `quit(code)`。若用 `--path GodotProject --script res://...`，需先完成一次 import（`.godot` 存在）且無 parse error。
- 效能與截圖工具（SubQ）：`godot --path GodotProject --script res://Tools/capture.gd -- --out=../artifacts/screens`（或使用 `--write-movie`/自訂截圖腳本；需可在桌面模式執行，記錄解析度、FPS、frame time、draw calls、tris、執行環境）。若環境無法桌面執行，需如實記錄替代證據。

---

## 8. Subagent 協作與整合流程

1. Lead 先完成 docs 與骨架（本階段）→ 在同一個訊息中並行 `task` 呼叫 `muse-gameplay` 與 `subq-presentation`。
2. Muse 先完成 Core/資料/測試/模擬與 `docs/MUSE_REPORT.md`；SubQ 先完成 GDScript 專案骨架/場景/UI/程序 Placeholder/本地化與 `docs/SUBQ_REPORT.md`。SubQ 在 Muse 尚未交付前可先以本文件的 state/命令/事件契約與 Data 初稿開發，並在 `docs/TASKS.md` 記錄假設。
3. Lead 逐輪審查（讀報告、跑測試、實際啟動、檢查畫面/console/效能），把問題記回 `docs/TASKS.md` 並用 `task` + `task_id` 續派修正；整合衝突以文件契約為準。
4. 所有跨檔案修正由擁有者執行；Lead 可直接修改 `project.godot`、`Data/`（若 Muse 未完成）與 docs；其他檔案問題原則上回派，必要時 Lead 可做小整合修正並在最終報告記錄。
