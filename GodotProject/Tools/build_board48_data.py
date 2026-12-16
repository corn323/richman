#!/usr/bin/env python3
"""Generates the 48-tile fork-board data from the MuseBot delivery data.

Source (kept in musebot/ for reference):
  musebot/richman-blender-map/richman-v3/fork-sample/blender-map/board_dice_data.json
Outputs (formal project data):
  GodotProject/Data/board.json, properties.json, Localization/{zh_TW,en,ja}.json (tile/property
  names + fork-choice keys), Data/config.json (airport destinations.facility tiles).
Type mapping: land->property, event->chance (tiles 3,47) / destiny (tile 22); others unchanged.
Property economics reuse the exact formulas GameData.validate() enforces on the old 32 board.
Run from repo root:  python GodotProject/Tools/build_board48_data.py
"""
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GP = ROOT / "GodotProject"
SRC = ROOT / "musebot/richman-blender-map/richman-v3/fork-sample/blender-map/board_dice_data.json"

EN = {
    0: "Start", 1: "Taipei Night Market", 2: "Bangkok Market", 3: "Chance", 4: "Seoul Hongdae",
    5: "Kyoto Gion", 6: "Ho Chi Minh City", 7: "Kuala Lumpur", 8: "New Delhi Market", 9: "Dubai Old Town",
    10: "Tax", 11: "Istanbul Grand Bazaar", 12: "Mumbai", 13: "Cairo Nilefront", 14: "Nairobi Market",
    15: "Athens Acropolis", 16: "Rome Colosseum District", 17: "International Airport", 18: "Paris Left Bank",
    19: "London Soho", 20: "Madrid", 21: "Berlin", 22: "Destiny", 23: "Vienna", 24: "Amsterdam",
    25: "Stockholm", 26: "New York Brooklyn", 27: "Chicago", 28: "San Francisco", 29: "Vancouver",
    30: "Rest Stop", 31: "Toronto Harbourfront", 32: "Downtown Los Angeles", 33: "Rio Beaches",
    34: "Sao Paulo", 35: "Buenos Aires", 36: "Bank", 37: "Sydney Harbour", 38: "Auckland Bay",
    39: "Hospital", 40: "Honolulu Beach", 41: "Melbourne", 42: "Mystery Merchant",
    43: "Mexico City Old Town", 44: "Jail / Detention", 45: "Deserted Island", 46: "Pacific Airport",
    47: "Chance",
}
JA = {
    0: "スタート", 1: "台北夜市", 2: "バンコク市場", 3: "チャンス", 4: "ソウル弘大（ホンデ）",
    5: "京都祇園", 6: "ホーチミン市", 7: "クアラルンプール", 8: "ニューデリー市場", 9: "ドバイ旧市街",
    10: "税金", 11: "イスタンブール大バザール", 12: "ムンバイ", 13: "カイロ・ナイル川畔", 14: "ナイロビ市場",
    15: "アテネ・アクロポリス地区", 16: "ローマ・コロッセオ地区", 17: "国際空港", 18: "パリ左岸",
    19: "ロンドン・ソーホー", 20: "マドリード", 21: "ベルリン", 22: "デスティニー", 23: "ウィーン",
    24: "アムステルダム", 25: "ストックホルム", 26: "ニューヨーク・ブルックリン", 27: "シカゴ",
    28: "サンフランシスコ", 29: "バンクーバー", 30: "休憩所", 31: "トロント港湾", 32: "ロサンゼルス中心部",
    33: "リオのビーチ", 34: "サンパウロ", 35: "ブエノスアイレス", 36: "銀行", 37: "シドニー港湾",
    38: "オークランド湾", 39: "病院", 40: "ホノルルビーチ", 41: "メルボルン", 42: "謎の商人",
    43: "メキシコシティ旧市街", 44: "刑務所/拘留所", 45: "無人島", 46: "太平洋空港", 47: "チャンス",
}
FORK_KEYS = {
    "zh_TW": {
        "fork.title": "選擇路線", "fork.main": "主環", "fork.branch": "支線",
        "fork.hint": "剩餘步數將沿所選路線前進。", "fork.preview": "接下來：{tiles}",
    },
    "en": {
        "fork.title": "Choose your route", "fork.main": "Main loop", "fork.branch": "Branch",
        "fork.hint": "Your remaining steps will follow the chosen route.", "fork.preview": "Ahead: {tiles}",
    },
    "ja": {
        "fork.title": "ルートを選ぶ", "fork.main": "メインループ", "fork.branch": "支線",
        "fork.hint": "残り歩数も選んだルートで進みます。", "fork.preview": "この先：{tiles}",
    },
}
DISTRICT_META = {
    "harbor": ("#E8634A", "prop_landmark_harbor"), "oldtown": ("#D9942E", "prop_landmark_oldtown"),
    "tech": ("#2F8FD8", "prop_landmark_tech"), "arts": ("#8B5FBF", "prop_landmark_arts"),
    "green": ("#4FA65B", "prop_landmark_green"), "skyline": ("#E8B53A", "prop_landmark_skyline"),
}
DISTRICT_ORDER = ["harbor", "oldtown", "arts", "skyline", "tech", "green"]


def rhu(x):
    return int(math.floor(x + 0.5))


def main():
    src = json.loads(SRC.read_text(encoding="utf-8"))
    tiles_in = sorted(src["tiles"], key=lambda t: t["index"])
    assert len(tiles_in) == 48

    def norm_type(t):
        if t["type"] == "land":
            return "property"
        if t["type"] == "event":
            return "destiny" if t["index"] == 22 else "chance"
        return t["type"]

    tiles = []
    properties = []
    zone_tiles = {z: [] for z in DISTRICT_ORDER}
    for t in tiles_in:
        idx = int(t["index"])
        ntype = norm_type(t)
        is_land = t["type"] == "land"
        tiles.append({
            "index": idx,
            "type": ntype,
            "district": t["zone"],
            "property_id": str(idx) if is_land else "",
            "position": t["position"],
            "next": [int(x) for x in t["next"]],
            "stand_offsets": t["stand_offsets"],
        })
        if is_land:
            zone_tiles[t["zone"]].append(idx)
            price = int(t["price"])
            base = rhu(price * 0.10)
            upg = rhu(price * 0.50 / 5.0) * 5
            properties.append({
                "id": str(idx),
                "tile_index": idx,
                "district_id": t["zone"],
                "name_key": f"property.{idx}.name",
                "price": price,
                "base_rent": base,
                "upgrade_cost": upg,
                "rent_levels": [base, rhu(base * 2.2), rhu(base * 4.0), rhu(base * 6.0)],
                "mortgage_value": rhu(price * 0.5),
                "redeem_cost": rhu(price * 0.55),
                "building_sell_value": rhu(upg * 0.5),
            })

    districts = []
    for zid in DISTRICT_ORDER:
        color, landmark = DISTRICT_META[zid]
        districts.append({
            "id": zid,
            "name_key": f"district.{zid}.name",
            "color": color,
            "tiles": zone_tiles[zid],
            "entry_tile": zone_tiles[zid][0],
            "landmark_asset_id": landmark,
        })
    airport_destinations = [d["entry_tile"] for d in districts]

    (GP / "Data/board.json").write_text(json.dumps(
        {"tiles": tiles, "districts": districts, "airport_destinations": airport_destinations},
        ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (GP / "Data/properties.json").write_text(
        json.dumps({"properties": properties}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    lands = [int(p["id"]) for p in properties]
    zh_names = {int(t["index"]): t["name"] for t in tiles_in}
    for lang in ["zh_TW", "en", "ja"]:
        path = GP / "Localization" / f"{lang}.json"
        loc = json.loads(path.read_text(encoding="utf-8"))
        import re as _re
        for k in [k for k in loc if _re.match(r"^tile\.\d+\.name$", k) or _re.match(r"^property\.\d+\.name$", k)]:
            del loc[k]
        names = zh_names if lang == "zh_TW" else (EN if lang == "en" else JA)
        for idx in range(48):
            loc[f"tile.{idx}.name"] = names[idx]
        for idx in lands:
            loc[f"property.{idx}.name"] = names[idx]
        loc.update(FORK_KEYS[lang])
        path.write_text(json.dumps(loc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    cfg_path = GP / "Data/config.json"
    cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
    cfg["airport_destinations"] = airport_destinations
    cfg["facility_tiles"] = [17, 30, 36, 39, 42, 46]
    cfg_path.write_text(json.dumps(cfg, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(f"board48 generated: tiles=48 lands={len(properties)} airport_destinations={airport_destinations}")
    print("zone tiles:", zone_tiles)


if __name__ == "__main__":
    main()
