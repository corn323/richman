# TASKS — Richman 主控看板

> 由主控（lead）維護。每項註明負責代理、狀態、驗證證據。
> 規格見 docs/GAME_DESIGN.md；審查見 docs/AUDIT.md。

## Phase 0：審查（完成，待使用者確認）

| # | 任務 | 負責 | 狀態 | 驗證證據 |
|---|---|---|---|---|
| P0-1 | 截圖工具 + 9 張關鍵畫面 | rm-godot-ui | ✅ 完成 | `artifacts/screens/*.png`（9 張，1280x720，已目視非空白）；建置 0 警告 0 錯誤；重跑：`dotnet build GodotProject\Tools\ScreenshotRunner\RunScreenshots.csproj -t:Screenshots` |
| P0-2 | Core 測試 / 模擬 / 建置基準線 | rm-qa-ops | ✅ 完成 | 測試 97 通過 / 1 失敗（`BoardConstraintTests.Accepts_BranchTileWithoutDeclaredRejoinId`，Board.cs `ValidateReachableFromStart` 與測試預期矛盾，見 AUDIT §6 T-1）；模擬 1000 局完成、平均 238 回合、無例外/死鎖、CSV 已產生；Godot 建置成功（`dotnet build GodotProject/Richman.Godot.csproj`） |
| P0-3 | AUDIT.md + GAME_DESIGN.md | rm-architect | ✅ 完成 | docs/AUDIT.md（V1–V12 視覺、I1–I15 互動、R1–R16 規則缺口、技術債）、docs/GAME_DESIGN.md（最終規則集、互動清單 18 項、Phase 1–3 任務與驗收） |
| P0-4 | 本看板 | 主控 | ✅ 完成 | 本檔 |

已知未驗證/待辦備註：
- HUD 硬編碼繁中、無三語切換（違反本地化鐵則）→ 排入 Phase 2。
- `GodotGameplayHud.cs`、`Richman.Godot.csproj` 有未提交修改（截圖工具所需，rm-godot-ui 所改）；`.opencode/` 大量刪改為先前既有變更，非本階段所做。
- 模擬器不輸出勝率，需事後統計 CSV（Phase 1 驗收要求「輸出勝率與平均回合數」→ 請 rm-qa-ops 或 rm-core-dev 補輸出或事後統計）。
- AUDIT §6 T-1 失敗測試 → Phase 1 由 rm-core-dev 處理（修 fixture 或改名 `Rejects_...`，不得放寬 `ValidateReachableFromStart`）。
- 決策點 7/8/15 已於 2026-11-04 定案（見 docs/DECISIONS.md）：稅金分所得稅 $100 / 奢侈稅 $150；破產移交建築等級一律重設 0；LastEventMessage Phase 4 移除。

## Phase 1：完整的基本遊戲（Core 優先）— 進行中（2026-11-04 使用者確認）

依 docs/GAME_DESIGN.md §3，建議拆分：

| # | 任務 | 負責 | 狀態 |
|---|---|---|---|
| P1-0 | 定案決策點 7/8/15（稅金、破產移交建築等級、LastEventMessage） | 使用者 + rm-architect | ✅ 完成（2026-11-04，見 DECISIONS.md） |
| P1-1 | 回合狀態機 RollDice → Move → ResolveTile → Decision → EndTurn；非法操作回傳明確錯誤碼 | rm-core-dev | ✅ 完成（2026-11-04）：PendingAction 擴充 Auction/BankruptcyResolution；InvalidPhase 路徑測試；無新錯誤碼需求 |
| P1-2 | 雙骰、同點再擲、連續三次同點入獄 | rm-core-dev | ✅ 完成（2026-11-04）：ConsecutiveDoubles 追蹤、三次同點不移動直接入獄、監獄同點不計 |
| P1-3 | 壟斷租金加成（+50%）、均勻建造、升級、賣建築 | rm-core-dev | ✅ 完成（2026-11-04）：見 P1-3b；GoldenReplay 因均勻建造改 bot 升級行為而更新（已記錄） |
| P1-3b | A2：壟斷事件/查詢 API、均勻建造、賣建築（退款 50%）、抵押/贖回（+10% 利息進位、抵押中租金 0）、稅金拆分（Income $100 / Luxury $150）、免費停車池（稅金/罰金/保釋金/卡牌 PayBank 全接入）、過起點薪水維持 | rm-core-dev | ✅ 完成（2026-11-04）：121/121 通過；模擬 1000 局無例外、平均 238 回合；新錯誤碼已同步 GAME_DESIGN §1.16 |
| P1-4 | 抵押與贖回（10% 利息、進位） | rm-core-dev | ✅ 完成（併入 P1-3b） |
| P1-5 | 過起點薪水、稅金格、免費停車池 | rm-core-dev | ✅ 完成（併入 P1-3b） |
| P1-6 | 監獄/法院流程（擲骰出獄、保釋、刑滿） | rm-core-dev | ✅ 完成（2026-11-04）：bail/fine/turns 移入 GameModeConfig；監獄格 EffectAmount 統一 3；法院 doubles→無罪、non-doubles→罰款 |
| P1-6b | 舊測試 35 個更新至新規則 | rm-core-dev | ✅ 完成（2026-11-04）：104/104 通過、無測試被刪除或弱化；模擬 1000 局無例外、平均 236 回合 |
| P1-7 | 機會/命運卡 ≥12 張，`Content/cards.json` 資料驅動，卡面用代碼 | rm-core-dev | ✅ 完成（2026-11-04）：`Content/cards.json` 16 張、CardCatalog.Validate、MapCard 去顯示文字；PayBank 已接入免費停車池；124/124 通過 |
| P1-8 | 購買或放棄 → 拍賣（Bot 出價：估值 = 購買價 × 0.8） | rm-core-dev | ✅ 完成（2026-11-04）：AuctionState/PlaceBid/PassAuction、4 新錯誤碼已接入 §1.16；模擬 1000 局共 1091 場拍賣、無卡死；124/124 通過 |
| P1-9 | 交易：現金+地產，雙方確認簡化版（熱座） | rm-core-dev | ✅ 完成（併入 A4，2026-11-04）：抵押地產可交易、GetLegalCommands 排除抵押地產可升級、快照失效/作廢測試補齊 |
| P1-10 | 破產處理順序（自動變賣建築 → 抵押 → 資產移交債權人/銀行） | rm-core-dev | ✅ 完成（2026-11-04）：租金/稅金/法院/保釋/卡牌全路徑觸發自動變賣→抵押；移交時 UpgradeLevel 一律重設 0、債權人繼承抵押；破產玩家未決交易提案作廢 |
| P1-11 | IEffect / ITurnHook 擴充點 | rm-core-dev | ✅ 完成（2026-11-04）：IEffect/ITurnHook/GameSessionContext/EffectRegistry；Salary/Tax/Bonus 遷移為 IEffect；範例 hook StartTileUpgradeHook；Hook 例外傳播 |
| P1-12 | T-1 失敗測試修正 + T3 斷言去字串化 + T1 黃金重播基準重建 | rm-core-dev | ✅ 完成（2026-11-04）：98/98 通過；T-1 修 fixture 未動驗證；T3 僅 1 處字串斷言已轉結構化；GoldenReplay 通過（hash 不變） |
| P1-13 | 新規則全數 NUnit 覆蓋；模擬 1000 局無例外/死鎖；輸出勝率與平均回合數 | rm-core-dev + rm-qa-ops | ✅ 完成（2026-11-04）：149/149；1000 局完成、平均 240、破產 4（0.4%）、淨值 4977、拍賣 964；勝率 P1 29.8 / P2 26.1 / P3 23.5 / P4 20.6；模擬器輸出勝率/回合/破產率/淨值，CSV 含新欄位 |
| P1-14 | Phase 1 驗收（規格一致性 + 看測試/模擬輸出） | rm-architect + rm-qa-ops | ✅ 有條件 Go → 收尾批次完成 → RM5 經濟調整（破產 0.4%）：149/149、GoldenReplay 僅 seed 7 兩次更新；勝率 P1 29.8 / P2 26.1 / P3 23.5 / P4 20.6；待使用者確認進 Phase 2 |
| P1-18 | 驗收收尾批次 R1–R4/R6/R7：PayBail/出獄卡/拍賣升級補測試（16 個新測試）、LegalCommands 監獄+拍賣升級、Bot 交易回應接線、註解/ Hospital reason / CSV 欄位 | rm-core-dev | ✅ 完成（2026-11-04，未提交）：149/149、GoldenReplay 不變 |
| P1-16 | 驗收修正批次：監獄格改探監無效果、均勻建造過濾擁有者、PayBail/出獄卡命令、Bot 交易回應、淨值公式、起點免費升級、拍賣後同回合升級、IEffect 接線、棋盤新格子（IncomeTax $100/LuxuryTax $150/FreeParking）、事件欄位、壟斷租金捨去、LegalCommands 擴充、模擬器補破產率/淨值 | rm-core-dev | ✅ 完成（2026-11-04，未提交）：133/133；模擬 1000 局、平均 240、破產 0、冠軍淨值 4977、955 拍賣 |
| P1-17 | §1.16 錯誤碼表同步、DECISIONS.md / AUDIT §7 更新 | 主控 | ✅ 完成（2026-11-04） |
| P1-15 | B1 確定性：Godot 端注入 `SeededRandom(seed)`，seed 由開局設定決定並顯示 | rm-godot-ui | ✅ 完成（2026-11-05）：開局面板可輸入 seed（預設 20261105），對局 HUD 小字顯示；`VerifyDeterminism` 以 seed 20261105/42 各建兩局，完整 EventLog 逐字元相同（`artifacts/determinism/`）；Godot 建置 0 警告 0 錯誤 |

驗收：新規則皆有 NUnit 測試；1000 局模擬無例外、無死鎖，輸出勝率與平均回合數。

## Phase 2：互動體驗 — 未開始（等 Phase 1 完成且使用者確認）

18 項互動見 docs/GAME_DESIGN.md §2 / AUDIT I1–I15；重點：地圖懸停/點擊地產卡、所有權標記與壟斷特效、建築升降動畫、棋子逐格跳躍、鏡頭跟隨/決策聚焦/Tab 總覽、回合橫幅、決策彈窗（餘額預覽+不足停用）、收租金錢飛行+飄字、拍賣/交易/抵押面板、事件紀錄、玩家面板、快捷鍵（空白/Enter/Esc）、Bot 延遲、**本地化三語補齊**。

### Phase 2 Batch A（rm-godot-ui，2026-11-05）

| # | 任務 | 狀態 | 驗證證據 |
|---|---|---|---|
| P2-A1 | 三語本地化表（zh/en/ja，267 keys）＋靜態 `Locale`、語言切換鈕與持久化 | ✅ 完成 | `LOCALE_KEYS=267 MISSING_ZH=0 MISSING_EN=0 MISSING_JA=0`；`phase2_property_card.png` / `_en` / `_ja` |
| P2-A2 | 地圖懸停 raycast 高亮、點擊開地產卡、所有權邊框/旗幟、壟斷脈動、棋盤標記本地化；Tab 總覽切換 | ✅ 完成 | `phase2_hover.png`、`phase2_monopoly.png`、`phase2_hud_refactor.png` |
| P2-A3 | HUD 重構：右側 342px 玩家列／目前地格／地產清單、底部 action bar、回合橫幅、決策彈窗（餘額預覽與不足停用）、快捷鍵 | ✅ 完成 | `phase2_turn_banner.png`、`phase2_decision_disabled.png`；Godot 建置 0 警告 0 錯誤 |
| P2-A4 | 截圖工具擴充 `phase2_*`（含壟斷 BFS 劇本、EN/JA 檢查） | ✅ 完成 | `dotnet build GodotProject\Tools\ScreenshotRunner\RunScreenshots.csproj -t:Screenshots` → `SCREENSHOT_RUNNER_OK` |

## Phase 3：視覺與質感 — 未開始

統一 Godot Theme、燈光/陰影/景深、格子分區配色、棋子辨識度、CC0 音效接口+音量、幀率維持；rm-architect 看圖給最終修改清單 → rm-godot-ui 修正。

## 完成定義（GOAL.md）

- 4 人（含 Bot）可從開局玩到結算，不需開發者介入。
- Phase 1 規則有測試覆蓋，模擬 1000 局通過。
- Phase 2 清單逐項可操作並有佐證。
- 更新 README.md 與 Introduction.md。
