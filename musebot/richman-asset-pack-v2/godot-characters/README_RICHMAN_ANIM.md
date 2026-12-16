# Richman 角色動畫資產（models_richman/）

24 位角色的專業動畫片段版：Quaternius Universal Animation Library 1+2（CC0）
專業關鍵幀片段，以 `tools/retarget_ual.py` 重定向烘焙到現有 chunky 角色骨架。
來源模型 `models_pro/` 未覆寫；`models_richman/` 檔名與之相同。

## 重新烘焙

```bash
~/workspace/.venv-3d/bin/python tools/bake_richman_24.py          # 全部 24 位（約 1 分鐘）
~/workspace/.venv-3d/bin/python tools/bake_richman_24.py 07_      # 只烘農夫
```

bake 已串接 `tools/polish_richman_v2.py`（v2 精修，冪等，見下節），
重烘不會洗掉精修。改 GLB 後記得先跑 Godot `--headless --import` 再渲染，
否則用的是舊匯入快取。
對應表在 `tools/bake_richman_24.py` 的 `COMMON` / `SPECIAL`；
烘焙清單另存 `models_richman/anim_manifest.json`。
單支片段用法：`tools/retarget_ual.py <target.glb> <out.glb> 來源名[=別名] ...`
烘焙命名 `ual_<來源名去掉 _Loop>`（Godot 匯入會吃掉 `_Loop` 後綴，預先去掉）；
`Sprint_Loop=Run` → `ual_Run`。

## 每位都有的動畫

共同組（UAL 重定向，30fps 烘焙、原地動作不漂移）：

| 名稱 | 來源片段 | 長度 | 建議用法 |
|---|---|---|---|
| `ual_Idle` | Idle_Loop | 2.50s | 待機循環（側身站姿、看向側邊；正面待機可用原包 `idle`） |
| `ual_Walk` | Walk_Loop | 1.33s | 走路循環 |
| `ual_Run` | Sprint_Loop | 0.67s | 衝刺循環（前傾明顯） |
| `ual_Victory` | Dance_Loop | 1.00s | 勝利慶祝循環（搖擺舞；舉手歡呼用原包 `win`） |
| `ual_Defeat` | Idle_No_Loop | 2.50s | 敗北搖頭循環（抱頭懊惱用原包 `lose`） |
| `ual_DiceThrow` | OverhandThrow | 1.33s | 擲骰（大幅彎腰投擲，建議 1.3–1.5 倍速） |
| `ual_Special` | 職業專屬（下表） | — | 主動技能 |

原包動畫原樣保留：`idle` / `hop` / `win` / `lose` / `cast` /
`CharacterArmature|PickUp`、`RecieveHit`、`Shoot_OneHanded`、`SitDown`、
`StandUp`、`Walk_Carry`。

## 職業 Special 對應

| # | 職業 | ual_Special 來源 | 長度 | 額外片段 |
|---|---|---|---|---|
| 01 | 房仲 | Interact | 2.00s | — |
| 02 | 銀行家 | Chest_Open | 1.37s | — |
| 03 | 夜市攤主 | Interact | 2.00s | — |
| 04 | 投資客 | Idle_TalkingPhone_Loop | 2.93s | — |
| 05 | 建築師 | PickUp_Table | 0.83s | — |
| 06 | 水電師傅 | Fixing_Kneeling | 5.20s | `ual_Special2`=PickUp_Table（短版） |
| 07 | 農夫 | TreeChopping_Loop | 0.97s | — |
| 08 | 室內設計師 | Idle_Talking_Loop | 2.93s | — |
| 09 | 飛行員 | Jump_Start | 1.33s | `ual_SpecialMid`=Jump_Loop、`ual_Special2`=Jump_Land |
| 10 | 計程車司機 | Driving_Loop | 1.67s | — |
| 11 | 郵差 | Walk_Carry_Loop | 2.00s | — |
| 12 | 導遊 | Idle_Rail_Call | 2.50s | — |
| 13 | 廚師 | Consume | 1.33s | — |
| 14 | 街頭音樂家 | Dance_Loop | 1.00s | — |
| 15 | 攝影師 | Pistol_Idle_Loop | 1.67s | — |
| 16 | 畫家 | Interact | 2.00s | — |
| 17 | 消防員 | Pistol_Shoot | 0.63s | `ual_Special2`=Pistol_Idle_Loop |
| 18 | 醫生 | Interact | 2.00s | — |
| 19 | 警察 | Idle_FoldArms_Loop | 2.50s | `ual_Special2`=Idle_No_Loop |
| 20 | 律師 | Idle_Talking_Loop | 2.93s | — |
| 21 | 魔術師 | Spell_Simple_Shoot | 0.50s | `ual_SpecialEnter/Exit/Idle` |
| 22 | 占卜師 | Spell_Simple_Idle_Loop | 2.10s | — |
| 23 | 駭客 | Sitting_Talking_Loop | 2.93s | — |
| 24 | 小偷 | Interact | 2.00s | `ual_Special2`=Crouch_Fwd_Loop（潛行） |

與最初建議表的差異（實測截圖比較後調整）：
- 警察：Idle_No 太含蓄 → 抱胸臨檢（FoldArms）為主、搖頭為輔。
- 小偷：Crouch_Fwd 在大頭身材上頭垂到地面像爬行 → 伸手抓取（Interact）為主、蹲行潛行為輔。
- 水電師傅：保留跪地維修，另加短版 PickUp_Table（Fixing_Kneeling 全長 5.2s）。
- 飛行員：另加 Jump_Loop 滯空段；魔術師另加 Spell Idle 段。
- ual_Defeat：Death01 倒地會穿過底座圓盤、道具浮空，棄用，改搖頭循環。

## v2 精修（tools/polish_richman_v2.py，烘進同一 GLB）

- **強化臉** `v2_face`：白眼+虹膜+高光、加粗眉、微笑嘴、腮紅（魔術師鬍子
  蓋住嘴/腮故略過），掛 Head 骨跟著頭動；不改蒙皮權重。已確認
  models_richman 身體幾何/權重與 models_pro 逐位元相同，繼承 v13 脖子修法
  （核心區手臂權重 0、無 JOINTS_1），手臂動作脖子不變細。
- **材質**：服裝飽和/對比提升、蒼白膚色加深加暖、粗糙度降低；
  底座職業色環加 emissive + 外圈發光環 `v2_base_ring`；手持道具放大 1.12x。
- **計程車** `special_taxi_car`：玩具計程車（座椅/車身/棋盤格條紋/儀表/
  擋風玻璃/輪子）靜態節點烘進 GLB，方向盤中心對齊 Driving 雙手
  （實測雙拳 (±0.185,0.61,0.32~0.36)，正落在 rim 上）。
- **駭客** `special_hacker_desk`：辦公椅+桌+桌上筆電（螢幕 code 條/蓋背
  發光標誌/馬克杯），雙手落在桌面鍵盤區。
- **投資客** `v2_phone`：手機綁右手 Fist.R（TalkingPhone 的手），
  Special 全程距拳 0.066m 貼下顎/耳側，螢幕圖表面朝鏡頭；
  平板在 Special 隱藏（原垂著像刀片），原右手金幣全面隱藏（與手機同手）。
- **顯隱機制**：車/桌椅以動畫 scale 軌道控制，只在 `ual_Special` 顯示，
  其他動畫縮到不可見；原手持方向盤/筆電/平板在 Special 反向隱藏。
  注意：(1) 未播任何動畫的 rest pose 會看到車/桌（站姿站在車裡），
  進場先播 idle 即可；(2) 動畫 blend 過渡時 scale 會插值，Special 建議
  用短 blend（≤0.15s）或切換，pop 感不明顯。

## 自檢素材（richman_check/）

- `../preview_richman_24_v2.png`：24 位全員展示圖（6 類別欄 x 4 列階梯）
- `closeup6_v2.png`：6 位近景；`single_taxi/hacker/investor.png`：三位特寫
- `sheet_special_01-06.png` … `sheet_special_19-24.png`：24 位 Special 三時間點拼圖
- `NN_special.png`：逐位原圖；`common_01/03/14.png`：共同組
- `grid_video_v2.mp4`：24 位同時循環 Special；`common_video_v2.mp4`：共同組動態
- 重跑截圖：`tools/render_richman_check.py` + `tools/montage_richman_check.py`
- 場景：`richman_anim_check.tscn`（mode=poses / single / preview24 /
  closeup6 / grid_video / common_video）

## 已知限制

- 道具一律跟著手走：大動作時道具會跟著揮（吉他、錢袋、鑰匙等），已逐位檢查無穿身。
- ual_Idle / Walk / Run 有 UAL 原片段的側身站姿與軀幹扭轉，屬來源動作本身。
- 循環片段烘焙為一般動畫，Godot 端需自行設 `loop_mode = LOOP_LINEAR`。
- **手指不動（扣分項）**：目標骨架只有 Fist 骨、無手指骨，UAL 來源雖有
  手指軌道也無處可綁；低成本補法只有「假手指」靜態幾何或整組換骨架重蒙皮，
  前者近看穿幫、後者等於重做角色，故不硬做。市面休閒手遊多有手指或
  以圓手造型迴避，本專案拳頭造型屬後者，但抓握道具時仍看得出是拳頭貼著道具。
- 手臂方向 swing 法使手腕朝向為近似；臉部為覆蓋式幾何非 blendshape，
  表情固定微笑，Defeat 時不會變臉。
- 底模仍是 Quaternius chunky 西式低多邊形：無貼圖、服裝褶皺/頭髮層次
  靠幾何與配色，精緻度天花板在此（見自評）。
