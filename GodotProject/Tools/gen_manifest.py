# -*- coding: utf-8 -*-
"""Generate GodotProject/Assets/manifest.json.

Character entries come from the measured audit (artifacts/screens/asset_audit.json,
written by GodotProject/Tools/asset_audit.gd). Procedural placeholder entries are
declared below and mirror what Scripts/visual/mesh_factory.gd actually builds.

Run:  python GodotProject/Tools/gen_manifest.py
"""
import json
import os
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AUDIT = os.path.join(ROOT, "artifacts", "screens", "asset_audit.json")
OUT = os.path.join(ROOT, "GodotProject", "Assets", "manifest.json")

TILE_TYPES = ["property", "chance", "destiny", "airport", "bank", "merchant",
              "jail", "hospital", "tax", "rest", "island", "start"]
DISTRICTS = ["harbor", "oldtown", "tech", "arts", "green", "skyline"]


def placeholder(asset_id, category, dims, fn, notes, status="placeholder"):
    return {
        "asset_id": asset_id,
        "filename": "(procedural:%s)" % fn,
        "category": category,
        "format": "procedural",
        "dimensions_m": {"x": dims[0], "y": dims[1], "z": dims[2]},
        "origin": "bottom_center",
        "facing": "-Z",
        "materials": ["shared cached StandardMaterial3D (MeshFactory.material)"],
        "textures": [],
        "animations": [],
        "rig": "none",
        "collision": "none (presentation only; tile picking is math-based)",
        "triangles": "low-poly primitives (BoxMesh/CylinderMesh/SphereMesh/PrimitiveMesh, cached)",
        "source": "placeholder",
        "status": status,
        "license_source": "generated in-project (no external asset)",
        "used_in": "Scripts/visual/board_view.gd + mesh_factory.gd",
        "notes": notes,
    }


def build_placeholders():
    out = [
        placeholder("board_base", "board", (18.4, 0.25, 18.4), "board_view._build_base",
                    "Wooden tray + inner city plate; 4 corner posts."),
        placeholder("board_center_plaza", "board", (14.0, 0.06, 14.0), "board_view._build_plaza",
                    "Sandstone plaza disc stack with fountain."),
    ]
    for t in TILE_TYPES:
        out.append(placeholder("tile_%s" % t, "tile", (1.8, 0.30, 1.8), "mesh_factory.tile_slab",
                               "1.8x0.3x1.8 slab, top accent frame + type symbol (no text)."))
    for d in DISTRICTS:
        out.append(placeholder("prop_landmark_%s" % d, "landmark", (2.0, 2.0, 2.0), "mesh_factory.landmark",
                               "District landmark in the central plaza, palette from ART_ASSET_SPEC."))
    for lv in (1, 2, 3):
        out.append(placeholder("bld_prop_t%d_generic" % lv, "building",
                               (1.0, 0.6 + lv * 0.35, 1.0), "mesh_factory.building",
                               "Level %d property building; district roofs/windows vary by palette." % lv))
    for fac in ["airport", "bank", "merchant", "hospital", "jail", "island", "tax", "rest", "start"]:
        out.append(placeholder("bld_fac_%s" % fac, "facility", (1.6, 1.2, 1.6), "mesh_factory.facility",
                               "Facility dressing on its tile."))
    out += [
        placeholder("vehicle_plane", "vehicle", (2.4, 0.8, 2.2), "mesh_factory.plane",
                    "Airport flight animation, arc path."),
        placeholder("prod_dice_red", "prop", (0.34, 0.34, 0.34), "mesh_factory.dice",
                    "Rounded-ish cube with pip discs; rolls then lands on the rolled face."),
        placeholder("prod_dice_blue", "prop", (0.34, 0.34, 0.34), "mesh_factory.dice",
                    "Second die (gold body)."),
        placeholder("prop_owner_flag", "prop", (0.3, 0.6, 0.3), "mesh_factory.owner_flag",
                    "Flag cloth recolored to the owner color."),
        placeholder("prop_level_pip", "prop", (0.12, 0.05, 0.12), "mesh_factory.level_pips",
                    "One pip per building level, owner colored."),
        placeholder("prop_selection_ring", "prop", (1.6, 0.04, 1.6), "mesh_factory.selection_ring",
                    "Glowing ring for selected tile / current player."),
        placeholder("prop_mortgage_sign", "prop", (0.34, 0.4, 0.1), "mesh_factory.mortgage_sign",
                    "Grey sign shown while a property is mortgaged."),
        placeholder("prop_item_escape_pass", "prop", (0.25, 0.1, 0.35), "mesh_factory.box",
                    "Shop item icon stand-in (merchant panel uses 2D text rows)."),
    ]
    for deco in ["tree_a", "tree_b", "lamp", "bench", "fountain", "bush"]:
        out.append(placeholder("prop_%s" % deco, "prop", (0.8, 1.2, 0.8), "mesh_factory.decoration",
                               "Plaza / street dressing."))
    out += [
        placeholder("prop_card_chance", "prop", (0.5, 0.2, 0.4), "board_view._build_tiles",
                    "Card pile on chance tiles."),
        placeholder("prop_card_destiny", "prop", (0.5, 0.2, 0.4), "board_view._build_tiles",
                    "Card pile on destiny tiles."),
        placeholder("pawn_base", "prop", (0.76, 0.08, 0.76), "mesh_factory.pawn_base",
                    "Player-colored base disc + torus under each pawn."),
        placeholder("prop_color_ring", "prop", (0.6, 0.05, 0.6), "mesh_factory.color_ring",
                    "Head-height ring so players can tell pawns apart."),
        placeholder("vfx_confetti", "vfx", (0.1, 0.1, 0.1), "board_view.burst_confetti",
                    "Tweened colored boxes; no texture particles needed."),
        placeholder("vfx_money_label", "vfx", (1.0, 0.4, 0.1), "board_view.floating_money",
                    "Billboard Label3D floating amount, fades upward."),
    ]
    return out


def main():
    chars = []
    if os.path.exists(AUDIT):
        with open(AUDIT, encoding="utf-8") as f:
            audit = json.load(f)
        for c in audit.get("characters", []):
            c = dict(c)
            c["format"] = "glb"
            c["textures"] = []
            c["used_in"] = "Scripts/visual/pawn_view.gd + board_view.gd"
            c["notes"] = ("Legacy user-provided model: multiple unrigged static meshes, "
                          "no animation clips, high material count. Normalised at runtime to "
                          "1.6 m height with feet on the tile top (y=0.30).")
            c["source"] = "user-provided legacy"
            chars.append(c)
    manifest = {
        "project": "Richman",
        "generated_at_unix": int(time.time()),
        "style": "stylized toy city (matt plastic / warm wood)",
        "notes": [
            "Character GLBs are the user-provided legacy set; they are NOT formal MuseBot deliveries.",
            "All other entries are procedural placeholders generated in-project by MeshFactory/BoardView.",
            "Replace placeholders with same asset_id GLBs when MuseBot delivers.",
        ],
        "assets": chars + build_placeholders(),
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print("wrote %s (%d assets: %d characters + %d placeholders)" % (
        OUT, len(manifest["assets"]), len(chars), len(manifest["assets"]) - len(chars)))


if __name__ == "__main__":
    main()
