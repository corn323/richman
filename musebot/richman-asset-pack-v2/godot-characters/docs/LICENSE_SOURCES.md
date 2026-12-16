# 第三方模型授權來源

## Quaternius — Ultimate Animated Character Pack（底模來源）

- 作者：Quaternius
- 官方產品頁：https://quaternius.com/packs/ultimatedanimatedcharacter.html
  - 頁面標示：Models 52 / Animated / Textured / Formats FBX OBJ Blend / **License CC0**（2026-12-14 查證）
- OpenGameArt 頁面：https://opengameart.org/content/animated-characters-pack
  - 標示 **License(s): CC0**，Uploader: quaternius（2026-12-14 查證）
- 下載來源：https://opengameart.org/sites/default/files/ultimate_animated_character_pack_by_quaternius.zip
- 作者 Patreon 公告亦寫明："Free for everyone to use in any project, even comercially! (CC0)"
  https://www.patreon.com/quaternius/posts/ultimate-pack-31403272
- CC0 1.0 全文：https://creativecommons.org/publicdomain/zero/1.0/

注意：Quaternius 目前官網的一般授權頁已改為 QAL（Quaternius Asset License，
https://quaternius.com/license.html），但本包（2019 年版）的官方產品頁與
OpenGameArt 頁面仍標示 CC0；QAL 亦允許免費商用、免標註，僅禁止轉售素材本身。
本專案使用方式（改造後放入遊戲）兩種授權下都允許；不得把底模原檔當素材包轉售。

## 本專案的改造

- 全部 24 職業對應底模見 `README_PRO.md` 表格（`models_pro/*.glb`）
- FBX 以 FBX2glTF 轉 GLB；轉檔弄壞了材質顏色（膚色變黑），已用
  `tools/customize_quaternius.py` 全部重上色為本專案配色。
- 加入棋子底座、每位職業道具，縮放至約 1.76 m。生成腳本 `tools/customize_quaternius_24.py`。
- 動畫沿用原包並改名對齊棋盤系統：Idle→idle、Walk→hop、Victory→win、
  Defeat→lose、Punch→cast（其餘 PickUp/SitDown 等保留原名）。

## Quaternius — Universal Animation Library 1 & 2（技能動畫片段來源，2026-12-16 加入）

- 作者：Quaternius；授權 CC0 1.0（免費商用、免標註、可再散布）
- UAL1：https://quaternius.itch.io/universal-animation-library （Standard 免費版 43 clips）
- UAL2：https://quaternius.itch.io/universal-animation-library-2 （Standard 免費版 43 clips，
  含 Farm/TreeChopping/OverhandThrow/Consume 等；Source 版 $14.99 未購買）
- 取得方式：UAL1_Standard.glb / UAL2_Standard.glb（anim_sources/，附 UAL2_LICENSE.txt；
  UAL2 檔案 sha256 8cee20ab… 與公開稽核紀錄一致）
- 使用方式：tools/retarget_ual.py 將片段重定向烘焙進角色 GLB（ual_* 動畫），
  不是程序化 FK 擺姿勢。Godot 匯入會吃掉動畫名 _Loop 後綴，引用時注意。
- Mixamo（Adobe）備選：免費 Adobe 帳號、royalty-free 商用，但不可再散布原始檔、
  需登入網站下載 FBX；本專案未使用。
