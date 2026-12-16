# MUSE_REPORT — Gameplay Core 完成報告
> **歷史文件**：本報告產生於舊雙 Agent 工作階段（2026-12-16 上午），分工與部分數據已過期，僅供追溯。現行狀態、決策與驗收結果以 `docs/FINAL_ACCEPTANCE_REPORT.md`、`docs/DECISIONS.md`（D-024 起）為準。

日期：2026-12-16（第二輪）
範圍：`GodotProject/Scripts/core/**`、`Scripts/data/**`、`Scripts/ai/**`、`GodotProject/Data/**`（Lead 初稿已與規格一致，僅由 GameData 驗證，未改數值）、`GodotProject/Tests/**`。

## 1. 做了什麼

- **GameData**（`Scripts/core/game_data.gd`，純 RefCounted，無 Godot 環境依賴）：`from_dicts()` 建構 + 完整驗證：32 格索引/座標、6 區各 3 塊、18 地產公式（`base_rent`、`upgrade_cost`、4 級租金、抵押/贖回/賣屋）、24 角色（CD/次數/timing 合法）、24 卡（12+12、效果型別、choice 選項唯一、gain_item 目標存在）、6 道具、config 必要鍵。`characters.json` 的 `params` 與 ARCH 的 `requires_params` 雙向正規化。
- **DataLoader**（`Scripts/data/data_loader.gd`）：唯一可使用 FileAccess/res:// 的載入器，讀 6 個 JSON，缺檔/解析/驗證錯誤彙整為 `errors` 並 `push_error`。
- **GameSession**（`Scripts/core/game_session.gd`，約 2600 行）：嚴格依 `ARCHITECTURE.md` §3.2 公開 API。
  - `execute` 交易性：深拷貝快照回滾，失敗不改 state、不產事件（測試以 serialize 比對驗證）。
  - `get_legal_commands` 與 execute 完全一致（測試逐狀態枚舉驗證，bank/propose 模板除外，其參數由呼叫端組成）。
  - 規則全涵蓋：xorshift32 可序列化 RNG、回合/雙骰/三雙骰、逐步移動（小偷被動、過起點薪水+角色加成+債務利息）、購買（房仲折扣）/租金公式全順序/整區/升級（建築師折扣）/賣屋/抵押/贖回、統一付款管線（防護盾、醫生破產防護、自動處分、低 tile_index 優先）、破產（轉移給玩家/銀行、律師 20% 加價）、監獄/荒島/醫院拘留與逃脫、機場→購買 pending 鏈、24 卡全效果（占卜師每圈重抽、幸運符、魔術師倍率、choice pending）、銀行貸款/還款/利息/銀行家存款利息/緊急貸款、神秘商人刷新與 6 道具、24 角色被動+主動（時機/CD/次數/參數/警察免疫/駭客 CD−1/timed effect 以 applied_turn 倒數）、交易（提案驗證、接受時重驗證失效自動 decline、交易後資不抵債檢查）、勝負/排名/60 回合上限。
- **AiController**（`Scripts/ai/ai_controller.gd`）：easy/normal/hard，`choose_command`/`choose_trade` 處理所有 pending（buy/airport/card/trade）、拘留逃脫、醫院、雙骰、銀行借還、商店、道具、主動技能參數；決定性雜湊偽隨機（seed+turn_count+salt），不改 state、只選合法命令。已修借還款迴圈（還清保留 $400 緩衝）。
- **Tests**（`GodotProject/Tests/run_tests.gd`）：15 群組覆蓋 TEST_PLAN §1 的 1–16 項（資料/RNG/回合移動/地產租金/拘留/機場/卡片/銀行/破產/道具/24 角色逐一被動+主動/交易/存讀檔含 10 種壞檔/合法命令一致性+AI 自對弈/Localization）。探針檔 `probe*.gd` 已刪除。
- **Simulation**（`GodotProject/Tests/run_simulation.gd`）：固定 seed 1000 場，2/3/4 人 × easy/normal/hard 均勻、24 角色全出現（每角 124–126 場）、每命令後 invariants 檢查、輸出 `summary.json` + `games.csv`。

## 2. 檔案清單（本 Agent 建立/修改）

| 檔案 | 說明 |
|---|---|
| `GodotProject/Scripts/core/game_data.gd` | GameData 建構與驗證 |
| `GodotProject/Scripts/core/game_session.gd` | GameSession 核心規則 |
| `GodotProject/Scripts/data/data_loader.gd` | Data JSON 載入器 |
| `GodotProject/Scripts/ai/ai_controller.gd` | AI 三難度控制器 |
| `GodotProject/Tests/run_tests.gd` | 核心測試（15 群組） |
| `GodotProject/Tests/run_simulation.gd` | 1000 場模擬 |
| `docs/MUSE_REPORT.md` | 本報告 |
| `docs/TASKS.md` | 僅更新 [MUSE] 列 |

未修改：Data JSON 數值（Lead 初稿經驗證與 GAME_DESIGN §3.1/§7.3/§10 完全一致）、project.godot、呈現層、Localization、其他 docs。

## 3. 與 ARCHITECTURE 的差異（新增事件/欄位/假設）

**新增事件**（ARCHITECTURE 允許增補）：
- `SkillEffectApplied{player_id, character_id, effect, ...}`：攤主/廚師 stall、投資客 district boost、設計師永久加成、畫家暫時加成、律師保護等 timed 效果的套用通知。
- `TurnEffectExpired{player_id, effect, property_id?, district_id?}`：timed 效果歸零移除通知。
- `TradeDeclined{from_id, target_id}`：decline 與 accept 失效時額外發出（ARCH 僅列 TradeResolved）。
- `TurnSkipped{player_id, reason}`：緊急貸款到期破產、回合開始未執行者。

**欄位慣例**：
- `PaymentMade` 恆含 `absorbed`（防護盾/醫生防護吸收額，0 為無）。
- `RentPaid.breakdown` 含 `base/pct_total/after_bonus/discount/flat/payer_id/level/district_id/full_district`。
- `CardResolved` 對 choice 卡 `effect_type="choice"`，`details={choice, applied_effect}`。
- `PlayerBankrupt` 含 `surcharge`（實付）與 `surcharge_waived`。
- `state.flow` 新增 `resume_double/resume_from_card/card_chain/elimination_order`（內部流程用，ARCH 允許 flow 擴充）。
- `GameStarted` 事件在 `new_game` 內產生但 API 無回傳通道（RESENTATION 以 state 建場景），此為契約固有行為。

**假設/偏離（請 Lead 裁示）**：
1. 三雙骰送監獄時位置移至 16（依「送往監獄」文意；卡片 go_to_jail 亦移位）。第一輪曾不移位，第二輪已按此修正並加測試。
2. 雙骰 `waiting_roll` 時使用 idle 道具（幸運骰等）與 idle 技能**不**放棄雙骰重擲；僅行動型命令（升級/交易/傳送券等）轉 `awaiting_action`。與 GAME_DESIGN §4.4 字面「任何非 roll 命令先轉 awaiting_action」有此一處刻意偏離，因否則幸運骰無法用於雙骰後重擲。
3. 律師收購加價的市值以「破產轉移時」（付款管線已處分建築後）的 level 計算（租金破產路徑通常 level 已售出歸 0）。
4. 計程車被動的 raw_total = 幸運骰加成後的骰總和。
5. `seed` 未提供時以 `RandomNumberGenerator.randomize()` 產生（Core 其餘部分不用 Godot 環境 API）。
6. `execute` 以每呼叫深拷貝快照保證交易性；1000 場模擬平均約 114ms/場，可接受範圍。

**與 SubQ 介面**：已核對 `main.gd`/`panels.gd`：preload 路徑、`params` 欄位、bank 模板以 `amount` 組成、AI 驅動模式（choose_command 回 end_turn 時再問 choose_trade）皆與本實作一致。回合開始未拘留時 `get_legal_commands` 不含 end_turn，SubQ HUD 依清單啟用按鈕無誤。

## 4. 驗證實際輸出（關鍵行）

測試：
```
$ godot --headless --path GodotProject --script res://Tests/run_tests.gd
== GROUP data == ... == GROUP localization ==
LOCALIZATION data_keys=264 missing_data=0 missing_extra=0
RESULT pass=9626 fail=0 skip=0
```
（9626 含每次 execute 後 invariants 檢查；unit 斷言另有數百項細查。）Localization：Data 引用 key 共 264 筆（地產/角色/技能/道具/卡片/選擇項/32 格名/6 區名）在 zh_TW/en/ja **全部存在**，額外檢查的 skill 命名 key 與 37 個 error key 亦全部存在，**無缺 key、無需回派 SubQ**。

1000 場模擬：
```
$ godot --headless --path GodotProject --script res://Tests/run_simulation.gd -- --games=1000 --seed=20261216
SIM_RESULT games=1000/1000 failures=0 elapsed_ms=114023 avg_turns=173.5 avg_commands=622.1 bankruptcies_per_game=0.44 loans=52760 trades=39480/39480 skills=8138 items=8045/9625 cards=27243
```
統計摘要（`artifacts/simulation/summary.json`，雙寫於 `GodotProject/artifacts/simulation/` 與 repo 根 `artifacts/simulation/`）：
- 0 crashes / 0 deadlocks / 0 invariant violations / 0 非法 AI 命令；總命令 622,125、總事件 2,684,909。
- 平均 173.5 回合（59.0 圈）、破產 0.44/局；結局 last_player_standing 116 場、round_limit 884 場。
- 買地 16,747、升級 64,453、抵押 68、抽卡 27,243、商店買道具 8,045、用道具 9,625、技能 8,138、貸款 52,760（利息總額 $2,514,817）。
- 玩家數 2/3/4 人 = 334/333/333 場；難度 easy/normal/hard = 334/333/333；24 角色出場 124–126 場全覆蓋。

## 5. 平衡觀察（非 bug，供 Lead 決策，規格數值未擅改）

- **AI 交易 39,480 提案全數被接受（100%）**：因提案以市價 95–100% 出價、接受方以價值評估回應，恆判定划算。提案率約 39/局偏高；如覺交易過於頻繁，建議調整 AI 的 trade 節流（`ai_controller.gd` throttle）entry，而非規則。
- **貸款頻繁（52.8/局）**：AI 現金低於 $220 即借至 $380，利息成本由勝率吸收；若 Lead 認為銀行貸款過易，屬 AI 策略參數，非規則錯誤。
- **勝率分布**：以出場 125 場計，郵差勝 82 場（約 66%，明顯高於其餘角色 24–58 場），農夫/夜市攤主/駭客/計程車司機僅 24–28 場。郵差被動（過起點 +40、特殊格 +20）+ 主動恆用（+90）在現行 AI 運用下偏強，建議 Lead 評估是否微調被動數值或 AI 使用率。
- 大多數對局打滿 60 圈（88.4%），淘汰結局僅 11.6%，與起始現金 $1,500 + 每圈薪水經濟強度有關。

## 6. 未解問題 / 需 Lead 配合

1. **§5 偏離第 2 點**（雙骰 idle 道具不放棄重擲）與第 1 點（三雙骰移位至 16）屬規格文意裁量，請 Lead 確認或指示改回字面實作（測試已配合目前實作，可同步調整）。
2. 平衡三項觀察（交易全接受、貸款頻繁、郵差勝率過高）如需調整，請指示改規格數值或僅改 AI 參數；本 Agent 未擅改 GAME_DESIGN 數值。
3. `GodotProject/artifacts/simulation/games.csv` 在編輯器匯入時會被當 CSV 翻譯資源掃描（僅 warning），因輸出同時寫 repo 根 `artifacts/`，Lead 可只保留根目錄版本。
4. 桌面實跑、截圖、效能與 UI 完整流程屬 Lead/SubQ 驗收範圍（TEST_PLAN §3–5），本報告不宣稱完成。
