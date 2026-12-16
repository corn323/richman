#!/usr/bin/env python3
"""Richman v2 角色精修（models_richman/*.glb 原地加工，冪等）。

在 bake_richman_24.py 之後執行（bake 會從 models_pro 重烘、洗掉本精修，
所以 bake 腳本已串接自動呼叫本檔）。內容：
1. 材質：服裝飽和/對比提升、蒼白膚色加深加暖、粗糙度降低求光澤定義、
   底座職業色環加 emissive。
2. 強化臉烘進 GLB：白眼+虹膜+高光、加粗眉、微笑嘴、腮紅、鼻，
   掛 Head 骨（跟著頭動，不改蒙皮權重）。
3. 道具放大 1.12x；底座加一圈發光職業色環。
4. 計程車：玩具計程車（座椅/車身/儀表/對齊雙手的方向盤/輪/棋盤格條紋）
   靜態節點烘進同一 GLB；駭客：辦公椅+桌+桌上筆電。
   兩者以動畫 scale 軌道控制：只在 ual_Special 顯示，其他動畫縮到不可見；
   原手持方向盤/筆電在 Special 反向隱藏，避免重複道具。
5. 投資客：手機綁右手 Fist.R（TalkingPhone 的手，Special 時貼耳），
   平板在 Special 隱藏（避免垂著像刀片），原右手金幣隱藏（與手機衝突）。

用法: polish_richman_v2.py [檔名片段...]  不給參數=全部 24 位
"""
import colorsys
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from retarget_ual import GLB  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
DIR = os.path.join(ROOT, "models_richman")
MARKER = "richman_v2_polish"

# ---------- color helpers (glTF baseColorFactor is linear) ----------

def lin2srgb(c):
    return [x * 12.92 if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055
            for x in c[:3]]


def srgb2lin(c):
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
            for x in c[:3]]


def hex2lin(h):
    h = h.lstrip("#")
    return srgb2lin([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def saturate(rgb_srgb, f):
    h, s, v = colorsys.rgb_to_hsv(*[min(1, max(0, x)) for x in rgb_srgb])
    s = min(1.0, s * f)
    return list(colorsys.hsv_to_rgb(h, s, v))


# ---------- geometry builders (world metres, +Z front) ----------

def _rot(euler_deg):
    ax, ay, az = [math.radians(a) for a in (euler_deg or (0, 0, 0))]
    cx, sx, cy, sy, cz, sz = (math.cos(ax), math.sin(ax), math.cos(ay),
                              math.sin(ay), math.cos(az), math.sin(az))
    rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return rz @ ry @ rx


class Part:
    """Collect transformed primitives per material name."""

    def __init__(self):
        self.by_mat = {}

    def _add(self, mat, verts, norms, faces):
        d = self.by_mat.setdefault(mat, {"v": [], "n": [], "f": []})
        base = len(d["v"])
        d["v"].extend(verts)
        d["n"].extend(norms)
        d["f"].extend([[a + base, b + base, c + base] for a, b, c in faces])

    def _xform(self, mat, verts, norms, faces, center, rot):
        r = _rot(rot)
        v = (r @ np.array(verts, float).T).T + np.array(center, float)
        n = (r @ np.array(norms, float).T).T
        self._add(mat, v.tolist(), n.tolist(), faces)

    def box(self, mat, center, size, rot=None):
        sx, sy, sz = [s / 2 for s in size]
        faces_def = [  # (normal, 4 corners)
            ((0, 0, 1), [(-sx, -sy, sz), (sx, -sy, sz), (sx, sy, sz), (-sx, sy, sz)]),
            ((0, 0, -1), [(sx, -sy, -sz), (-sx, -sy, -sz), (-sx, sy, -sz), (sx, sy, -sz)]),
            ((1, 0, 0), [(sx, -sy, sz), (sx, -sy, -sz), (sx, sy, -sz), (sx, sy, sz)]),
            ((-1, 0, 0), [(-sx, -sy, -sz), (-sx, -sy, sz), (-sx, sy, sz), (-sx, sy, -sz)]),
            ((0, 1, 0), [(-sx, sy, sz), (sx, sy, sz), (sx, sy, -sz), (-sx, sy, -sz)]),
            ((0, -1, 0), [(-sx, -sy, -sz), (sx, -sy, -sz), (sx, -sy, sz), (-sx, -sy, sz)]),
        ]
        verts, norms, faces = [], [], []
        for nrm, corners in faces_def:
            b = len(verts)
            verts.extend(corners)
            norms.extend([nrm] * 4)
            faces.extend([[b, b + 1, b + 2], [b, b + 2, b + 3]])
        self._xform(mat, verts, norms, faces, center, rot)

    def ellipsoid(self, mat, center, radii, rot=None, seg=18, rings=12):
        verts, norms, faces = [], [], []
        for i in range(rings + 1):
            phi = math.pi * i / rings
            for j in range(seg + 1):
                th = 2 * math.pi * j / seg
                d = np.array([math.sin(phi) * math.cos(th), math.cos(phi),
                              math.sin(phi) * math.sin(th)])
                verts.append((d * np.array(radii)).tolist())
                n = d / np.array(radii)
                norms.append((n / np.linalg.norm(n)).tolist())
        for i in range(rings):
            for j in range(seg):
                a = i * (seg + 1) + j
                b, c, dd = a + seg + 1, a + 1, a + seg + 2
                faces.extend([[a, b, c], [c, b, dd]])
        self._xform(mat, verts, norms, faces, center, rot)

    def cylinder(self, mat, center, radius, height, rot=None, seg=20,
                 r_top=None):
        rt = radius if r_top is None else r_top
        verts, norms, faces = [], [], []
        for j in range(seg + 1):
            th = 2 * math.pi * j / seg
            co, si = math.cos(th), math.sin(th)
            verts.append([radius * co, -height / 2, radius * si])
            verts.append([rt * co, height / 2, rt * si])
            norms.extend([[co, 0, si], [co, 0, si]])
        for j in range(seg):
            a = j * 2
            faces.extend([[a, a + 2, a + 1], [a + 1, a + 2, a + 3]])
        for sgn, yy, rr in ((1, height / 2, rt), (-1, -height / 2, radius)):
            b = len(verts)
            verts.append([0, yy, 0])
            norms.append([0, sgn, 0])
            for j in range(seg + 1):
                th = 2 * math.pi * j / seg
                verts.append([rr * math.cos(th), yy, rr * math.sin(th)])
                norms.append([0, sgn, 0])
            for j in range(seg):
                if sgn > 0:
                    faces.append([b, b + 2 + j, b + 1 + j])
                else:
                    faces.append([b, b + 1 + j, b + 2 + j])
        self._xform(mat, verts, norms, faces, center, rot)

    def torus(self, mat, center, radius, tube, rot=None, seg=28, tseg=12):
        verts, norms, faces = [], [], []
        for i in range(seg + 1):
            th = 2 * math.pi * i / seg
            for j in range(tseg + 1):
                ph = 2 * math.pi * j / tseg
                d = np.array([math.cos(ph) * math.cos(th),
                              math.cos(ph) * math.sin(th), math.sin(ph)])
                c = np.array([radius * math.cos(th), radius * math.sin(th), 0])
                verts.append((c + tube * d).tolist())
                norms.append(d.tolist())
        for i in range(seg):
            for j in range(tseg):
                a = i * (tseg + 1) + j
                b, c, dd = a + tseg + 1, a + 1, a + tseg + 2
                faces.extend([[a, b, c], [c, b, dd]])
        self._xform(mat, verts, norms, faces, center, rot)


# ---------- GLB editing helpers ----------

def add_material(g, name, hex_color, metallic=0.0, roughness=0.55,
                 emissive=None, alpha=None):
    for i, m in enumerate(g.g.get("materials", [])):
        if m.get("name") == name:
            return i
    mat = {"name": name, "doubleSided": True,
           "pbrMetallicRoughness": {
               "baseColorFactor": hex2lin(hex_color) + [1.0 if alpha is None else alpha],
               "metallicFactor": metallic, "roughnessFactor": roughness}}
    if emissive:
        mat["emissiveFactor"] = [c * emissive[1] for c in hex2lin(emissive[0])]
    if alpha is not None:
        mat["alphaMode"] = "BLEND"
    g.g.setdefault("materials", []).append(mat)
    return len(g.g["materials"]) - 1


def add_index_accessor(g, faces):
    arr = np.array(faces, dtype=np.uint32).reshape(-1, 1)
    while len(g.bin) % 4:
        g.bin.append(0)
    off = len(g.bin)
    g.bin += arr.tobytes()
    g.g["bufferViews"].append({"buffer": 0, "byteOffset": off,
                               "byteLength": arr.nbytes})
    g.g["accessors"].append({"bufferView": len(g.g["bufferViews"]) - 1,
                             "componentType": 5125, "count": len(arr),
                             "type": "SCALAR"})
    return len(g.g["accessors"]) - 1


def add_part_mesh(g, part, mat_specs, mesh_name):
    """mat_specs: {mat_name: kwargs for add_material} -> one mesh, prims per mat."""
    prims = []
    for mat_name, d in part.by_mat.items():
        spec = mat_specs[mat_name]
        mat_idx = add_material(g, "V2_" + mat_name, **spec)
        pos_acc = g.add_accessor(np.array(d["v"], np.float32), "VEC3")
        nrm_acc = g.add_accessor(np.array(d["n"], np.float32), "VEC3")
        idx_acc = add_index_accessor(g, d["f"])
        prims.append({"attributes": {"POSITION": pos_acc, "NORMAL": nrm_acc},
                      "indices": idx_acc, "material": mat_idx})
    g.g.setdefault("meshes", []).append({"name": mesh_name, "primitives": prims})
    return len(g.g["meshes"]) - 1


def node_world_matrix(g, idx, anim_name=None, frac=0.5):
    """World matrix of a node at rest, or posed by an animation at frac."""
    tracks = {}
    if anim_name:
        anim = next(a for a in g.g["animations"] if a["name"] == anim_name)
        dur = 0.0
        for ch in anim["channels"]:
            s = anim["samplers"][ch["sampler"]]
            times = g.accessor(s["input"])[:, 0]
            dur = max(dur, times[-1])
            tracks[(ch["target"]["node"], ch["target"]["path"])] = (
                times, g.accessor(s["output"]))
        t = frac * dur
    m = np.eye(4)
    for j in g.chain(idx):
        n = g.g["nodes"][j]
        tr = np.array(n.get("translation", [0, 0, 0]), float)
        q = np.array(n.get("rotation", [0, 0, 0, 1]), float)
        sc = np.array(n.get("scale", [1, 1, 1]), float)
        if anim_name:
            for path in ("translation", "rotation", "scale"):
                if (j, path) in tracks:
                    times, vals = tracks[(j, path)]
                    k = int(np.clip(np.searchsorted(times, t) - 1, 0, len(times) - 2))
                    f = 0.0 if times[k + 1] == times[k] else \
                        float(np.clip((t - times[k]) / (times[k + 1] - times[k]), 0, 1))
                    v = vals[k] * (1 - f) + vals[k + 1] * f
                    if path == "translation":
                        tr = v
                    elif path == "rotation":
                        q = v / np.linalg.norm(v)
                    else:
                        sc = v
        x, y, z, w = q
        r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                      [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                      [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
        a = np.eye(4)
        a[:3, :3] = r @ np.diag(sc)
        a[:3, 3] = tr
        m = m @ a
    return m


def decompose(m):
    tr = m[:3, 3]
    sc = np.linalg.norm(m[:3, :3], axis=0)
    r = m[:3, :3] / sc
    if np.linalg.det(r) < 0:
        sc[0] *= -1
        r[:, 0] *= -1
    # rotation matrix -> quaternion (x,y,z,w)
    t = np.trace(r)
    if t > 0:
        s = math.sqrt(t + 1) * 2
        q = [(r[2, 1] - r[1, 2]) / s, (r[0, 2] - r[2, 0]) / s,
             (r[1, 0] - r[0, 1]) / s, 0.25 * s]
    else:
        i = int(np.argmax(np.diag(r)))
        j, k = (i + 1) % 3, (i + 2) % 3
        s = math.sqrt(1 + r[i, i] - r[j, j] - r[k, k]) * 2
        q = [0, 0, 0, 0]
        q[i] = 0.25 * s
        q[j] = (r[j, i] + r[i, j]) / s
        q[k] = (r[k, i] + r[i, k]) / s
        q[3] = (r[k, j] - r[j, k]) / s
    q = (np.array(q) / np.linalg.norm(q)).tolist()
    return tr.tolist(), q, sc.tolist()


def add_node(g, name, mesh_idx, parent_idx, local_matrix):
    tr, q, sc = decompose(local_matrix)
    node = {"name": name, "mesh": mesh_idx, "translation": tr,
            "rotation": q, "scale": sc}
    g.g["nodes"].append(node)
    idx = len(g.g["nodes"]) - 1
    g.g["nodes"][parent_idx].setdefault("children", []).append(idx)
    g.parent[idx] = parent_idx
    return idx


def add_scale_tracks(g, node_idx, scale_by_anim):
    """scale_by_anim: fn(anim_name)->uniform scale. Constant keys 0..dur."""
    for anim in g.g.get("animations", []):
        dur = 0.0
        for ch in anim["channels"]:
            s = anim["samplers"][ch["sampler"]]
            dur = max(dur, g.g["accessors"][s["input"]]["max"][0])
        dur = max(dur, 0.01)
        s = scale_by_anim(anim["name"])
        time_acc = g.add_accessor(np.array([[0.0], [dur]], np.float32), "SCALAR")
        val_acc = g.add_accessor(np.array([[s, s, s], [s, s, s]], np.float32), "VEC3")
        anim["samplers"].append({"input": time_acc, "output": val_acc,
                                 "interpolation": "LINEAR"})
        anim["channels"].append({"sampler": len(anim["samplers"]) - 1,
                                 "target": {"node": node_idx, "path": "scale"}})


def joint_idx(g, name):
    for j in g.g["skins"][0]["joints"]:
        if g.g["nodes"][j].get("name") == name:
            return j
    raise KeyError(name)


def root_idx(g):
    return g.g["scenes"][0]["nodes"][0]


# ---------- polish steps ----------

def polish_materials(g):
    for m in g.g.get("materials", []):
        name = m.get("name", "")
        pbr = m.setdefault("pbrMetallicRoughness", {})
        col = pbr.get("baseColorFactor", [1, 1, 1, 1])
        srgb = lin2srgb(col)
        if name == "Skin":
            lum = 0.2126 * srgb[0] + 0.7152 * srgb[1] + 0.0722 * srgb[2]
            srgb = saturate(srgb, 1.08)
            if lum > 0.55:  # 蒼白膚色加深加暖，深膚色不動明度
                f = 0.82 if lum > 0.70 else 0.90
                srgb = [min(1, srgb[0] * f * 1.04), srgb[1] * f,
                        srgb[2] * f * 0.92]
            pbr["roughnessFactor"] = 0.60
        elif name == "Face":
            continue
        elif name == "Hair":
            srgb = saturate(srgb, 1.15)
            pbr["roughnessFactor"] = 0.52
        elif name == "TokenRing":
            srgb = saturate(srgb, 1.15)
            pbr["metallicFactor"] = 0.10
            pbr["roughnessFactor"] = 0.35
            m["emissiveFactor"] = [c * 0.30 for c in srgb2lin(srgb)]
        elif name == "TokenBase":
            srgb = [min(1, c * 1.25 + 0.02) for c in srgb]
            pbr["roughnessFactor"] = 0.50
        elif name.startswith("Prop"):
            srgb = saturate(srgb, 1.10)
            pbr["roughnessFactor"] = min(pbr.get("roughnessFactor", 0.6), 0.48)
        else:  # 服裝
            srgb = saturate(srgb, 1.12)
            srgb = [min(1, max(0, (c - 0.5) * 1.04 + 0.5)) for c in srgb]
            if max(srgb) > 0.93 and min(srgb) > 0.85:
                srgb = [c * 0.97 for c in srgb]  # 白衣防過曝
            pbr["roughnessFactor"] = 0.62
        pbr["baseColorFactor"] = srgb2lin(srgb) + [col[3] if len(col) > 3 else 1.0]


def ring_color_hex(g):
    for m in g.g.get("materials", []):
        if m.get("name") == "TokenRing":
            srgb = lin2srgb(m["pbrMetallicRoughness"]["baseColorFactor"])
            return "#" + "".join(f"{int(min(1, c) * 255):02x}" for c in srgb)
    return "#f2c14e"


def skin_color_hex(g):
    for m in g.g.get("materials", []):
        if m.get("name") == "Skin":
            srgb = lin2srgb(m["pbrMetallicRoughness"]["baseColorFactor"])
            return "#" + "".join(f"{int(min(1, c) * 255):02x}" for c in srgb)
    return "#e0ac7e"


def add_face(g, slug):
    """強化臉掛 Head 骨。頭部 rest: 正面 z=0.27, 眼心 (±0.134,1.41),
    眉 y~1.50, 嘴 y~1.29（實測 Face/Skin 幾何）。"""
    p = Part()
    bearded = slug.startswith("21_")  # 魔術師鬍子蓋嘴/腮
    for sgn in (-1, 1):
        p.ellipsoid("EyeWhite", (sgn * 0.134, 1.412, 0.268), (0.042, 0.056, 0.020))
        p.ellipsoid("Iris", (sgn * 0.134, 1.408, 0.284), (0.030, 0.042, 0.014))
        p.ellipsoid("EyeShine", (sgn * 0.122, 1.432, 0.296), (0.010, 0.014, 0.006))
        p.box("Brow", (sgn * 0.138, 1.500, 0.272), (0.115, 0.026, 0.022),
              rot=(0, sgn * -8, sgn * 5))
        if not bearded:
            p.ellipsoid("Blush", (sgn * 0.188, 1.332, 0.258), (0.046, 0.026, 0.014),
                        rot=(0, sgn * 18, 0))
    if not bearded:
        for i in range(5):  # 微笑弧
            t = i / 4.0
            a = math.pi * (0.18 + 0.64 * t)
            p.ellipsoid("Mouth", (math.cos(a) * 0.062, 1.306 - math.sin(a) * 0.026,
                                  0.284), (0.021, 0.014, 0.010))
    specs = {
        "EyeWhite": dict(hex_color="#ffffff", roughness=0.30),
        "Iris": dict(hex_color="#241408", roughness=0.25),
        "EyeShine": dict(hex_color="#ffffff", roughness=0.20,
                         emissive=("#ffffff", 0.55)),
        "Brow": dict(hex_color="#2b1a12", roughness=0.60),
        "Blush": dict(hex_color="#f2a08e", roughness=0.80, alpha=0.34),
        "Mouth": dict(hex_color="#9c4a3c", roughness=0.60),
    }
    mesh = add_part_mesh(g, p, specs, "v2_face")
    head = joint_idx(g, "Head")
    local = np.linalg.inv(node_world_matrix(g, head))  # geometry in world coords
    return add_node(g, "v2_face", mesh, head, local)


def add_base_ring(g):
    p = Part()
    p.torus("GlowRing", (0, 0.018, 0), 0.362, 0.020, rot=(90, 0, 0))
    accent = ring_color_hex(g)
    mesh = add_part_mesh(g, p, {"GlowRing": dict(
        hex_color=accent, roughness=0.35, emissive=(accent, 0.35))},
        "v2_base_ring")
    root = root_idx(g)
    local = np.linalg.inv(node_world_matrix(g, root))
    return add_node(g, "v2_base_ring", mesh, root, local)


def enlarge_props(g, factor=1.12):
    for n in g.g["nodes"]:
        if n.get("name", "").startswith("prop_") and "scale" in n:
            n["scale"] = [s * factor for s in n["scale"]]


def hide_props_in_special(g, prop_names):
    """原手持道具只在 ual_Special 隱藏（被場景版取代）。"""
    for i, n in enumerate(g.g["nodes"]):
        if n.get("name") in prop_names:
            base = n.get("scale", [0.01])[0]
            add_scale_tracks(g, i, lambda a, b=base:
                             0.00001 if a == "ual_Special" else b)


def add_taxi_car(g):
    """玩具計程車。Driving 實測: 雙手 (±0.185,0.61,0.32~0.36),
    髖 y0.29, 膝 (±0.21,0.57,0.25), 腳 z-0.03。"""
    p = Part()
    yellow, dark, cream = "TaxiYellow", "TaxiDark", "TaxiCream"
    # 座椅
    p.box("Seat", (0, 0.285, -0.04), (0.54, 0.11, 0.46))
    p.box("Seat", (0, 0.55, -0.27), (0.54, 0.56, 0.10), rot=(-8, 0, 0))
    p.box(cream, (0, 0.345, -0.04), (0.46, 0.03, 0.38))  # 椅墊面
    # 車身 tub：側板/後板/車頭
    for sgn in (-1, 1):
        p.box(yellow, (sgn * 0.36, 0.30, 0.02), (0.10, 0.30, 1.02))
        p.ellipsoid(yellow, (sgn * 0.36, 0.45, 0.02), (0.055, 0.045, 0.52))
    p.box(yellow, (0, 0.32, -0.50), (0.82, 0.34, 0.10))
    p.box(yellow, (0, 0.30, 0.56), (0.82, 0.30, 0.30))          # 車頭
    p.ellipsoid(yellow, (0, 0.44, 0.56), (0.41, 0.07, 0.17))    # 引擎蓋圓頂
    p.box(dark, (0, 0.16, 0.02), (0.78, 0.08, 1.06))            # 底盤
    # 儀表板 + 方向盤（對齊雙手）
    p.box(dark, (0, 0.50, 0.44), (0.68, 0.12, 0.14), rot=(12, 0, 0))
    p.torus(dark, (0, 0.615, 0.335), 0.185, 0.028, rot=(68, 0, 0))
    p.box(dark, (0, 0.615, 0.335), (0.35, 0.035, 0.03), rot=(-22, 0, 0))
    p.cylinder("TaxiGold", (0, 0.615, 0.335), 0.045, 0.05, rot=(68, 0, 0))
    p.cylinder(dark, (0, 0.555, 0.395), 0.028, 0.20, rot=(55, 0, 0))  # 轉向柱
    # 車燈/水箱罩/保險桿
    for sgn in (-1, 1):
        p.ellipsoid("Headlight", (sgn * 0.27, 0.36, 0.72), (0.075, 0.075, 0.04))
        p.ellipsoid("TailLight", (sgn * 0.30, 0.38, -0.56), (0.06, 0.05, 0.03))
    p.box("TaxiChrome", (0, 0.30, 0.72), (0.30, 0.14, 0.03))
    p.box("TaxiChrome", (0, 0.17, 0.74), (0.86, 0.07, 0.06))
    p.box("TaxiChrome", (0, 0.17, -0.58), (0.86, 0.07, 0.06))
    # 棋盤格條紋（兩側）
    for sgn in (-1, 1):
        for i in range(8):
            mat = dark if i % 2 == 0 else cream
            p.box(mat, (sgn * 0.415, 0.36, -0.40 + i * 0.115), (0.012, 0.075, 0.11))
    # TAXI 頂燈（放引擎蓋前緣小燈箱，無字以棋盤紋示意）
    p.box(cream, (0, 0.53, 0.665), (0.30, 0.09, 0.06), rot=(-10, 0, 0))
    for i in range(4):
        p.box(dark, (-0.11 + i * 0.075, 0.53, 0.70), (0.06, 0.05, 0.012), rot=(-10, 0, 0))
    # 擋風玻璃（半透明）+ 框
    p.box("Windshield", (0, 0.72, 0.47), (0.66, 0.34, 0.015), rot=(-16, 0, 0))
    p.box(dark, (0, 0.885, 0.425), (0.70, 0.035, 0.035), rot=(-16, 0, 0))
    for sgn in (-1, 1):
        p.box(dark, (sgn * 0.335, 0.72, 0.47), (0.035, 0.36, 0.035), rot=(-16, 0, 0))
    # 輪子
    for sx in (-1, 1):
        for zz in (0.40, -0.38):
            p.cylinder(dark, (sx * 0.40, 0.145, zz), 0.145, 0.10, rot=(0, 0, 90))
            p.cylinder("TaxiChrome", (sx * 0.455, 0.145, zz), 0.065, 0.03,
                       rot=(0, 0, 90))
    specs = {
        yellow: dict(hex_color="#f7b731", roughness=0.38),
        dark: dict(hex_color="#2b211b", roughness=0.50),
        cream: dict(hex_color="#fff6e0", roughness=0.45),
        "Seat": dict(hex_color="#3d5a73", roughness=0.70),
        "TaxiGold": dict(hex_color="#e9b93a", metallic=0.55, roughness=0.32),
        "TaxiChrome": dict(hex_color="#c3ccd4", metallic=0.6, roughness=0.30),
        "Headlight": dict(hex_color="#fff2b0", roughness=0.25,
                          emissive=("#ffdf80", 0.5)),
        "Windshield": dict(hex_color="#bfe3f2", roughness=0.15, alpha=0.28),
        "TailLight": dict(hex_color="#d93a2b", roughness=0.35,
                          emissive=("#d93a2b", 0.35)),
    }
    mesh = add_part_mesh(g, p, specs, "v2_taxi_car")
    root = root_idx(g)
    idx = add_node(g, "special_taxi_car", mesh, root,
                   np.linalg.inv(node_world_matrix(g, root)))
    base = g.g["nodes"][idx]["scale"][0]
    add_scale_tracks(g, idx, lambda a, b=base: b if a == "ual_Special" else 0.0001)
    hide_props_in_special(g, {"prop_0", "prop_1", "prop_2"})  # 手持方向盤
    return idx


def add_hacker_desk(g):
    """辦公椅+桌+桌上筆電。Sitting_Talking 實測: 雙手 (±0.19,0.54~0.65,
    0.40~0.47), 髖 y0.29, 膝 (±0.18,0.58,0.25)。"""
    p = Part()
    # 辦公椅
    p.box("ChairSeat", (0, 0.285, -0.04), (0.52, 0.10, 0.46))
    p.box("ChairSeat", (0, 0.56, -0.28), (0.50, 0.52, 0.09), rot=(-7, 0, 0))
    p.box("ChairAccent", (0, 0.78, -0.315), (0.50, 0.07, 0.03), rot=(-7, 0, 0))
    p.cylinder("DeskMetal", (0, 0.13, -0.06), 0.035, 0.24)
    p.cylinder("DeskMetal", (0, 0.025, -0.06), 0.26, 0.05)
    for sgn in (-1, 1):  # 扶手
        p.box("ChairSeat", (sgn * 0.31, 0.46, -0.02), (0.07, 0.04, 0.34))
        p.box("DeskMetal", (sgn * 0.31, 0.36, -0.14), (0.04, 0.18, 0.04))
    # 桌
    p.box("DeskTop", (0, 0.565, 0.60), (1.00, 0.05, 0.44))
    p.box("ChairAccent", (0, 0.535, 0.60), (1.00, 0.02, 0.44))
    for sgn in (-1, 1):
        p.box("DeskLeg", (sgn * 0.45, 0.27, 0.60), (0.06, 0.54, 0.38))
    # 桌上筆電（螢幕朝角色 -Z，背面朝鏡頭加發光標誌）
    p.box("LaptopBody", (0, 0.605, 0.58), (0.46, 0.03, 0.32))
    p.box("Keyboard", (0, 0.622, 0.60), (0.40, 0.008, 0.24))
    p.box("LaptopBody", (0, 0.735, 0.445), (0.46, 0.27, 0.03), rot=(-13, 0, 0))
    p.box("LaptopScreen", (0, 0.735, 0.428), (0.41, 0.22, 0.012), rot=(-13, 0, 0))
    for i in range(3):  # 螢幕 code 條（角色側）
        p.box("CodeGlow", (-0.06 + i * 0.02, 0.70 + i * 0.07, 0.418 - i * 0.016),
              (0.26 - i * 0.05, 0.028, 0.008), rot=(-13, 0, 0))
    p.ellipsoid("CodeGlow", (0, 0.745, 0.472), (0.055, 0.055, 0.012),
                rot=(-13, 0, 0))  # 蓋背發光標誌
    # 桌邊小物：馬克杯 + 滑鼠
    p.cylinder("Mug", (0.36, 0.635, 0.52), 0.045, 0.09)
    p.ellipsoid("DeskMetal", (-0.34, 0.605, 0.62), (0.045, 0.025, 0.07))
    specs = {
        "ChairSeat": dict(hex_color="#26313d", roughness=0.70),
        "ChairAccent": dict(hex_color="#2ec4b6", roughness=0.45,
                            emissive=("#2ec4b6", 0.25)),
        "DeskTop": dict(hex_color="#4a3a2c", roughness=0.55),
        "DeskLeg": dict(hex_color="#33302c", roughness=0.60),
        "DeskMetal": dict(hex_color="#8a939c", metallic=0.6, roughness=0.35),
        "LaptopBody": dict(hex_color="#1d2126", roughness=0.40),
        "Keyboard": dict(hex_color="#39424c", roughness=0.50),
        "LaptopScreen": dict(hex_color="#0d2818", roughness=0.30,
                             emissive=("#14532d", 0.35)),
        "CodeGlow": dict(hex_color="#2eff8f", roughness=0.40,
                         emissive=("#2eff8f", 0.65)),
        "Mug": dict(hex_color="#d94f3d", roughness=0.45),
    }
    mesh = add_part_mesh(g, p, specs, "v2_hacker_desk")
    root = root_idx(g)
    idx = add_node(g, "special_hacker_desk", mesh, root,
                   np.linalg.inv(node_world_matrix(g, root)))
    base = g.g["nodes"][idx]["scale"][0]
    add_scale_tracks(g, idx, lambda a, b=base: b if a == "ual_Special" else 0.0001)
    hide_props_in_special(g, {f"prop_{i}" for i in range(6)})  # 手持筆電
    return idx


def add_investor_phone(g):
    """手機綁 Fist.R。Special 實測右拳 (-0.258,1.054,0.184) 貼下顎；
    以該幀拳頭世界矩陣反推 local，手機直立貼耳側。"""
    p = Part()
    # geometry authored in Special-pose world coords, centred on phone centre
    cx, cy, cz = -0.285, 1.115, 0.185
    yaw = (0, -38, 0)  # 螢幕朝左前，鏡頭看得到圖表
    p.box("PhoneBody", (cx, cy, cz), (0.032, 0.205, 0.108), rot=yaw)
    p.box("PhoneScreen", (cx - 0.014, cy, cz + 0.011), (0.006, 0.182, 0.092), rot=yaw)
    for i in range(4):  # 螢幕上升圖表（外側面，鏡頭看得到）
        dz = -0.032 + i * 0.021
        p.box("PhoneChart", (cx - 0.017 - dz * 0.62, cy - 0.052 + i * 0.026,
                             cz + 0.013 + dz * 0.79),
              (0.004, 0.034 + i * 0.018, 0.014), rot=yaw)
    p.box("PhoneGold", (cx, cy + 0.108, cz), (0.034, 0.014, 0.110), rot=yaw)
    specs = {
        "PhoneBody": dict(hex_color="#1d2126", roughness=0.35),
        "PhoneScreen": dict(hex_color="#17301f", roughness=0.30,
                            emissive=("#14532d", 0.30)),
        "PhoneChart": dict(hex_color="#2eff8f", roughness=0.40,
                           emissive=("#2eff8f", 0.60)),
        "PhoneGold": dict(hex_color="#e9b93a", metallic=0.55, roughness=0.32),
    }
    mesh = add_part_mesh(g, p, specs, "v2_phone")
    fist = joint_idx(g, "Fist.R")
    fist_world_special = node_world_matrix(g, fist, "ual_Special", 0.5)
    local = np.linalg.inv(fist_world_special)  # geometry already in world coords
    idx = add_node(g, "v2_phone", mesh, fist, local)
    # 平板 Special 隱藏；金幣（prop_6）與手機同手，全面隱藏
    hide_props_in_special(g, {f"prop_{i}" for i in range(6)})
    for n in g.g["nodes"]:
        if n.get("name") == "prop_6":
            n["scale"] = [0.00001] * 3
    return idx


def polish(path):
    slug = os.path.basename(path)[:-4]
    g = GLB(path)
    if any(n.get("name") == MARKER for n in g.g["nodes"]):
        print("skip (already v2)", slug)
        return
    polish_materials(g)
    enlarge_props(g)
    add_face(g, slug)
    add_base_ring(g)
    if slug.startswith("10_"):
        add_taxi_car(g)
    elif slug.startswith("23_"):
        add_hacker_desk(g)
    elif slug.startswith("04_"):
        add_investor_phone(g)
    # 冪等標記（空節點掛 root）
    root = root_idx(g)
    g.g["nodes"].append({"name": MARKER})
    g.g["nodes"][root].setdefault("children", []).append(len(g.g["nodes"]) - 1)
    g.save(path)
    print("polished", slug, os.path.getsize(path), "bytes")


def main():
    only = sys.argv[1:]
    for fname in sorted(os.listdir(DIR)):
        if not fname.endswith(".glb"):
            continue
        if only and not any(o in fname for o in only):
            continue
        polish(os.path.join(DIR, fname))


if __name__ == "__main__":
    main()
