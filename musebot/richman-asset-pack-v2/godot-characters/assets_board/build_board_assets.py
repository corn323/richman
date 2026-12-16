#!/usr/bin/env python3
"""Richman 棋盤場景 + 特殊設施 + 三階房屋 GLB 建置腳本（v2）。
來源：Kenney CC0 包（City Kit Commercial/Suburban/Roads、Nature Kit，OpenGameArt 下載）
     + 程序化玩具風補件（招牌/飛機/摩天輪/攤位/卡片等）統一明亮配色。
座標：Y-up，正面 +Z；棋盤格距沿用 board.gd（格 1.22~1.34，角色 1.76m x0.52=0.92）。
v2 統一規格：所有設施/房屋/卡片 GLB 本體即「格上尺寸」——底座寬深 <=1.10、
原點在底座中心地面（y=0）、正面 +Z、匯入 scale=1 直接放格子中心；
建築靠後半部、前庭低矮，角色站前庭中心（格中心 z+0.30）不被遮擋。
環境動畫內建 GLB（animation 名稱 "ambient"，循環關鍵幀，見 B.anim_* 與
inject_animations）；board_ambient.gd/.tscn 負責自動播放 + 粒子。
"""
import math, os, copy, json, struct
import numpy as np
import trimesh
from PIL import Image, ImageDraw, ImageFont

WORK = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.expanduser("~/workspace/your_files/ricman-skill-monopoly/godot-characters/assets_board")
KEN = os.path.join(WORK, "kenney")
if not os.path.isdir(KEN):  # Kenney 原始包放在工作目錄（不隨資產包交付）
    KEN = os.path.expanduser("~/workspace/board-assets-work/kenney")
FONT = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"

def C(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (255,)

CREAM, CORAL, TEAL, SKY, SUNNY, MINT, PINK, LAV = "#FFF3D6", "#FF7A59", "#22B8A6", "#4FB3E8", "#FFC94D", "#7ED491", "#FF9FB2", "#B8A9E8"
WOOD, DWOOD, DARK, WHITE, GRASS, DGRASS, SAND, WATER = "#A96F42", "#6E4525", "#333D4A", "#FFFFFF", "#3D9E34", "#2A7224", "#EDBE58", "#0E84C4"
GOLD, RED, GREY, LGREY = "#F5B921", "#E8443A", "#8B95A5", "#D9DEE6"

# ---------- Kenney 載入（換色變體） ----------
# colormap 圖集換色：把灰藍屋頂/飾邊換成明亮色，做出地區差異
REMAPS = {
    "coral": {"#515566": "#E85D3F", "#61cb8b": "#FF8A5C"},
    "teal":  {"#515566": "#1E9C8A", "#61cb8b": "#2EC4B6"},
    "sunny": {"#515566": "#E8A13A", "#61cb8b": "#FFC94D"},
    "pink":  {"#515566": "#E86A92", "#61cb8b": "#FF9FB2"},
    "sky":   {"#515566": "#3E8FD0", "#61cb8b": "#5FB8E8"},
    "lav":   {"#515566": "#8B7BD8", "#61cb8b": "#B8A9E8"},
    "orig":  {},
}
NATURE_COLORS = {  # Nature Kit 材質名 -> 明亮飽和色
    "leafsGreen": "#1F8A3A", "leafsDark": "#2E8B3E", "woodBark": "#8A5A33",
    "wood": "#B07A4F", "stone": "#A8B0BC", "rock": "#98A2B0", "sand": "#F6D98B",
    "grass": "#4CAF3C", "dirt": "#9A6B42", "water": "#35B6E8", "red": "#E8443A",
    "white": "#FFFFFF", "yellow": "#FFC94D", "orange": "#FF8A3D", "purple": "#9B7EDE",
    "pink": "#FF9FB2", "brown": "#8A5A33", "grey": "#8B95A5", "gray": "#8B95A5",
}
_ken_cache = {}

def _remap_image(img, remap):
    """圖集換色：綠色系（屋頂）-> accent、深藍灰系（屋頂/飾邊）-> roof，保留漸層明暗。"""
    if not remap:
        return img
    arr = np.array(img.convert("RGBA")).astype(float)
    r, g, bl = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    lum = (0.35 * r + 0.5 * g + 0.15 * bl)
    out = arr.copy()
    # remap: {"#515566": roof, "#61cb8b": accent}
    roof = np.array(C(remap.get("#515566", "#515566"))[:3], float)
    accent = np.array(C(remap.get("#61cb8b", "#61cb8b"))[:3], float)
    green = (g > r + 28) & (g > bl + 8)
    factor = np.clip(lum / 165.0, 0.72, 1.18)
    for k in range(3):
        out[:, :, k] = np.where(green, np.clip(accent[k] * factor, 0, 255), out[:, :, k])
    dark_grey = (~green) & (lum > 45) & (lum < 118) & (np.abs(r - bl) < 42) & (bl >= r - 6)
    factor2 = np.clip(lum / 82.0, 0.70, 1.22)
    for k in range(3):
        out[:, :, k] = np.where(dark_grey, np.clip(roof[k] * factor2, 0, 255), out[:, :, k])
    return Image.fromarray(out.astype(np.uint8))

def kenney_geoms(relpath, variant="orig"):
    key = (relpath, variant)
    if key in _ken_cache:
        return _ken_cache[key]
    scene = trimesh.load(os.path.join(KEN, relpath))
    geoms = []
    dumped = scene.dump() if hasattr(scene, "dump") else [scene]
    for g in dumped:
        gg = g.copy()
        mat = gg.visual.material
        try:
            mat.metallicFactor = 0.0
            mat.roughnessFactor = 0.85
        except Exception:
            pass
        tex = getattr(mat, "baseColorTexture", None)
        if tex is not None and variant in REMAPS and REMAPS[variant]:
            mat.baseColorTexture = _remap_image(tex, REMAPS[variant])
        elif tex is None:  # Nature Kit：baseColorFactor 換飽和色
            mname = (getattr(mat, "name", "") or "").lower()
            for k, v in NATURE_COLORS.items():
                if k.lower() in mname:
                    c = C(v)
                    mat.baseColorFactor = np.array([c[0], c[1], c[2], 255], dtype=np.uint8)
                    break
        geoms.append(gg)
    _ken_cache[key] = geoms
    return geoms

COM = "kenney_city-kit-commercial_2.1/Models/GLB format/"
SUB = "kenney_city-kit-suburban_2.0/Models/GLB format/"
ROAD = "kenney_city-kit-roads_2.2/Models/GLB format/"
NAT = "nature-kit/Models/GLTF format/"

# ---------- Builder ----------
class B:
    def __init__(self):
        self.scene = trimesh.Scene()
        self.n = 0
        self.anims = []  # [{node, path, times, values}] -> GLB "ambient" 動畫

    def add(self, mesh, name, pos=(0, 0, 0), rot=(0, 0, 0), scale=1.0, parent=None):
        self.n += 1
        if isinstance(scale, (int, float)):
            scale = (scale, scale, scale)
        T = trimesh.transformations.translation_matrix(pos)
        R = trimesh.transformations.euler_matrix(
            math.radians(rot[0]), math.radians(rot[1]), math.radians(rot[2]), 'sxyz')
        S = np.diag([scale[0], scale[1], scale[2], 1.0])
        node_name = f"{name}_{self.n}"
        self.scene.add_geometry(mesh, transform=T @ R @ S,
                                node_name=node_name, parent_node_name=parent)
        return node_name

    def add_matrix(self, mesh, name, matrix):
        self.n += 1
        self.scene.add_geometry(mesh, transform=matrix, node_name=f"{name}_{self.n}")
        return self

    # --- 環境動畫登記（pivot 節點以 add() 回傳的 node_name 指定） ---
    @staticmethod
    def _quat(axis, angle_rad):
        q = [0.0, 0.0, 0.0, math.cos(angle_rad / 2)]
        q["xyz".index(axis)] = math.sin(angle_rad / 2)
        return q

    @staticmethod
    def _quat_mul(a, b):
        ax, ay, az, aw = a
        bx, by, bz, bw = b
        return [aw*bx + ax*bw + ay*bz - az*by,
                aw*by - ax*bz + ay*bw + az*bx,
                aw*bz + ax*by - ay*bx + az*bw,
                aw*bw - ax*bx - ay*by - az*bz]

    @classmethod
    def _base_quat(cls, base_euler):
        q = [0.0, 0.0, 0.0, 1.0]
        for axis, deg in zip("xyz", base_euler or (0, 0, 0)):
            if deg:
                q = cls._quat_mul(cls._quat(axis, math.radians(deg)), q)
        return q

    def anim_rotate(self, node, axis, duration, turns=1.0, phase=0.0, base_euler=None):
        """繞 axis 連續旋轉（線性循環，首尾同姿勢）。base_euler=節點初始姿勢。"""
        steps = 24
        times = [duration * i / steps for i in range(steps + 1)]
        qb = self._base_quat(base_euler)
        values = [self._quat_mul(qb, self._quat(axis, math.radians(360.0 * turns * (i / steps + phase))))
                  for i in range(steps + 1)]
        self.anims.append({"node": node, "path": "rotation", "times": times, "values": values})
        return self

    def anim_sway(self, node, axis, amp_deg, duration, phase=0.0, base_euler=None, world=False):
        """繞 axis 正弦搖擺（旗幟/招牌/氣球）。world=True 時搖擺軸為世界軸。"""
        steps = 16
        times = [duration * i / steps for i in range(steps + 1)]
        qb = self._base_quat(base_euler)
        values = []
        for i in range(steps + 1):
            q = self._quat(axis, math.radians(amp_deg * math.sin(2 * math.pi * (i / steps + phase))))
            values.append(self._quat_mul(q, qb) if world else self._quat_mul(qb, q))
        self.anims.append({"node": node, "path": "rotation", "times": times, "values": values})
        return self

    def anim_bob(self, node, base_pos, amp, duration, axis="y", phase=0.0):
        """沿 axis 正弦位移（雲漂移/船浮沉/水晶球）。"""
        steps = 16
        times = [duration * i / steps for i in range(steps + 1)]
        values = []
        for i in range(steps + 1):
            p = list(base_pos)
            p["xyz".index(axis)] += amp * math.sin(2 * math.pi * (i / steps + phase))
            values.append(p)
        self.anims.append({"node": node, "path": "translation", "times": times, "values": values})
        return self

    def anim_orbit(self, node, center, radius, duration, start_deg, y_off=0.0):
        """繞 center 的 Z 軸圓周位移但保持直立（摩天輪車廂）。"""
        steps = 24
        times = [duration * i / steps for i in range(steps + 1)]
        values = []
        for i in range(steps + 1):
            a = math.radians(start_deg + 360.0 * i / steps)
            values.append([center[0] + radius * math.cos(a),
                           center[1] + radius * math.sin(a) + y_off, center[2]])
        self.anims.append({"node": node, "path": "translation", "times": times, "values": values})
        return self

    def merge_scene(self, sub_builder, name, pos, scale=1.0, rot_y=0):
        M = (trimesh.transformations.translation_matrix(pos)
             @ trimesh.transformations.euler_matrix(0, math.radians(rot_y), 0, 'sxyz')
             @ np.diag([scale, scale, scale, 1.0]))
        for node_name in sub_builder.scene.graph.nodes_geometry:
            T, geom_name = sub_builder.scene.graph[node_name]
            self.add_matrix(sub_builder.scene.geometry[geom_name], name, M @ T)
        return self

    def _colored(self, mesh, color):
        mesh.visual.face_colors = C(color)
        return mesh

    def box(self, name, size, pos, color, rot=(0, 0, 0), parent=None):
        return self.add(self._colored(trimesh.creation.box(extents=size), color), name, pos, rot, parent=parent)

    def cyl(self, name, r, h, pos, color, rot=(0, 0, 0), seg=24, r2=None, axis="y", parent=None):
        # axis: y 直立 / z 朝前 / x 橫向；r=底部半徑, r2=頂部半徑（截頂圓錐）
        if r2 is None:
            m = trimesh.creation.cylinder(radius=r, height=h, sections=seg)
        else:
            m = trimesh.creation.cylinder(radius=r, height=h, sections=seg)
            v = m.vertices.copy()
            top = v[:, 2] > h / 2 - 1e-6
            if r > 0:
                v[top, 0] *= r2 / r
                v[top, 1] *= r2 / r
            m = trimesh.Trimesh(vertices=v, faces=m.faces, process=False)
        base = {"y": (-90, 0, 0), "z": (0, 0, 0), "x": (0, 90, 0)}[axis]
        return self.add(self._colored(m, color), name, pos,
                        (base[0] + rot[0], base[1] + rot[1], base[2] + rot[2]), parent=parent)

    def sphere(self, name, r, pos, color, scale=(1, 1, 1), rot=(0, 0, 0), parent=None):
        m = trimesh.creation.icosphere(subdivisions=3, radius=r)
        return self.add(self._colored(m, color), name, pos, rot, scale, parent=parent)

    def capsule(self, name, r, h, pos, color, rot=(0, 0, 0), scale=(1, 1, 1), parent=None):
        m = trimesh.creation.capsule(radius=r, height=h, count=[12, 24])
        return self.add(self._colored(m, color), name, pos, rot, scale, parent=parent)

    def torus(self, name, major, minor, pos, color, rot=(0, 0, 0), parent=None):
        m = trimesh.creation.torus(major_radius=major, minor_radius=minor,
                                   major_segments=36, minor_segments=12)
        return self.add(self._colored(m, color), name, pos, rot, parent=parent)

    def prism(self, name, pts2d, depth, pos, color, rot=(0, 0, 0), parent=None):
        """2D 多邊形（XY）沿 Z 擠出 depth（置中）。pts 需為星形/凸多邊形。"""
        pts = np.array(pts2d, dtype=float)
        n = len(pts)
        cen = pts.mean(axis=0)
        verts = []
        for z in (-depth / 2, depth / 2):
            verts.append(np.column_stack([pts, np.full(n, z)]))
            verts.append(np.array([[cen[0], cen[1], z]]))
        verts = np.vstack(verts)
        faces = []
        cf, cb = n, 2 * n + 1
        for i in range(n):
            j = (i + 1) % n
            faces.append([cf, j, i])                    # 前蓋 (+Z 反向)
            faces.append([cb, n + 1 + i, n + 1 + j])    # 後蓋
            faces.append([i, j, n + 1 + j])             # 側面
            faces.append([i, n + 1 + j, n + 1 + i])
        m = trimesh.Trimesh(vertices=verts, faces=np.array(faces), process=False)
        m.fix_normals()
        return self.add(self._colored(m, color), name, pos, rot, parent=parent)

    def roof(self, name, w, h, d, pos, color, rot_y=0, parent=None):
        # 山形屋頂：三角形 prism，屋脊沿 Z
        pts = [(-w/2, 0), (w/2, 0), (0, h)]
        return self.prism(name, pts, d, pos, color, rot=(0, rot_y, 0), parent=parent)

    def plane_tex(self, name, w, h, pos, img, rot=(0, 0, 0), parent=None):
        verts = np.array([[-w/2, -h/2, 0], [w/2, -h/2, 0], [w/2, h/2, 0], [-w/2, h/2, 0]], float)
        faces = np.array([[0, 1, 2], [0, 2, 3]])
        uv = np.array([[0, 0], [1, 0], [1, 1], [0, 1]], float)
        mat = trimesh.visual.material.PBRMaterial(
            name=name, baseColorTexture=img, metallicFactor=0.0,
            roughnessFactor=0.8, doubleSided=True)
        m = trimesh.Trimesh(vertices=verts, faces=faces, process=False,
                            visual=trimesh.visual.TextureVisuals(uv=uv, material=mat))
        return self.add(m, name, pos, rot, parent=parent)

    def sign(self, name, text, w, h, pos, bg, fg="#FFFFFF", rot=(0, 0, 0), sub=None, border="#FFFFFF", parent=None):
        img = text_image(text, bg, fg, sub=sub, border=border,
                         size=(1024, max(224, int(1024 * h / w))))
        # 背板
        self.box(name + "_back", (w + 0.04, h + 0.04, 0.045), pos, border, rot, parent=parent)
        # 前面貼圖（沿 rot 方向偏移 +Z 0.03）— 僅支援 rot_y
        ry, rx = math.radians(rot[1]), math.radians(rot[0])
        off = (math.sin(ry) * math.cos(rx) * 0.032, -math.sin(rx) * 0.032,
               math.cos(ry) * math.cos(rx) * 0.032)
        return self.plane_tex(name, w, h, (pos[0] + off[0], pos[1] + off[1], pos[2] + off[2]), img, rot, parent=parent)

    def kenney(self, relpath, pos=(0, 0, 0), rot_y=0, scale=1.0, variant="orig", name=None):
        nm = name or os.path.basename(relpath).replace(".glb", "")
        dy = 0.05 * (scale if isinstance(scale, (int, float)) else scale[1]) if relpath.startswith("nature") else 0.0
        for g in kenney_geoms(relpath, variant):
            self.add(g, nm, (pos[0], pos[1] + dy, pos[2]), (0, rot_y, 0), scale)
        return self

    def tree(self, pos, scale=1.0, variant="orig", kind="oak"):
        f = {"oak": "tree_oak.glb", "default": "tree_default.glb",
             "palm": "tree_palm.glb", "palm_short": "tree_palmShort.glb",
             "pine": "tree_pineRoundA.glb", "fat": "tree_fat.glb"}[kind]
        return self.kenney(NAT + f, pos, rot_y=(hash(pos) % 360), scale=scale, variant=variant, name="tree_" + kind)

    def lamp(self, pos, rot_y=0, scale=1.0):
        return self.kenney(ROAD + "light-curved.glb", pos, rot_y=rot_y, scale=scale, name="lamp")

    def export(self, filename):
        os.makedirs(OUT, exist_ok=True)
        path = os.path.join(OUT, filename)
        self.scene.export(path)
        if self.anims:
            inject_animations(path, self.anims)
        b = self.scene.bounds
        ext = b[1] - b[0]
        print(f"{filename}: {os.path.getsize(path)/1024:.0f}KB ext=({ext[0]:.2f},{ext[1]:.2f},{ext[2]:.2f}) "
              f"min=({b[0][0]:.2f},{b[0][1]:.2f},{b[0][2]:.2f}) nodes={self.n} anim_channels={len(self.anims)}")
        return path

def inject_animations(path, anims, anim_name="ambient"):
    """把登記的環境動畫寫進 GLB（glTF 2.0 animation，單一循環動畫）。
    trimesh 不匯出動畫，故後處理：append accessor 資料到 BIN chunk，
    動畫目標節點由 matrix 改寫為 TRS（pivot 僅平移，旋轉由動畫驅動）。"""
    data = open(path, "rb").read()
    assert data[:4] == b"glTF"
    json_len = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20:20 + json_len])
    rest = data[20 + json_len:]
    bin_data = b""
    if len(rest) >= 8:
        bin_len = struct.unpack("<I", rest[0:4])[0]
        assert rest[4:8] == b"BIN\x00"
        bin_data = rest[8:8 + bin_len]
    name_to_idx = {n.get("name"): i for i, n in enumerate(gltf["nodes"])}
    buf = bytearray(bin_data)
    samplers, channels = [], []
    for anim in anims:
        node_idx = name_to_idx[anim["node"]]
        node = gltf["nodes"][node_idx]
        if "matrix" in node:  # 分解為 TRS，動畫才能覆寫單一路徑
            m = np.array(node.pop("matrix"), dtype=float).reshape(4, 4).T
            scale, shear, angles, translate, _ = trimesh.transformations.decompose_matrix(m)
            node["translation"] = [float(v) for v in translate]
            q = trimesh.transformations.quaternion_from_euler(*angles, axes="sxyz")
            node["rotation"] = [float(q[1]), float(q[2]), float(q[3]), float(q[0])]
            node["scale"] = [float(v) for v in scale]
        accessors = []
        for values, ncomp in [(anim["times"], 1), (anim["values"], len(anim["values"][0]))]:
            flat = np.array(values, dtype="<f4").reshape(-1, ncomp)
            while len(buf) % 4:
                buf.append(0)
            offset = len(buf)
            buf.extend(flat.tobytes())
            gltf["bufferViews"].append({"buffer": 0, "byteOffset": offset,
                                        "byteLength": flat.nbytes})
            acc = {"bufferView": len(gltf["bufferViews"]) - 1, "componentType": 5126,
                   "count": len(flat), "type": {1: "SCALAR", 3: "VEC3", 4: "VEC4"}[ncomp],
                   "min": [float(v) for v in flat.min(axis=0)],
                   "max": [float(v) for v in flat.max(axis=0)]}
            gltf["accessors"].append(acc)
            accessors.append(len(gltf["accessors"]) - 1)
        samplers.append({"input": accessors[0], "output": accessors[1],
                         "interpolation": "LINEAR"})
        channels.append({"sampler": len(samplers) - 1,
                         "target": {"node": node_idx, "path": anim["path"]}})
    gltf["buffers"][0]["byteLength"] = len(buf)
    gltf.setdefault("animations", []).append(
        {"name": anim_name, "samplers": samplers, "channels": channels})
    json_bytes = json.dumps(gltf, separators=(",", ":")).encode()
    json_bytes += b" " * ((4 - len(json_bytes) % 4) % 4)
    bin_bytes = bytes(buf) + b"\x00" * ((4 - len(buf) % 4) % 4)
    total = 12 + 8 + len(json_bytes) + 8 + len(bin_bytes)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total))
        f.write(struct.pack("<I4s", len(json_bytes), b"JSON"))
        f.write(json_bytes)
        f.write(struct.pack("<I4s", len(bin_bytes), b"BIN\x00"))
        f.write(bin_bytes)

def _shade(hex_color, factor):
    c = C(hex_color)
    return tuple(max(0, min(255, int(v * factor))) for v in c[:3]) + (255,)

def text_image(text, bg, fg="#FFFFFF", sub=None, border=None, size=(512, 192), icon=None):
    """招牌貼圖 v2：字級放大、深色描邊、高對比邊框，遠景仍可讀。"""
    img = Image.new("RGBA", size, C(bg))
    d = ImageDraw.Draw(img)
    W, H = size
    # 底色漸層（上亮下深）增加立體感
    for yy in range(H):
        f = 1.10 - 0.28 * yy / max(1, H - 1)
        d.line([(0, yy), (W, yy)], fill=_shade(bg, f))
    if border:
        d.rounded_rectangle([5, 5, W - 6, H - 6], radius=30, outline=C(border), width=14)
        d.rounded_rectangle([22, 22, W - 23, H - 23], radius=22,
                            outline=_shade(bg, 0.62), width=5)
    lines = [(text, 0.66 if not sub else 0.54)]
    if sub:
        lines = [(text, 0.54), (sub, 0.28)]
    y = H * (0.10 if sub else 0.15)
    for line, frac in lines:
        fs = int(H * frac)
        font = ImageFont.truetype(FONT, fs)
        while d.textlength(line, font=font) > W * 0.88 and fs > 20:
            fs -= 6
            font = ImageFont.truetype(FONT, fs)
        d.text((W / 2, y + fs / 2), line, font=font, fill=C(fg), anchor="mm",
               stroke_width=max(3, fs // 14), stroke_fill=_shade(bg, 0.45))
        y += fs * 1.22
    return img

def star_pts(r_out, r_in, n=5):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = math.pi / 2 + i * math.pi / n
        pts.append((r * math.cos(a), r * math.sin(a)))
    return pts

def rounded_rect_pts(w, d, r, seg=5):
    pts = []
    for cx, cz, a0 in [(w/2-r, d/2-r, 0), (-w/2+r, d/2-r, 90), (-w/2+r, -d/2+r, 180), (w/2-r, -d/2+r, 270)]:
        for i in range(seg + 1):
            a = math.radians(a0 + i * 90 / seg)
            pts.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return pts

def base_plate(b, w, d, color=GRASS, rim=SAND, y=0.0, h=0.10):
    # 圓角底座：rim 大一圈在下、主色在上（prism XY-> 旋轉 x -90 使平面 XZ、擠出方向 Y）
    # v2：rim 只大 0.08，w=1.02 時總寬 1.10，符合格上規格上限
    b.prism("base_rim", rounded_rect_pts(w + 0.08, d + 0.08, 0.20), h * 0.7,
            (0, y + h * 0.35, 0), rim, rot=(-90, 0, 0))
    b.prism("base", rounded_rect_pts(w, d, 0.16), h,
            (0, y + h / 2 + 0.015, 0), color, rot=(-90, 0, 0))
    return y + h + 0.015

def light_beam(b, pos, length, parent):
    """半透明燈塔光束（錐體沿 +X 展開），掛在燈室 pivot 下旋轉。"""
    m = trimesh.creation.cylinder(radius=0.26, height=length, sections=20)
    v = m.vertices.copy()
    top = v[:, 2] > length / 2 - 1e-6
    v[top, 0] *= 0.08 / 0.26
    v[top, 1] *= 0.08 / 0.26
    m = trimesh.Trimesh(vertices=v, faces=m.faces, process=False)
    mat = trimesh.visual.material.PBRMaterial(
        name="light_beam", baseColorFactor=np.array([255, 240, 170, 58], dtype=np.uint8),
        metallicFactor=0.0, roughnessFactor=1.0, doubleSided=True, alphaMode="BLEND")
    m.visual = trimesh.visual.TextureVisuals(
        uv=np.zeros((len(m.vertices), 2)), material=mat)
    # 圓柱 +Z 端為窄端；rot y -90 使 +Z 朝 -X（窄端靠燈室），中心偏移 +X
    return b.add(m, "light_beam", pos, rot=(0, -90, 0), parent=parent)

# ---------- 三階房屋（v2 格上尺寸：底座 1.10、建築靠後、前庭留角色站位） ----------
# 地區風格變體：配色 + 樹種 + 前庭小道具（seaside 海濱 / city 城市 / farm 農業）
HOUSE_STYLES = {
    None:      {"roof": ["coral", "teal", "sunny"], "base": GRASS, "rim": SAND,
                "tree": "oak", "accent": CORAL},
    "seaside": {"roof": ["sky", "teal", "sky"], "base": SAND, "rim": SKY,
                "tree": "palm_short", "accent": CORAL},
    "city":    {"roof": ["lav", "sky", "lav"], "base": "#C9D2DC", "rim": GREY,
                "tree": "oak", "accent": SUNNY},
    "farm":    {"roof": ["coral", "sunny", "coral"], "base": GRASS, "rim": WOOD,
                "tree": "fat", "accent": RED},
}

def _variant_props(b, top, variant):
    """前庭兩側小道具（低矮、不擋前庭中央角色站位）。"""
    if variant == "seaside":
        b.sphere("beach_ball", 0.085, (-0.40, top + 0.085, 0.38), PINK)
        b.sphere("beach_ball2", 0.06, (-0.28, top + 0.06, 0.44), SKY)
        b.kenney(COM + "detail-parasol-a.glb", (0.40, top, 0.34), scale=0.55,
                 variant="coral", name="parasol")
    elif variant == "city":
        b.lamp((-0.42, top, 0.36), rot_y=180, scale=0.72)
        b.box("bench", (0.34, 0.05, 0.14), (0.34, top + 0.14, 0.40), WOOD)
        b.box("bench_back", (0.34, 0.16, 0.04), (0.34, top + 0.24, 0.32), WOOD)
        for dx in (-0.13, 0.13):
            b.box("bench_leg", (0.05, 0.14, 0.12), (0.34 + dx, top + 0.07, 0.40), DARK)
    elif variant == "farm":
        for i, f in enumerate(["crop_pumpkin.glb", "crop_carrot.glb"]):
            b.kenney(NAT + f, (-0.40 + i * 0.22, top, 0.40), scale=0.62, name="crop")
        b.kenney(NAT + "fence_simple.glb", (0.18, top, 0.71), scale=0.62, name="fence")
        b.cyl("hay_bale", 0.10, 0.16, (0.42, top + 0.10, 0.16), SUNNY, axis="x", seg=16)

def house_lv1(variant=None):
    st = HOUSE_STYLES[variant]
    b = B()
    top = base_plate(b, 1.02, 1.02, st["base"], st["rim"])
    b.kenney(SUB + "building-type-i.glb", (-0.04, top, -0.17),
             scale=(0.54, 0.64, 0.54), variant=st["roof"][0], name="house1")
    b.box("chimney", (0.10, 0.16, 0.10), (0.16, top + 0.46, -0.30), "#C0533F")
    b.box("chimney_cap", (0.14, 0.04, 0.14), (0.16, top + 0.55, -0.30), LGREY)
    b.box("path", (0.26, 0.03, 0.36), (-0.04, top + 0.015, 0.32), "#EFE3C8")
    b.box("mailbox_post", (0.04, 0.24, 0.04), (0.34, top + 0.12, 0.40), DWOOD)
    b.box("mailbox", (0.17, 0.12, 0.10), (0.34, top + 0.29, 0.40), RED)
    b.cyl("mailbox_top", 0.06, 0.17, (0.34, top + 0.35, 0.40), RED, axis="x", seg=14)
    for i, c in enumerate([PINK, SUNNY, CORAL]):
        b.sphere("flower", 0.05, (-0.40 + i * 0.15, top + 0.09, 0.42), c)
        b.cyl("stem", 0.014, 0.09, (-0.40 + i * 0.15, top + 0.045, 0.42), DGRASS, seg=8)
    b.tree((-0.33, top, -0.31), scale=0.36 if st["tree"] == "palm_short" else 0.40, kind=st["tree"])
    b.kenney(SUB + "fence-low.glb", (0.36, top, -0.02), rot_y=90, scale=0.42, name="fence")
    _variant_props(b, top, variant)
    return b

def house_lv2(variant=None):
    st = HOUSE_STYLES[variant]
    b = B()
    top = base_plate(b, 1.02, 1.02, st["base"], st["rim"])
    b.kenney(SUB + "building-type-b.glb", (-0.06, top, -0.18),
             scale=(0.44, 0.64, 0.44), variant=st["roof"][1], name="house2")
    b.box("chimney", (0.10, 0.18, 0.10), (0.22, top + 0.72, -0.32), "#C0533F")
    # 二樓陽台 + 門口雨棚（拉開與 Lv1 的層數差）
    b.box("balcony", (0.46, 0.05, 0.17), (-0.06, top + 0.44, 0.13), WHITE)
    for i in range(5):
        b.cyl("balcony_rail", 0.013, 0.13, (-0.26 + i * 0.10, top + 0.53, 0.20), GREY, seg=8)
    b.box("balcony_top", (0.46, 0.03, 0.04), (-0.06, top + 0.60, 0.20), GREY)
    for i, c in enumerate([PINK, SUNNY, TEAL]):
        b.sphere("balcony_flower", 0.045, (-0.22 + i * 0.16, top + 0.50, 0.17), c)
    b.box("awning", (0.36, 0.035, 0.20), (-0.06, top + 0.32, 0.13), st["accent"], rot=(18, 0, 0))
    b.box("path", (0.26, 0.03, 0.34), (-0.20, top + 0.015, 0.33), "#EFE3C8")
    b.box("driveway", (0.30, 0.03, 0.38), (0.30, top + 0.015, 0.31), LGREY)
    toy_car(b, (0.30, top + 0.03, 0.32), st["accent"], s=0.62)
    b.tree((0.35, top, -0.33), scale=0.36 if st["tree"] == "palm_short" else 0.40, kind=st["tree"])
    b.lamp((-0.44, top, 0.38), rot_y=180, scale=0.72)
    for i, c in enumerate([SUNNY, PINK]):
        b.sphere("bush", 0.08, (-0.42 + i * 0.18, top + 0.07, 0.12), DGRASS, scale=(1, 0.8, 1))
        b.sphere("flower", 0.04, (-0.42 + i * 0.18, top + 0.14, 0.12), c)
    _variant_props(b, top, variant)
    return b

def house_lv3(variant=None):
    st = HOUSE_STYLES[variant]
    b = B()
    top = base_plate(b, 1.02, 1.02, "#EFE3C8" if variant is None else st["base"],
                     GOLD if variant is None else st["rim"])
    b.kenney(COM + "building-l.glb", (0, top, -0.16),
             scale=(0.52, 0.52, 0.46), variant=st["roof"][2], name="tower3")
    # 金色門廊 + 紅毯 + 噴泉 + 旗幟（旗面搖擺動畫）
    b.box("canopy", (0.48, 0.045, 0.24), (0, top + 0.36, 0.24), GOLD)
    for sx in (-0.20, 0.20):
        b.cyl("column", 0.03, 0.36, (sx, top + 0.18, 0.33), WHITE, seg=12)
    b.box("carpet", (0.28, 0.025, 0.30), (0, top + 0.013, 0.34), RED)
    b.cyl("fountain_basin", 0.14, 0.08, (-0.38, top + 0.04, 0.36), LGREY, seg=20)
    b.cyl("fountain_water", 0.11, 0.03, (-0.38, top + 0.09, 0.36), WATER, seg=20)
    drop = b.sphere("fountain_drop", 0.05, (-0.38, top + 0.24, 0.36), SKY)
    b.anim_bob(drop, (-0.38, top + 0.24, 0.36), 0.035, 1.6)
    for sx, c in [(-0.46, CORAL), (0.46, TEAL)]:
        b.cyl("flagpole", 0.015, 0.68, (sx, top + 0.34, 0.40), GREY, seg=8)
        flag = b.box("flag", (0.17, 0.11, 0.015), (sx + (0.095 if sx < 0 else -0.095),
                     top + 0.60, 0.40), c)
        b.anim_sway(flag, "z", 7.0, 2.2, phase=0.0 if sx < 0 else 0.5)
        b.tree((sx * 0.80, top, -0.35), scale=0.34 if st["tree"] == "palm_short" else 0.38,
               kind="pine" if variant is None else st["tree"])
    # 屋頂花園（塔頂約 top+1.18）
    ry = top + 1.19
    b.box("roof_garden", (0.54, 0.05, 0.50), (0, ry, -0.16), GRASS)
    b.sphere("roof_bush", 0.09, (-0.18, ry + 0.09, -0.28), DGRASS)
    b.sphere("roof_flower", 0.055, (-0.18, ry + 0.18, -0.28), PINK)
    b.cyl("helipad", 0.14, 0.025, (0.16, ry + 0.04, -0.28), DARK, seg=24)
    b.sign("sign_lv3", "★", 0.26, 0.26, (0, top + 0.70, 0.19), GOLD, fg="#FFFFFF", border=WHITE)
    _variant_props(b, top, variant)
    return b

def toy_car(b, pos, color, rot_y=0, s=1.0):
    x, y, z = pos
    b.box("car_body", (0.30*s, 0.11*s, 0.52*s), (x, y + 0.09*s, z), color, rot=(0, rot_y, 0))
    b.box("car_cab", (0.26*s, 0.11*s, 0.28*s), (x, y + 0.19*s, z - 0.02*s), SKY, rot=(0, rot_y, 0))
    for dx in (-0.14, 0.14):
        for dz in (-0.17, 0.17):
            b.cyl("wheel", 0.055*s, 0.04*s, (x + dx*s, y + 0.055*s, z + dz*s), DARK, axis="x", seg=14)

# ---------- 特殊設施（v2 格上尺寸：底座 <=1.10、招牌放大、建築靠後） ----------
def facility_bank():
    b = B()
    top = base_plate(b, 1.02, 1.02, "#EFE3C8", GOLD)
    b.kenney(COM + "building-e.glb", (0, top, -0.22),
             scale=(0.52, 0.66, 0.52), variant="sunny", name="bank_bldg")
    # 神殿式門廊：台階 + 柱 + 山牆 + 大招牌
    for i in range(2):
        b.box("step", (0.72 - i * 0.10, 0.045, 0.13), (0, top + 0.022 + i * 0.045, 0.34 - i * 0.08), LGREY)
    for sx in (-0.32, -0.11, 0.11, 0.32):
        b.cyl("column", 0.038, 0.52, (sx, top + 0.35, 0.20), WHITE, seg=14)
        b.box("capital", (0.10, 0.045, 0.10), (sx, top + 0.63, 0.20), GOLD)
    b.prism("pediment", [(-0.46, 0), (0.46, 0), (0, 0.24)], 0.15, (0, top + 0.66, 0.20), CREAM)
    b.box("frieze", (0.92, 0.07, 0.15), (0, top + 0.64, 0.20), GOLD)
    b.sign("sign_bank", "銀行 BANK", 0.94, 0.27, (0, top + 1.02, 0.02), "#14684C", border=GOLD)
    for sx in (-0.34, 0.34):
        b.cyl("sign_post", 0.02, 0.22, (sx, top + 0.80, 0.02), DWOOD, seg=8)
    # 旋轉金幣圖騰（ambient 動畫）
    coin = b.cyl("coin", 0.15, 0.045, (0, top + 0.76, 0.30), GOLD, axis="z", seg=28)
    b.sign("coin_face", "$", 0.21, 0.21, (0, 0, 0.028), GOLD, fg="#8A5A00",
           border="#FFE29A", parent=coin)
    b.anim_rotate(coin, "y", 4.0)
    b.box("atm", (0.19, 0.36, 0.14), (-0.40, top + 0.18, 0.30), TEAL)
    b.box("atm_screen", (0.13, 0.12, 0.02), (-0.40, top + 0.27, 0.375), SKY)
    money_bag(b, (0.40, top, 0.34), 0.78)
    b.tree((-0.36, top, -0.35), scale=0.40, kind="oak")
    b.tree((0.36, top, -0.35), scale=0.40, kind="oak")
    b.lamp((-0.44, top, 0.40), rot_y=180, scale=0.62)
    b.lamp((0.44, top, 0.40), rot_y=180, scale=0.62)
    return b

def money_bag(b, pos, s=1.0):
    x, y, z = pos
    b.sphere("bag", 0.16*s, (x, y + 0.15*s, z), "#2F9E5F", scale=(1, 1.05, 1))
    b.cyl("bag_neck", 0.07*s, 0.10*s, (x, y + 0.34*s, z), "#247A49", seg=14, r2=0.05*s)
    b.torus("bag_tie", 0.075*s, 0.02*s, (x, y + 0.31*s, z), GOLD, rot=(90, 0, 0))
    b.sign("bag_dollar", "$", 0.16*s, 0.16*s, (x, y + 0.16*s, z + 0.155*s), "#2F9E5F", fg="#FFE29A", border="#2F9E5F")

def red_cross(b, pos, s=1.0, rot_y=0):
    b.box("cross_v", (0.13*s, 0.40*s, 0.06*s), pos, RED, rot=(0, rot_y, 0))
    b.box("cross_h", (0.40*s, 0.13*s, 0.06*s), pos, RED, rot=(0, rot_y, 0))

def facility_hospital():
    b = B()
    top = base_plate(b, 1.02, 1.02, "#DDE6EE", RED)
    b.kenney(COM + "building-j.glb", (0, top, -0.20),
             scale=(0.42, 0.55, 0.42), variant="sky", name="hosp_bldg")
    # 屋頂紅十字塔 + 大招牌
    b.box("cross_tower", (0.34, 0.42, 0.12), (0, top + 1.10, -0.20), WHITE)
    red_cross(b, (0, top + 1.10, -0.125), 0.82)
    b.sign("sign_hosp", "醫院 HOSPITAL", 0.96, 0.26, (0, top + 0.80, 0.10), "#D92B20", border=WHITE)
    # 急診雨棚 + 入口
    b.box("canopy", (0.58, 0.045, 0.30), (-0.12, top + 0.40, 0.16), RED)
    for sx in (-0.38, 0.14):
        b.cyl("canopy_pole", 0.022, 0.40, (sx, top + 0.20, 0.28), GREY, seg=10)
    b.box("door", (0.32, 0.38, 0.04), (-0.12, top + 0.19, 0.03), SKY)
    ambulance(b, (0.38, top, 0.20), rot_y=-14, s=0.48)
    b.tree((-0.38, top, 0.32), scale=0.36, kind="fat")
    b.sphere("bush", 0.085, (-0.40, top + 0.07, -0.02), DGRASS)
    b.sphere("bush", 0.085, (0.42, top + 0.07, -0.06), DGRASS)
    return b

def ambulance(b, pos, rot_y=0, s=1.0):
    x, y, z = pos
    b.box("amb_body", (0.34*s, 0.34*s, 0.72*s), (x, y + 0.27*s, z), WHITE, rot=(0, rot_y, 0))
    b.box("amb_stripe", (0.36*s, 0.10*s, 0.74*s), (x, y + 0.30*s, z), RED, rot=(0, rot_y, 0))
    b.box("amb_cab", (0.32*s, 0.24*s, 0.24*s), (x, y + 0.22*s, z + 0.46*s), WHITE, rot=(0, rot_y, 0))
    b.box("amb_glass", (0.28*s, 0.14*s, 0.03*s), (x, y + 0.28*s, z + 0.585*s), SKY, rot=(0, rot_y, 0))
    red_cross(b, (x + 0.185*s, y + 0.30*s, z), 0.55*s, rot_y=90)
    for dx in (-0.16, 0.16):
        for dz in (-0.24, 0.38):
            b.cyl("amb_wheel", 0.075*s, 0.05*s, (x + dx*s, y + 0.075*s, z + dz*s), DARK, axis="x", seg=14)
    b.box("amb_light", (0.20*s, 0.06*s, 0.10*s), (x, y + 0.47*s, z + 0.30*s), RED)
    b.box("amb_light2", (0.20*s, 0.06*s, 0.10*s), (x, y + 0.47*s, z + 0.18*s), SKY)

def facility_prison():
    b = B()
    top = base_plate(b, 1.02, 1.02, "#AEB8C6", DARK)
    b.box("prison_main", (0.94, 0.66, 0.42), (0, top + 0.33, -0.28), "#8E99AB")
    b.roof("prison_roof", 1.02, 0.22, 0.52, (0, top + 0.66, -0.28), DARK)
    for i in range(4):
        wx = -0.34 + i * 0.23
        b.box("cell_win", (0.15, 0.26, 0.03), (wx, top + 0.42, -0.055), "#232C38")
        for j in range(3):
            b.cyl("bar", 0.011, 0.26, (wx - 0.045 + j * 0.045, top + 0.42, -0.035), LGREY, seg=8)
    b.sign("sign_prison", "監獄 PRISON", 0.92, 0.26, (0, top + 0.95, 0.04), DARK, fg=SUNNY, border=SUNNY)
    # 側圍牆 + 敞開鐵門（前庭中央留角色站位）+ 前角瞭望塔
    for sx in (-0.38, 0.38):
        b.box("wall", (0.30, 0.40, 0.08), (sx, top + 0.20, 0.40), "#98A2B2")
        b.box("wall_top", (0.34, 0.055, 0.11), (sx, top + 0.43, 0.40), GREY)
    for side in (-1, 1):  # 鐵門向內敞開
        for i in range(3):
            b.cyl("gate_bar", 0.014, 0.40,
                  (side * (0.20 - i * 0.02), top + 0.20, 0.40 - i * 0.09), DARK, seg=8)
        b.box("gate_rail", (0.04, 0.04, 0.28), (side * 0.18, top + 0.38, 0.31), DARK)
    for sx in (-0.40, 0.40):
        b.cyl("tower", 0.105, 0.78, (sx, top + 0.39, 0.38), "#8E99AB", seg=16)
        b.cyl("tower_cab", 0.14, 0.20, (sx, top + 0.88, 0.38), SKY, seg=16)
        b.cyl("tower_roof", 0.145, 0.18, (sx, top + 1.07, 0.38), RED, seg=16, r2=0.02)
        b.sphere("searchlight", 0.045, (sx, top + 0.88, 0.50), SUNNY)
    b.sphere("iron_ball", 0.105, (0.30, top + 0.105, 0.08), DARK)
    for i in range(3):
        b.torus("chain", 0.035, 0.011, (0.21 - i * 0.055, top + 0.075, 0.08), GREY,
                rot=(0, 90 * (i % 2), 0))
    b.kenney(ROAD + "construction-cone.glb", (-0.32, top, 0.12), scale=1.05, name="cone")
    return b

def facility_island():
    b = B()
    # 海水盤（直徑 1.10）+ 沙灘島 + 草頂
    b.cyl("sea_rim", 0.55, 0.055, (0, 0.028, 0), SKY, seg=40)
    b.cyl("sea", 0.52, 0.09, (0, 0.045, 0), WATER, seg=40)
    b.cyl("sand", 0.42, 0.26, (0, 0.17, 0), SAND, seg=40, r2=0.29)
    b.cyl("grass_top", 0.28, 0.10, (0, 0.34, 0), GRASS, seg=36, r2=0.22)
    for i in range(8):  # 浪花圈
        a = i * math.pi / 4
        b.sphere("foam", 0.055, (0.47 * math.cos(a), 0.09, 0.47 * math.sin(a)), WHITE,
                 scale=(1.4, 0.35, 1))
    palm = b.tree((-0.14, 0.37, -0.10), scale=0.52, kind="palm")
    b.tree((0.18, 0.37, -0.16), scale=0.42, kind="palm_short")
    treasure_chest(b, (-0.24, 0.26, 0.22), rot_y=24, s=0.72)
    b.kenney(COM + "detail-parasol-a.glb", (0.30, 0.22, 0.20), scale=0.62,
             variant="coral", name="parasol")
    b.box("sign_post", (0.045, 0.34, 0.045), (0.02, 0.42, 0.36), DWOOD)
    b.sign("sign_island", "無人島", 0.46, 0.22, (0.02, 0.66, 0.36), WOOD, fg="#FFF3D6", border="#FFF3D6")
    b.kenney(NAT + "rock_largeA.glb", (-0.30, 0.06, -0.14), scale=0.52, name="rock")
    b.prism("starfish", star_pts(0.08, 0.037), 0.028, (0.34, 0.24, 0.38), CORAL, rot=(-90, 0, 20))
    b.sphere("coconut", 0.045, (-0.06, 0.41, 0.04), DWOOD)
    b.sphere("coconut", 0.045, (0.04, 0.41, 0.10), DWOOD)
    return b

def treasure_chest(b, pos, rot_y=0, s=1.0):
    x, y, z = pos
    b.box("chest", (0.40*s, 0.24*s, 0.28*s), (x, y + 0.12*s, z), DWOOD, rot=(0, rot_y, 0))
    b.cyl("chest_lid", 0.15*s, 0.40*s, (x, y + 0.24*s, z), WOOD, rot=(0, rot_y, 0), axis="x", seg=16)
    b.box("chest_band", (0.08*s, 0.30*s, 0.30*s), (x, y + 0.16*s, z), GOLD, rot=(0, rot_y, 0))
    b.box("chest_lock", (0.10*s, 0.12*s, 0.04*s), (x, y + 0.20*s, z + 0.15*s), GOLD, rot=(0, rot_y, 0))
    for i in range(5):
        b.cyl("coin_pile", 0.05*s, 0.02*s, (x - 0.24*s + i*0.02*s, y + 0.02*s + i*0.018*s, z + 0.22*s), GOLD, seg=14)

def toy_plane(b, pos, rot_y=0, s=1.0, color=CORAL):
    x, y, z = pos
    a = math.radians(rot_y)
    def P(dx, dy, dz):
        return (x + (dx * math.cos(a) + dz * math.sin(a)) * s, y + dy * s,
                z + (-dx * math.sin(a) + dz * math.cos(a)) * s)
    b.capsule("fuselage", 0.17*s, 0.85*s, P(0, 0.34, 0), WHITE, rot=(0, rot_y, 0))
    b.sphere("nose", 0.165*s, P(0, 0.34, 0.52), color)
    b.box("cockpit", (0.20*s, 0.12*s, 0.30*s), P(0, 0.48, 0.30), SKY, rot=(0, rot_y, 0))
    b.box("stripe", (0.355*s, 0.09*s, 0.95*s), P(0, 0.30, -0.02), color, rot=(0, rot_y, 0))
    for i in range(5):
        for sx in (-0.175, 0.175):
            b.sphere("window", 0.032*s, P(sx, 0.42, 0.22 - i * 0.17), DARK)
    b.box("wing", (1.35*s, 0.045*s, 0.34*s), P(0, 0.26, -0.02), color, rot=(0, rot_y, 0))
    for sx in (-0.42, 0.42):
        b.capsule("engine", 0.085*s, 0.16*s, P(sx, 0.16, 0.02), GREY, rot=(0, rot_y, 0))
    b.box("tail_fin", (0.04*s, 0.34*s, 0.30*s), P(0, 0.58, -0.52), color, rot=(0, rot_y, 0))
    b.box("tail_wing", (0.55*s, 0.04*s, 0.20*s), P(0, 0.44, -0.55), color, rot=(0, rot_y, 0))
    for dx, dz in [(0, 0.38), (-0.20, -0.05), (0.20, -0.05)]:
        b.cyl("gear", 0.025*s, 0.16*s, P(dx, 0.10, dz), GREY, seg=8)
        b.cyl("plane_wheel", 0.06*s, 0.045*s, P(dx, 0.06, dz), DARK, rot=(0, rot_y, 0), axis="x", seg=14)

def facility_airport():
    b = B()
    top = base_plate(b, 1.02, 1.02, "#C9D2DC", SKY)
    b.box("tarmac", (0.96, 0.03, 0.52), (0, top + 0.015, 0.24), "#4E5866")
    for i in range(4):
        b.box("runway_dash", (0.15, 0.012, 0.05), (-0.36 + i * 0.24, top + 0.036, 0.44), WHITE)
    b.kenney(COM + "building-k.glb", (-0.10, top, -0.30),
             scale=(0.40, 0.52, 0.40), variant="sky", name="terminal")
    b.sign("sign_airport", "機場 AIRPORT", 0.90, 0.26, (-0.06, top + 0.92, -0.06), "#1E7FB8", border=WHITE)
    b.box("terminal_canopy", (0.78, 0.04, 0.22), (-0.10, top + 0.32, -0.02), TEAL)
    # 管制塔（右後角）
    b.cyl("tower_shaft", 0.085, 0.78, (0.36, top + 0.39, -0.34), WHITE, seg=18, r2=0.11)
    b.cyl("tower_cab", 0.15, 0.20, (0.36, top + 0.88, -0.34), SKY, seg=18, r2=0.125)
    b.cyl("tower_roof", 0.17, 0.07, (0.36, top + 1.02, -0.34), CORAL, seg=18)
    beacon = b.sphere("beacon", 0.04, (0.36, top + 1.14, -0.34), RED)
    b.anim_bob(beacon, (0.36, top + 1.14, -0.34), 0.02, 1.2)
    toy_plane(b, (-0.06, top + 0.03, 0.16), rot_y=-20, s=0.52)
    b.box("cart", (0.24, 0.11, 0.16), (-0.42, top + 0.11, -0.02), SUNNY)
    b.box("suitcase", (0.12, 0.15, 0.06), (-0.46, top + 0.24, -0.02), PINK)
    b.box("suitcase2", (0.10, 0.13, 0.06), (-0.34, top + 0.23, -0.02), TEAL)
    for dx, dz in [(0.42, 0.42), (0.46, 0.05)]:
        b.kenney(ROAD + "construction-cone.glb", (dx, top, dz), scale=0.95, name="cone")
    b.cyl("windsock_pole", 0.015, 0.50, (0.38, top + 0.25, -0.12), GREY, seg=8)
    sock = b.cyl("windsock", 0.03, 0.24, (0.38, top + 0.48, -0.12), CORAL, axis="x", seg=14, r2=0.065)
    b.anim_sway(sock, "y", 24.0, 3.0, base_euler=(0, 90, 0), world=True)
    return b

def facility_merchant():
    b = B()
    top = base_plate(b, 1.02, 1.02, "#EFE3C8", LAV)
    b.box("counter", (0.88, 0.38, 0.36), (0.04, top + 0.19, 0.10), WOOD)
    b.box("counter_top", (0.96, 0.05, 0.44), (0.04, top + 0.405, 0.10), DWOOD)
    for sx in (-0.46, 0.46):
        for sz in (-0.28, 0.34):
            b.cyl("stall_pole", 0.028, 0.98, (sx, top + 0.49, sz), DWOOD, seg=12)
    for i in range(7):  # 條紋斜棚
        c = "#6A4FC4" if i % 2 == 0 else WHITE
        b.box("canopy_stripe", (0.155, 0.03, 0.86), (-0.465 + i * 0.155, top + 1.06, 0.03), c, rot=(14, 0, 0))
    b.sign("sign_merchant", "神秘商人", 0.80, 0.26, (0.02, top + 0.92, 0.46), "#4A3796",
           fg=SUNNY, border=SUNNY, rot=(10, 0, 0))
    for i, c in enumerate([CORAL, SUNNY, TEAL, PINK, SKY]):
        fx = -0.40 + i * 0.20
        flag = b.prism("bunting", [(-0.075, 0), (0.075, 0), (0, -0.14)], 0.015,
                       (fx, top + 0.78, 0.42), c)
        b.anim_sway(flag, "z", 9.0, 2.0, phase=i * 0.18)
    for sx in (-0.46, 0.46):
        b.sphere("lantern", 0.08, (sx, top + 0.80, 0.34), CORAL, scale=(1, 0.85, 1))
        b.cyl("lantern_cap", 0.038, 0.03, (sx, top + 0.88, 0.34), GOLD, seg=10)
    # 商品：藥水 / 寶石 / 金幣
    for i, c in enumerate([TEAL, PINK, SKY]):
        px = -0.28 + i * 0.16
        b.sphere("potion", 0.062, (px, top + 0.49, 0.20), c)
        b.cyl("potion_neck", 0.024, 0.075, (px, top + 0.57, 0.20), c, seg=10)
        b.cyl("cork", 0.027, 0.035, (px, top + 0.625, 0.20), WOOD, seg=10)
    for i, c in enumerate([RED, "#35C4E8", "#7ED491"]):
        b.prism("gem", [(0, 0.085), (0.06, 0.015), (0.038, -0.075), (-0.038, -0.075), (-0.06, 0.015)],
                0.055, (0.18 + i * 0.14, top + 0.52, 0.22), c)
    for i in range(4):
        b.cyl("coin_stack", 0.045, 0.016, (0.42, top + 0.44 + i * 0.018, 0.02), GOLD, seg=16)
    treasure_chest(b, (0.36, top, 0.32), rot_y=-18, s=0.62)
    merchant_figure(b, (-0.18, top, 0.32), s=0.72)
    # 水晶球（上下漂浮動畫）
    b.cyl("crystal_stand", 0.065, 0.22, (-0.44, top + 0.11, -0.08), "#4A3796", seg=14, r2=0.045)
    ball = b.sphere("crystal_ball", 0.095, (-0.44, top + 0.32, -0.08), LAV)
    b.prism("sparkle", star_pts(0.05, 0.022, 4), 0.015, (0, 0.15, 0), SUNNY, parent=ball)
    b.anim_bob(ball, (-0.44, top + 0.32, -0.08), 0.03, 2.4)
    return b

def merchant_figure(b, pos, s=1.0):
    x, y, z = pos
    b.cyl("robe", 0.30*s, 0.62*s, (x, y + 0.31*s, z), "#4A3796", seg=20, r2=0.17*s)
    b.torus("belt", 0.205*s, 0.035*s, (x, y + 0.42*s, z), GOLD, rot=(90, 0, 0))
    b.sphere("head", 0.17*s, (x, y + 0.78*s, z), "#F2C49B")
    b.cyl("beard", 0.13*s, 0.30*s, (x, y + 0.58*s, z + 0.08*s), WHITE, seg=16, r2=0.03*s)
    b.sphere("nose", 0.045*s, (x, y + 0.76*s, z + 0.16*s), "#E8A87C")
    for sx in (-0.065, 0.065):
        b.sphere("eye", 0.022*s, (x + sx*s, y + 0.83*s, z + 0.15*s), DARK)
    b.cyl("hat_brim", 0.27*s, 0.035*s, (x, y + 0.94*s, z), "#3D2C7E", seg=24)
    b.cyl("hat", 0.19*s, 0.34*s, (x, y + 1.12*s, z), "#4A3796", seg=20, r2=0.05*s)
    b.prism("hat_star", star_pts(0.07*s, 0.032*s), 0.02*s, (x, y + 1.10*s, z + 0.145*s), SUNNY)
    for sx, rz in [(-1, 55), (1, -55)]:
        b.capsule("arm", 0.065*s, 0.30*s, (x + sx * 0.30*s, y + 0.58*s, z + 0.06*s), "#4A3796", rot=(90, 0, rz))
        b.sphere("hand", 0.065*s, (x + sx * 0.44*s, y + 0.72*s, z + 0.08*s), "#F2C49B")

# ---------- 機會 / 命運卡 ----------
def card(kind):
    b = B()
    if kind == "chance":
        bg, accent, title, sub, glyph = "#F07D1E", SUNNY, "機會", "CHANCE", "?"
    else:
        bg, accent, title, sub, glyph = "#4A3796", LAV, "命運", "FATE", "★"
    # 卡身（圓角擠出）+ 金邊；整體寬 <=1.02、懸浮上下動畫（pivot=卡身）
    pivot = b.prism("card_edge", rounded_rect_pts(0.66, 0.94, 0.08), 0.045, (0, 0.60, 0), GOLD)
    img = card_face(bg, accent, title, sub, glyph)
    b.plane_tex("card_front", 0.60, 0.88, (0, 0, 0.026), img, parent=pivot)
    back = card_face("#27406E", SKY, "Richman", "技能大富翁", "R")
    b.plane_tex("card_back", 0.60, 0.88, (0, 0, -0.026), back, rot=(0, 180, 0), parent=pivot)
    b.anim_bob(pivot, (0, 0.60, 0), 0.035, 2.6)
    b.cyl("card_base", 0.27, 0.065, (0, 0.033, 0), accent, seg=28)
    b.cyl("card_base2", 0.20, 0.055, (0, 0.09, 0), GOLD, seg=28)
    for dx, dy, s in [(-0.44, 0.98, 0.9), (0.45, 0.84, 0.75), (0.40, 1.10, 0.55)]:
        spark = b.prism("sparkle", star_pts(0.08 * s, 0.036 * s, 4), 0.022, (dx, dy, 0.05), SUNNY)
        b.anim_sway(spark, "z", 18.0, 2.2, phase=dx)
    b.sphere("orb", 0.05, (-0.42, 0.64, 0.05), accent)
    b.sphere("orb", 0.042, (0.44, 0.48, 0.05), PINK)
    return b

def card_face(bg, accent, title, sub, glyph):
    W, H = 512, 744
    img = Image.new("RGBA", (W, H), C(bg))
    d = ImageDraw.Draw(img)
    # 斜紋裝飾
    for i in range(-4, 10):
        bc, ac = C(bg), C(accent)
        blend = tuple(int(bc[k] * 0.72 + ac[k] * 0.28) for k in range(3)) + (255,)
        d.polygon([(i*90, H), (i*90+140, 0), (i*90+190, 0), (i*90+50, H)], fill=blend)
    d.rounded_rectangle([22, 22, W-23, H-23], radius=42, outline=C("#FFFFFF"), width=12)
    d.rounded_rectangle([48, 48, W-49, H-49], radius=32, outline=C(GOLD), width=6)
    # 中央圓徽 + 符號
    d.ellipse([W/2-150, 150, W/2+150, 450], fill=C("#FFFFFF"), outline=C(GOLD), width=10)
    f = ImageFont.truetype(FONT, 230)
    d.text((W/2, 305), glyph, font=f, fill=C(bg), anchor="mm")
    f2 = ImageFont.truetype(FONT, 118)
    d.text((W/2, 560), title, font=f2, fill=C("#FFFFFF"), anchor="mm",
           stroke_width=6, stroke_fill=C("#000000"))
    f3 = ImageFont.truetype(FONT, 52)
    d.text((W/2, 662), sub, font=f3, fill=C("#FFE9B8"), anchor="mm")
    for cx, cy in [(92, 108), (W-92, 108), (92, H-108), (W-92, H-108)]:
        d.ellipse([cx-16, cy-16, cx+16, cy+16], fill=C(GOLD))
    return img


# ---------- 完整棋盤場景（32 格分岔封閉地圖，座標/邊沿用 board.gd） ----------
TILE_DEFS = [
    ("起點", "start", 0, "#F2D959"), ("台北夜市", "land", 600, "#D9734D"),
    ("曼谷市集", "land", 700, "#D9734D"), ("事件", "event", 0, "#A68CD9"),
    ("首爾弘大", "land", 900, "#D9734D"), ("稅金", "tax", 400, "#8C8C94"),
    ("新德里市集", "land", 800, "#E6A640"), ("杜拜老城", "land", 1100, "#E6A640"),
    ("事件", "event", 0, "#A68CD9"), ("伊斯坦堡大巴扎", "land", 1200, "#59A68C"),
    ("國際機場", "airport", 0, "#66B3E6"), ("雅典衛城區", "land", 1300, "#59A68C"),
    ("羅馬競技場區", "land", 1500, "#7399D9"), ("巴黎左岸", "land", 1600, "#7399D9"),
    ("稅金", "tax", 600, "#8C8C94"), ("倫敦蘇活區", "land", 1700, "#7399D9"),
    ("休息站", "rest", 0, "#8CCC8C"), ("紐約布魯克林", "land", 1800, "#CC5973"),
    ("墨西哥城老城", "land", 1400, "#CC5973"), ("事件", "event", 0, "#A68CD9"),
    ("里約海灘", "land", 1500, "#CC5973"), ("多倫多港灣", "land", 1600, "#598CBF"),
    ("拘留所", "jail", 0, "#666673"), ("洛杉磯市中心", "land", 1900, "#598CBF"),
    ("開羅尼羅河畔", "land", 1000, "#BFA659"), ("奈洛比市集", "land", 900, "#BFA659"),
    ("太平洋機場", "airport", 0, "#66B3E6"), ("雪梨港灣", "land", 1700, "#4DB3BF"),
    ("奧克蘭海灣", "land", 1500, "#4DB3BF"), ("檀香山海灘", "land", 1600, "#4DB3BF"),
    ("事件", "event", 0, "#A68CD9"), ("稅金", "tax", 700, "#8C8C94"),
]
TILE_POS = [(-6.2, 3.6), (-4.6, 4.2), (-3.0, 3.7), (-1.4, 4.3), (-0.1, 3.6), (1.4, 4.2),
            (3.0, 3.7), (4.6, 4.2), (6.2, 3.4), (6.8, 1.8), (6.1, 0.2), (6.8, -1.5),
            (6.1, -3.1), (4.6, -3.9), (3.0, -3.3), (1.4, -4.0), (-0.1, -3.4), (-1.6, -4.0),
            (-3.1, -3.4), (-4.7, -4.0), (-6.2, -3.2), (-6.9, -1.6), (-6.2, 0.0), (-6.9, 1.8),
            (-0.2, 1.8), (1.2, 0.9), (3.2, 0.2), (-0.7, -2.0), (-2.0, -1.0), (-3.6, 0.0),
            (1.8, -0.8), (0.7, -1.9)]
NEXT_EDGES = [[1], [2], [3], [4], [5, 24], [6], [7], [8], [9], [10], [11], [12], [13],
              [14], [15], [16], [17, 27], [18], [19], [20], [21], [22], [23], [0],
              [25], [26, 30], [10], [28], [29], [22], [31], [27]]
TYPE_GLYPH = {"start": "★", "event": "?", "tax": "$", "airport": "✈", "rest": "♥", "jail": "▦", "land": ""}

def tile_face(name, typ, price, color):
    """格面貼圖 v2：512px、名稱/價格放大、深色描邊、地區色邊框加厚。"""
    W = H = 512
    img = Image.new("RGBA", (W, H), C(color))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([10, 10, W-11, H-11], radius=52, outline=_shade(color, 0.62), width=16)
    d.rounded_rectangle([44, 44, W-45, H-45], radius=40, fill=C("#FFF6DF"),
                        outline=C("#FFFFFF"), width=8)
    glyph = TYPE_GLYPH.get(typ, "")
    if glyph:
        f = ImageFont.truetype(FONT, 150)
        d.text((W/2, 168), glyph, font=f, fill=C(color), anchor="mm",
               stroke_width=8, stroke_fill=_shade(color, 0.55))
        ny = 330
    else:
        # 地產格：頂部地區色帶 + 名稱置中放大
        d.rounded_rectangle([44, 44, W-45, 150], radius=40, fill=C(color))
        d.rectangle([44, 110, W-45, 150], fill=C(color))
        ny = 252
    fs = 96 if len(name) <= 5 else 76
    f = ImageFont.truetype(FONT, fs)
    while d.textlength(name, font=f) > W - 120 and fs > 40:
        fs -= 6
        f = ImageFont.truetype(FONT, fs)
    d.text((W/2, ny), name, font=f, fill=C("#2B2721"), anchor="mm",
           stroke_width=5, stroke_fill=C("#FFFFFF"))
    if price:
        f2 = ImageFont.truetype(FONT, 88)
        d.text((W/2, 414), f"${price}", font=f2, fill=C("#9C6206"), anchor="mm",
               stroke_width=5, stroke_fill=C("#FFE9B8"))
    return img

def mini_stall(b, pos, color, rot_y=0):
    x, y, z = pos
    b.box("stall_counter", (0.72, 0.34, 0.36), (x, y + 0.17, z), WOOD, rot=(0, rot_y, 0))
    for dx in (-0.36, 0.36):
        b.cyl("stall_pole", 0.025, 0.78, (x + dx, y + 0.39, z + 0.16), DWOOD, seg=8)
    for i in range(4):
        c = color if i % 2 == 0 else WHITE
        b.box("stall_canopy", (0.22, 0.03, 0.62), (x - 0.33 + i * 0.22, y + 0.82, z), c, rot=(16, rot_y, 0))
    for i, c in enumerate([CORAL, SUNNY, TEAL]):
        b.sphere("stall_goods", 0.07, (x - 0.20 + i * 0.20, y + 0.42, z + 0.08), c)

def ferris_wheel(b, pos):
    """摩天輪：輪體繞 Z 旋轉、車廂沿圓周位移保持直立（ambient 動畫 24s/圈）。"""
    x, y, z = pos
    cy = y + 1.62
    hub = b.sphere("ferris_hub", 0.17, (x, cy, z + 0.06), GOLD)
    b.torus("ferris_rim", 1.28, 0.055, (0, 0, -0.06), CORAL, parent=hub)
    b.torus("ferris_rim2", 0.92, 0.035, (0, 0, -0.06), SUNNY, parent=hub)
    for i in range(6):
        b.box("ferris_spoke", (0.045, 2.52, 0.045), (0, 0, -0.06), WHITE,
              rot=(0, 0, i * 60), parent=hub)
    b.prism("ferris_star", star_pts(0.13, 0.06), 0.05, (0, 0, 0.10), CORAL, parent=hub)
    b.anim_rotate(hub, "z", 24.0)
    cabin_colors = [TEAL, PINK, SKY, SUNNY, LAV, MINT, CORAL, "#FF9FB2"]
    for i in range(8):
        a_deg = i * 45 + 22
        a = math.radians(a_deg)
        cx, cyy = x + 1.28 * math.cos(a), cy + 1.28 * math.sin(a)
        cabin = b.box("ferris_cabin", (0.30, 0.26, 0.26), (cx, cyy - 0.16, z), cabin_colors[i])
        b.roof("ferris_cabin_roof", 0.36, 0.13, 0.32, (0, 0.13, 0), WHITE, parent=cabin)
        b.anim_orbit(cabin, (x, cy, z), 1.28, 24.0, a_deg, y_off=-0.16)
    for sx in (-0.85, 0.85):
        b.box("ferris_leg", (0.11, 1.95, 0.11), (x + sx * 0.55, y + 0.82, z), TEAL, rot=(0, 0, -sx * 24))
    b.box("ferris_base", (2.0, 0.14, 0.70), (x, y + 0.07, z), "#EFE3C8")
    b.sign("sign_ferris", "樂園", 0.72, 0.34, (x, y + 0.42, z + 0.38), "#E85D3F", border=WHITE)

def lighthouse(b, pos):
    """燈塔：燈室 pivot 帶半透明光束繞 Y 掃射（ambient 動畫 9s/圈）。"""
    x, y, z = pos
    for i, c in enumerate([WHITE, RED, WHITE, RED]):
        b.cyl("lighthouse_band", 0.30 - i * 0.035, 0.42, (x, y + 0.21 + i * 0.42, z), c, seg=20,
              r2=0.265 - i * 0.035)
    b.cyl("lighthouse_gallery", 0.30, 0.08, (x, y + 1.72, z), DARK, seg=20)
    b.cyl("lighthouse_lamp", 0.19, 0.30, (x, y + 1.91, z), SUNNY, seg=16)
    b.cyl("lighthouse_roof", 0.30, 0.34, (x, y + 2.23, z), RED, seg=16, r2=0.02)
    lamp = b.sphere("lighthouse_light", 0.10, (x, y + 1.91, z), "#FFF3B0")
    light_beam(b, (0.85, 0, 0), 1.7, parent=lamp)
    light_beam(b, (-0.85, 0, 0), 1.7, parent=lamp)
    b.anim_rotate(lamp, "y", 9.0)

def windmill(b, pos):
    """風車：葉片組繞 Z 旋轉（ambient 動畫 7s/圈）。"""
    x, y, z = pos
    b.cyl("windmill_body", 0.34, 1.05, (x, y + 0.525, z), CREAM, seg=18, r2=0.24)
    b.cyl("windmill_roof", 0.36, 0.42, (x, y + 1.26, z), CORAL, seg=18, r2=0.03)
    b.box("windmill_door", (0.20, 0.34, 0.04), (x, y + 0.17, z + 0.32), DWOOD)
    hub = b.sphere("windmill_hub", 0.09, (x, y + 1.18, z + 0.36), GOLD)
    for i in range(4):
        a = math.radians(i * 90 + 45)
        b.box("windmill_blade", (0.15, 0.60, 0.03),
              (0.40 * math.cos(a), 0.40 * math.sin(a), -0.02), CREAM,
              rot=(0, 0, i * 90 + 45), parent=hub)
    b.anim_rotate(hub, "z", 7.0)

def carousel(b, pos):
    """旋轉木馬：轉盤+木馬繞 Y 旋轉（ambient 動畫 10s/圈）。"""
    x, y, z = pos
    b.cyl("carousel_base", 0.62, 0.10, (x, y + 0.05, z), "#E85D3F", seg=28)
    b.cyl("carousel_pole", 0.07, 0.95, (x, y + 0.55, z), GOLD, seg=14)
    disc = trimesh.creation.cylinder(radius=0.55, height=0.06, sections=28)
    disc.apply_transform(trimesh.transformations.rotation_matrix(math.radians(90), [1, 0, 0]))
    rotor = b.add(b._colored(disc, CREAM), "carousel_disc", (x, y + 0.16, z))
    horse_colors = [PINK, SKY, SUNNY, MINT]
    for i in range(4):
        a = math.radians(i * 90 + 30)
        hx, hz = 0.40 * math.cos(a), 0.40 * math.sin(a)
        b.cyl("carousel_horse_pole", 0.018, 0.62, (hx, 0.34, hz), GREY, seg=8, parent=rotor)
        b.box("carousel_horse", (0.30, 0.16, 0.13), (hx, 0.38, hz), horse_colors[i],
              rot=(0, -math.degrees(a), 0), parent=rotor)
        b.box("carousel_horse_head", (0.12, 0.18, 0.11),
              (hx + 0.16 * math.sin(a), 0.50, hz + 0.16 * math.cos(a)), horse_colors[i],
              rot=(0, -math.degrees(a), 0), parent=rotor)
    b.anim_rotate(rotor, "y", 10.0)
    b.cyl("carousel_roof", 0.72, 0.42, (x, y + 1.24, z), "#E85D3F", seg=28, r2=0.06)
    b.sphere("carousel_top", 0.09, (x, y + 1.52, z), GOLD)
    for i in range(8):
        a = math.radians(i * 45)
        b.sphere("carousel_bulb", 0.045, (x + 0.68 * math.cos(a), y + 1.06, z + 0.68 * math.sin(a)), SUNNY)

def toy_boat(b, pos, rot_y=0):
    x, y, z = pos
    hull = b.prism("boat_hull", [(-0.55, 0.22), (0.55, 0.22), (0.38, -0.12), (-0.38, -0.12)],
                   0.42, (x, y + 0.16, z), CORAL, rot=(0, rot_y, 0))
    b.box("boat_deck", (0.95, 0.06, 0.38), (0, 0.24, 0), CREAM, parent=hull)
    b.cyl("boat_mast", 0.03, 0.95, (0, 0.72, 0), DWOOD, seg=8, parent=hull)
    b.prism("boat_sail", [(0, 0), (0, 0.78), (0.52, 0.06)], 0.03, (0.03, 0.32, 0), WHITE, parent=hull)
    b.prism("boat_sail2", [(0, 0), (0, 0.62), (-0.40, 0.06)], 0.03, (-0.03, 0.36, 0), SKY, parent=hull)
    flag = b.box("boat_flag", (0.20, 0.11, 0.02), (0.11, 1.16, 0), SUNNY, parent=hull)
    b.anim_bob(hull, (x, y + 0.16, z), 0.05, 3.4)
    b.anim_sway(hull, "z", 3.0, 3.4, phase=0.25, base_euler=(0, rot_y, 0))

def board_scene():
    b = B()
    # 水域 / 沙岸 / 草地島（高低差底座）
    b.prism("water", rounded_rect_pts(19.6, 13.8, 2.2), 0.30, (0, -0.20, 0), WATER, rot=(-90, 0, 0))
    b.prism("water_shallow", rounded_rect_pts(18.4, 12.6, 1.9), 0.22, (0, -0.10, 0), "#35AEE0", rot=(-90, 0, 0))
    b.prism("sand_shore", rounded_rect_pts(17.7, 12.0, 1.6), 0.30, (0, -0.02, 0), SAND, rot=(-90, 0, 0))
    b.prism("island", rounded_rect_pts(17.0, 11.4, 1.4), 0.34, (0, 0.02, 0), GRASS, rot=(-90, 0, 0))
    TOP = 0.19  # 島面高度
    # 地區色塊
    districts = [
        ((-4.5, 3.95), (6.6, 2.3), "#F0B96E"),   # 商業街（前左）
        ((4.7, 3.65), (5.8, 2.7), "#8FC4EC"),    # 現代城市（前右）
        ((6.55, -0.4), (2.3, 5.6), "#9DB9E4"),   # 城市東側
        ((4.7, -3.75), (6.2, 2.3), "#BE9BE4"),   # 文化藝術（後右）
        ((-4.6, -3.65), (6.6, 2.4), "#F29BB8"),  # 娛樂觀光（後左）
        ((-5.6, -0.1), (3.4, 4.6), "#7CD2DA"),   # 海濱（左側）
        ((1.3, 1.05), (5.2, 3.0), "#AED97E"),    # 農業（中央）
        ((-1.9, -1.55), (4.6, 2.6), "#8CCFA8"),  # 海濱支線
    ]
    for i, ((cx, cz), (w, d), c) in enumerate(districts):
        b.prism("district", rounded_rect_pts(w, d, 0.55), 0.045,
                (cx, TOP + 0.012 + i * 0.004, cz), c, rot=(-90, 0, 0))
    # 道路（沿 NEXT_EDGES）+ 虛線 + 方向箭頭
    for src, dsts in enumerate(NEXT_EDGES):
        ax, az = TILE_POS[src]
        for dst in dsts:
            bx, bz = TILE_POS[dst]
            mx, mz = (ax + bx) / 2, (az + bz) / 2
            length = math.hypot(bx - ax, bz - az)
            ang = math.degrees(math.atan2(bx - ax, bz - az))
            b.box("road_edge", (0.80, 0.045, length + 0.30), (mx, TOP + 0.045, mz), WHITE, rot=(0, ang, 0))
            b.box("road", (0.66, 0.055, length + 0.30), (mx, TOP + 0.055, mz), "#E0C184", rot=(0, ang, 0))
            steps = max(2, int(length / 0.42))
            for s_i in range(1, steps):
                t = s_i / steps
                b.box("road_dash", (0.09, 0.02, 0.20),
                      (ax + (bx - ax) * t, TOP + 0.09, az + (bz - az) * t),
                      CORAL if s_i % 2 else TEAL, rot=(0, ang, 0))
            t = 0.60
            arrow_b = B()
            arrow_b.prism("road_arrow", [(-0.17, -0.14), (0.17, -0.14), (0, 0.22)], 0.03,
                          (0, 0, 0), "#E85D3F")
            # 三角尖端 +Y -> 平放後指向 -Z，再以 Y 軸旋轉對齊路線方向
            M = (trimesh.transformations.translation_matrix(
                    [ax + (bx - ax) * t, TOP + 0.095, az + (bz - az) * t])
                 @ trimesh.transformations.euler_matrix(0, math.radians(ang + 180), 0, 'sxyz')
                 @ trimesh.transformations.euler_matrix(math.radians(-90), 0, 0, 'sxyz'))
            for node_name in arrow_b.scene.graph.nodes_geometry:
                T, geom_name = arrow_b.scene.graph[node_name]
                b.add_matrix(arrow_b.scene.geometry[geom_name], "road_arrow", M @ T)
    # 格子
    house_cycle = [house_lv1, house_lv2, house_lv1, house_lv3, house_lv2]
    house_variants = [None, "seaside", "city", "farm"]
    land_i = 0
    for i, (name, typ, price, color) in enumerate(TILE_DEFS):
        x, z = TILE_POS[i]
        fork = len(NEXT_EDGES[i]) > 1
        size = 1.34 if fork else 1.22
        b.box("tile_border", (size + 0.10, 0.10, size + 0.10), (x, TOP + 0.05, z), WHITE)
        b.box("tile", (size, 0.13, size), (x, TOP + 0.065, z), color)
        b.plane_tex("tile_face", size - 0.06, size - 0.06, (x, TOP + 0.135, z),
                    tile_face(name, typ, price, color), rot=(-90, 0, 0))
        if fork:  # 分岔標記：雙箭頭小旗
            b.cyl("fork_pole", 0.025, 0.55, (x + 0.52, TOP + 0.28, z - 0.52), DWOOD, seg=8)
            b.sign("fork_sign", "分岔", 0.52, 0.26, (x + 0.52, TOP + 0.62, z - 0.52), SUNNY,
                   fg="#7A4E00", border=WHITE)
        # 格上小道具（北側角落，不擋角色）
        # 示意小屋/卡片置於格後角（v2 本體為格上尺寸，此處縮小示意以保留格面名稱；
        # 正式上格請用獨立 GLB scale=1 放格中心，見 README）
        px, pz = x + (0.32 if x <= 0 else -0.32), z - 0.34
        if typ == "land":
            hb = house_cycle[land_i % len(house_cycle)](
                variant=house_variants[land_i % len(house_variants)])
            land_i += 1
            b.merge_scene(hb, "tile_house", (px, TOP + 0.10, pz), scale=0.52)
        elif typ == "event":
            cb = card("chance" if i % 2 else "fate")
            b.merge_scene(cb, "tile_card", (px, TOP + 0.10, pz), scale=0.50, rot_y=18)
        elif typ == "tax":
            money_bag(b, (px, TOP + 0.10, pz), 0.85)
        elif typ == "airport":
            toy_plane(b, (px, TOP + 0.10, pz), rot_y=32, s=0.42)
        elif typ == "jail":
            for j in range(4):
                b.cyl("jail_bar", 0.018, 0.46, (px - 0.15 + j * 0.10, TOP + 0.33, pz), DARK, seg=8)
            b.box("jail_rail", (0.44, 0.05, 0.04), (px, TOP + 0.56, pz), DARK)
            b.sphere("jail_ball", 0.10, (px + 0.05, TOP + 0.20, pz + 0.16), DARK)
        elif typ == "rest":
            b.tree((px, TOP + 0.10, pz), scale=0.62, kind="fat")
            b.box("bench", (0.44, 0.06, 0.18), (x - 0.30, TOP + 0.22, z - 0.42), WOOD)
            b.box("bench_back", (0.44, 0.20, 0.04), (x - 0.30, TOP + 0.34, z - 0.52), WOOD)
    # 起點拱門
    sx, sz = TILE_POS[0]
    for dx in (-0.62, 0.62):
        b.cyl("start_pillar", 0.09, 1.05, (sx + dx, TOP + 0.525, sz - 0.55), CORAL, seg=14)
        b.sphere("start_ball", 0.13, (sx + dx, TOP + 1.12, sz - 0.55), SUNNY)
    b.box("start_beam", (1.55, 0.16, 0.14), (sx, TOP + 1.02, sz - 0.55), TEAL)
    b.sign("sign_start", "起點 START", 1.30, 0.38, (sx, TOP + 1.02, sz - 0.46), CORAL, border=WHITE)
    for i, c in enumerate([SUNNY, PINK, SKY, MINT]):
        b.prism("start_flag", [(-0.10, 0), (0.10, 0), (0, -0.18)], 0.02,
                (sx - 0.45 + i * 0.30, TOP + 0.92, sz - 0.46), c)
    _board_decor(b, TOP)
    return b

def _board_decor(b, TOP):
    y = TOP
    # --- 商業街（前左）：市集攤 + 低層商店（不擋前排格） ---
    mini_stall(b, (-7.65, y, 4.85), CORAL, rot_y=22)
    mini_stall(b, (-6.75, y, 5.30), TEAL, rot_y=-8)
    b.kenney(COM + "building-c.glb", (-1.15, y, 5.30), scale=0.50, variant="sunny", name="shop")
    b.kenney(COM + "building-a.glb", (-8.0, y, 3.55), scale=0.58, variant="pink", name="shop")
    for lx in (-6.4, -4.7, -3.0):
        b.cyl("lantern_pole", 0.025, 0.85, (lx, y + 0.425, 5.35), DWOOD, seg=8)
        b.sphere("lantern", 0.11, (lx, y + 0.92, 5.35), CORAL, scale=(1, 0.85, 1))
    # 商業街燈串（兩排小燈泡，夜市感）
    for row_z, phase in [(5.02, 0), (4.68, 1)]:
        for i in range(14):
            lx = -7.6 + i * 0.42
            ly = y + 1.02 - 0.10 * abs(math.sin(i * math.pi / 3.5))
            b.sphere("string_light", 0.045, (lx, ly, row_z),
                     [SUNNY, CORAL, PINK, TEAL][(i + phase) % 4])
    mini_stall(b, (-2.05, y, 5.15), SUNNY, rot_y=10)
    for i, c in enumerate([RED, SUNNY, TEAL, PINK]):  # 市集貨箱
        b.box("market_crate", (0.30, 0.24, 0.30), (-5.55 + i * 0.36, y + 0.12, 5.28), WOOD)
        b.sphere("market_goods", 0.10, (-5.55 + i * 0.36, y + 0.30, 5.28), c)
    # --- 現代城市（前右 + 東側 + 後右高樓） ---
    b.kenney(COM + "building-skyscraper-a.glb", (7.55, y, -4.55), scale=0.72, variant="sky", name="tower")
    b.kenney(COM + "building-skyscraper-c.glb", (6.35, y, -5.05), scale=0.62, variant="teal", name="tower")
    b.kenney(COM + "building-m.glb", (7.75, y, -2.9), scale=0.66, variant="pink", name="tower")
    b.kenney(COM + "building-f.glb", (7.85, y, 3.1), scale=0.72, variant="sky", name="city_bldg")
    b.kenney(COM + "building-g.glb", (7.85, y, 1.55), scale=0.72, variant="coral", name="city_bldg")
    b.kenney(COM + "building-b.glb", (5.9, y, 5.15), scale=0.66, variant="teal", name="city_bldg")
    b.kenney(COM + "building-d.glb", (7.35, y, 5.0), scale=0.66, variant="sunny", name="city_bldg")
    toy_car(b, (4.35, y + 0.02, 5.25), SKY, s=1.15)
    toy_car(b, (2.95, y + 0.02, 5.30), CORAL, s=1.15)
    b.kenney(ROAD + "traffic-light.glb", (5.15, y, 5.35), scale=1.5, name="traffic")
    for i in range(5):  # 斑馬線
        b.box("crosswalk", (0.16, 0.02, 0.62), (3.55 + i * 0.30, y + 0.03, 5.28), WHITE)
    b.box("billboard_post", (0.09, 0.85, 0.09), (7.95, y + 0.42, 4.35), GREY)
    b.sign("billboard", "Richman", 1.25, 0.46, (7.95, y + 1.12, 4.35), "#1E7FB8",
           fg=SUNNY, border=WHITE, rot=(0, -18, 0))
    b.box("bus_stop_roof", (0.85, 0.05, 0.36), (1.95, y + 0.62, 5.32), TEAL)
    for dx in (-0.38, 0.38):
        b.cyl("bus_stop_pole", 0.025, 0.62, (1.95 + dx, y + 0.31, 5.42), GREY, seg=8)
    b.box("bus_stop_bench", (0.70, 0.05, 0.20), (1.95, y + 0.24, 5.38), WOOD)
    # --- 文化藝術（後右）：博物館 + 石柱 + 旗幟 ---
    b.kenney(COM + "building-k.glb", (3.35, y, -5.10), scale=0.72, variant="lav", name="museum")
    b.prism("museum_pediment", [(-0.62, 0), (0.62, 0), (0, 0.30)], 0.18, (3.35, y + 1.12, -4.62), CREAM)
    for dx in (-0.45, -0.15, 0.15, 0.45):
        b.cyl("museum_column", 0.05, 0.68, (3.35 + dx, y + 0.34, -4.62), WHITE, seg=12)
    b.sign("sign_museum", "博物館", 0.92, 0.32, (3.35, y + 0.92, -4.58), "#7B61C9", border=WHITE)
    b.kenney(NAT + "statue_column.glb", (1.85, y, -4.95), scale=1.05, name="statue")
    b.kenney(NAT + "statue_obelisk.glb", (4.85, y, -4.95), scale=1.05, name="statue")
    for i, c in enumerate([CORAL, SUNNY, TEAL, PINK]):
        fx = 0.55 + i * 0.55
        b.cyl("banner_pole", 0.022, 1.05, (fx, y + 0.525, -5.25), GREY, seg=8)
        banner = b.box("banner", (0.30, 0.52, 0.03), (fx + 0.17, y + 0.78, -5.25), c)
        b.anim_sway(banner, "z", 6.0, 2.6, phase=i * 0.22)
    for hx in (2.35, 4.35):  # 博物館前樹籬 + 花壇
        b.box("hedge", (0.85, 0.26, 0.30), (hx, y + 0.13, -4.35), DGRASS)
        for i, c in enumerate([PINK, WHITE, SUNNY]):
            b.sphere("hedge_flower", 0.06, (hx - 0.28 + i * 0.28, y + 0.30, -4.35), c)
    # --- 娛樂觀光（後左）：摩天輪 + 馬戲帳 + 氣球 ---
    ferris_wheel(b, (-6.55, y, -4.85))
    b.kenney(NAT + "tent_detailedOpen.glb", (-4.35, y, -5.05), scale=1.35, name="tent")
    carousel(b, (-2.55, y, -4.90))
    for i, c in enumerate([CORAL, SKY, SUNNY]):
        bx = -3.55 + i * 0.32
        b.cyl("balloon_string", 0.008, 0.75, (bx, y + 0.55, -4.30), GREY, seg=6)
        balloon = b.sphere("balloon", 0.16, (bx, y + 1.08, -4.30), c, scale=(1, 1.18, 1))
        b.anim_bob(balloon, (bx, y + 1.08, -4.30), 0.07, 3.0, phase=i * 0.3)
    # --- 海濱（左側）：燈塔 + 棕櫚 + 沙灘傘 + 小船 ---
    lighthouse(b, (-8.05, y - 0.05, 1.15))
    b.tree((-7.95, y, -0.55), scale=0.80, kind="palm")
    b.tree((-7.85, y, -2.15), scale=0.68, kind="palm_short")
    b.tree((-4.55, y, -1.55), scale=0.60, kind="palm_short")
    b.kenney(COM + "detail-parasol-a.glb", (-7.75, y, 2.75), scale=1.05, variant="coral", name="parasol")
    # 海濱木棧道 + 衝浪板 + 救生圈
    for i in range(5):
        b.box("pier_plank", (0.34, 0.05, 0.62), (-8.55 + i * 0.02, y - 0.02, 0.55 - i * 0.34), WOOD)
    for i, c in enumerate([CORAL, TEAL, SUNNY]):
        b.box("surfboard", (0.20, 0.72, 0.035), (-7.55 + i * 0.30, y + 0.34, -3.05), c,
              rot=(-14, i * 8 - 8, 0))
    b.torus("life_ring", 0.17, 0.055, (-7.95, y + 0.55, 2.05), WHITE, rot=(0, 24, 0))
    b.cyl("life_ring_pole", 0.025, 0.60, (-7.95, y + 0.30, 2.05), DWOOD, seg=8)
    b.sphere("beach_ball", 0.15, (-7.45, y + 0.15, 3.25), PINK)
    b.sphere("beach_ball", 0.12, (-7.80, y + 0.12, 3.55), SKY)
    toy_boat(b, (9.05, -0.02, 2.45), rot_y=-30)
    b.kenney(NAT + "canoe.glb", (-8.75, -0.02, -1.4), rot_y=28, scale=1.15, name="canoe")
    # --- 農業（中央）：穀倉 + 風車 + 作物 + 圍欄 ---
    b.kenney(SUB + "building-type-g.glb", (4.55, y, 1.35), scale=0.72, variant="coral", name="barn")
    b.cyl("silo", 0.19, 0.80, (5.40, y + 0.40, 0.95), LGREY, seg=18)
    b.cyl("silo_roof", 0.22, 0.20, (5.40, y + 0.90, 0.95), CORAL, seg=18, r2=0.03)
    windmill(b, (-5.15, y, 2.35))
    for i in range(5):
        b.kenney(NAT + "crops_cornStageD.glb", (0.55 + i * 0.48, y, 2.75), scale=0.52, name="corn")
        b.kenney(NAT + "crops_wheatStageB.glb", (0.55 + i * 0.48, y, 2.32), scale=0.62, name="wheat")
    for i, f in enumerate(["crop_pumpkin.glb", "crop_melon.glb", "crop_carrot.glb", "crop_turnip.glb"]):
        b.kenney(NAT + f, (2.85 + i * 0.52, y, 2.72), scale=0.85, name="crop")
    b.kenney(NAT + "fence_simple.glb", (1.35, y, 3.05), scale=1.6, name="fence")
    b.kenney(NAT + "fence_simple.glb", (2.95, y, 3.05), scale=1.6, name="fence")
    # 稻草人 + 乾草捆 + 向日葵
    b.cyl("scarecrow_pole", 0.03, 0.95, (4.05, y + 0.475, 2.55), DWOOD, seg=8)
    b.box("scarecrow_arms", (0.72, 0.05, 0.05), (4.05, y + 0.78, 2.55), DWOOD)
    b.box("scarecrow_shirt", (0.34, 0.42, 0.14), (4.05, y + 0.62, 2.55), SKY)
    b.sphere("scarecrow_head", 0.13, (4.05, y + 1.02, 2.55), SAND)
    b.cyl("scarecrow_hat", 0.20, 0.05, (4.05, y + 1.13, 2.55), SUNNY, seg=16)
    for hx, hz in [(3.35, 1.85), (3.75, 1.70)]:
        b.cyl("hay_bale", 0.20, 0.34, (hx, y + 0.20, hz), "#E8C84D", axis="x", seg=18)
    for i in range(4):
        sx = 0.35 + i * 0.42
        b.cyl("sunflower_stem", 0.018, 0.55, (sx, y + 0.275, 1.78), DGRASS, seg=8)
        b.cyl("sunflower", 0.11, 0.04, (sx, y + 0.60, 1.78), SUNNY, axis="z", seg=16)
        b.cyl("sunflower_core", 0.055, 0.05, (sx, y + 0.60, 1.79), DWOOD, axis="z", seg=12)
    # 中央噴泉 + 花園
    fx, fz = -1.05, 0.15
    b.cyl("fountain_basin", 0.46, 0.18, (fx, y + 0.09, fz), LGREY, seg=28)
    b.cyl("fountain_water", 0.38, 0.05, (fx, y + 0.19, fz), WATER, seg=28)
    b.cyl("fountain_pole", 0.07, 0.42, (fx, y + 0.36, fz), LGREY, seg=12)
    b.cyl("fountain_top", 0.20, 0.07, (fx, y + 0.58, fz), LGREY, seg=20)
    drop = b.sphere("fountain_drop", 0.09, (fx, y + 0.72, fz), SKY)
    for i in range(6):  # 旋轉水花（掛在水滴 pivot 下繞 Y 轉）
        a = math.radians(i * 60)
        b.sphere("fountain_spray", 0.045,
                 (0.30 * math.cos(a), -0.22, 0.30 * math.sin(a)), "#7CD2F2", parent=drop)
    b.anim_rotate(drop, "y", 3.2)
    for i, c in enumerate([PINK, SUNNY, CORAL, LAV, WHITE, TEAL]):
        a = math.radians(i * 60 + 20)
        b.sphere("garden_flower", 0.075, (fx + 0.68 * math.cos(a), y + 0.10, fz + 0.68 * math.sin(a)), c)
        b.sphere("garden_bush", 0.11, (fx + 0.85 * math.cos(a + 0.5), y + 0.09, fz + 0.85 * math.sin(a + 0.5)), DGRASS)
    # 後排山丘 + 松樹（高低差）
    for hx, hz, hr in [(-1.2, -5.35, 1.15), (0.15, -5.5, 0.85), (-8.0, -4.6, 0.95)]:
        b.sphere("hill", hr, (hx, y - hr * 0.55, hz), DGRASS, scale=(1, 0.62, 1))
        b.tree((hx, y + hr * 0.38, hz), scale=0.62, kind="pine")
    # 路燈 + 樹木散布（避開格子中心）
    for lx, lz in [(-5.4, 3.0), (-2.2, 4.95), (2.2, 4.95), (5.6, 2.6), (7.45, -0.6),
                   (5.5, -2.55), (2.2, -4.7), (-2.4, -4.65), (-5.5, -2.5), (-7.55, 0.35),
                   (4.15, 0.15), (-4.35, 1.15)]:
        b.lamp((lx, y, lz), rot_y=180 if lz > 0 else 0, scale=1.15)
    for tx, tz, kind, sc in [(-7.9, 3.9, "oak", 0.72), (-1.15, 5.2, "fat", 0.66),
                             (1.15, 5.25, "oak", 0.70), (6.9, 4.35, "fat", 0.62),
                             (-7.95, -3.3, "oak", 0.70), (0.35, -5.15, "fat", 0.60),
                             (5.65, -5.15, "oak", 0.66), (-4.9, 0.95, "oak", 0.58),
                             (3.95, -1.75, "fat", 0.58), (-2.85, -2.75, "oak", 0.56)]:
        b.tree((tx, y, tz), scale=sc, kind=kind)
    # 中央右公園：池塘 + 樹 + 長椅（填補空地）
    b.cyl("pond", 0.85, 0.07, (4.55, y + 0.035, -1.65), WATER, seg=32)
    b.cyl("pond_rim", 0.95, 0.045, (4.55, y + 0.022, -1.65), SAND, seg=32)
    b.sphere("pond_rock", 0.16, (3.85, y + 0.10, -1.15), GREY, scale=(1.2, 0.7, 1))
    b.tree((5.65, y, -2.25), scale=0.72, kind="oak")
    b.tree((3.55, y, -2.35), scale=0.64, kind="fat")
    b.box("park_bench", (0.55, 0.07, 0.22), (4.55, y + 0.20, -0.62), WOOD)
    b.box("park_bench_back", (0.55, 0.24, 0.05), (4.55, y + 0.34, -0.74), WOOD)
    for i, c in enumerate([PINK, SUNNY, CORAL, LAV]):
        b.sphere("park_flower", 0.08, (3.75 + i * 0.42, y + 0.09, -0.55), c)
    # 中央左花園
    b.cyl("garden_ring", 0.62, 0.06, (-4.85, y + 0.03, -2.55), "#F7B8CC", seg=28)
    for i, c in enumerate([CORAL, SUNNY, PINK, WHITE, LAV, TEAL]):
        a = math.radians(i * 60)
        b.sphere("garden_bloom", 0.10, (-4.85 + 0.42 * math.cos(a), y + 0.13, -2.55 + 0.42 * math.sin(a)), c)
    b.tree((-4.85, y, -2.55), scale=0.58, kind="fat")
    # 地區指示牌
    for label, (gx, gz), gc in [("商業街", (-4.45, 5.48), CORAL), ("現代城市", (4.65, 5.48), SKY),
                                ("文化藝術", (1.05, -5.48), "#7B61C9"), ("娛樂觀光", (-2.35, -5.48), PINK),
                                ("海濱", (-8.18, -1.25), TEAL), ("農業", (1.55, 3.22), DGRASS)]:
        b.cyl("district_sign_pole", 0.03, 0.55, (gx, y + 0.275, gz), DWOOD, seg=8)
        b.sign("district_sign", label, 1.18, 0.40, (gx, y + 0.70, gz), gc, border=WHITE, rot=(-30, 0, 0))
    # 雲朵（後方高處不擋格，左右漂移 ambient 動畫）
    for ci, (cx, cy, cz, cs) in enumerate([(-6.8, 4.15, -6.2, 1.0), (5.8, 4.5, -6.4, 1.2),
                                           (0.4, 4.8, -6.8, 0.9), (-2.6, 5.1, -7.0, 0.8)]):
        cloud = b.sphere("cloud", 0.58 * cs, (cx, cy, cz), WHITE, scale=(1.25, 0.62, 1))
        for dx, r in [(-0.55, 0.42), (0.58, 0.44)]:
            b.sphere("cloud_puff", r * cs, (dx * cs, -0.04, 0), WHITE,
                     scale=(1.25, 0.62, 1), parent=cloud)
        b.anim_bob(cloud, (cx, cy, cz), 0.85, 26.0, axis="x", phase=ci * 0.27)

def build_all():
    house_lv1().export("house_lv1.glb")
    house_lv2().export("house_lv2.glb")
    house_lv3().export("house_lv3.glb")
    for variant in ("seaside", "city", "farm"):  # 地區風格變體（配色+道具）
        house_lv1(variant).export(f"house_lv1_{variant}.glb")
        house_lv2(variant).export(f"house_lv2_{variant}.glb")
        house_lv3(variant).export(f"house_lv3_{variant}.glb")
    facility_bank().export("facility_bank.glb")
    facility_hospital().export("facility_hospital.glb")
    facility_prison().export("facility_prison.glb")
    facility_island().export("facility_island.glb")
    facility_airport().export("facility_airport.glb")
    facility_merchant().export("facility_merchant.glb")
    card("chance").export("card_chance.glb")
    card("fate").export("card_fate.glb")
    board_scene().export("board_scene.glb")

if __name__ == "__main__":
    import sys
    if "--no-board" in sys.argv:
        house_lv1().export("house_lv1.glb"); house_lv2().export("house_lv2.glb"); house_lv3().export("house_lv3.glb")
        for variant in ("seaside", "city", "farm"):
            house_lv1(variant).export(f"house_lv1_{variant}.glb")
            house_lv2(variant).export(f"house_lv2_{variant}.glb")
            house_lv3(variant).export(f"house_lv3_{variant}.glb")
        facility_bank().export("facility_bank.glb"); facility_hospital().export("facility_hospital.glb")
        facility_prison().export("facility_prison.glb"); facility_island().export("facility_island.glb")
        facility_airport().export("facility_airport.glb"); facility_merchant().export("facility_merchant.glb")
        card("chance").export("card_chance.glb"); card("fate").export("card_fate.glb")
    else:
        build_all()
