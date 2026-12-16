#!/usr/bin/env python3
"""Richman 超大地圖 v3 建置腳本（免費 CC0：Kenney + 程序化）。

規格（與遊戲端整合約定）：
- TILE_POS_V3 = board.gd TILE_POS 每座標 x2.6（32 格分岔封閉邏輯/格名/價格/類型不變）。
- 每格格面 plate 3.0x3.0、頂面 y=0.55；格面貼圖 1024px（名稱在前緣、價格牌、圖示、地區色帶）。
- 角色站格前半部（格中心 z+0.55，models_richman scale 0.92）、房屋放後半部
  （z-0.72，房屋 GLB scale 1.65，佔地約 1.8）；裝飾避開格面中央與前半部。
- 輸出 assets_board/board_scene_v3.glb（ambient 循環動畫：摩天輪/旋轉木馬/風車/
  燈塔光束/雲/噴泉/旗幟/氣球/船/水紋），不覆蓋 v2 資產。
- 設施/房屋沿用既有 GLB，遊戲端以 scale 放大（見 README_ASSETS.md v3 段落）。

建置：~/workspace/.venv-3d/bin/python tools/build_board_v3.py
底層 Builder / Kenney 載入 / 動畫注入沿用 assets_board/build_board_assets.py（v2）。
"""
import math, os, sys, random
import numpy as np
import trimesh
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "assets_board"))
import build_board_assets as v2

B, C = v2.B, v2.C
COM, SUB, ROAD, NAT = v2.COM, v2.SUB, v2.ROAD, v2.NAT
CREAM, CORAL, TEAL, SKY, SUNNY, MINT, PINK, LAV = v2.CREAM, v2.CORAL, v2.TEAL, v2.SKY, v2.SUNNY, v2.MINT, v2.PINK, v2.LAV
WOOD, DWOOD, DARK, WHITE, GRASS, DGRASS, SAND, WATER = v2.WOOD, v2.DWOOD, v2.DARK, v2.WHITE, v2.GRASS, v2.DGRASS, v2.SAND, v2.WATER
GOLD, RED, GREY, LGREY = v2.GOLD, v2.RED, v2.GREY, v2.LGREY
FONT = v2.FONT
rng = random.Random(20261216)

SCALE = 2.6
TILE_DEFS = v2.TILE_DEFS
TILE_POS_V3 = [(x * SCALE, z * SCALE) for x, z in v2.TILE_POS]
NEXT_EDGES = v2.NEXT_EDGES
PLATE_TOP = 0.55
GROUND = 0.18  # 島面高度

# ---------------------------------------------------------------- Builder 擴充
class B3(B):
    def sphere(self, name, r, pos, color, scale=(1, 1, 1), rot=(0, 0, 0), parent=None):
        m = trimesh.creation.icosphere(subdivisions=2, radius=r)
        return self.add(self._colored(m, color), name, pos, rot, scale, parent=parent)

    def ball(self, name, r, pos, color, scale=(1, 1, 1), parent=None):
        m = trimesh.creation.icosphere(subdivisions=1, radius=r)
        return self.add(self._colored(m, color), name, pos, (0, 0, 0), scale, parent=parent)

    def anim_scale(self, node, base, amp, duration, phase=0.0):
        steps = 16
        times = [duration * i / steps for i in range(steps + 1)]
        values = []
        for i in range(steps + 1):
            f = 1.0 + amp * (0.5 + 0.5 * math.sin(2 * math.pi * (i / steps + phase)))
            values.append([base[0] * f, base[1], base[2] * f])
        self.anims.append({"node": node, "path": "scale", "times": times, "values": values})
        return self

    def tube(self, name, p1, p2, r, color, seg=8):
        """兩點之間的圓柱（燈串線/旗繩/鳥翼）。"""
        p1, p2 = np.array(p1, float), np.array(p2, float)
        d = p2 - p1
        length = np.linalg.norm(d)
        if length < 1e-6:
            return None
        m = trimesh.creation.cylinder(radius=r, height=length, sections=seg)
        axis = np.cross([0, 0, 1], d / length)
        if np.linalg.norm(axis) < 1e-6:
            R = np.eye(4)
        else:
            ang = math.acos(np.clip(np.dot([0, 0, 1], d / length), -1, 1))
            R = trimesh.transformations.rotation_matrix(ang, axis)
        M = trimesh.transformations.translation_matrix((p1 + p2) / 2) @ R
        self.n += 1
        self.scene.add_geometry(self._colored(m, color), transform=M,
                                node_name=f"{name}_{self.n}")
        return self

def off(x, z, dx, dz, ry_deg):
    a = math.radians(ry_deg)
    return (x + dx * math.cos(a) + dz * math.sin(a),
            z - dx * math.sin(a) + dz * math.cos(a))

# ---------------------------------------------------------------- 程序化地面貼圖
def _noise(d, W, H, colors, n, rmin=2, rmax=7, seed=1):
    r = random.Random(seed)
    for _ in range(n):
        x, y = r.uniform(0, W), r.uniform(0, H)
        rad = r.uniform(rmin, rmax)
        d.ellipse([x - rad, y - rad * 0.6, x + rad, y + rad * 0.6],
                  fill=C(r.choice(colors)))

def ground_texture(kind, size=1024):
    """地面紋理：草紋/沙粒/磚縫/石板/柏油/田壟/木紋/水波（非純色塊）。"""
    W = H = size
    base = {"grass": "#3E9C34", "grass_light": "#4CA843", "sand": "#EDC66E",
            "plaza": "#DFC79C", "plaza_pink": "#EFC0AA", "stone": "#9FB0BE",
            "pave": "#93A5B4", "asphalt": "#4E5866", "soil": "#7E5228",
            "field": "#5F9C3A", "water": "#1288C8", "wood": "#A97645"}[kind]
    img = Image.new("RGBA", (W, H), C(base))
    d = ImageDraw.Draw(img)
    r = random.Random(hash(kind) & 0xffff)
    if kind in ("grass", "grass_light", "field"):
        _noise(d, W, H, ["#3B9431", "#55BE48", "#2F7F28", "#6CC95C"], 2600, 3, 10, 3)
        for _ in range(1600):  # 草葉短筆觸
            x, y = r.uniform(0, W), r.uniform(0, H)
            d.line([(x, y), (x + r.uniform(-4, 4), y - r.uniform(6, 13))],
                   fill=C(r.choice(["#2F7F28", "#67C758", "#3B9431"])), width=3)
        if kind == "field":
            for yy in range(0, H, 86):
                d.rectangle([0, yy, W, yy + 26], fill=C("#7A4E2A"))
                _noise(d, W, 26, ["#8A5A33", "#65401F"], 60, 2, 5, yy)
    elif kind == "sand":
        _noise(d, W, H, ["#E8BE62", "#F8DE9E", "#DDAF4E", "#FFF0C0"], 3200, 2, 6, 5)
        for i in range(9):  # 沙波紋
            yy = 60 + i * 112
            pts = [(x, yy + 16 * math.sin(x / 90.0 + i)) for x in range(0, W + 40, 40)]
            d.line(pts, fill=C("#E3B95C"), width=7)
    elif kind in ("plaza", "plaza_pink", "stone", "pave"):
        bw, bh = (128, 86) if kind != "stone" else (170, 128)
        tones = {"plaza": ["#E8D2A4", "#D9BE8C", "#F0DCB2", "#CFB27E"],
                 "plaza_pink": ["#F2C8B0", "#E6B294", "#F8D4BE", "#DEA888"],
                 "stone": ["#A9BAC8", "#93A6B6", "#B4C4D2", "#8699AA"],
                 "pave": ["#9DB0BE", "#879AAB", "#A9BAC6", "#7A8FA2"]}[kind]
        row = 0
        for yy in range(0, H, bh):
            shift = (bw // 2) if row % 2 else 0
            for xx in range(-bw, W + bw, bw):
                d.rectangle([xx + shift + 3, yy + 3, xx + shift + bw - 3, yy + bh - 3],
                            fill=C(r.choice(tones)))
            row += 1
        _noise(d, W, H, ["#00000022"], 0)  # noop keep rng order stable
        for _ in range(900):
            x, y = r.uniform(0, W), r.uniform(0, H)
            d.ellipse([x - 3, y - 2, x + 3, y + 2], fill=C(r.choice(tones)))
    elif kind == "asphalt":
        _noise(d, W, H, ["#4A525E", "#626B78", "#707A88", "#3E454F"], 4200, 2, 5, 7)
    elif kind == "soil":
        for yy in range(0, H, 92):
            d.rectangle([0, yy, W, yy + 92], fill=C("#8A5A33" if (yy // 92) % 2 else "#7A4E2A"))
            d.rectangle([0, yy + 62, W, yy + 92], fill=C("#65401F"))
        _noise(d, W, H, ["#9A6B42", "#5E3A1E", "#A97B4E"], 2400, 2, 7, 9)
    elif kind == "water":
        for i in range(26):
            yy = 24 + i * 40
            pts = [(x, yy + 10 * math.sin(x / 70.0 + i * 1.7)) for x in range(0, W + 40, 40)]
            d.line(pts, fill=C("#3FB2E6" if i % 2 else "#0E7FB8"), width=8)
        _noise(d, W, H, ["#7CD2F2", "#BDEBFF"], 500, 2, 6, 11)
    elif kind == "wood":
        for yy in range(0, H, 104):
            d.rectangle([0, yy + 3, W, yy + 101], fill=C(r.choice(["#B98555", "#A97645", "#C2905F"])))
            for _ in range(14):
                gy = yy + r.uniform(10, 94)
                d.line([(0, gy), (W, gy + r.uniform(-6, 6))], fill=C("#8A5A33"), width=3)
            d.ellipse([r.uniform(60, W - 60), yy + 40, r.uniform(0, 0) + 0, yy + 40], fill=C("#8A5A33"))
    return img

_TEX = {}
def tex(kind):
    if kind not in _TEX:
        _TEX[kind] = ground_texture(kind)
    return _TEX[kind]

def ground_patch(b, cx, cz, w, d, kind, top_y, rim):
    """地區平台：圓角基座 + 紋理頂面（高低差分區）。"""
    b.prism("district_base", v2.rounded_rect_pts(w, d, 1.1), top_y - 0.02,
            (cx, (top_y - 0.02) / 2 + 0.02, cz), rim, rot=(-90, 0, 0))
    b.plane_tex("district_top", w - 0.25, d - 0.25, (cx, top_y + 0.012, cz),
                tex(kind), rot=(-90, 0, 0))

# ---------------------------------------------------------------- 格面貼圖 1024
TYPE_LABEL = {"start": "START 起點", "event": "EVENT 事件", "tax": "TAX 稅金",
              "airport": "AIRPORT 機場", "rest": "REST 休息站", "jail": "JAIL 拘留所",
              "land": "LAND 地產"}
TYPE_GLYPH = {"start": "★", "event": "?", "tax": "$", "airport": "✈",
              "rest": "♥", "jail": "▦", "land": "◆"}

def tile_face_v3(name, typ, price, color):
    """1024 格面：後緣地區色帶+圖示徽章、中央浮水印圖示、
    名稱放大置於前緣（房屋站後半/角色站前半時名稱兩端仍可讀）、價格金牌。"""
    W = H = 1024
    img = Image.new("RGBA", (W, H), C(color))
    d = ImageDraw.Draw(img)
    dark = v2._shade(color, 0.58)
    # 外框 + 內底（奶油 + 細點紋理）
    d.rounded_rectangle([14, 14, W - 15, H - 15], radius=92, outline=dark, width=22)
    cc = C(color)
    tint = tuple(int(cc[k] * 0.22 + 255 * 0.78) for k in range(3)) + (255,)
    d.rounded_rectangle([58, 58, W - 59, H - 59], radius=72, fill=tint,
                        outline=C("#FFFFFF"), width=12)
    for i in range(-6, 14):  # 斜紋底紋（地區色淡紋）
        d.line([(i * 110, H), (i * 110 + 420, 220)], fill=tuple(
            int(cc[k] * 0.34 + 255 * 0.66) for k in range(3)) + (255,), width=26)
    r = random.Random(hash(name) & 0xffff)
    for _ in range(260):
        x, y = r.uniform(80, W - 80), r.uniform(80, H - 80)
        d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=C("#F3E3BC"))
    # 後緣（貼圖上方 = 格後方）地區色帶 + 類型標籤
    d.rounded_rectangle([58, 58, W - 59, 218], radius=72, fill=C(color))
    d.rectangle([58, 150, W - 59, 218], fill=C(color))
    d.rectangle([58, 206, W - 59, 222], fill=C(GOLD))
    f = ImageFont.truetype(FONT, 74)
    d.text((W / 2, 138), TYPE_LABEL[typ], font=f, fill=C("#FFFFFF"), anchor="mm",
           stroke_width=8, stroke_fill=dark)
    # 中央大圖示徽章（浮水印式，房屋未蓋時清楚、蓋屋後由房屋本身表意）
    glyph = TYPE_GLYPH[typ]
    d.ellipse([W/2 - 185, 252, W/2 + 185, 622], fill=C("#FFFFFF"), outline=C(color), width=18)
    d.ellipse([W/2 - 152, 285, W/2 + 152, 589], outline=C(GOLD), width=7)
    if typ == "land":  # 房屋圖示（屋頂/牆/門/窗）
        d.polygon([(W/2 - 150, 448), (W/2 + 150, 448), (W/2, 318)], fill=C(color), outline=dark)
        d.rectangle([W/2 - 112, 448, W/2 + 112, 568], fill=C("#FFF6DF"), outline=dark, width=10)
        d.rectangle([W/2 - 34, 478, W/2 + 34, 568], fill=C(color), outline=dark, width=8)
        for wx in (W/2 - 88, W/2 + 52):
            d.rectangle([wx, 478, wx + 40, 518], fill=C(SKY), outline=dark, width=7)
    else:
        fg = ImageFont.truetype(FONT, 300)
        d.text((W / 2, 442), glyph, font=fg, fill=C(color), anchor="mm",
               stroke_width=12, stroke_fill=dark)
    # 四角裝飾點
    for cx, cy in [(118, 278), (W - 118, 278), (118, 660), (W - 118, 660)]:
        d.ellipse([cx - 20, cy - 20, cx + 20, cy + 20], fill=C(color), outline=C(GOLD), width=5)
    # 名稱（前緣大字，深字白描邊）
    fs = 168 if len(name) <= 4 else (146 if len(name) <= 5 else 124)
    f = ImageFont.truetype(FONT, fs)
    while d.textlength(name, font=f) > W - 170 and fs > 60:
        fs -= 8
        f = ImageFont.truetype(FONT, fs)
    d.text((W / 2, 756), name, font=f, fill=C("#2B2721"), anchor="mm",
           stroke_width=10, stroke_fill=C("#FFFFFF"))
    # 價格金牌 / 特殊格說明牌
    label = f"${price}" if price else TYPE_LABEL[typ].split()[1]
    d.rounded_rectangle([W/2 - 230, 856, W/2 + 230, 972], radius=58,
                        fill=C("#8A5A00") if price else C(color),
                        outline=C(GOLD), width=8)
    fp = ImageFont.truetype(FONT, 96)
    d.text((W / 2, 916), label, font=fp, fill=C("#FFE9B8") if price else C("#FFFFFF"),
           anchor="mm", stroke_width=6, stroke_fill=C("#5E3A00") if price else dark)
    return img

# ---------------------------------------------------------------- 小道具 helpers
def tree(b, x, z, y=GROUND, scale=1.6, kind="oak"):
    b.tree((x, y, z), scale=scale, kind=kind)

def lamp(b, x, z, y=GROUND, ry=0, scale=2.6):
    b.lamp((x, y, z), rot_y=ry, scale=scale)
    # 燈泡光球（玩具風亮點）
    lx, lz = off(x, z, 0, -0.20 * scale, ry)
    b.ball("lamp_globe", 0.11, (lx, y + 0.66 * scale, lz), "#FFF3B0")

def bench(b, x, z, y=GROUND, ry=0, color=WOOD):
    for dx, dz, sx, sy, sz, dy in [(0, 0, 1.15, 0.09, 0.42, 0.42),
                                   (0, -0.22, 1.15, 0.5, 0.08, 0.72)]:
        px, pz = off(x, z, dx, dz, ry)
        b.box("bench", (sx, sy, sz), (px, y + dy, pz), color, rot=(0, ry, 0))
    for dx in (-0.45, 0.45):
        px, pz = off(x, z, dx, 0, ry)
        b.box("bench_leg", (0.09, 0.42, 0.38), (px, y + 0.21, pz), DARK, rot=(0, ry, 0))

def flowerbed(b, x, z, y=GROUND, r=0.75, colors=(PINK, SUNNY, CORAL, WHITE, LAV)):
    b.cyl("flowerbed_soil", r, 0.14, (x, y + 0.07, z), "#6E4525", seg=20)
    b.cyl("flowerbed_green", r * 0.88, 0.16, (x, y + 0.13, z), DGRASS, seg=20)
    for i in range(9):
        a = i * 2.4
        rr = r * (0.35 + 0.5 * ((i * 37) % 10) / 10)
        b.ball("flower", 0.13, (x + rr * math.cos(a), y + 0.30, z + rr * math.sin(a)),
               colors[i % len(colors)])
        b.ball("flower_core", 0.055, (x + rr * math.cos(a), y + 0.40, z + rr * math.sin(a)), SUNNY)

def bush(b, x, z, y=GROUND, s=1.0, color=DGRASS):
    b.ball("bush", 0.42 * s, (x, y + 0.34 * s, z), color, scale=(1.15, 0.8, 1.15))
    b.ball("bush2", 0.30 * s, (x + 0.34 * s, y + 0.26 * s, z + 0.12 * s), GRASS, scale=(1, 0.8, 1))
    for i, c in enumerate([PINK, SUNNY, WHITE]):
        b.ball("bush_flower", 0.09 * s,
               (x + (i - 1) * 0.30 * s, y + 0.58 * s, z + 0.18 * s), c)

def planter(b, x, z, y=GROUND, ry=0):
    b.box("planter", (1.15, 0.42, 0.5), (x, y + 0.21, z), "#C0533F", rot=(0, ry, 0))
    px, pz = off(x, z, 0, 0, ry)
    b.box("planter_green", (1.05, 0.3, 0.42), (px, y + 0.52, pz), DGRASS, rot=(0, ry, 0))
    for i, c in enumerate([CORAL, SUNNY, PINK, TEAL]):
        fx, fz = off(x, z, -0.4 + i * 0.27, 0, ry)
        b.ball("planter_flower", 0.13, (fx, y + 0.74, fz), c)

def rock(b, x, z, y=GROUND, s=1.0):
    b.kenney(NAT + "rock_largeA.glb", (x, y, z), rot_y=rng.uniform(0, 360),
             scale=s, name="rock")

def crate_stack(b, x, z, y=GROUND, ry=0):
    for i, (dx, dy, dz, c) in enumerate([(0, 0.3, 0, WOOD), (0.62, 0.3, 0.1, "#C2905F"),
                                         (0.3, 0.88, 0.05, WOOD)]):
        px, pz = off(x, z, dx, dz, ry)
        b.box("crate", (0.58, 0.58, 0.58), (px, y + dy, pz), c, rot=(0, ry + i * 9, 0))
        b.box("crate_band", (0.62, 0.1, 0.62), (px, y + dy, pz), DWOOD, rot=(0, ry + i * 9, 0))
    for i, c in enumerate([CORAL, SUNNY, TEAL]):
        px, pz = off(x, z, 0.14 + i * 0.18, 0.05, ry)
        b.ball("crate_goods", 0.13, (px, y + 1.3, pz), c)

def awning(b, x, y, z, w, color, ry=0):
    """條紋雨棚（正面 +Z 方向，ry 旋轉）。"""
    n = max(4, int(w / 0.42))
    for i in range(n):
        dx = -w / 2 + (i + 0.5) * w / n
        px, pz = off(x, z, dx, 0, ry)
        b.box("awning_stripe", (w / n + 0.02, 0.06, 0.85), (px, y, pz),
              color if i % 2 == 0 else WHITE, rot=(24, ry, 0))

def building(b, x, z, model, scale, variant, ry=0, sign_text=None, sign_bg=CORAL,
             awning_color=None, y=GROUND, roof_prop=True):
    """Kenney 建築 + 招牌 + 雨棚 + 屋頂道具（窗戶為 Kenney 圖集細節）。"""
    b.kenney(COM + model, (x, y, z), rot_y=ry, scale=scale, variant=variant, name="bldg")
    # 估算正面位置（模型寬深約 0.9-1.4 x scale，取半深 0.52*scale）
    front = 0.52 * scale
    h_est = {"building-skyscraper-c.glb": 4.08, "building-skyscraper-a.glb": 2.88,
             "building-m.glb": 3.15, "building-l.glb": 2.27, "building-f.glb": 1.69,
             "building-g.glb": 1.69, "building-j.glb": 1.69, "building-k.glb": 1.47}.get(model, 1.29) * scale
    if sign_text:
        sx, sz = off(x, z, 0, front + 0.10, ry)
        sw = min(2.6, 0.95 * scale + 0.5)
        b.sign("bldg_sign", sign_text, sw, 0.62, (sx, y + h_est * 0.62, sz),
               sign_bg, border=WHITE, rot=(0, ry, 0))
    if awning_color:
        ax, az = off(x, z, 0, front + 0.34, ry)
        awning(b, ax, y + 1.28, az, min(2.4, 0.9 * scale), awning_color, ry=ry)
        # 店門 + 櫥窗
        dx_, dz_ = off(x, z, -0.45, front + 0.03, ry)
        b.box("shop_door", (0.62, 1.15, 0.07), (dx_, y + 0.58, dz_), DWOOD, rot=(0, ry, 0))
        wx, wz = off(x, z, 0.5, front + 0.03, ry)
        b.box("shop_window", (0.85, 0.85, 0.07), (wx, y + 0.72, wz), "#9ADCF5", rot=(0, ry, 0))
        b.box("shop_window_frame", (0.95, 0.1, 0.09), (wx, y + 1.18, wz), WHITE, rot=(0, ry, 0))
    if roof_prop:
        kind = rng.choice(["ac", "antenna", "tank", "none"])
        rx, rz = off(x, z, rng.uniform(-0.4, 0.4), -0.25, ry)
        if kind == "ac":
            b.box("roof_ac", (0.55, 0.4, 0.55), (rx, y + h_est - 0.02, rz), LGREY, rot=(0, ry, 0))
        elif kind == "antenna":
            b.cyl("antenna", 0.035, 1.3, (rx, y + h_est + 0.42, rz), GREY, seg=8)
            b.ball("antenna_light", 0.09, (rx, y + h_est + 1.12, rz), RED)
        elif kind == "tank":
            b.cyl("water_tank", 0.42, 0.8, (rx, y + h_est + 0.3, rz), WOOD, seg=14)
            b.cyl("tank_roof", 0.48, 0.35, (rx, y + h_est + 0.87, rz), CORAL, seg=14, r2=0.05)
    return h_est

def stall(b, x, z, color, ry=0, y=GROUND, sign_text=None):
    """市集攤位（放大版 mini_stall）：櫃台/條紋棚/商品/燈籠。"""
    def P(dx, dy, dz):
        px, pz = off(x, z, dx, dz, ry)
        return (px, y + dy, pz)
    b.box("stall_counter", (1.9, 0.85, 0.95), P(0, 0.43, 0), WOOD, rot=(0, ry, 0))
    b.box("stall_front", (1.94, 0.5, 0.08), P(0, 0.42, 0.5), color, rot=(0, ry, 0))
    for dx in (-0.92, 0.92):
        for dz in (-0.45, 0.5):
            b.cyl("stall_pole", 0.055, 1.72, P(dx, 0.86, dz), DWOOD, seg=10)
    for i in range(6):
        px, py, pz = P(-0.95 + i * 0.38, 1.84, 0.02)
        b.box("stall_canopy", (0.4, 0.07, 1.65), (px, py, pz),
              color if i % 2 == 0 else WHITE, rot=(17, ry, 0))
    for i, c in enumerate([CORAL, SUNNY, TEAL, PINK, MINT]):
        b.ball("stall_goods", 0.19, P(-0.68 + i * 0.34, 1.05, 0.22), c)
        b.cyl("stall_basket", 0.17, 0.2, P(-0.68 + i * 0.34, 0.93, 0.22), "#C2905F", seg=12, r2=0.13)
    for dx in (-0.92, 0.92):
        b.ball("stall_lantern", 0.17, P(dx, 1.48, 0.52), CORAL, scale=(1, 0.85, 1))
        b.cyl("lantern_cap", 0.07, 0.07, P(dx, 1.65, 0.52), GOLD, seg=10)
    if sign_text:
        sx, sy, sz = P(0, 1.4, 0.58)
        b.sign("stall_sign", sign_text, 1.5, 0.48, (sx, sy, sz), color, border=WHITE, rot=(0, ry, 0))

def lantern_pole(b, x, z, y=GROUND, color=CORAL, h=2.5):
    b.cyl("lantern_pole", 0.06, h, (x, y + h / 2, z), DWOOD, seg=10)
    b.box("lantern_arm", (0.7, 0.07, 0.07), (x, y + h - 0.05, z), DWOOD)
    for dx in (-0.3, 0.3):
        b.ball("lantern", 0.21, (x + dx, y + h - 0.42, z), color, scale=(1, 0.85, 1))
        b.cyl("lantern_cap", 0.08, 0.08, (x + dx, y + h - 0.2, z), GOLD, seg=10)
        b.cyl("lantern_tassel", 0.03, 0.22, (x + dx, y + h - 0.68, z), GOLD, seg=8)

def string_lights(b, p1, p2, n=11, sag=0.55):
    pts = []
    for i in range(n + 1):
        t = i / n
        x = p1[0] + (p2[0] - p1[0]) * t
        y = p1[1] + (p2[1] - p1[1]) * t - sag * 4 * t * (1 - t)
        z = p1[2] + (p2[2] - p1[2]) * t
        pts.append((x, y, z))
    for i in range(n):
        b.tube("string_wire", pts[i], pts[i + 1], 0.018, DARK, seg=6)
    for i, p in enumerate(pts[1:-1]):
        b.ball("string_bulb", 0.105, (p[0], p[1] - 0.13, p[2]),
               [SUNNY, CORAL, PINK, TEAL, SKY][i % 5])

def flag_pole(b, x, z, y=GROUND, color=CORAL, h=3.0, phase=0.0):
    b.cyl("flagpole", 0.045, h, (x, y + h / 2, z), GREY, seg=10)
    b.ball("flagpole_top", 0.09, (x, y + h + 0.06, z), GOLD)
    flag = b.box("flag", (0.85, 0.52, 0.04), (x + 0.46, y + h - 0.36, z), color)
    b.anim_sway(flag, "z", 7.0, 2.4, phase=phase)
    b.prism("flag_star", v2.star_pts(0.14, 0.065), 0.03, (0, 0, 0.035), WHITE, parent=flag)

def banner_pole(b, x, z, y=GROUND, color=LAV, phase=0.0):
    b.cyl("banner_pole", 0.05, 3.2, (x, y + 1.6, z), GREY, seg=10)
    b.box("banner_arm", (0.75, 0.07, 0.07), (x + 0.3, y + 3.05, z), GREY)
    banner = b.box("banner", (0.62, 1.35, 0.045), (x + 0.55, y + 2.3, z), color)
    b.anim_sway(banner, "z", 6.0, 2.8, phase=phase)
    b.prism("banner_star", v2.star_pts(0.17, 0.08), 0.03, (0, 0.32, 0.04), WHITE, parent=banner)
    b.box("banner_stripe", (0.62, 0.18, 0.05), (0, -0.5, 0), GOLD, parent=banner)

def car(b, x, z, color, ry=0, y=GROUND, s=2.5):
    v2.toy_car(b, (x, y, z), color, rot_y=ry, s=s)

def disc_tex(b, name, r, pos, img, seg=36):
    """圓形貼圖面（池塘/噴泉水面，避免方形貼圖露出直角）。"""
    verts = [[0, 0, 0]]
    uv = [[0.5, 0.5]]
    for i in range(seg):
        a = 2 * math.pi * i / seg
        verts.append([r * math.cos(a), 0, r * math.sin(a)])
        uv.append([0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)])
    faces = [[0, 1 + (i + 1) % seg, 1 + i] for i in range(seg)]
    mat = trimesh.visual.material.PBRMaterial(
        name=name, baseColorTexture=img, metallicFactor=0.0,
        roughnessFactor=0.55, doubleSided=True)
    m = trimesh.Trimesh(vertices=np.array(verts, float), faces=np.array(faces),
                        process=False,
                        visual=trimesh.visual.TextureVisuals(uv=np.array(uv, float), material=mat))
    return b.add(m, name, pos)

def striped_cone(b, name, r, h, pos, c1, c2, seg=24, r2=0.15):
    """條紋圓錐頂（旋轉木馬/馬戲帳/涼亭）：逐面交替色。"""
    m = trimesh.creation.cylinder(radius=r, height=h, sections=seg)
    v = m.vertices.copy()
    top = v[:, 2] > h / 2 - 1e-6
    v[top, 0] *= r2 / r
    v[top, 1] *= r2 / r
    m = trimesh.Trimesh(vertices=v, faces=m.faces, process=False)
    colors = np.zeros((len(m.faces), 4), dtype=np.uint8)
    for i, f in enumerate(m.faces):
        cen = m.vertices[f].mean(axis=0)
        if abs(cen[2]) > h / 2 - 0.01:
            colors[i] = C(c1)
        else:
            ang = math.degrees(math.atan2(cen[1], cen[0])) % 360
            colors[i] = C(c1) if int(ang // (360 / seg)) % 2 == 0 else C(c2)
    m.visual.face_colors = colors
    return b.add(m, name, pos, rot=(-90, 0, 0))

# ---------------------------------------------------------------- 地標（放大版，含 ambient 動畫）
def ferris_wheel(b, x, z, y=GROUND, R=3.5):
    cy = y + R + 0.55
    b.box("ferris_base", (R * 1.55, 0.35, 1.7), (x, y + 0.18, z), "#EFE3C8")
    b.plane_tex("ferris_base_top", R * 1.5, 1.6, (x, y + 0.37, z), tex("plaza_pink"), rot=(-90, 0, 0))
    for sx in (-1, 1):
        b.box("ferris_leg", (0.26, cy - y + 0.6, 0.26),
              (x + sx * R * 0.42, y + (cy - y) / 2, z), TEAL, rot=(0, 0, -sx * 23))
        b.box("ferris_leg2", (0.2, cy - y + 0.4, 0.2),
              (x + sx * R * 0.42, y + (cy - y) / 2, z - 0.55), "#1E9C8A", rot=(0, 0, -sx * 23))
    hub = b.sphere("ferris_hub", 0.42, (x, cy, z + 0.15), GOLD)
    b.torus("ferris_rim", R, 0.13, (0, 0, -0.15), CORAL, parent=hub)
    b.torus("ferris_rim2", R * 0.72, 0.09, (0, 0, -0.15), SUNNY, parent=hub)
    b.torus("ferris_rim3", R * 0.4, 0.07, (0, 0, -0.15), TEAL, parent=hub)
    for i in range(8):
        b.box("ferris_spoke", (0.11, R * 2, 0.11), (0, 0, -0.15), WHITE,
              rot=(0, 0, i * 45), parent=hub)
    for i in range(24):  # 輪緣燈泡
        a = math.radians(i * 15)
        b.ball("ferris_bulb", 0.11, (R * math.cos(a), R * math.sin(a), 0.02),
               [SUNNY, PINK, SKY][i % 3], parent=hub)
    b.prism("ferris_star", v2.star_pts(0.34, 0.16), 0.12, (0, 0, 0.3), CORAL, parent=hub)
    b.anim_rotate(hub, "z", 28.0)
    cabin_colors = [TEAL, PINK, SKY, SUNNY, LAV, MINT, CORAL, "#FF9FB2",
                    TEAL, SUNNY, PINK, SKY]
    for i in range(12):
        a_deg = i * 30 + 15
        a = math.radians(a_deg)
        cx, cyy = x + R * math.cos(a), cy + R * math.sin(a)
        cabin = b.box("ferris_cabin", (0.78, 0.68, 0.68), (cx, cyy - 0.48, z + 0.15),
                      cabin_colors[i])
        b.roof("ferris_cabin_roof", 0.92, 0.34, 0.82, (0, 0.34, 0), WHITE, parent=cabin)
        b.box("ferris_cabin_win", (0.6, 0.34, 0.05), (0, 0.08, 0.35), "#9ADCF5", parent=cabin)
        b.cyl("ferris_cabin_arm", 0.045, 0.5, (0, 0.72, 0), GREY, seg=8, parent=cabin)
        b.anim_orbit(cabin, (x, cy, z + 0.15), R, 28.0, a_deg, y_off=-0.48)
    b.sign("sign_ferris", "樂園摩天輪", 2.2, 0.72, (x, y + 1.05, z + 1.05), "#E85D3F", border=WHITE)
    for dx in (-1.6, 1.6):
        lamp(b, x + dx, z + 1.3, y=y, ry=180, scale=2.4)

def carousel(b, x, z, y=GROUND, R=1.75):
    b.cyl("carousel_base", R + 0.35, 0.3, (x, y + 0.15, z), "#E85D3F", seg=36)
    b.cyl("carousel_floor", R + 0.15, 0.12, (x, y + 0.34, z), CREAM, seg=36)
    b.cyl("carousel_pole", 0.2, 2.7, (x, y + 1.6, z), GOLD, seg=16)
    b.cyl("carousel_core", 0.62, 1.5, (x, y + 1.35, z), PINK, seg=20)
    for i in range(8):
        a = math.radians(i * 45)
        b.ball("carousel_core_bulb", 0.1,
               (x + 0.64 * math.cos(a), y + 1.95, z + 0.64 * math.sin(a)), SUNNY)
    disc = trimesh.creation.cylinder(radius=R, height=0.16, sections=36)
    disc.apply_transform(trimesh.transformations.rotation_matrix(math.radians(90), [1, 0, 0]))
    rotor = b.add(b._colored(disc, CREAM), "carousel_disc", (x, y + 0.48, z))
    horse_colors = [PINK, SKY, SUNNY, MINT, LAV, CORAL]
    for i in range(6):
        a = math.radians(i * 60 + 20)
        hx, hz = (R - 0.42) * math.cos(a), (R - 0.42) * math.sin(a)
        ry = -math.degrees(a)
        b.cyl("carousel_horse_pole", 0.045, 1.75, (hx, 0.95, hz), GOLD, seg=10, parent=rotor)
        horse = b.box("carousel_horse", (0.85, 0.45, 0.36), (hx, 1.02 + (0.14 if i % 2 else -0.05), hz),
                      horse_colors[i], rot=(0, ry, 0), parent=rotor)
        b.box("carousel_horse_head", (0.34, 0.52, 0.3),
              (hx + 0.45 * math.sin(a), 1.38, hz + 0.45 * math.cos(a)),
              horse_colors[i], rot=(0, ry, 0), parent=rotor)
        b.box("carousel_saddle", (0.4, 0.14, 0.42), (hx, 1.3, hz), RED,
              rot=(0, ry, 0), parent=rotor)
        for lx, lz in [(-0.3, -0.12), (0.3, -0.12), (-0.3, 0.12), (0.3, 0.12)]:
            px, pz = off(hx, hz, lx, lz, ry)
            b.cyl("carousel_leg", 0.055, 0.55, (px, 0.55, pz), horse_colors[i], seg=8, parent=rotor)
    b.anim_rotate(rotor, "y", 11.0)
    striped_cone(b, "carousel_roof", R + 0.38, 1.35, (x, y + 3.62, z), CORAL, WHITE, seg=24, r2=0.16)
    b.cyl("carousel_roof_trim", R + 0.42, 0.22, (x, y + 3.0, z), SUNNY, seg=36)
    b.sphere("carousel_top", 0.26, (x, y + 4.35, z), GOLD)
    b.prism("carousel_star", v2.star_pts(0.3, 0.14), 0.1, (x, y + 4.75, z), SUNNY)
    for i in range(16):
        a = math.radians(i * 22.5)
        b.ball("carousel_bulb", 0.11,
               (x + (R + 0.5) * math.cos(a), y + 2.86, z + (R + 0.5) * math.sin(a)),
               [SUNNY, PINK, SKY][i % 3])
    b.sign("sign_carousel", "旋轉木馬", 1.9, 0.62, (x, y + 0.95, z + R + 0.75),
           "#C93A6E", border=WHITE)

def windmill(b, x, z, y=GROUND, s=2.6):
    b.cyl("windmill_body", 0.34 * s, 1.05 * s, (x, y + 0.525 * s, z), CREAM, seg=20,
          r2=0.24 * s)
    b.cyl("windmill_band", 0.36 * s, 0.12 * s, (x, y + 0.55 * s, z), CORAL, seg=20)
    b.cyl("windmill_roof", 0.37 * s, 0.44 * s, (x, y + 1.27 * s, z), CORAL, seg=20, r2=0.03)
    b.box("windmill_door", (0.2 * s, 0.36 * s, 0.06), (x, y + 0.18 * s, z + 0.33 * s), DWOOD)
    for dy in (0.62, 0.88):
        b.box("windmill_win", (0.16 * s, 0.2 * s, 0.05), (x, y + dy * s, z + 0.30 * s), SKY)
    hub = b.sphere("windmill_hub", 0.1 * s, (x, y + 1.18 * s, z + 0.38 * s), GOLD)
    for i in range(4):
        a = math.radians(i * 90 + 45)
        blade = b.box("windmill_blade", (0.17 * s, 0.68 * s, 0.04),
                      (0.46 * s * math.cos(a), 0.46 * s * math.sin(a), -0.03), CREAM,
                      rot=(0, 0, i * 90 - 45), parent=hub)
        b.box("windmill_blade_tip", (0.19 * s, 0.2 * s, 0.045),
              (0.72 * s * math.cos(a), 0.72 * s * math.sin(a), -0.03), CORAL,
              rot=(0, 0, i * 90 - 45), parent=hub)
    b.anim_rotate(hub, "z", 7.5)

def lighthouse(b, x, z, y=GROUND, s=2.7):
    for i, c in enumerate([WHITE, RED, WHITE, RED, WHITE]):
        b.cyl("lighthouse_band", (0.32 - i * 0.03) * s, 0.44 * s,
              (x, y + (0.22 + i * 0.44) * s, z), c, seg=24, r2=(0.29 - i * 0.03) * s)
    b.cyl("lighthouse_gallery", 0.34 * s, 0.09 * s, (x, y + 2.24 * s, z), DARK, seg=24)
    for i in range(10):
        a = math.radians(i * 36)
        b.cyl("lighthouse_rail", 0.02 * s, 0.22 * s,
              (x + 0.32 * s * math.cos(a), y + 2.38 * s, z + 0.32 * s * math.sin(a)),
              DARK, seg=6)
    b.cyl("lighthouse_lamp", 0.21 * s, 0.34 * s, (x, y + 2.45 * s, z), SUNNY, seg=18)
    b.cyl("lighthouse_roof", 0.33 * s, 0.38 * s, (x, y + 2.80 * s, z), RED, seg=18, r2=0.02)
    b.box("lighthouse_door", (0.22 * s, 0.4 * s, 0.06), (x, y + 0.2 * s, z + 0.31 * s), DWOOD)
    lamp_node = b.sphere("lighthouse_light", 0.11 * s, (x, y + 2.45 * s, z), "#FFF3B0")
    v2.light_beam(b, (1.15 * s, 0, 0), 2.3 * s, parent=lamp_node)
    v2.light_beam(b, (-1.15 * s, 0, 0), 2.3 * s, parent=lamp_node)
    b.anim_rotate(lamp_node, "y", 10.0)

def boat(b, x, z, y=0.0, ry=-30, s=2.6):
    hull = b.prism("boat_hull", [(-0.58 * s, 0.24 * s), (0.58 * s, 0.24 * s),
                                 (0.4 * s, -0.14 * s), (-0.4 * s, -0.14 * s)],
                   0.46 * s, (x, y + 0.18 * s, z), CORAL, rot=(0, ry, 0))
    b.box("boat_deck", (1.0 * s, 0.07 * s, 0.4 * s), (0, 0.26 * s, 0), CREAM,
          rot=(0, 0, 0), parent=hull)
    b.cyl("boat_mast", 0.035 * s, 1.05 * s, (0, 0.8 * s, 0), DWOOD, seg=10, parent=hull)
    b.prism("boat_sail", [(0, 0), (0, 0.85 * s), (0.58 * s, 0.07 * s)], 0.04,
            (0.04 * s, 0.36 * s, 0), WHITE, parent=hull)
    b.prism("boat_sail2", [(0, 0), (0, 0.68 * s), (-0.45 * s, 0.07 * s)], 0.04,
            (-0.04 * s, 0.4 * s, 0), SKY, parent=hull)
    flag = b.box("boat_flag", (0.24 * s, 0.13 * s, 0.03), (0.13 * s, 1.28 * s, 0),
                 SUNNY, parent=hull)
    b.anim_sway(flag, "z", 10.0, 1.8)
    b.anim_bob(hull, (x, y + 0.18 * s, z), 0.14, 3.6)
    b.anim_sway(hull, "z", 3.5, 3.6, phase=0.25, base_euler=(0, ry, 0))
    return hull

def fountain(b, x, z, y=GROUND, R=2.1):
    b.cyl("fountain_rim", R + 0.35, 0.22, (x, y + 0.11, z), SAND, seg=40)
    b.cyl("fountain_basin", R, 0.55, (x, y + 0.28, z), LGREY, seg=40)
    b.cyl("fountain_basin_trim", R + 0.08, 0.14, (x, y + 0.56, z), WHITE, seg=40)
    water = b.cyl("fountain_water", R - 0.22, 0.1, (x, y + 0.52, z), WATER, seg=40)
    disc_tex(b, "fountain_water_top", R - 0.2, (x, y + 0.575, z), tex("water"))
    b.cyl("fountain_pole", 0.22, 1.25, (x, y + 1.05, z), LGREY, seg=16)
    b.cyl("fountain_tier", R * 0.48, 0.18, (x, y + 1.72, z), WHITE, seg=32)
    b.cyl("fountain_tier_water", R * 0.42, 0.08, (x, y + 1.83, z), WATER, seg=32)
    b.cyl("fountain_top_pole", 0.12, 0.6, (x, y + 2.1, z), LGREY, seg=12)
    drop = b.sphere("fountain_drop", 0.3, (x, y + 2.55, z), SKY)
    for i in range(8):
        a = math.radians(i * 45)
        b.ball("fountain_spray", 0.14,
               ((R * 0.62) * math.cos(a), -0.75, (R * 0.62) * math.sin(a)),
               "#7CD2F2", parent=drop)
        b.ball("fountain_spray2", 0.1,
               ((R * 0.4) * math.cos(a + 0.4), -0.42, (R * 0.4) * math.sin(a + 0.4)),
               "#BDEBFF", parent=drop)
    b.anim_rotate(drop, "y", 3.4)
    for i in range(8):  # 池邊花盆
        a = math.radians(i * 45 + 22)
        planter(b, x + (R + 0.95) * math.cos(a), z + (R + 0.95) * math.sin(a),
                y=y, ry=-math.degrees(a) + 90)
    return (x, y + 2.6, z)

def circus_tent(b, x, z, y=GROUND, R=2.3):
    b.cyl("tent_wall", R, 1.9, (x, y + 0.95, z), CREAM, seg=28)
    for i in range(12):
        a = math.radians(i * 30)
        b.box("tent_stripe", (0.62, 1.9, 0.08),
              (x + (R + 0.02) * math.cos(a), y + 0.95, z + (R + 0.02) * math.sin(a)),
              CORAL if i % 2 == 0 else WHITE, rot=(0, -math.degrees(a) + 90, 0))
    striped_cone(b, "tent_roof", R + 0.32, 1.85, (x, y + 2.82, z), CORAL, WHITE, seg=24, r2=0.12)
    b.cyl("tent_trim", R + 0.36, 0.24, (x, y + 1.95, z), SUNNY, seg=28)
    for i in range(14):
        a = math.radians(i * 360 / 14)
        b.ball("tent_bulb", 0.11, (x + (R + 0.34) * math.cos(a), y + 1.82,
                                   z + (R + 0.45) * math.sin(a)), SUNNY)
    b.cyl("tent_pole", 0.05, 1.0, (x, y + 4.1, z), DWOOD, seg=8)
    flag = b.box("tent_flag", (0.85, 0.45, 0.04), (x + 0.45, y + 4.35, z), SUNNY)
    b.anim_sway(flag, "z", 9.0, 2.0)
    b.box("tent_door", (0.95, 1.6, 0.1), (x, y + 0.8, z + R + 0.04), "#7A2E2E")
    b.sign("sign_circus", "馬戲團", 1.9, 0.62, (x, y + 2.25, z + R + 0.3), "#C93A2E", border=WHITE)

def ticket_booth(b, x, z, y=GROUND, ry=0):
    b.box("booth", (1.5, 1.9, 1.3), (x, y + 0.95, z), TEAL, rot=(0, ry, 0))
    wx, wz = off(x, z, 0, 0.68, ry)
    b.box("booth_window", (1.05, 0.75, 0.08), (wx, y + 1.25, wz), "#9ADCF5", rot=(0, ry, 0))
    b.box("booth_counter", (1.2, 0.09, 0.35), (wx, y + 0.82, wz + 0.1), WOOD, rot=(0, ry, 0))
    b.roof("booth_roof", 1.85, 0.62, 1.65, (x, y + 1.9, z), CORAL, rot_y=ry)
    sx, sz = off(x, z, 0, 0.78, ry)
    b.sign("sign_ticket", "售票", 1.25, 0.5, (sx, y + 1.95, sz), "#E85D3F", border=WHITE, rot=(0, ry, 0))
    for i, c in enumerate([SUNNY, PINK, SKY]):
        bx, bz = off(x, z, -0.55 + i * 0.55, 0.85, ry)
        balloon = b.ball("booth_balloon", 0.24, (bx, y + 2.9, bz), c, scale=(1, 1.18, 1))
        b.anim_bob(balloon, (bx, y + 2.9, bz), 0.16, 3.0, phase=i * 0.3)
        b.tube("balloon_string", (bx, y + 1.9, bz), (bx, y + 2.62, bz), 0.015, GREY, seg=6)

def museum(b, x, z, y=GROUND):
    building(b, x, z, "building-k.glb", 3.4, "lav", y=y, roof_prop=False)
    # 柱廊 + 山牆 + 台階（正面 +Z）
    front_z = z + 2.15
    for i in range(3):
        b.box("museum_step", (7.6 - i * 0.7, 0.18, 0.75),
              (x, y + 0.09 + i * 0.18, front_z + 0.85 - i * 0.42), LGREY)
    for i in range(6):
        cx = x - 3.1 + i * 1.24
        b.cyl("museum_column", 0.21, 2.9, (cx, y + 1.95, front_z), WHITE, seg=16)
        b.box("museum_capital", (0.55, 0.22, 0.55), (cx, y + 3.5, front_z), GOLD)
        b.box("museum_column_base", (0.55, 0.22, 0.55), (cx, y + 0.45, front_z), LGREY)
    b.box("museum_frieze", (7.9, 0.42, 0.7), (x, y + 3.82, front_z), CREAM)
    b.sign("sign_museum", "博物館 MUSEUM", 3.6, 0.78, (x, y + 3.35, front_z + 0.42),
           "#7B61C9", border=WHITE)
    b.prism("museum_pediment", [(-3.95, 0), (3.95, 0), (0, 1.25)], 0.75,
            (x, y + 4.03, front_z), CREAM)
    b.prism("museum_pediment_star", v2.star_pts(0.42, 0.2), 0.12,
            (x, y + 4.45, front_z + 0.42), GOLD)
    for dx in (-4.6, 4.6):
        flag_pole(b, x + dx, front_z + 0.6, y=y, color=LAV if dx < 0 else CORAL,
                  h=4.2, phase=0.2 if dx < 0 else 0.6)

def statue(b, x, z, y=GROUND, ry=0, color="#B9C4CE"):
    b.box("statue_pedestal", (0.95, 0.85, 0.95), (x, y + 0.43, z), LGREY, rot=(0, ry, 0))
    b.box("statue_pedestal_trim", (1.1, 0.16, 1.1), (x, y + 0.93, z), WHITE, rot=(0, ry, 0))
    b.cyl("statue_robe", 0.34, 1.15, (x, y + 1.58, z), color, seg=16, r2=0.22)
    b.sphere("statue_head", 0.27, (x, y + 2.42, z), color)
    b.cyl("statue_crown", 0.3, 0.16, (x, y + 2.66, z), GOLD, seg=16)
    for sx, rz in [(-1, 48), (1, -48)]:
        ax, az = off(x, z, sx * 0.42, 0.08, ry)
        b.capsule("statue_arm", 0.11, 0.55, (ax, y + 1.95, az), color, rot=(70, ry, rz))
    tx, tz = off(x, z, 0.62, 0.3, ry)
    b.cyl("statue_torch", 0.05, 0.5, (tx, y + 2.35, tz), GOLD, seg=8)
    b.ball("statue_flame", 0.17, (tx, y + 2.72, tz), SUNNY, scale=(1, 1.3, 1))

def hedge_row(b, x, z, length, ry=0, y=GROUND):
    px, pz = x, z
    b.box("hedge", (length, 0.62, 0.62), (px, y + 0.31, pz), DGRASS, rot=(0, ry, 0))
    n = max(2, int(length / 0.75))
    for i in range(n):
        dx = -length / 2 + (i + 0.5) * length / n
        fx, fz = off(x, z, dx, 0, ry)
        b.ball("hedge_top", 0.36, (fx, y + 0.66, fz), GRASS, scale=(1.1, 0.75, 1.1))
        b.ball("hedge_flower", 0.11, (fx, y + 0.88, fz), [PINK, WHITE, SUNNY][i % 3])

def tractor(b, x, z, ry=0, y=GROUND):
    def P(dx, dy, dz):
        px, pz = off(x, z, dx, dz, ry)
        return (px, y + dy, pz)
    b.box("tractor_body", (0.95, 0.62, 1.9), P(0, 0.78, 0.1), RED, rot=(0, ry, 0))
    b.box("tractor_cab", (0.9, 0.95, 0.95), P(0, 1.55, -0.42), "#9ADCF5", rot=(0, ry, 0))
    b.box("tractor_roof", (1.05, 0.12, 1.1), P(0, 2.08, -0.42), RED, rot=(0, ry, 0))
    b.cyl("tractor_exhaust", 0.07, 0.85, P(0.32, 1.45, 0.75), DARK, seg=10)
    for dx, dz, r in [(-0.58, -0.62, 0.58), (0.58, -0.62, 0.58),
                      (-0.5, 0.82, 0.36), (0.5, 0.82, 0.36)]:
        px, py, pz = P(dx, r, dz)
        b.cyl("tractor_wheel", r, 0.3, (px, py, pz), DARK, rot=(0, ry, 0), axis="x", seg=20)
        b.cyl("tractor_hub", r * 0.45, 0.34, (px, py, pz), SUNNY, rot=(0, ry, 0), axis="x", seg=14)

def scarecrow(b, x, z, y=GROUND):
    b.cyl("scarecrow_pole", 0.07, 2.3, (x, y + 1.15, z), DWOOD, seg=10)
    b.box("scarecrow_arms", (1.8, 0.09, 0.09), (x, y + 1.85, z), DWOOD)
    b.box("scarecrow_shirt", (0.82, 1.0, 0.36), (x, y + 1.45, z), SKY)
    b.box("scarecrow_patch", (0.3, 0.3, 0.04), (x + 0.2, y + 1.3, z + 0.2), CORAL)
    b.sphere("scarecrow_head", 0.32, (x, y + 2.35, z), SAND)
    b.cyl("scarecrow_hat", 0.5, 0.09, (x, y + 2.62, z), SUNNY, seg=18)
    b.cyl("scarecrow_hat_top", 0.3, 0.3, (x, y + 2.8, z), SUNNY, seg=16, r2=0.22)
    for sx in (-0.85, 0.85):
        b.ball("scarecrow_hand", 0.16, (x + sx, y + 1.85, z), "#E8C84D")

def cloud(b, x, y, z, s=1.0, phase=0.0):
    node = b.sphere("cloud", 1.05 * s, (x, y, z), WHITE, scale=(1.3, 0.78, 1.05))
    for dx, dy, dz, r in [(-1.0, -0.12, 0.1, 0.78), (1.05, -0.1, -0.08, 0.82),
                          (0.2, 0.34, 0, 0.88), (-0.45, 0.22, 0.42, 0.62)]:
        b.sphere("cloud_puff", r * s, (dx * s, dy * s, dz * s), WHITE,
                 scale=(1.25, 0.78, 1.05), parent=node)
    b.anim_bob(node, (x, y, z), 1.6, 30.0, axis="x", phase=phase)

# ---------------------------------------------------------------- 道路 / 河流
def road_segment(b, ax, az, bx, bz, sidewalk=True):
    mx, mz = (ax + bx) / 2, (az + bz) / 2
    length = math.hypot(bx - ax, bz - az)
    ang = math.degrees(math.atan2(bx - ax, bz - az))
    if sidewalk:
        b.box("sidewalk", (2.5, 0.16, length + 0.6), (mx, 0.24, mz), "#D9DEE6", rot=(0, ang, 0))
        # 人行道磚縫（橫線）
        steps = max(2, int(length / 1.15))
        for i in range(1, steps):
            t = i / steps
            b.box("sidewalk_joint", (2.5, 0.02, 0.07),
                  (ax + (bx - ax) * t, 0.325, az + (bz - az) * t), "#B9C2CC", rot=(0, ang, 0))
    b.box("road", (1.85, 0.18, length + 0.6), (mx, 0.27, mz), "#5A636F", rot=(0, ang, 0))
    for sx in (-0.86, 0.86):  # 邊線
        ex, ez = off(mx, mz, sx, 0, ang)
        b.box("road_edge_line", (0.13, 0.02, length + 0.4), (ex, 0.365, ez), WHITE, rot=(0, ang, 0))
    steps = max(2, int(length / 1.05))
    for i in range(1, steps):  # 中央虛線（黃白交替）
        t = i / steps
        b.box("road_dash", (0.16, 0.025, 0.52),
              (ax + (bx - ax) * t, 0.37, az + (bz - az) * t),
              SUNNY if i % 2 else WHITE, rot=(0, ang, 0))
    # 方向箭頭（路線中段，指向 dst）
    t = 0.58
    arrow_b = B()
    arrow_b.prism("road_arrow", [(-0.42, -0.36), (0.42, -0.36), (0, 0.58)], 0.05,
                  (0, 0, 0), "#FFD23F")
    M = (trimesh.transformations.translation_matrix(
            [ax + (bx - ax) * t, 0.385, az + (bz - az) * t])
         @ trimesh.transformations.euler_matrix(0, math.radians(ang + 180), 0, 'sxyz')
         @ trimesh.transformations.euler_matrix(math.radians(-90), 0, 0, 'sxyz'))
    for node_name in arrow_b.scene.graph.nodes_geometry:
        T, geom_name = arrow_b.scene.graph[node_name]
        b.add_matrix(arrow_b.scene.geometry[geom_name], "road_arrow", M @ T)

RIVER = [(-4.6, 18.5), (-5.8, 14.0), (-6.6, 10.0), (-6.0, 6.0), (-6.8, 2.0),
         (-6.2, -2.0), (-7.0, -6.0), (-6.4, -10.0), (-5.6, -14.0), (-4.8, -18.5)]

def river(b):
    for i in range(len(RIVER) - 1):
        ax, az = RIVER[i]
        bx, bz = RIVER[i + 1]
        mx, mz = (ax + bx) / 2, (az + bz) / 2
        length = math.hypot(bx - ax, bz - az)
        ang = math.degrees(math.atan2(bx - ax, bz - az))
        b.box("river_bank", (3.6, 0.14, length + 1.2), (mx, 0.20, mz), SAND, rot=(0, ang, 0))
        b.box("river_water", (2.6, 0.16, length + 1.0), (mx, 0.23, mz), WATER, rot=(0, ang, 0))
        b.plane_tex("river_surface", 2.5, length + 0.8, (mx, 0.315, mz),
                    tex("water"), rot=(-90, 0, 0))
        # 注：plane_tex 無法沿 ang 旋轉平面內方向時以 rot z 補償（-90 x 後 z 為平面內）
    for (x, z) in RIVER[1:-1]:
        b.cyl("river_joint", 1.3, 0.16, (x, 0.23, z), WATER, seg=24)
        b.cyl("river_bank_joint", 1.8, 0.13, (x, 0.195, z), SAND, seg=24)
    # 水紋圈（縮放動畫）+ 蘆葦 + 石頭
    for i, (x, z) in enumerate([(-6.3, 8.0), (-6.5, 0.5), (-6.7, -4.2), (-6.1, -12.0),
                                (-5.5, 15.8)]):
        ring = b.torus("ripple", 0.55, 0.045, (x, 0.34, z), "#BDEBFF", rot=(90, 0, 0))
        b.anim_scale(ring, (1, 1, 1), 0.45, 3.2, phase=i * 0.2)
    for i in range(26):
        t = rng.random()
        seg = min(len(RIVER) - 2, int(t * (len(RIVER) - 1)))
        ax, az = RIVER[seg]
        bx, bz = RIVER[seg + 1]
        tt = rng.random()
        x = ax + (bx - ax) * tt + rng.choice([-1, 1]) * rng.uniform(1.55, 1.95)
        z = az + (bz - az) * tt
        if i % 3 == 0:
            rock(b, x, z, y=0.16, s=rng.uniform(0.7, 1.2))
        else:
            for j in range(3):
                b.cyl("reed", 0.03, rng.uniform(0.7, 1.1),
                      (x + rng.uniform(-0.15, 0.15), 0.55, z + rng.uniform(-0.15, 0.15)),
                      DGRASS, seg=6)
            b.cyl("reed_head", 0.06, 0.28, (x, 1.05, z), DWOOD, seg=8)

def bridge(b, ax, az, bx, bz):
    """跨河橋：拱形橋面三段 + 木欄杆 + 橋頭燈（沿道路方向）。"""
    ang = math.degrees(math.atan2(bx - ax, bz - az))
    mx, mz = (ax + bx) / 2, (az + bz) / 2
    for i, (t, dy, pitch) in enumerate([(0.28, 0.14, -13), (0.5, 0.3, 0), (0.72, 0.14, 13)]):
        x = ax + (bx - ax) * t
        z = az + (bz - az) * t
        b.box("bridge_deck", (2.35, 0.22, 1.9), (x, 0.42 + dy, z), WOOD,
              rot=(pitch, ang, 0))
        b.box("bridge_deck_top", (2.0, 0.06, 1.9), (x, 0.56 + dy, z), "#C2905F",
              rot=(pitch, ang, 0))
    for sx in (-1.1, 1.1):
        for i in range(5):
            t = 0.16 + i * 0.17
            x = ax + (bx - ax) * t
            z = az + (bz - az) * t
            px, pz = off(x, z, sx, 0, ang)
            arch = 0.3 * (1 - (2 * t - 1) ** 2)
            b.cyl("bridge_post", 0.07, 0.85, (px, 0.75 + arch, pz), DWOOD, seg=10)
            b.ball("bridge_post_top", 0.1, (px, 1.22 + arch, pz), GOLD)
        p1x, p1z = off(ax + (bx - ax) * 0.14, az + (bz - az) * 0.14, sx, 0, ang)
        p2x, p2z = off(mx, mz, sx, 0, ang)
        p3x, p3z = off(ax + (bx - ax) * 0.86, az + (bz - az) * 0.86, sx, 0, ang)
        b.tube("bridge_rail", (p1x, 1.12, p1z), (p2x, 1.42, p2z), 0.055, WOOD, seg=8)
        b.tube("bridge_rail", (p2x, 1.42, p2z), (p3x, 1.12, p3z), 0.055, WOOD, seg=8)
    for t in (0.1, 0.9):
        x = ax + (bx - ax) * t
        z = az + (bz - az) * t
        px, pz = off(x, z, 1.55, 0, ang)
        lamp(b, px, pz, y=0.2, ry=ang + 180, scale=2.2)

def seg_dist(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    L2 = dx * dx + dz * dz
    t = 0 if L2 == 0 else max(0, min(1, ((px - ax) * dx + (pz - az) * dz) / L2))
    return math.hypot(px - (ax + dx * t), pz - (az + dz * t))

# ---------------------------------------------------------------- 主場景
def board_scene_v3():
    b = B3()
    # ---- 島嶼底座分層（水/淺灘/沙岸/草島，高低差）----
    b.prism("water_deep", v2.rounded_rect_pts(59, 43, 5.5), 0.5, (0, -0.42, 0),
            "#0E74B8", rot=(-90, 0, 0))
    b.plane_tex("water_surface", 58.5, 42.5, (0, -0.16, 0), tex("water"), rot=(-90, 0, 0))
    b.prism("water_shallow", v2.rounded_rect_pts(54.5, 38.5, 4.6), 0.42, (0, -0.24, 0),
            "#35AEE0", rot=(-90, 0, 0))
    b.prism("sand_shore", v2.rounded_rect_pts(52, 36.5, 4.0), 0.5, (0, -0.14, 0),
            SAND, rot=(-90, 0, 0))
    b.plane_tex("sand_top", 51.5, 36, (0, 0.115, 0), tex("sand"), rot=(-90, 0, 0))
    b.prism("island_cliff", v2.rounded_rect_pts(50, 35, 3.4), 0.55, (0, -0.05, 0),
            "#8A6B4A", rot=(-90, 0, 0))
    b.prism("island", v2.rounded_rect_pts(49.4, 34.4, 3.2), 0.4, (0, -0.02, 0),
            GRASS, rot=(-90, 0, 0))
    b.plane_tex("island_top", 49, 34, (0, GROUND + 0.005, 0), tex("grass"), rot=(-90, 0, 0))
    # 浪花圈（沿沙岸邊緣的白色泡沫球）
    for i in range(64):
        a = i * 2 * math.pi / 64
        x, z = 26.6 * math.cos(a), 19.3 * math.sin(a)
        if abs(x) < 25.8 and abs(z) < 18.6:
            continue
        b.ball("foam", rng.uniform(0.32, 0.55), (x, -0.08, z), WHITE, scale=(1.5, 0.35, 1))

    # ---- 地區平台（材質分區 + 高低差）----
    ground_patch(b, -10.5, 12.3, 19.5, 9.6, "plaza", 0.26, "#D9A05B")       # 商業街
    ground_patch(b, 10.5, 12.3, 19.5, 9.6, "pave", 0.26, "#8B95A5")         # 現代城市前
    ground_patch(b, 21.2, -1.5, 7.6, 24, "pave", 0.30, "#7E8A99")           # 現代城市東
    ground_patch(b, 10.5, -12.6, 19.5, 9.8, "plaza", 0.34, "#B8A9E8")       # 文化藝術
    ground_patch(b, -11.5, -12.6, 19, 9.8, "plaza_pink", 0.30, "#E88CA8")   # 娛樂觀光
    ground_patch(b, -21.3, 0, 8.2, 27, "sand", 0.24, "#E8BE62")             # 海濱
    ground_patch(b, 9.0, 2.2, 15.5, 11.5, "grass_light", 0.23, "#7A9A4A")   # 農業
    ground_patch(b, -1.8, -0.8, 11.5, 11, "grass", 0.22, "#5E9A4A")         # 中央花園
    ground_patch(b, -11.8, 4.2, 9.5, 8.5, "grass_light", 0.22, "#5E9A4A")   # 西北公園
    ground_patch(b, -12.5, -6.5, 10, 6.5, "grass", 0.22, "#5E9A4A")         # 西南草坪

    # ---- 河流（先於道路，橋樑後加）----
    river(b)

    # ---- 道路網（沿 NEXT_EDGES）+ 跨河橋 ----
    bridges = []
    for src, dsts in enumerate(NEXT_EDGES):
        ax, az = TILE_POS_V3[src]
        for dst in dsts:
            bx, bz = TILE_POS_V3[dst]
            road_segment(b, ax, az, bx, bz)
            # 檢查與河流折線相交（取最近點距離）
            for i in range(len(RIVER) - 1):
                rx, rz = RIVER[i]
                rx2, rz2 = RIVER[i + 1]
                # 線段相交粗判：道路中點附近河流距離
                mx, mz = (ax + bx) / 2, (az + bz) / 2
                if seg_dist(mx, mz, rx, rz, rx2, rz2) < 2.6:
                    bridges.append((ax, az, bx, bz))
                    break
    seen = set()
    for ax, az, bx, bz in bridges:
        key = (round((ax + bx) / 2), round((az + bz) / 2))
        if key in seen:
            continue
        seen.add(key)
        # 橋段取道路中段 55%（跨河寬）
        bridge(b, ax + (bx - ax) * 0.3, az + (bz - az) * 0.3,
               ax + (bx - ax) * 0.7, az + (bz - az) * 0.7)

    # ---- 32 格 plate（3.0x3.0，頂面 y=0.55）----
    for i, (name, typ, price, color) in enumerate(TILE_DEFS):
        x, z = TILE_POS_V3[i]
        fork = len(NEXT_EDGES[i]) > 1
        b.box("tile_shadow_base", (3.34, 0.2, 3.34), (x, 0.24, z), "#8A7A5F")
        b.box("tile_rim", (3.18, 0.34, 3.18), (x, 0.34, z), WHITE)
        b.box("tile_plate", (3.0, 0.42, 3.0), (x, PLATE_TOP - 0.21, z), color)
        b.plane_tex("tile_face", 2.96, 2.96, (x, PLATE_TOP + 0.008, z),
                    tile_face_v3(name, typ, price, color), rot=(-90, 0, 0))
        # 四角小燈（格面邊界感，不擋中央/前半）
        for dx, dz in [(-1.42, -1.42), (1.42, -1.42), (-1.42, 1.42), (1.42, 1.42)]:
            b.ball("tile_corner_light", 0.09, (x + dx, PLATE_TOP + 0.07, z + dz), SUNNY)
        if fork:
            px, pz = x + 1.85, z - 1.85
            b.cyl("fork_pole", 0.06, 1.7, (px, 1.0, pz), DWOOD, seg=10)
            b.sign("fork_sign", "分岔", 1.25, 0.6, (px, 1.95, pz), SUNNY,
                   fg="#7A4E00", border=WHITE)
            for sgn in (-1, 1):
                b.prism("fork_arrow", [(-0.14, -0.3), (0.14, -0.3), (0, 0.34)], 0.06,
                        (px + sgn * 0.34, 1.42, pz), CORAL, rot=(0, 0, sgn * -38))
        # 格後角小道具（避開中央房屋區 x±0.95/z-1.62..0.18 與前半角色區）
        cx = x + (1.22 if x <= 0 else -1.22)
        cz = z - 1.22
        if typ == "event":
            cb = v2.card("chance" if i % 2 else "fate")
            b.merge_scene(cb, "tile_card", (cx, PLATE_TOP, cz), scale=0.85, rot_y=16)
        elif typ == "tax":
            v2.money_bag(b, (cx, PLATE_TOP, cz), 1.5)
        elif typ == "airport":
            v2.toy_plane(b, (cx, PLATE_TOP, cz), rot_y=30, s=0.85)
            b.cyl("airport_beacon_pole", 0.04, 1.1, (x - (1.22 if x <= 0 else -1.22),
                  PLATE_TOP + 0.55, cz), GREY, seg=8)
            beacon = b.ball("airport_beacon", 0.13,
                            (x - (1.22 if x <= 0 else -1.22), PLATE_TOP + 1.18, cz), RED)
            b.anim_bob(beacon, (x - (1.22 if x <= 0 else -1.22), PLATE_TOP + 1.18, cz),
                       0.07, 1.4)
        elif typ == "jail":
            for j in range(5):
                b.cyl("jail_bar", 0.04, 1.05, (cx - 0.36 + j * 0.18, PLATE_TOP + 0.53, cz),
                      DARK, seg=8)
            b.box("jail_rail", (0.95, 0.1, 0.08), (cx, PLATE_TOP + 1.08, cz), DARK)
            b.ball("jail_ball", 0.22, (cx + 0.15, PLATE_TOP + 0.22, cz + 0.42), DARK)
        elif typ == "rest":
            tree(b, cx, cz, y=PLATE_TOP, scale=0.95, kind="fat")
            bench(b, x - (1.05 if x <= 0 else -1.05), cz, y=PLATE_TOP, ry=0)
        elif typ == "land":
            # 後角小旗（地區色）+ 花盆
            flag_pole(b, cx, cz, y=PLATE_TOP, color=color, h=1.55, phase=i * 0.13)
            planter(b, x - (1.18 if x <= 0 else -1.18), cz, y=PLATE_TOP)

    # 起點拱門（格 0 後緣）
    sx, sz = TILE_POS_V3[0]
    for dx in (-1.85, 1.85):
        b.cyl("start_pillar", 0.24, 3.1, (sx + dx, 1.7, sz - 1.75), CORAL, seg=18)
        b.cyl("start_pillar_band", 0.29, 0.3, (sx + dx, 2.6, sz - 1.75), GOLD, seg=18)
        b.sphere("start_ball", 0.36, (sx + dx, 3.45, sz - 1.75), SUNNY)
        b.box("start_pillar_base", (0.75, 0.5, 0.75), (sx + dx, 0.4, sz - 1.75), WHITE)
    b.box("start_beam", (4.5, 0.42, 0.36), (sx, 3.15, sz - 1.75), TEAL)
    b.sign("sign_start", "起點 START", 3.4, 0.95, (sx, 3.15, sz - 1.52), CORAL, border=WHITE)
    for i, c in enumerate([SUNNY, PINK, SKY, MINT, LAV]):
        flag = b.prism("start_flag", [(-0.26, 0), (0.26, 0), (0, -0.46)], 0.05,
                       (sx - 1.3 + i * 0.65, 2.9, sz - 1.5), c)
        b.anim_sway(flag, "z", 10.0, 2.0, phase=i * 0.18)

    _regions(b)
    _planting(b)
    _scatter(b)
    # 雲朵 + 鳥
    for ci, (cx, cy, cz, cs) in enumerate([(-16, 12.5, -15, 1.5), (13, 13.5, -16, 1.8),
                                           (0, 14.5, -17, 1.3), (-21, 11.5, -6, 1.2),
                                           (21, 12.5, -9, 1.4), (7, 15, -18, 1.1)]):
        cloud(b, cx, cy, cz, cs, phase=ci * 0.23)
    for bx, by, bz in [(-9, 9.5, -13), (-7.6, 10.1, -13.6), (10, 10.5, -14), (18, 9.8, -12)]:
        b.tube("bird_wing", (bx - 0.42, by + 0.16, bz), (bx, by, bz), 0.045, DARK, seg=6)
        b.tube("bird_wing", (bx, by, bz), (bx + 0.42, by + 0.16, bz), 0.045, DARK, seg=6)
    return b

# ---------------------------------------------------------------- 六地區場景
def _regions(b):
    y = GROUND
    # ============ 商業街（前左）：店面排屋 + 攤位 + 燈籠燈串 + 貨箱 ============
    shops = [(-17.8, "building-a.glb", "coral", "夜市小吃", CORAL),
             (-13.9, "building-c.glb", "sunny", "珍奶茶飲", "#E8A13A"),
             (-10.0, "building-b.glb", "pink", "伴手禮", "#E86A92"),
             (-2.7, "building-d.glb", "teal", "拉麵食堂", TEAL),
             (0.9, "building-a.glb", "sky", "書店咖啡", SKY)]
    for x, model, var, label, bg in shops:
        building(b, x, 16.15, model, 2.25, var, sign_text=label, sign_bg=bg,
                 awning_color=bg, y=0.26)
        planter(b, x - 1.55, 14.95, y=0.26)
    # 河濱步道橋（跨越商業街河道）+ 河口石岸/小瀑布階
    bridge(b, -8.7, 14.05, -4.3, 14.05)
    for sx in (-8.15, -4.55):
        b.box("river_embankment", (0.55, 0.85, 3.6), (sx, 0.55, 16.6), "#9FB0BE")
        b.box("river_embankment_top", (0.7, 0.16, 3.6), (sx, 1.02, 16.6), LGREY)
    for i in range(3):
        b.box("river_fall_step", (2.7, 0.18, 0.55), (-6.35, 0.34 - i * 0.16, 17.9 + i * 0.5),
              "#7CD2F2")
    # 步行街（攤位兩排 + 燈籠 + 燈串跨街）
    for i, (x, c, label) in enumerate([(-16.5, CORAL, "烤香腸"), (-12.4, TEAL, "水果攤"),
                                       (-9.9, SUNNY, "糖葫蘆"), (-2.9, PINK, "雞蛋糕")]):
        stall(b, x, 14.05, c, ry=0, y=0.26, sign_text=label)
    for x in (-18.6, -14.4, -11.2, -8.9, -3.9, -1.2):
        lantern_pole(b, x, 14.05, y=0.26, color=CORAL if int(x) % 2 else SUNNY, h=2.25)
    for x0, x1 in [(-18.6, -14.4), (-14.4, -11.2), (-3.9, -1.2)]:
        string_lights(b, (x0, 2.7, 14.05), (x1, 2.7, 14.05), n=12)
        string_lights(b, (x0, 2.85, 15.15), (x1, 2.85, 15.15), n=12, sag=0.45)
    crate_stack(b, -19.3, 14.6, y=0.26, ry=12)
    crate_stack(b, -1.2, 14.8, y=0.26, ry=-18)
    for x in (-15.2, -9.8, -3.4):
        bench(b, x, 12.55, y=0.26, ry=180)
        flowerbed(b, x + 1.6, 12.55, y=0.26, r=0.62)
    b.cyl("district_sign_pole", 0.07, 1.5, (-0.6, 1.0, 16.4), DWOOD, seg=10)
    b.sign("district_sign", "商業街", 2.6, 0.85, (-0.6, 2.05, 16.4), CORAL, border=WHITE, rot=(-16, 0, 0))

    # ============ 現代城市（前右 + 東側）：街區建築/道路標線/紅綠燈/路燈/公車亭/車 ============
    # 前排大道（柏油 + 標線 + 斑馬線）
    b.box("avenue", (19.5, 0.14, 2.9), (10.5, 0.30, 14.35), "#4E5866")
    b.plane_tex("avenue_top", 19.4, 2.8, (10.5, 0.375, 14.35), tex("asphalt"), rot=(-90, 0, 0))
    for i in range(16):
        b.box("avenue_dash", (0.72, 0.025, 0.16), (1.9 + i * 1.18, 0.39, 14.35), SUNNY)
    for cx in (5.2, 12.8):  # 斑馬線
        for i in range(6):
            b.box("crosswalk", (0.5, 0.025, 0.34), (cx, 0.39, 13.25 + i * 0.44), WHITE)
    city_front = [("building-f.glb", "sky", "銀行大樓", "#1E7FB8"), ("building-g.glb", "coral", "百貨公司", CORAL),
                  ("building-b.glb", "teal", "健身中心", TEAL), ("building-d.glb", "sunny", "電影院", "#E8A13A"),
                  ("building-f.glb", "lav", "飯店 HOTEL", "#7B61C9")]
    for i, (model, var, label, bg) in enumerate(city_front):
        x = 2.6 + i * 4.05
        building(b, x, 16.15, model, 2.15, var, sign_text=label, sign_bg=bg,
                 awning_color=bg if i % 2 else None, y=0.26)
    car(b, 4.2, 13.65, SKY, ry=90, y=0.38)
    car(b, 9.6, 15.05, CORAL, ry=-90, y=0.38)
    car(b, 15.8, 13.65, SUNNY, ry=90, y=0.38)
    car(b, 18.3, 15.05, TEAL, ry=-90, y=0.38)
    for x, ry in [(4.3, 0), (13.7, 180)]:
        b.kenney(ROAD + "traffic-light.glb", (x, 0.26, 12.75), rot_y=ry, scale=3.4, name="traffic")
        b.cyl("traffic_pole_base", 0.16, 0.3, (x, 0.41, 12.75), GREY, seg=12)
    # 公車亭 + 站牌
    bx = 7.6
    b.box("bus_stop_roof", (2.5, 0.12, 1.05), (bx, 2.45, 12.7), TEAL)
    b.box("bus_stop_glass", (2.4, 1.5, 0.07), (bx, 1.35, 13.12), "#9ADCF5")
    for dx in (-1.15, 1.15):
        b.cyl("bus_stop_pole", 0.06, 2.2, (bx + dx, 1.36, 12.35), GREY, seg=10)
    bench(b, bx, 12.75, y=0.26, ry=180, color=TEAL)
    b.cyl("bus_sign_pole", 0.05, 2.6, (bx + 1.7, 1.56, 12.55), GREY, seg=8)
    b.sign("bus_sign", "公車站", 1.15, 0.55, (bx + 1.7, 2.75, 12.55), "#1E7FB8", border=WHITE)
    for x in (1.8, 6.2, 11.0, 15.4, 19.2):
        lamp(b, x, 12.55, y=0.26, ry=180)
        planter(b, x + 1.15, 12.55, y=0.26)
    # 東側高樓群 + 廣告看板
    towers = [(22.6, 7.5, "building-skyscraper-a.glb", 2.1, "sky"),
              (22.4, 2.6, "building-m.glb", 2.0, "pink"),
              (22.7, -2.6, "building-skyscraper-c.glb", 1.9, "teal"),
              (22.4, -7.8, "building-l.glb", 2.2, "lav"),
              (21.9, -12.2, "building-skyscraper-a.glb", 1.8, "coral")]
    for x, z, model, sc, var in towers:
        building(b, x, z, model, sc, var, y=0.30)
    b.box("billboard_post", (0.22, 2.6, 0.22), (20.6, 1.6, 10.6), GREY)
    b.sign("billboard", "Richman 技能大富翁", 4.4, 1.35, (20.6, 3.55, 10.6),
           "#1E7FB8", fg=SUNNY, border=WHITE, rot=(0, -24, 0))
    b.box("billboard_post2", (0.2, 2.2, 0.2), (20.4, 1.4, -5.2), GREY)
    b.sign("billboard2", "城市 CITY", 3.4, 1.1, (20.4, 3.1, -5.2), CORAL, border=WHITE, rot=(0, -70, 0))
    for z in (9.5, 5.2, 0.8, -4.2, -9.6):
        lamp(b, 19.9, z, y=0.30, ry=-90)
        tree(b, 20.15, z - 2.1, y=0.30, scale=1.45, kind="oak")
    car(b, 20.7, 5.8, PINK, ry=0, y=0.30)
    car(b, 20.7, -6.4, SKY, ry=180, y=0.30)
    b.sign("district_sign_city", "現代城市", 2.9, 0.9, (19.6, 1.9, 12.4), SKY,
           border=WHITE, rot=(-14, -18, 0))
    b.cyl("district_sign_pole_c", 0.07, 1.6, (19.6, 0.95, 12.4), DWOOD, seg=10)

    # ============ 文化藝術（後右）：博物館柱廊/廣場/旗幟/花壇樹籬/雕像 ============
    museum(b, 11.5, -15.3, y=0.34)
    # 廣場噴泉（小型）+ 雕像 + 樹籬花壇
    fountain(b, 4.2, -14.6, y=0.34, R=1.35)
    statue(b, 17.6, -14.8, y=0.34, ry=-14, color="#7E8A99")
    statue(b, 6.9, -16.3, y=0.34, ry=10, color="#8A6B4A")
    b.kenney(NAT + "statue_column.glb", (18.6, 0.34, -12.3), scale=2.6, name="statue_col")
    b.kenney(NAT + "statue_obelisk.glb", (2.6, 0.34, -16.4), scale=2.8, name="obelisk")
    hedge_row(b, 8.6, -12.35, 5.2, ry=0, y=0.34)
    hedge_row(b, 14.6, -12.35, 5.2, ry=0, y=0.34)
    hedge_row(b, 19.3, -15.2, 4.4, ry=90, y=0.34)
    for i, c in enumerate([CORAL, SUNNY, TEAL, PINK, LAV]):
        banner_pole(b, 3.4 + i * 3.4, -11.55, y=0.34, color=c, phase=i * 0.2)
    for x, z in [(5.8, -12.6), (17.2, -12.6), (9.8, -16.6), (15.4, -16.6)]:
        flowerbed(b, x, z, y=0.34, r=0.85)
    for x in (3.2, 19.6):
        bench(b, x, -13.4, y=0.34, ry=0)
        lamp(b, x + (0.9 if x < 10 else -0.9), -13.4, y=0.34, ry=0)
    b.sign("district_sign_culture", "文化藝術", 2.9, 0.9, (18.9, 1.55, -11.45),
           "#7B61C9", border=WHITE, rot=(14, -16, 0))
    for dx in (-1.2, 1.2):
        b.cyl("culture_sign_post", 0.06, 1.15, (18.9 + dx, 0.9, -11.45), DWOOD, seg=8)

    # ============ 娛樂觀光（後左）：摩天輪/旋轉木馬/馬戲帳/氣球/售票亭 ============
    ferris_wheel(b, -16.2, -14.6, y=0.30, R=3.45)
    carousel(b, -8.6, -14.9, y=0.30, R=1.8)
    circus_tent(b, -2.1, -15.3, y=0.30, R=2.15)
    ticket_booth(b, -12.3, -12.15, y=0.30, ry=8)
    ticket_booth(b, -5.9, -12.0, y=0.30, ry=-8)
    # 入口拱門 + 燈串
    for dx in (-2.1, 2.1):
        b.cyl("park_arch_pole", 0.16, 3.6, (-9.1 + dx, 2.1, -11.5), PINK, seg=14)
        b.sphere("park_arch_ball", 0.3, (-9.1 + dx, 4.05, -11.5), SUNNY)
    b.box("park_arch_beam", (5.0, 0.4, 0.34), (-9.1, 3.75, -11.5), CORAL)
    b.sign("sign_park", "娛樂觀光樂園", 4.0, 1.05, (-9.1, 3.75, -11.28), "#C93A6E", border=WHITE)
    for i, c in enumerate([SUNNY, TEAL, PINK, SKY, MINT]):
        flag = b.prism("park_flag", [(-0.24, 0), (0.24, 0), (0, -0.42)], 0.05,
                       (-10.5 + i * 0.7, 3.5, -11.28), c)
        b.anim_sway(flag, "z", 10.0, 2.1, phase=i * 0.2)
    string_lights(b, (-19.6, 3.3, -12.2), (-12.3, 3.3, -12.2), n=13)
    string_lights(b, (-5.9, 3.3, -12.2), (-0.6, 3.3, -12.2), n=11)
    for x, z in [(-19.6, -12.2), (-0.6, -12.2)]:
        b.cyl("string_pole", 0.07, 3.1, (x, 1.85, z), DWOOD, seg=10)
    for i, c in enumerate([CORAL, SKY, SUNNY, PINK]):
        bx, bz = -14.6 + i * 1.15, -11.7
        balloon = b.ball("park_balloon", 0.34, (bx, 3.1, bz), c, scale=(1, 1.18, 1))
        b.anim_bob(balloon, (bx, 3.1, bz), 0.22, 3.2, phase=i * 0.28)
        b.tube("balloon_string", (bx, 0.35, bz), (bx, 2.68, bz), 0.016, GREY, seg=6)
        b.box("balloon_weight", (0.3, 0.3, 0.3), (bx, 0.45, bz), GOLD)
    for x in (-18.9, -6.9, -1.4):
        bench(b, x, -12.15, y=0.30, ry=0)
        flowerbed(b, x + 1.5, -12.15, y=0.30, r=0.6)

    # ============ 海濱（左側）：沙灘/碼頭木棧道/燈塔/棕櫚/遮陽傘/船 ============
    # 木棧道碼頭（向西伸入海面）+ 欄杆 + 燈
    pier_y = 0.42
    for i in range(9):
        x = -24.6 - i * 0.62
        b.box("pier_plank", (0.56, 0.14, 2.5), (x, pier_y, 1.2), WOOD if i % 2 else "#C2905F")
    for dx in (-24.8, -27.2, -29.6):
        for dz in (0.25, 2.15):
            b.cyl("pier_post", 0.13, 1.15, (dx, -0.05, dz), DWOOD, seg=10)
    for dz in (0.08, 2.32):
        b.tube("pier_rail", (-24.5, pier_y + 0.85, dz), (-30.0, pier_y + 0.85, dz),
               0.055, DWOOD, seg=8)
        for i in range(6):
            b.cyl("pier_rail_post", 0.05, 0.85, (-24.7 - i * 1.05, pier_y + 0.43, dz),
                  DWOOD, seg=8)
    lamp(b, -29.7, 0.35, y=pier_y + 0.07, ry=90, scale=2.2)
    crate_stack(b, -29.3, 1.95, y=pier_y + 0.07, ry=20)
    b.sign("sign_pier", "海濱碼頭", 2.2, 0.7, (-24.4, 1.75, 1.2), TEAL, border=WHITE, rot=(0, 90, 0))
    b.cyl("pier_sign_pole", 0.06, 1.7, (-24.4, 0.95, 1.2), DWOOD, seg=8)
    # 燈塔（礁石上）+ 救生員塔
    for dx, dz, s in [(0, 0, 2.2), (1.1, 0.7, 1.5), (-1.0, 0.8, 1.3), (0.5, -1.0, 1.1)]:
        rock(b, -22.6 + dx, 6.8 + dz, y=0.12, s=s)
    lighthouse(b, -22.6, 6.8, y=0.42, s=2.55)
    # 救生員瞭望塔
    lx, lz = -22.9, -3.4
    for dx, dz in [(-0.55, -0.55), (0.55, -0.55), (-0.55, 0.55), (0.55, 0.55)]:
        b.box("lifeguard_leg", (0.13, 2.1, 0.13), (lx + dx, 1.28, lz + dz), WHITE,
              rot=(dz * 8, 0, -dx * 8))
    b.box("lifeguard_cab", (1.55, 1.05, 1.55), (lx, 2.85, lz), WHITE)
    b.box("lifeguard_stripe", (1.6, 0.32, 1.6), (lx, 2.62, lz), RED)
    b.roof("lifeguard_roof", 1.9, 0.62, 1.9, (lx, 3.38, lz), RED)
    b.sign("sign_lifeguard", "救生站", 1.25, 0.48, (lx, 3.05, lz + 0.84), RED, border=WHITE)
    b.torus("life_ring", 0.34, 0.11, (lx + 0.85, 2.5, lz + 0.4), WHITE, rot=(0, 55, 0))
    b.torus("life_ring_red", 0.34, 0.115, (lx + 0.85, 2.5, lz + 0.4), RED, rot=(90, 55, 0))
    # 棕櫚 / 遮陽傘 / 沙灘椅 / 衝浪板 / 沙灘球
    for x, z, sc, kind in [(-21.2, 10.6, 1.9, "palm"), (-23.6, 3.4, 1.7, "palm"),
                           (-21.0, -6.8, 1.85, "palm"), (-23.4, -9.8, 1.6, "palm_short"),
                           (-20.6, -11.6, 1.5, "palm_short"), (-23.8, 11.8, 1.55, "palm_short")]:
        tree(b, x, z, y=0.24, scale=sc, kind=kind)
    for x, z, var in [(-22.4, 9.2, "coral"), (-21.6, -1.6, "sky"), (-22.8, -8.2, "sunny")]:
        b.kenney(COM + "detail-parasol-a.glb", (x, 0.24, z), scale=3.4, variant=var, name="parasol")
        for dx, c in [(-0.75, TEAL), (0.75, PINK)]:
            b.box("beach_chair", (0.62, 0.1, 1.35), (x + dx, 0.48, z + 0.55), c, rot=(-16, dx * 14, 0))
            b.box("beach_chair_back", (0.62, 0.85, 0.1), (x + dx, 0.78, z - 0.05), c, rot=(28, dx * 14, 0))
        b.ball("beach_ball", 0.34, (x + 1.15, 0.58, z + 1.0), PINK)
        b.ball("beach_ball2", 0.26, (x - 1.2, 0.5, z + 1.15), SKY)
    for i, c in enumerate([CORAL, TEAL, SUNNY]):
        b.box("surfboard", (0.46, 1.75, 0.08), (-20.9 + i * 0.72, 1.05, -5.4), c,
              rot=(-13, i * 9 - 9, 0))
        b.box("surfboard_stripe", (0.14, 1.75, 0.09), (-20.9 + i * 0.72, 1.05, -5.4), WHITE,
              rot=(-13, i * 9 - 9, 0))
    # 沙堡 + 貝殼星
    b.cyl("sandcastle", 0.62, 0.75, (-21.8, 0.62, 4.9), "#E8BE62", seg=18, r2=0.45)
    for dx, dz in [(-0.72, 0.4), (0.72, 0.4), (0, -0.68)]:
        b.cyl("sandcastle_tower", 0.3, 1.0, (-21.8 + dx, 0.74, 4.9 + dz), "#E8BE62", seg=14, r2=0.22)
        b.cyl("sandcastle_cone", 0.34, 0.42, (-21.8 + dx, 1.45, 4.9 + dz), CORAL, seg=14, r2=0.03)
    b.prism("starfish", v2.star_pts(0.34, 0.16), 0.1, (-20.7, 0.32, 6.3), CORAL, rot=(-90, 0, 24))
    b.prism("starfish2", v2.star_pts(0.26, 0.12), 0.09, (-23.1, 0.32, -6.1), SUNNY, rot=(-90, 0, -18))
    # 船（海上，浮沉動畫）+ 獨木舟
    boat(b, -27.8, -5.2, y=-0.12, ry=32, s=2.5)
    boat(b, 27.4, 9.0, y=-0.12, ry=-58, s=2.0)
    b.kenney(NAT + "canoe.glb", (-26.2, -0.05, 8.6), rot_y=24, scale=2.4, name="canoe")
    b.sign("district_sign_sea", "海濱", 2.4, 0.85, (-20.3, 1.85, -12.6), TEAL,
           border=WHITE, rot=(0, 32, 0))
    b.cyl("sea_sign_pole", 0.07, 1.7, (-20.3, 0.95, -12.6), DWOOD, seg=8)

    # ============ 農業（中央東）：田地作物行列/穀倉筒倉/風車/圍欄/稻草人 ============
    # 田地 A：玉米行列（土壤紋理 + 作物列）
    ground_patch(b, 11.6, 5.6, 7.6, 4.6, "soil", 0.30, "#6E4525")
    for row in range(5):
        for col in range(7):
            b.kenney(NAT + "crops_cornStageD.glb",
                     (8.45 + col * 1.02, 0.32, 3.95 + row * 0.82),
                     rot_y=(row * 40 + col * 17) % 360, scale=1.18, name="corn")
    # 田地 B：小麥 + 南瓜/瓜/胡蘿蔔
    ground_patch(b, 11.8, -4.6, 7.2, 4.2, "field", 0.30, "#7A9A4A")
    for row in range(3):
        for col in range(6):
            b.kenney(NAT + "crops_wheatStageB.glb",
                     (9.1 + col * 1.12, 0.32, -5.9 + row * 1.05),
                     rot_y=(col * 53) % 360, scale=1.55, name="wheat")
    for i, f in enumerate(["crop_pumpkin.glb", "crop_melon.glb", "crop_carrot.glb",
                           "crop_turnip.glb", "crop_pumpkin.glb"]):
        b.kenney(NAT + f, (8.9 + i * 1.35, 0.32, -2.95), scale=1.7, name="crop")
    # 穀倉 + 筒倉 + 風車
    b.kenney(SUB + "building-type-g.glb", (14.6, 0.23, 1.7), rot_y=-12, scale=2.5,
             variant="coral", name="barn")
    b.sign("sign_barn", "穀倉農場", 2.3, 0.72, (14.35, 2.35, 3.35), "#B03A2E",
           border=WHITE, rot=(0, -12, 0))
    awning(b, 14.35, 1.55, 3.42, 2.4, CORAL, ry=-12)
    for dx, dz in [(2.35, -0.7), (3.35, 0.55)]:
        b.cyl("silo", 0.62, 3.1, (14.6 + dx, 1.78, 1.7 + dz), LGREY, seg=20)
        b.cyl("silo_roof", 0.7, 0.72, (14.6 + dx, 3.68, 1.7 + dz), CORAL, seg=20, r2=0.06)
        b.cyl("silo_band", 0.64, 0.16, (14.6 + dx, 2.6, 1.7 + dz), GREY, seg=20)
    windmill(b, 5.2, 7.0, y=0.23, s=2.85)
    scarecrow(b, 8.1, 8.0, y=0.32)
    tractor(b, 13.2, -0.9, ry=24, y=0.23)
    # 圍欄（田地邊）+ 乾草捆 + 向日葵列
    for i in range(6):
        b.kenney(NAT + "fence_simple.glb", (8.35 + i * 1.32, 0.30, 8.15), scale=1.35, name="fence")
        b.kenney(NAT + "fence_simple.glb", (8.6 + i * 1.32, 0.30, -6.95), scale=1.35, name="fence")
    for hx, hz, ry in [(7.2, 3.4, 0), (7.9, 2.7, 40), (15.3, -3.2, 15)]:
        b.cyl("hay_bale", 0.55, 0.95, (hx, 0.78, hz), "#E8C84D", rot=(0, ry, 0), axis="x", seg=20)
        b.torus("hay_band", 0.56, 0.045, (hx, 0.78, hz), "#C9A227", rot=(0, ry + 90, 0))
    for i in range(6):
        sx, sz = 4.6 + i * 0.95, 4.35
        b.cyl("sunflower_stem", 0.045, 1.35, (sx, 0.9, sz), DGRASS, seg=8)
        b.cyl("sunflower", 0.3, 0.09, (sx, 1.68, sz), SUNNY, axis="z", seg=18)
        b.cyl("sunflower_core", 0.16, 0.11, (sx, 1.68, sz + 0.02), DWOOD, axis="z", seg=14)
        b.ball("sunflower_leaf", 0.17, (sx + 0.2, 0.95, sz), GRASS, scale=(1.3, 0.4, 0.7))
    crate_stack(b, 16.6, 4.4, y=0.23, ry=-14)
    b.sign("district_sign_farm", "農業", 2.4, 0.85, (6.9, 1.8, 8.35), DGRASS,
           border=WHITE, rot=(-14, 0, 0))
    b.cyl("farm_sign_pole", 0.07, 1.6, (6.9, 0.95, 8.35), DWOOD, seg=8)

    # ============ 中央花園：大噴泉廣場 + 涼亭 + 池塘公園 ============
    ground_patch(b, -1.8, -0.8, 8.6, 8.2, "plaza", 0.27, "#C9B88A")
    fountain(b, -1.8, -0.8, y=0.27, R=2.05)
    for i, c in enumerate([CORAL, SUNNY, TEAL, PINK]):
        a = math.radians(i * 90 + 45)
        bench(b, -1.8 + 3.6 * math.cos(a), -0.8 + 3.6 * math.sin(a), y=0.27,
              ry=-math.degrees(a) + 90)
        lamp(b, -1.8 + 4.35 * math.cos(a + 0.5), -0.8 + 4.35 * math.sin(a + 0.5),
             y=0.27, ry=180)
        flowerbed(b, -1.8 + 3.55 * math.cos(a + 0.78), -0.8 + 3.55 * math.sin(a + 0.78),
                  y=0.27, r=0.7)
    # 西北公園池塘 + 涼亭 + 鴨子
    px, pz = -11.8, 4.6
    b.cyl("pond_rim", 2.85, 0.2, (px, 0.28, pz), SAND, seg=36)
    b.cyl("pond", 2.55, 0.22, (px, 0.31, pz), WATER, seg=36)
    disc_tex(b, "pond_top", 2.5, (px, 0.43, pz), tex("water"))
    for i, (dx, dz) in enumerate([(-0.9, 0.5), (0.75, -0.65)]):
        b.ball("duck_body", 0.3, (px + dx, 0.58, pz + dz), WHITE, scale=(1.25, 0.8, 1))
        b.ball("duck_head", 0.19, (px + dx + 0.3, 0.85, pz + dz), WHITE)
        b.cyl("duck_beak", 0.09, 0.2, (px + dx + 0.52, 0.82, pz + dz), "#F07D1E",
              axis="x", seg=10, r2=0.03)
    for i in range(7):
        a = math.radians(i * 51)
        rock(b, px + 2.8 * math.cos(a), pz + 2.8 * math.sin(a), y=0.22, s=rng.uniform(0.7, 1.1))
    gx, gz = -13.7, 6.5
    b.cyl("gazebo_floor", 1.45, 0.24, (gx, 0.34, gz), WOOD, seg=8)
    for i in range(6):
        a = math.radians(i * 60 + 30)
        b.cyl("gazebo_pole", 0.09, 2.2, (gx + 1.2 * math.cos(a), 1.55, gz + 1.2 * math.sin(a)),
              WHITE, seg=10)
    striped_cone(b, "gazebo_roof", 1.72, 1.1, (gx, 3.2, gz), TEAL, WHITE, seg=16, r2=0.14)
    b.ball("gazebo_top", 0.2, (gx, 3.95, gz), GOLD)
    bench(b, gx, gz, y=0.46, ry=24)
    # 山丘 + 松樹（後排與角落高低差）
    for hx, hz, hr in [(-0.8, -16.2, 2.2), (2.2, -16.4, 1.7), (-20.2, -15.4, 2.0),
                       (20.6, 15.5, 1.9), (-20.6, 15.3, 1.7)]:
        b.sphere("hill", hr, (hx, 0.02, hz), DGRASS, scale=(1, 0.42, 1))
        tree(b, hx, hz, y=0.02 + hr * 0.4, scale=1.3, kind="pine")
        tree(b, hx + hr * 0.55, hz + 0.4, y=0.02 + hr * 0.3, scale=1.05, kind="pine")


def _planting(b):
    """定點植栽（填補散布到不了的口袋區：河岸/西南草坪/公園邊/農場邊）。"""
    trees = [(-12.0, -4.8, "oak"), (-14.2, -6.2, "fat"), (-10.5, -6.8, "pine"),
             (-14.0, 1.8, "oak"), (-8.6, 7.6, "fat"), (-4.2, 7.4, "oak"),
             (-4.0, 1.2, "fat"), (-4.3, -3.6, "oak"), (-4.1, -7.8, "pine"),
             (1.9, 7.6, "oak"), (3.9, -4.6, "fat"), (6.6, -5.6, "oak"),
             (-13.8, -1.8, "fat"), (14.8, 8.6, "oak"), (-19.8, 13.2, "oak"),
             (18.9, 13.0, "fat"), (-9.2, -12.2, "pine"), (0.8, -12.4, "oak"),
             (7.4, 8.7, "fat"), (-15.6, 6.4, "oak")]
    for x, z, kind in trees:
        tree(b, x, z, scale=rng.uniform(1.35, 1.8), kind=kind)
    for x, z in [(-11.2, -5.6), (-13.2, 3.2), (-4.6, 4.4), (-4.5, -5.8),
                 (2.8, -6.2), (12.4, 8.8), (-18.8, -13.0), (19.2, -13.2),
                 (-8.8, -7.6), (5.8, 3.9)]:
        flowerbed(b, x, z, r=rng.uniform(0.6, 0.85))
    for x, z in [(-14.8, -4.2), (-9.6, 2.6), (-4.4, -1.2), (0.6, -7.4),
                 (8.2, -7.8), (-20.6, 12.4), (20.4, 12.8), (-12.8, 8.6)]:
        bush(b, x, z, s=rng.uniform(0.95, 1.3))
    for x, z, ry in [(-4.5, 6.2, 90), (-4.4, -6.6, 90), (-12.6, -3.4, 0),
                     (6.2, 8.6, 180), (-13.4, 0.4, 90)]:
        bench(b, x, z, ry=ry)
        lamp(b, x + 1.1, z, ry=180)

# ---------------------------------------------------------------- 散布裝飾（避開格/路/河/地標）
EXCLUDE_RECTS = [  # (cx, cz, hw, hd) 地標區不散布
    (-10.5, 14.6, 10, 2.6), (10.5, 14.8, 10, 2.8), (21.8, -1.5, 3.4, 13),
    (10.5, -14.6, 10, 3.2), (-11.5, -14.4, 10, 3.4), (-22.2, 0, 3.6, 13.5),
    (11.6, 5.6, 4.6, 3.2), (11.8, -4.6, 4.4, 3.0), (14.8, 1.2, 3.6, 2.6),
    (-1.8, -0.8, 4.8, 4.6), (-11.8, 4.6, 3.6, 3.6), (-14.6, 7.3, 2.4, 2.4),
    (5.4, 6.9, 2.0, 2.0),
]

def _clear(x, z, tile_r=2.75, road_r=2.05):
    if abs(x) > 23.6 or abs(z) > 16.3:
        return False
    for tx, tz in TILE_POS_V3:
        if math.hypot(x - tx, z - tz) < tile_r:
            return False
    for src, dsts in enumerate(NEXT_EDGES):
        ax, az = TILE_POS_V3[src]
        for dst in dsts:
            bx, bz = TILE_POS_V3[dst]
            if seg_dist(x, z, ax, az, bx, bz) < road_r:
                return False
    for i in range(len(RIVER) - 1):
        if seg_dist(x, z, *RIVER[i], *RIVER[i + 1]) < 2.5:
            return False
    for cx, cz, hw, hd in EXCLUDE_RECTS:
        if abs(x - cx) < hw and abs(z - cz) < hd:
            return False
    return True

def _scatter(b):
    placed = []
    def try_place(n, fn, tile_r=2.75, road_r=2.05, min_gap=1.7):
        done, tries = 0, 0
        while done < n and tries < n * 60:
            tries += 1
            x, z = rng.uniform(-23.5, 23.5), rng.uniform(-16.2, 16.2)
            if not _clear(x, z, tile_r, road_r):
                continue
            if any(math.hypot(x - px, z - pz) < min_gap for px, pz in placed):
                continue
            placed.append((x, z))
            fn(x, z)
            done += 1
        return done
    kinds = ["oak", "default", "fat", "pine", "oak", "fat"]
    n_tree = try_place(95, lambda x, z: tree(
        b, x, z, scale=rng.uniform(1.2, 1.9), kind=rng.choice(kinds)),
        tile_r=2.5, road_r=1.8, min_gap=1.55)
    n_lamp = try_place(42, lambda x, z: lamp(b, x, z, ry=rng.choice([0, 90, 180, 270])),
                       tile_r=2.35, road_r=1.65, min_gap=1.9)
    n_bench = try_place(22, lambda x, z: bench(b, x, z, ry=rng.choice([0, 45, 90, 135, 180])),
                        tile_r=2.4, road_r=1.7, min_gap=1.8)
    n_flower = try_place(38, lambda x, z: flowerbed(b, x, z, r=rng.uniform(0.55, 0.9)),
                         tile_r=2.35, road_r=1.65, min_gap=1.45)
    n_bush = try_place(44, lambda x, z: bush(b, x, z, s=rng.uniform(0.8, 1.3)),
                       tile_r=2.3, road_r=1.6, min_gap=1.25)
    n_rock = try_place(18, lambda x, z: rock(b, x, z, s=rng.uniform(0.7, 1.4)),
                       tile_r=2.3, road_r=1.6, min_gap=1.6)
    print(f"scatter: trees={n_tree} lamps={n_lamp} benches={n_bench} "
          f"flowers={n_flower} bushes={n_bush} rocks={n_rock}")

if __name__ == "__main__":
    board_scene_v3().export("board_scene_v3.glb")
