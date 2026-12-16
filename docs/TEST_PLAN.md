# TEST_PLAN — 測試、模擬與驗收計畫

版本：1.1（2026-12-16，依現行單一 Agent 模式修訂；舊版分工敘述見 Git 歷史）
所有門檻需有實際執行輸出；無法執行者需記錄原因與替代證據。測試程式在 `GodotProject/Tests/`，呈現/存檔/效能工具在 `GodotProject/Tools/`，由同一 Agent 實作並重跑驗證。

## 1. Core 單元／整合測試（`Tests/run_tests.gd`）

執行：`godot --headless --path GodotProject --script res://Tests/run_tests.gd`（失敗 exit code 1；成功印出 PASS/FAIL 數量）。

必測清單（每項至少 1 個測試；重要規則多個邊界）：

1. **資料與設定**：6 個 JSON 可載入；32 格、地圖索引/座標；18 地產數值與公式表；24 卡（12/12）id 唯一；24 角色（唯一、CD/次數/參數定義）；6 道具；config 參數；無效 config（玩家數 1/5、重複角色、未知角色、未知難度）驗證失敗。
2. **RNG**：同 seed 同命令序列得到相同 state/events；xorshift 狀態序列化後可續跑；洗牌/骰子/小偷/神秘禮物決定性。
3. **回合與移動**：起始狀態（現金 1500、位置 0、phase waiting_roll、round 1）；roll_dice 移動步數/PawnStepped/落點；過起點薪水 200、落起點不重複；傳送不領薪；雙骰額外擲骰選項；連續三雙骰入獄且不移動/不領薪；非法命令（非當前玩家、錯誤 phase、pending 時其他命令）不變更 state。
4. **地產**：購買（房仲折扣、現金不足只能 decline、decline 後不買）、升級 1→3 費用/建築師折扣、上限 3、賣屋得 50%、抵押/贖回限制、租金 4 等級（含 rounding）、整區 +50%、租金公式組合（設計師/畫家/投資客/攤主/廚師/導遊/醫生）、地主拘留免租、音樂家打賞、拍賣不存在。**升級鎖（D-035）**：購買後 `upgrade_unlocked=false`、一般升級回 `upgrade_locked` 且不列合法命令、建築師主動不可繞過、再次抵達發 `PropertyUpgradeUnlocked` 後可升級、交易轉讓重置、存讀檔保留。
5. **拘留/醫院/荒島**：入獄（卡片/三雙骰/荒島格/醫院格）；付費逃脫（金額、現金不足不合法、拘留中不可 end_turn）；逃脫令；逃脫擲骰成功/失敗/刑滿釋放且不行走；醫院回合自動扣天數與消防員解除；消防員被動天數最低 1；三雙骰後立即下一玩家。
6. **機場**：決策出現、飛往 6 個入口格扣 60、飛行員免費、現金不足 skip、抵達地產租金/購買、機場→購買 pending 鏈、skip。
7. **卡片**：牌堆 24 張、抽牌/棄牌/重洗；全部效果型別：gain/lose、move_forward（含過起點/落點/購買鏈）、move_to_tile、go_to_jail/hospital/island、collect_from_each、pay_each、repair_fee（水電減半/免疫）、gain_item（隨機/滿背包 $80）、choice（pending 選擇後套用）；負面卡判定；幸運符抵銷；占卜師每圈一次重抽（同圈第二次不重抽、下圈可再用）；魔法師 gain +25%/loss −50%；卡片負面導致破產。
8. **銀行/貸款**：額度公式（一般 40%/銀行家 50%、總資產含抵押半價、扣 debt、下限 0）；借款/部分還款/還清；過起點利息 10%/銀行家 5% 加 debt、InterestCharged；銀行家存款利息上限 100；利息造成資不抵債破產；緊急貸款 +300、3 回合後 345 自動扣款、未清不可再用、到期破產、還清後再用、CD7/2。
9. **破產**：付款不足自動拆建築（低 tile_index 先）→抵押→仍不足；債權人為玩家（現金+建築價值+地產 level 重置）與銀行（回無主）；律師被動收購加價 20%（現金不足扣至 0）；醫生破產防護保留 100、不處分、差額吸收、僅一次；淘汰後跳過回合、不可成為目標、勝負判定（剩 1 人）；排名。
10. **道具**：6 種商人購買（庫存/背包 4/現金/位置限制）；每回合限 1 次；escape_pass/loaded_dice（每顆+1 上限 6、逃脫骰不吃）/teleport_ticket（限地產格、不領薪、結算）/shield_token（非自願付款上限 400、自願不吃）/salary_coupon（400 基本薪、只一次）/lucky_charm（僅負面卡）；重複持有消耗 1；影響中不可重複啟動；滿背包/無效時機錯誤。
11. **24 角色**：每位至少 1 被動 + 1 主動測試（含參數合法性、CD 設定、次數耗盡、每回合一次、駭客 CD−1 最低 3、警察封鎖主動、小偷/駭客/攝影師對警察免疫、小偷被動每回合一次/現金 0、小偷主動偷道具/背包滿、攝影師/音樂家移動減益疊加最低 1、占卜師優勢取高、計程車/飛行員/導遊移動技取代擲骰、導遊前進最近設施（含循環過起點）、魔術師交換不結算、消防員解除、醫生被動租金門檻、設計師永久每塊一次、律師保護刷新/禁止升級與交易、畫家保護可升級可抵押不可交易）。
12. **交易**：提案驗證（非當前/目標自己或淘汰/重複地產/非擁有/抵押/保護/現金不足/每回合限一次）；pending 只能由 target 回應；decline；accept 成功交換（現金/地產/建築 level 保留）；accept 時失效自動 decline；交易後資不抵債檢查；交易後 phase 回 awaiting_action；AI 交易不無限循環。
13. **存讀檔**：serialize 為 deep copy/JSON 安全；round-trip `from_state` 無損且續玩同 seed 結果一致；在關鍵狀態（pending buy/airport/card/trade、拘留、銀行家緊急貸款、進行中 double）存讀；拒絕壞版本/缺欄位/錯型別/非法 phase/pending/rng_state=0/未知卡/負現金等。
14. **事件/不變量**：每個測試在每次 execute 後檢查 invariants：現金≥0（存活）、debt≥0、道具總數≤4、地產 level 0..3、抵押→level 0、owner 合法、phase/pending 一致性、淘汰者不再行動、finished 後拒絕命令、rankings/winner 合法、event 必有 type；非合法命令不改變 state hash。
15. **合法命令完整**：`get_legal_commands` 在代表性狀態（waiting_roll、awaiting_action、double、拘留、pending 4 種、醫院 skip、交易）與 `execute` 一致；對 AI 自對弈 100 局驗證每個被選命令皆 ok/合法、無空命令循環。
16. **Localization keys**（依賴 SubQ 檔案；未就緒可 SKIP 並註明）：Data 所有 `*_key` 與 choice title_key 存在於 zh_TW/en/ja；UI 靜態掃描可另做（見第 4 節）。

## 2. 1,000 場模擬（`Tests/run_simulation.gd`）

執行：`godot --headless --path GodotProject --script res://Tests/run_simulation.gd -- --games=1000 --seed=20261216`（可加 `--quick=20` 開發用）。
- 每個 game：以 seed 衍生決定性 seed；玩家數 2/3/4 依序/混合；所有 AI（easy/normal/hard 混合，確保每難度有場次）；角色從 24 人無重複挑選並輪替使全 24 角色皆出現且主動技有機會施放；AI 迴圈直到 finished；上限保護（例如每局最多 100,000 命令，超過視為 deadlock 失敗）。
- 每局記錄（CSV/JSON 到 `artifacts/simulation/`）：game_index、seed、player_count、difficulty、characters、winner、reason、rounds、turns、commands、events、bankruptcies、loans_taken、interest_total、properties_bought、upgrades、mortgages、cards_drawn、items_bought、items_used、trades_proposed/accepted、skills_used、max_cash、error。
- 全域不變量檢查（每命令後）：無非法狀態、無現金負值（存活）、無死鎖、無「空合法命令」、事件 type 合法且無完成後事件、player/current 合法、pending 可被解決、每局正常 finished。任何失敗立即記錄並讓 script exit 1。
- 模擬後檢查：0 crashes、0 deadlocks、0 invariant violations、0 非法 AI 命令；整理場次統計（平均回合、勝率/角色平衡、破產率、貸款/交易/技能使用率）寫入 `docs/MUSE_REPORT.md` 與最終報告；若發現規則漏洞/無限循環需修復後重跑。
- 效能：1,000 場 headless 總時間與平均每局時間記錄。

## 3. 編輯器／資源匯入與啟動檢查

1. 刪除/備份舊 `.godot` 後 `godot --headless --editor --path GodotProject --import --quit`：無 parse error / script error / 匯入錯誤。
2. `godot --headless --path GodotProject --quit-after 5`（或 `--quit-after` 支援時）啟動無 script error；檢查輸出中無 `SCRIPT ERROR`、`ERROR`（可容忍者需註明）。
3. 靜態搜尋：`GodotProject/Scripts` 無 C#/`.cs` 引用；Core 檔案無 `Node`/`SceneTree`/`FileAccess`/`OS.`/`Engine.`（loader 除外）；UI 腳本無硬編玩家可見中文字串（靜態 grep 抽樣 + 人工檢視）。
4. Save/Load 工具測試：`godot --headless --path GodotProject --script res://Tools/save_load_check.gd`，涵蓋 round-trip、pending 保留、損壞 JSON／版本不符／checksum 竄改拒絕（ALL PASS）。
5. MuseBot 素材驗證：`godot --headless --path GodotProject --script res://Tools/verify_musebot_assets.gd`，逐一確認 24 名正式角色（骨架＋ `ual_*` 動畫）與 20 件棋盤 GLB 可載入；manifest 以 `Tools/asset_audit.gd`＋`Tools/build_manifest.py` 由實際檔案再產生。
6. 48 格站位檢查（2.0）：`godot --headless --path GodotProject --script res://Tools/check_board_stands.gd`，逐格確認 4 個 `stand_offsets` 齊全、兩兩間距 ≥0.55 m、離圓盤中心 ≤2.4 m（CI 亦跑此步）。

## 4. 實際桌面執行、截圖與 UI/UX 檢查

- 以 Godot 桌面模式（非 headless）啟動遊戲，實際走過：主選單 → 新遊戲（2–4 人、角色選擇、難度）→ 一局真人操作直到 AI 回合與至少一次決策/收租/升級/銀行/商店/交易/卡片/拘留/存檔讀檔/結果畫面（若環境可操作；至少以自動化輸入腳本/測試工具驅動畫面）。
- 截圖存 `artifacts/screens/*.png`：main_menu、new_game、gameplay_board、property_panel、assets_panel（2.0 資產總覽）、decision_buy、card_drawn、bank_panel、merchant_shop、trade_panel、detained、game_over、save_load、settings（至少 8 張關鍵畫面，1280×720 與 1920×1080 各驗一次，含設定頁三語與 CheckButton hover/focus 文字可讀、資產與地產面板資訊正確、Modal 可由關閉按鈕/Esc（非決策類）/點擊外側關閉）。
- UI 決策流程測試（2.1，D-037）：`godot --path GodotProject res://Tests/run_ui_decision.tscn`（headless 亦可；CI validate 已納入）。驅動真實 Main 場景/按鈕驗證：分岔選路後舊 decision_id 視窗立即關閉（動畫前）、主線連續買地新窗以新 id 開啟、支線落點、重複觸發與舊 id 延遲訊號被忽略、AI 分岔不留窗（36 項）。解析度驗收至少 1280×720 與 1920×1080（本輪另驗 1600×900、2560×1440），三語各截設定頁檢視。
- 人工視覺檢查：3D 棋盤在鏡頭下清楚、24 角色可辨識、六區色彩/地標、HUD 不遮擋棋盤中心、繁中文字無截斷/亂碼、按鈕狀態與 phase 一致、動畫佇列不阻斷輸入、無 console error、無過多空白/模板感。所有玩家可見文字需來自 Localization（檢查 en/ja 切換即時生效）。
- 效能：`godot --path GodotProject -- --benchmark`（桌面模式），記錄 FPS 平均/最低、frame time、draw calls、primitives、video memory、renderer 與執行環境；目標 1920×1080 中階獨顯平均 ≥60 FPS（**Forward Plus**，正式 renderer，見 D-025）；若低於目標需提出優化或如實記錄。headless 測試效能另記。

## 5. 驗收門檻

- 全部必要測試 PASS、1,000 場模擬 0 失敗、Headless import/啟動 0 重大錯誤、桌面實跑與截圖/效能有證據、UI 接 Core 完整可玩、Localization 三語 key 齊全（zh_TW/en/ja）、存讀檔 round-trip 成功與壞檔安全、無不可達/死鎖狀態、正式素材缺口在報告與 manifest 清楚標示（不把 Placeholder 當正式素材）、`docs/FINAL_ACCEPTANCE_REPORT.md` 完整列出證據與限制。
