# DECISIONS — 決策紀錄

## 2026-11-04 — Phase 0 決策點定案（使用者）

1. **稅金格種類（GAME_DESIGN §4 決策點 7）**：分所得稅（Income Tax，固定 $100）與奢侈稅（Luxury Tax，固定 $150）兩種；暫不做比例稅；兩者皆注入免費停車池。
2. **破產移交時建築等級（決策點 8）**：一律重設為 0（欠債權人或欠銀行皆同）；抵押狀態由債權人繼承。
3. **`LastEventMessage` 退役時程（決策點 15）**：依 GAME_DESIGN §4 決策點 15 原建議——Phase 1 新事件一律走 `GameEvent`；`LastEventMessage` 標注 `[Obsolete]`；Phase 4 移除。

## 2026-11-04 — Phase 1 驗收修正批次（0135756+fix）

rm-architect 驗收判定 Phase 1 不通過後，依 GAME_DESIGN 規格修正（規格為準）：

1. 監獄格改為「探監、無效果」（§1.10）；入獄原因僅：三次同點、法院判決/傳票卡。
2. 均勻建造/拆除 min/max 過濾同一玩家擁有的地產（四處：GameSession GetDistrictMin/Max、GetLegalCommands 兩份內嵌、AutoLiquidate）。
3. 新增 PayBailCommand（監獄中主動 $100 保釋）、UseGetOutOfPrisonCardCommand（出獄卡）。
4. SimpleBotStrategy 交易回應：收到 ≥ 付出 × 1.1 → accept，否則 reject（§1.13）。
5. 淨值公式改為「現金 + 購買價 + 建築價值」（§1.14）。
6. 起點獎勵升級 cost=0（§1.5）。
7. 拍賣得標後同回合可升級（§1.12 PostAction）。
8. IEffect 真正接線（Salary/Tax/Bonus 走 EffectRegistry；Tax 與 ResolveTax 行為對等含 LuxuryTax/破產路徑）。
9. 原型棋盤加入 IncomeTax（$100）、LuxuryTax（$150）、FreeParking 格；舊 Tax 格 EffectAmount=90 已替換。
10. 事件欄位：PropertyUpgraded.cost、PlayerDetained.reason（ThreeDoubles/Court/Card）、CourtRuled.NotGuilty（原 Acquittal）。
11. 壟斷租金改無條件捨去（§1.0）。
12. LegalCommands 擴充：Mortgage/Redeem/SellBuilding/PlaceBid/PassAuction/PayBail/UseGetOutOfPrisonCard。
13. 模擬器補輸出破產率與平均（冠軍）淨值。

規格自相矛盾（維持現狀，待規格修訂）：§1.10「監獄中可以升級」機制上不可能（監獄不能移動）。

**GoldenReplay 雜湊紀錄澄清**：P1-12 稱 hash 不變（T-1/T3 批次）、P1-3 稱因均勻建造更新（A2）、A4 稱 seed 928371 更新（自動變賣）、本批次再更新（棋盤新格子/事件欄位等）。後者皆為規則刻意變更導致，非雜湊漂移；快照常數均已顯式更新。

**環境**：此機器 WDAC 封鎖 repo bin 目錄 dll（0x800711C7）；`dotnet test`/`dotnet run` 需加 `--artifacts-path "$env:TEMP\..."`（例：`dotnet test ... --artifacts-path "$env:TEMP\richman_artifacts"`）。

**Phase 1 最終基準**（主控親自以 artifacts-path 重跑）：測試 133/133 通過；模擬 1000 局完成、平均 240 回合、拍賣 955 次、破產 0（0.0%）、冠軍平均淨值 4977、勝率 P1 27.2 / P2 26.9 / P3 22.4 / P4 23.5。

## 2026-11-04 — R5 平衡裁定：使用者選擇「調整經濟參數」

使用者裁定以經濟參數讓破產真正發生（不動起始金、薪水、租金、棋盤資料）。三批調整：

1. **自動變賣建築退款**（破產自動處理路徑）：50% → 30%（批次1）→ **20%**（批次2）。規格路徑 `SellBuildingCommand` 玩家主動賣維持 50%（§1.4 不變）。
2. **抵押價值**：購買價 50% → 30%（批次1）→ **20%**（批次3）。贖回利息 +10% 不動。→ **偏離 GAME_DESIGN §1.6**（規格寫 50%），以本決策為準。
3. 結果：破產率 0.0% → 0.2% → 0.2% → **0.4%**（4/1000）；測試 149/149 全綠；GoldenReplay 僅 seed 7 hash 兩次更新（30%、20% 批次），批次3 不變。勝率（批次3）：P1 29.8 / P2 26.1 / P3 23.5 / P4 20.6（先手優勢 ~9pp）。

**判斷**：參數空間內的調整邊際遞減；破產仍極少發生，主因是薪水與租金流入對等穩定、自動變賣仍有現金注入。若要破產成為常態，需調整薪水/起始金/租金/TurnLimit 語意——屬較大規模的平衡工程（連帶黃金雜湊與本地化文案），**待使用者另行裁定**；目前維持 0.4%，Phase 2 破產演出以低起始金測試場景呈現。

**環境**：同上（WDAC；需 --artifacts-path）。

## 2026-11-04 — Phase 0 基準線

- Core 測試 97 通過 / 1 失敗（`BoardConstraintTests.Accepts_BranchTileWithoutDeclaredRejoinId`，`Board.cs:366 ValidateReachableFromStart`）。修法：修 fixture 或改名 `Rejects_...`，**不得放寬連通性驗證**（ADR-0002）。
- 模擬 1000 局完成、平均 238 回合、無例外/死鎖；模擬器不輸出勝率 → Phase 1 驗收前補輸出或事後統計。
- Godot 建置成功（`dotnet build GodotProject/Richman.Godot.csproj`）。
- 截圖工具：`GodotProject/Tools/ScreenshotRunner/`，重跑 `dotnet build GodotProject\Tools\ScreenshotRunner\RunScreenshots.csproj -t:Screenshots`。
