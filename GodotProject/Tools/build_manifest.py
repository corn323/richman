#!/usr/bin/env python3
"""Regenerates GodotProject/Assets/manifest.json from actual files.

Sources:
- characters: artifacts/screens/asset_audit.json (GodotProject/Tools/asset_audit.gd output)
- board GLBs: direct GLB JSON-chunk parse of GodotProject/Assets/musebot/board/*.glb
- procedural placeholders: carried over from the previous manifest (status stays "placeholder")
Run from repo root:  python GodotProject/Tools/build_manifest.py
"""
import hashlib
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GP = ROOT / "GodotProject"
MANIFEST = GP / "Assets" / "manifest.json"
AUDIT = ROOT / "artifacts" / "screens" / "asset_audit.json"
BOARD_DIR = GP / "Assets" / "musebot" / "board"

LICENSE = "MuseBot richman-asset-pack-v2 / richman-map-models (Quaternius UAL rig + clips, CC0; see docs/ASSET_LICENSES.md)"
LICENSE_BLENDER = "MuseBot richman-blender-map (original procedural Blender models; tile-sign font Noto Sans CJK SIL OFL; see docs/ASSET_LICENSES.md)"


def sha256_prefix(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()[:16]


def parse_glb(path: Path) -> dict:
    data = path.read_bytes()
    if data[:4] != b"glTF":
        raise ValueError(f"not a GLB: {path}")
    total_len = struct.unpack_from("<I", data, 8)[0]
    assert total_len == len(data), (path, total_len, len(data))
    chunk_len, chunk_type = struct.unpack_from("<II", data, 12)
    assert chunk_type == 0x4E4F534A, "first chunk must be JSON"
    gltf = json.loads(data[20:20 + chunk_len].decode("utf-8"))
    tris = 0
    accessors = gltf.get("accessors", [])
    bounds_min = [float("inf")] * 3
    bounds_max = [float("-inf")] * 3
    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            acc_idx = prim.get("indices")
            if acc_idx is not None:
                tris += accessors[acc_idx]["count"] // 3
            else:
                tris += accessors[prim["attributes"]["POSITION"]]["count"] // 3
            pos_acc = accessors[prim["attributes"]["POSITION"]]
            for i in range(3):
                bounds_min[i] = min(bounds_min[i], float(pos_acc["min"][i]))
                bounds_max[i] = max(bounds_max[i], float(pos_acc["max"][i]))
    dimensions = {k: round(bounds_max[i] - bounds_min[i], 3) for i, k in enumerate("xyz")}
    skins = gltf.get("skins", [])
    bones = sum(len(s.get("joints", [])) for s in skins)
    return {
        "triangles": tris,
        "material_count": len(gltf.get("materials", [])),
        "materials": [m.get("name", "") for m in gltf.get("materials", [])],
        "textures": len(gltf.get("textures", [])),
        "bones": bones,
        "animations": [a.get("name", "") for a in gltf.get("animations", [])],
        "file_size_bytes": len(data),
        "sha256_16": sha256_prefix(path),
        "dimensions_m": dimensions,
    }


def main() -> int:
    if not AUDIT.exists():
        print(f"missing {AUDIT} — run Tools/asset_audit.gd first", file=sys.stderr)
        return 1
    audit = json.loads(AUDIT.read_text(encoding="utf-8"))
    old = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {"assets": []}
    old_by_id = {a["asset_id"]: a for a in old.get("assets", [])}

    assets = []
    for e in audit["characters"]:
        aid = e["asset_id"]
        path = GP / "Assets" / "characters" / f"{aid}.glb"
        entry = dict(e)
        entry["source"] = "musebot-richman-asset-pack-v2"
        entry["status"] = "integrated-musebot-rigged"
        entry["license_source"] = LICENSE
        entry["used_in"] = "Scripts/visual/pawn_view.gd via BoardView.setup_pawns/set_preview_character"
        entry["sha256_16"] = sha256_prefix(path)
        entry["file_size_bytes"] = path.stat().st_size
        entry["placeholder"] = False
        assets.append(entry)

    # Legacy 32-tile board parts: retained on disk as fallback display only.
    for path in sorted(BOARD_DIR.glob("*.glb")):
        aid = path.stem
        info = parse_glb(path)
        assets.append({
            "asset_id": aid,
            "category": "board",
            "format": "glb",
            "filename": f"musebot/board/{path.name}",
            "source": "musebot-richman-asset-pack-v2",
            "status": "superseded-board48",
            "placeholder": False,
            "license_source": LICENSE,
            "godot_import": "ok (Tools/verify_musebot_assets.gd)",
            "used_in": "fallback procedural BoardView only (when board_blender_map.glb is missing); superseded 2026-12-16 by the 48-tile Blender map",
            **info,
        })

    # Blender whole-map delivery (48-tile fork board).
    blender_specs = [
        ("board/board_blender_map.glb", "board_blender_map", "integrated-musebot",
         "BoardView whole-map display (terrain/roads/discs/signs/baked houses+facilities)"),
        ("facilities/bld_fac_airport.glb", "bld_fac_airport", "integrated-standalone",
         "baked into board_blender_map (facility_airport_* nodes); standalone copy retained, not instantiated separately"),
        ("facilities/bld_fac_bank.glb", "bld_fac_bank", "integrated-standalone",
         "baked into board_blender_map (facility_bank node); standalone copy retained"),
        ("facilities/bld_fac_hospital.glb", "bld_fac_hospital", "integrated-standalone",
         "baked into board_blender_map (facility_hospital node); standalone copy retained"),
        ("facilities/bld_fac_island.glb", "bld_fac_island", "integrated-standalone",
         "baked into board_blender_map (facility_island node); standalone copy retained"),
        ("facilities/bld_fac_merchant.glb", "bld_fac_merchant", "integrated-standalone",
         "baked into board_blender_map (facility_merchant node); standalone copy retained"),
        ("facilities/bld_fac_prison.glb", "bld_fac_prison", "integrated-standalone",
         "baked into board_blender_map (facility_prison node); standalone copy retained"),
        ("facilities/bld_fac_rest.glb", "bld_fac_rest", "integrated-standalone",
         "baked into board_blender_map (facility_rest node); standalone copy retained"),
        ("buildings/house_lv1.glb", "house_lv1_blender", "integrated-musebot",
         "BoardView upgrade overlay Lv1 at baked plot transform (scale 0.6)"),
        ("buildings/house_lv2.glb", "house_lv2_blender", "integrated-musebot",
         "BoardView upgrade overlay Lv2 at baked plot transform (scale 0.6)"),
        ("buildings/house_lv3.glb", "house_lv3_blender", "integrated-musebot",
         "BoardView upgrade overlay Lv3 at baked plot transform (scale 0.6)"),
    ]
    for rel, aid, status, used in blender_specs:
        path = GP / "Assets" / rel
        if not path.exists():
            print(f"WARNING missing blender asset {rel}")
            continue
        info = parse_glb(path)
        assets.append({
            "asset_id": aid,
            "category": "board" if not aid.startswith("bld_fac") else "facility",
            "format": "glb",
            "filename": rel,
            "source": "musebot-richman-blender-map",
            "status": status,
            "placeholder": False,
            "license_source": LICENSE_BLENDER,
            "godot_import": "ok (Godot 4.7.2 headless import 2026-12-16)",
            "used_in": used,
            **info,
        })

    formal_ids = {a["asset_id"] for a in assets}
    for aid, e in sorted(old_by_id.items()):
        if aid in formal_ids:
            continue
        entry = dict(e)
        entry["status"] = "placeholder"
        entry["source"] = "procedural (MeshFactory/BoardView)"
        entry["placeholder"] = True
        assets.append(entry)

    out = {
        "project": "Richman",
        "generated_at_unix": audit.get("generated_at_unix"),
        "godot_version": audit.get("godot_version"),
        "style": "stylized toy city (matt plastic / warm wood)",
        "notes": [
            "Characters are the formal MuseBot richman-asset-pack-v2 rigged GLBs (32 bones, ual_* clips), unified under Assets/characters/ (see character_map below). The former user-provided legacy static set was removed from the formal project; it remains in Git history / backup branch.",
            "Board display is the MuseBot Blender whole-map (Assets/board/board_blender_map.glb, 48-tile fork board) with baked houses/facilities; dynamic upgrade houses come from Assets/buildings/house_lv{1,2,3}.glb. Legacy Assets/musebot/board/ parts are superseded-board48 (fallback display only, retained on disk). board_scene v1/v3 remain source-only (see source_only).",
            "Entries with placeholder=true are procedural MeshFactory geometry, not MuseBot deliveries.",
            "Regenerate: godot asset_audit.gd, then python GodotProject/Tools/build_manifest.py, then Tools/verify_musebot_assets.gd.",
        ],
        "character_map": [
            {"asset_id": "char_01_agent", "source_file": "01_real_estate_agent.glb"}, {"asset_id": "char_02_banker", "source_file": "02_banker.glb"},
            {"asset_id": "char_03_vendor", "source_file": "03_night_market_vendor.glb"}, {"asset_id": "char_04_investor", "source_file": "04_investor.glb"},
            {"asset_id": "char_05_architect", "source_file": "05_architect.glb"}, {"asset_id": "char_06_plumber", "source_file": "06_plumber_electrician.glb"},
            {"asset_id": "char_07_farmer", "source_file": "07_farmer.glb"}, {"asset_id": "char_08_designer", "source_file": "08_interior_designer.glb"},
            {"asset_id": "char_09_pilot", "source_file": "09_pilot.glb"}, {"asset_id": "char_10_taxi_driver", "source_file": "10_taxi_driver.glb"},
            {"asset_id": "char_11_postman", "source_file": "11_post_carrier.glb"}, {"asset_id": "char_12_tour_guide", "source_file": "12_tour_guide.glb"},
            {"asset_id": "char_13_chef", "source_file": "13_chef.glb"}, {"asset_id": "char_14_musician", "source_file": "14_street_musician.glb"},
            {"asset_id": "char_15_photographer", "source_file": "15_photographer.glb"}, {"asset_id": "char_16_painter", "source_file": "16_painter.glb"},
            {"asset_id": "char_17_firefighter", "source_file": "17_firefighter.glb"}, {"asset_id": "char_18_doctor", "source_file": "18_doctor.glb"},
            {"asset_id": "char_19_police", "source_file": "19_police_officer.glb"}, {"asset_id": "char_20_lawyer", "source_file": "20_lawyer.glb"},
            {"asset_id": "char_21_magician", "source_file": "21_magician.glb"}, {"asset_id": "char_22_fortune_teller", "source_file": "22_fortune_teller.glb"},
            {"asset_id": "char_23_hacker", "source_file": "23_hacker.glb"}, {"asset_id": "char_24_thief", "source_file": "24_thief.glb"},
        ],
        "source_only": [
            {"asset_id": "board_scene", "path": "musebot/richman-asset-pack-v2/godot-characters/assets_board/board_scene.glb", "status": "not-integrated (full-board v1 candidate; superseded by procedural 32-tile board)"},
            {"asset_id": "board_scene_v3", "path": "musebot/richman-map-models/richman-map-models/godot-characters/assets_board/board_scene_v3.glb", "status": "not-integrated (full-board v3 candidate; grid scale differs from formal 2.0m tile spacing)"},
            {"asset_id": "UAL1_Standard", "path": "musebot/richman-asset-pack-v2/godot-characters/anim_sources/UAL1_Standard.glb", "status": "source library (Quaternius UAL1, CC0)"},
            {"asset_id": "UAL2_Standard", "path": "musebot/richman-asset-pack-v2/godot-characters/anim_sources/UAL2_Standard.glb", "status": "source library (Quaternius UAL2, CC0; see UAL2_LICENSE.txt)"},
        ],
        "assets": assets,
    }
    MANIFEST.write_text(json.dumps(out, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    from collections import Counter
    print("manifest assets:", len(assets), dict(Counter(a["status"] for a in assets)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
