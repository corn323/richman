#!/usr/bin/env python3
"""24 位角色 Richman 動畫資產批次烘焙：models_pro/*.glb -> models_richman/*.glb

共同組（每位都有）:
  ual_Idle      <- Idle_Loop
  ual_Walk      <- Walk_Loop
  ual_Run       <- Sprint_Loop
  ual_Victory   <- Dance_Loop        （原包 win 亦保留，舉手歡呼）
  ual_Defeat    <- Idle_No_Loop      （原包 lose 亦保留，抱頭懊惱；
                                      Death01 實測倒地穿過底座圓盤，已棄用）
  ual_DiceThrow <- OverhandThrow
  ual_Special   <- 職業專屬片段（見 SPECIAL）
原包動畫（idle/hop/win/lose/cast/CharacterArmature|*）原樣保留。
不覆寫 models_pro；重跑一律從 models_pro 重新烘焙（冪等）。
用法: bake_richman_24.py [檔名片段...]  不給參數=全部 24 位
"""
import os, sys, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from retarget_ual import GLB, SRC_FILES, bake
from polish_richman_v2 import polish as polish_v2

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
SRC_DIR = os.path.join(ROOT, "models_pro")
OUT_DIR = os.path.join(ROOT, "models_richman")

COMMON = ["Idle_Loop=Idle", "Walk_Loop=Walk", "Sprint_Loop=Run",
          "Dance_Loop=Victory", "Idle_No_Loop=Defeat", "OverhandThrow=DiceThrow"]

# 檔名 -> (職業, [Special 片段規格...])  第一支烘成 ual_Special
SPECIAL = {
    "01_real_estate_agent.glb":   ("房仲",       ["Interact=Special"]),
    "02_banker.glb":              ("銀行家",     ["Chest_Open=Special"]),
    "03_night_market_vendor.glb": ("夜市攤主",   ["Interact=Special"]),
    "04_investor.glb":            ("投資客",     ["Idle_TalkingPhone_Loop=Special"]),
    "05_architect.glb":           ("建築師",     ["PickUp_Table=Special"]),
    "06_plumber_electrician.glb": ("水電師傅",   ["Fixing_Kneeling=Special",
                                                  "PickUp_Table=Special2"]),
    "07_farmer.glb":              ("農夫",       ["TreeChopping_Loop=Special"]),
    "08_interior_designer.glb":   ("室內設計師", ["Idle_Talking_Loop=Special"]),
    "09_pilot.glb":               ("飛行員",     ["Jump_Start=Special", "Jump_Loop=SpecialMid",
                                                  "Jump_Land=Special2"]),
    "10_taxi_driver.glb":         ("計程車司機", ["Driving_Loop=Special"]),
    "11_post_carrier.glb":        ("郵差",       ["Walk_Carry_Loop=Special"]),
    "12_tour_guide.glb":          ("導遊",       ["Idle_Rail_Call=Special"]),
    "13_chef.glb":                ("廚師",       ["Consume=Special"]),
    "14_street_musician.glb":     ("街頭音樂家", ["Dance_Loop=Special"]),
    "15_photographer.glb":        ("攝影師",     ["Pistol_Idle_Loop=Special"]),
    "16_painter.glb":             ("畫家",       ["Interact=Special"]),
    "17_firefighter.glb":         ("消防員",     ["Pistol_Shoot=Special",
                                                  "Pistol_Idle_Loop=Special2"]),
    "18_doctor.glb":              ("醫生",       ["Interact=Special"]),
    # 警察：Idle_No 太含蓄，改抱胸臨檢為主、搖頭警告為輔（實測比較後調整）
    "19_police_officer.glb":      ("警察",       ["Idle_FoldArms_Loop=Special",
                                                  "Idle_No_Loop=Special2"]),
    "20_lawyer.glb":              ("律師",       ["Idle_Talking_Loop=Special"]),
    "21_magician.glb":            ("魔術師",     ["Spell_Simple_Shoot=Special",
                                                  "Spell_Simple_Enter=SpecialEnter",
                                                  "Spell_Simple_Exit=SpecialExit",
                                                  "Spell_Simple_Idle_Loop=SpecialIdle"]),
    "22_fortune_teller.glb":      ("占卜師",     ["Spell_Simple_Idle_Loop=Special"]),
    "23_hacker.glb":              ("駭客",       ["Sitting_Talking_Loop=Special"]),
    # 小偷：Crouch_Fwd 在大頭身材上頭垂到地面像爬行，改伸手抓取為主、蹲行潛行為輔
    "24_thief.glb":               ("小偷",       ["Interact=Special",
                                                  "Crouch_Fwd_Loop=Special2"]),
}

def main():
    only = sys.argv[1:]
    os.makedirs(OUT_DIR, exist_ok=True)
    sources = [GLB(p) for p in SRC_FILES]
    manifest = {}
    for fname in sorted(SPECIAL):
        if only and not any(o in fname for o in only):
            continue
        prof, specials = SPECIAL[fname]
        print(f"=== {fname} {prof} ===")
        bake(os.path.join(SRC_DIR, fname), os.path.join(OUT_DIR, fname),
             COMMON + specials, sources)
        polish_v2(os.path.join(OUT_DIR, fname))  # v2 精修（臉/材質/場景道具）
        manifest[fname] = {"prof": prof, "common": COMMON, "special": specials}
    if not only:
        with open(os.path.join(OUT_DIR, "anim_manifest.json"), "w", encoding="utf-8") as f:
            json.dump(manifest, f, ensure_ascii=False, indent=2)
        print("manifest ->", os.path.join(OUT_DIR, "anim_manifest.json"))

if __name__ == "__main__":
    main()
