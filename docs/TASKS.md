# TASKS — Richman 看板（GDScript 現行版）

> 規則見 `AGENTS.md`、`docs/GAME_DESIGN.md`、`docs/ARCHITECTURE.md`、`docs/TEST_PLAN.md`、`docs/AGENT_WORK_SPLIT.md`（現行：單一 Agent）。
> 舊雙 Subagent 看板封存於 Git 歷史；`docs/MUSE_REPORT.md`、`docs/SUBQ_REPORT.md` 為歷史報告。
> 狀態：`[ ]` 未開始、`[~]` 進行中、`[x]` 完成、`[!]` 阻塞／待修。

## 現行主線（Godot 4.7.2 純 GDScript）

- [x] 核心：`GameSession`/`GameData`（資料驗證、回合／移動／地產／租金／貸款／卡片／道具／24 角色／交易／付款管線／破產／存檔序列化）→ `GodotProject/Scripts/core/`
- [x] AI：easy/normal/hard 決定性控制器，只選合法命令 → `Scripts/ai/ai_controller.gd`
- [x] 呈現：Blender 整圖棋盤（48 格分岔、編號圓盤＋站位、升級替換烘焙建築）、PawnView 骨架動畫、全景＋跟隨鏡頭、骰子／飛機、全部面板與 HUD（含分岔選路 UI）→ `Scripts/{presentation,ui,visual}/`
- [x] 本地化：zh_TW／en／ja 共 503 keys，`Tools/check_localization.gd` 全過
- [x] MuseBot 正式素材整合：24 名骨架角色（`Assets/characters/`）＋Blender 整圖/設施/房屋（`Assets/{board,facilities,buildings}/`），舊棋盤零件標 superseded；`Tools/verify_musebot_assets.gd` 全過，manifest 由實際檔案產生（101 筆）

## 本輪（2026-12-16）清理與驗收

- [x] Phase 0 盤點：Git 狀態、備份分支與本機備份確認、基準測試（9626 pass）
- [x] Phase 1 結構清理：移除舊 Unity／C#、MuseBot 重複副本與未用整盤資產；`.gitignore` 重寫；`.opencode/` 改為本機專用不進 Git → `docs/PROJECT_CLEANUP_REPORT.md`
- [x] Phase 2 文件：`AGENTS.md`、`README.md`、AGENT_WORK_SPLIT／DECISIONS／MUSEBOT_ASSET_REQUEST／TEST_PLAN／ASSET_LICENSES 同步（Forward Plus、D-024～D-031）
- [x] Phase 3 素材：角色統一目錄與對應表、24 名角色動畫驗證、manifest 重產
- [x] Phase 4 平衡：AI 交易節流／溢價、貸款門檻、郵差被動調整；1000 場模擬複驗
- [x] Phase 5/6 驗收：桌面截圖 19 張、存讀檔檢查、Forward Plus 效能複測 → `docs/FINAL_ACCEPTANCE_REPORT.md`
- [x] CI 遠端執行通過（兩次 push 皆 success，含 Windows 匯出冒煙測試）

## 48 格 Blender 地圖整合（2026-12-16 第二輪）

- [x] 歷史/分支整理：master squash 為單一 root commit；刪除 `backup/pre-gdscript-remake` 與 `phase1/core-rework`（本機＋遠端）；不建立新 tag/Release（D-034）
- [x] 交付搬移：整圖/設施/房屋 GLB → `GodotProject/Assets/{board,facilities,buildings}/`（雜湊驗證、刪交付重複副本與 zip）；工具 → `musebot/tools/`；預覽 → `musebot/previews/`；彩蛋/整合說明留 `musebot/richman-blender-map/`
- [x] Board 資料：48 格分岔圖併入（35 地產 $600–$1,900、13 互動格），`Tools/build_board48_data.py` 可重產；舊 32 格資料由 Git 歷史保留
- [x] Core：沿 `next` 步進、`fork_choice` pending、過起點（35→0／47→0）、同區集滿改 zone 分組；AI 分岔投影選路＋導遊 BFS
- [x] 驗證：匯入 4.7.2 OK（326 nodes）、graph 48/50/[8,26]/0 死路、核心測試 16368 pass、1000 場模擬 0 failures、實機截圖（全景/街道跟隨/分岔 UI）
- [x] CI 遠端執行通過（squash push 與本地驗證；詳見 FINAL §11）
- [!] 平衡紀錄：建築師 75.2% 勝率、新地價下購地 5.7 塊/局 — 已記錄（D-033），數值本輪不改，待平衡專項

## Richman 2.0 改版（2026-12-16 第三輪）

- [x] 升級解鎖規則（D-035）：Core `upgrade_unlocked`（買地 false、再次抵達解鎖、轉讓重置、存讀檔保留）、一般升級/建築師/AI 共用檢查、新增核心測試與本地化（`error.upgrade_locked`）
- [x] HUD 改版：頂部骰子/提示、玩家卡（負債/技能狀態）、操作列合理顯示與動畫鎖定；新增資產總覽面板（分區地產/定位/道具/技能）
- [x] 地產詳情改版：解鎖狀態、區域進度、金額欄位、無法操作原因、賣建築/抵押/贖回確認列、在棋盤定位
- [x] 設定頁修版：CheckButton/CheckBox 全狀態主題、彈性版面、操作說明；`setting_changed` 即時套用（跟隨/速度/音量/全螢幕/語言）
- [x] Modal 統一：關閉按鈕（決策類不顯示）、Esc/外點關閉（非決策類）、決策自動關閉與連續分岔流程；主選單裝飾色塊移除
- [x] CameraRig：右鍵旋轉/中鍵平移/滾輪縮放/F 聚焦/R 全景，移除 T 衝突，跟隨不覆寫手動縮放
- [x] 移動動畫時序：`sync_state(instant=false)` 先播後校正、`ual_Walk` 貼地步行、骰子展示停留、攝影機跟隨移動中棋子
- [x] 選格射線逐格地形高度；分岔面板資訊（路口/剩餘步數/兩路線預覽）與決策合法命令修正（pending 決策者）
- [x] 驗證：核心 16895 pass、本地化 548 referenced ALL PASS、素材 failures=0、存讀檔 ALL PASS、站位檢查 48/48、1000 場模擬 0 failures、1280×720+1920×1080 截圖、benchmark 148.9 FPS

## Richman 2.1 改版（2026-12-16 第四輪）

- [x] 分岔決策視窗生命週期修正（D-037）：`GamePanels` 以 decision_id 追蹤/關閉/對帳，按鈕綁定 id＋送出鎖定防重複；`main` 於 Core 確認 `DecisionResolved` 後、動畫前即依 id 關窗，結束後才開下一決策（同段移動連續決策亦然）；AI 路徑相同。根因：2.0 在動畫結束後依名稱無條件關窗、期間按鈕看似可點卻被 `_busy` 吞掉
- [x] UI 全面改版（D-037）：設計系統（深石板/暖紙白/黃銅、區色限地產識別）；HUD 窄玩家軌＋擲骰/結束主按鈕＋「更多」選單、事件精簡突出；資產總覽 KPI＋分區清單（等級點/租金/市值/抵押鎖定晶片/定位）；地產詳情（晶片頭/區段進度/金額統計/租金階梯/解鎖橫幅/確認列）；銀行摘要；交易雙方對照；設定分組；分岔雙路線視覺流程（路口/步數晶片、逐格地價、起點薪水晶片）；主選單/新局/暫停/結算統一
- [x] UI 決策流程測試（新）：`Tests/run_ui_decision.tscn` 駆動真實 Main 場景與按鈕——主線→連續買地、支線→銀行、AI 分岔無殘窗、舊 id 延遲訊號/重複觸發被忽略，36 項全 PASS（桌面與 headless 皆然），已加入 CI validate
- [x] 響應式與三語：1280×720、1600×900、1920×1080、2560×1440 完整 `--capture` 截圖並逐張檢視（修正標籤換行直排、空交易面板等）；zh_TW/en/ja 補新鍵並翻好日語 UI  chrome（設定/選單/HUD/面板鍵）
- [x] 驗證：核心 16895 pass、本地化 551 referenced ALL PASS、素材 failures=0、站位 48/48、存讀檔 ALL PASS、1000 場模擬 0 failures（指標與 2.0 相同，Core 未變）、benchmark 148.8 FPS

## 已知限制（非待修錯誤）

- 舊整盤 GLB（v1／v3）未採用，僅封存於 `musebot/`（D-027）；舊 `Assets/musebot/board/` 零件標 superseded 僅備援。
- 對局節奏：絕大多數以 60 回合上限結算，屬現行規則特性（D-031）。
- 專案整體 LICENSE 尚未定稿（D-022）；`musebot/` 展示場景非正式入口。
- 整圖招牌文字為烘焙中文（en/ja 的格名以 UI 面板為準）；圓盤編號方向依格別，背面視角可能呈倒置。
