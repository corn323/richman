"""Richman full map rebuilt in Blender: single terrain mesh, continuous ribbon
roads, every building/facility/landmark one complete joined+beveled mesh.
Country-flavoured details per property tile, integrated into the building.
Run: blender -b --python build_blender_map.py
Outputs: ../blender-map/ (GLBs, previews, manifest data)
Coords: data position is Godot [x,y,z]; Blender = (x, -z, y). glTF export
converts back to Godot Y-up with matching x/z.
"""
import bpy, math, os, json, random
from mathutils import Vector

random.seed(11)
HERE = os.path.dirname(os.path.abspath(__file__))
FORK = os.path.abspath(os.path.join(HERE, '..'))
OUT = os.path.join(FORK, 'blender-map')
PREV = os.path.join(OUT, 'previews')
ASSETS = os.path.join(OUT, 'GodotProject', 'Assets')
for d in (OUT, PREV, ASSETS + '/board', ASSETS + '/facilities', ASSETS + '/buildings'):
    os.makedirs(d, exist_ok=True)
DATA = json.load(open(os.path.join(FORK, 'board_fork_data.json')))
TILES = DATA['tiles']
FONT = '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

MAP_SCALE = 1.0  # 48-tile data already at final scale  # bigger island / wider tile spacing, buildings stay small
def B(pos):  # godot [x,y,z] -> blender Vector
    return Vector((pos[0]*MAP_SCALE, -pos[2]*MAP_SCALE, pos[1]))
TILE_B = {t['index']: B(t['position']) for t in TILES}

# ---------------- materials ----------------
def mat(name, rgb, rough=0.8, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    bsdf = m.node_tree.nodes['Principled BSDF']
    _g = sum(rgb)/3.0; rgb = tuple(c*0.72+_g*0.28 for c in rgb)  # desaturate
    bsdf.inputs['Base Color'].default_value = (*(c**2.2 for c in rgb), 1)
    bsdf.inputs['Roughness'].default_value = rough
    bsdf.inputs['Metallic'].default_value = metal
    return m

M = {}
def defm(name, rgb, rough=0.8, metal=0.0):
    M[name] = mat(name, rgb, rough, metal); return M[name]
defm('trim', (0.97,0.94,0.87), .7); defm('stone', (0.70,0.66,0.58), .92)
defm('glass', (0.17,0.35,0.48), .15, .35); defm('glass_warm', (0.98,0.80,0.45), .3)
defm('wood', (0.52,0.36,0.23), .82); defm('wood_dark', (0.38,0.26,0.17), .85)
defm('gold', (0.85,0.64,0.22), .35, .7); defm('red', (0.72,0.27,0.23), .6)
defm('teal', (0.23,0.55,0.52), .6); defm('navy', (0.20,0.30,0.48), .65)
defm('asphalt', (0.235,0.26,0.30), .96); defm('asphalt2', (0.27,0.30,0.34), .96)
defm('line', (0.95,0.92,0.82), .8); defm('chev', (0.93,0.78,0.36), .7)
defm('curb', (0.76,0.72,0.64), .92); defm('walk', (0.83,0.79,0.69), .94)
defm('leaf', (0.34,0.57,0.32), .92); defm('leaf2', (0.46,0.67,0.38), .92)
defm('leaf_pine', (0.24,0.45,0.34), .92); defm('trunk', (0.40,0.29,0.19), .92)
defm('water', (0.30,0.58,0.72), .18, .1); defm('sand', (0.90,0.82,0.62), .95)
defm('white', (0.96,0.95,0.92), .75); defm('black', (0.16,0.17,0.20), .7)
defm('orange', (0.88,0.52,0.26), .65); defm('purple', (0.48,0.36,0.62), .65)
defm('pink', (0.90,0.62,0.66), .7); defm('mint', (0.62,0.82,0.72), .75)
# zone palettes: wall, roof
ZONE = {
 'harbor':  ((0.90,0.84,0.72), (0.30,0.50,0.52)),
 'oldtown': ((0.90,0.78,0.62), (0.62,0.36,0.26)),
 'green':   ((0.86,0.88,0.78), (0.38,0.55,0.38)),
 'tech':    ((0.82,0.85,0.88), (0.30,0.38,0.50)),
 'arts':    ((0.90,0.80,0.74), (0.55,0.34,0.38)),
 'skyline': ((0.84,0.82,0.80), (0.34,0.40,0.52)),
}
for z,(w,r) in ZONE.items():
    defm('wall_'+z, w, .86); defm('roof_'+z, r, .8)

def assign(o, material):
    if o.data.materials: o.data.materials[0] = material
    else: o.data.materials.append(material)
    return o

# ---------------- primitives (built at origin, front = +Y) ----------------
def box(name, loc, scale, material, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name; o.dimensions = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return assign(o, material)
def cyl(name, loc, radius, depth, material, rot=(0,0,0), verts=18, r2=None):
    bpy.ops.mesh.primitive_cone_add(location=loc, rotation=rot, radius1=radius,
        radius2=radius if r2 is None else r2, depth=depth, vertices=verts)
    o = bpy.context.active_object; o.name = name
    return assign(o, material)
def sphere(name, loc, radius, material, scale=(1,1,1), seg=20):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=loc,
        segments=seg, ring_count=max(8, seg//2))
    o = bpy.context.active_object; o.name = name; o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return assign(o, material)
def ico(name, loc, radius, material, scale=(1,1,1), sub=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=radius, location=loc)
    o = bpy.context.active_object; o.name = name; o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return assign(o, material)
def torus(name, loc, major, minor, material, rot=(0,0,0)):
    bpy.ops.mesh.primitive_torus_add(location=loc, rotation=rot,
        major_radius=major, minor_radius=minor, major_segments=36, minor_segments=10)
    o = bpy.context.active_object; o.name = name
    return assign(o, material)
def prism(name, loc, w, d, h, material, ridge_x=True):
    x, y = w/2, d/2
    if ridge_x:
        verts = [(-x,-y,0),(x,-y,0),(x,y,0),(-x,y,0),(-x,0,h),(x,0,h)]
        faces = [(0,1,5,4),(2,3,4,5),(0,3,2,1),(0,4,3),(1,2,5)]
    else:
        verts = [(-x,-y,0),(x,-y,0),(x,y,0),(-x,y,0),(0,-y,h),(0,y,h)]
        faces = [(0,1,4),(1,2,5,4),(2,3,5),(3,0,4,5),(0,3,2,1)]
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); scene.collection.objects.link(o)
    o.location = loc
    return assign(o, material)
def poly(name, pts2d, z, thick, material):
    me = bpy.data.meshes.new(name)
    me.from_pydata([(p[0], p[1], 0) for p in pts2d], [], [tuple(range(len(pts2d)))])
    me.update()
    o = bpy.data.objects.new(name, me); scene.collection.objects.link(o)
    o.location = (0, 0, z)
    mod = o.modifiers.new('sol', 'SOLIDIFY'); mod.thickness = thick
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return assign(o, material)
def text_mesh(body, loc, size, material, rot=(math.pi/2, 0, math.pi)):
    bpy.ops.object.text_add(location=loc, rotation=rot)
    t = bpy.context.active_object
    t.data.body = body; t.data.align_x = 'CENTER'; t.data.align_y = 'CENTER'
    t.data.size = size; t.data.extrude = 0.025; t.data.resolution_u = 1
    try:
        t.data.font = bpy.data.fonts.load(FONT)
    except Exception as e:
        print('FONT FAIL', e)
    bpy.ops.object.convert(target='MESH')
    return assign(bpy.context.active_object, material)
def join_parts(parts, name, bevel=0.03):
    parts = [p for p in parts if p is not None]
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1: bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    if bevel > 0:
        mod = o.modifiers.new('bevel', 'BEVEL')
        mod.width = bevel; mod.segments = 1; mod.limit_method = 'ANGLE'
        bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.shade_smooth()
    wn = o.modifiers.new('wn', 'WEIGHTED_NORMAL')
    bpy.ops.object.modifier_apply(modifier=wn.name)
    return o
def place(o, loc, rot_z=0.0, scale=1.0):
    o.location = loc; o.rotation_euler.z = rot_z
    if scale != 1.0: o.scale = (scale, scale, scale)
    return o

# ---------------- route splines ----------------
def catmull(pts, closed=False, per=14):
    P = pts[:]
    if closed: ext = [P[-1]] + P + [P[0], P[1]]
    else: ext = [P[0]*2-P[1]] + P + [P[-1]*2-P[-2]]
    out = []
    for i in range(len(ext)-3):
        p0,p1,p2,p3 = ext[i:i+4]
        for j in range(per):
            t = j/per; t2,t3 = t*t, t*t*t
            out.append(0.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t2+(-p0+3*p1-3*p2+p3)*t3))
    if not closed: out.append(P[-1].copy())
    return out
ROUTES = [('main', catmull([TILE_B[i] for i in DATA['routes'][0]], closed=True, per=10), True),
          ('branchA', catmull([TILE_B[i] for i in DATA['routes'][1]], per=10), False),
          ('branchB', catmull([TILE_B[i] for i in DATA['routes'][2]], per=10), False)]
ROAD_PTS = [pt for _, pts, _ in ROUTES for pt in pts]
def dist_road(x, y):
    return min(math.hypot(x-p.x, y-p.y) for p in ROAD_PTS[::3])

def river_x(y):  # blender coords; river runs north-south east of center
    return 9.4 + 1.6*math.sin(y*0.11)
def ground_h(x, y):
    # elevation field from tiles (IDW)
    num = den = 0.0
    for t in TILES:
        p = TILE_B[t['index']]
        w = 1.0/((x-p.x)**2 + (y-p.y)**2 + 6.0)
        num += w*p.z; den += w
    e = num/den
    d = math.sqrt((x/41.9)**2 + (y/28.4)**2)  # island ellipse
    mask = max(0.0, min(1.0, (1.06-d)/0.16))
    mask = mask*mask*(3-2*mask)
    dr = dist_road(x, y)
    wild = max(0.0, min(1.0, (dr-4.6)/6.0))  # sculpt away from road
    hills = (0.55*math.exp(-((x-21)**2+(y-16)**2)/90.0)
             + 0.45*math.exp(-((x+20)**2+(y-13)**2)/110.0)
             + 0.10*math.sin(x*0.22)*math.cos(y*0.26))
    h = e - 0.07 + hills*wild
    # river carve (not under road bridges: keep banks, road deck spans it)
    rd = abs(x - river_x(y))
    if rd < 2.4 and -24 < y < 24:
        t = max(0.0, (2.4-rd)/2.4)
        h = h*(1-t*0.92) + (-0.35)*(t*0.92)
    return h*mask + (-1.5)*(1-mask)

# ---------------- terrain: one sculpted mesh, vertex-color zoning ----------------
def terrain():
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=124, y_subdivisions=86, size=1)
    o = bpy.context.active_object; o.name = 'terrain_island'
    o.dimensions = (94, 65, 0); bpy.ops.object.transform_apply(scale=True)
    me = o.data
    col = me.color_attributes.new(name='Col', type='FLOAT_COLOR', domain='POINT')
    for i, v in enumerate(me.vertices):
        x, y = v.co.x, v.co.y
        h = ground_h(x, y); v.co.z = h
        g = 0.93 + 0.11*math.sin(x*1.9+y*2.6)*math.cos(x*0.7-y*1.3)
        if h < 0.16: c = (0.90,0.82,0.62)          # beach sand
        elif abs(x-river_x(y)) < 2.1 and h < 0.25: c = (0.78,0.74,0.58)
        elif -13.5 < x < -3.5 and -12 < y < -4.2:  # farm field (blender y=-godot z)
            c = (0.58,0.66,0.42) if int((x+13.5)*1.0) % 2 else (0.50,0.61,0.39)
        elif math.hypot(x+1.4, y-1.4) < 6.5: c = (0.79,0.75,0.64)  # central plaza
        else: c = (0.47*g, 0.62*g, 0.43*g)
        col.data[i].color = (*(cc**2.2 for cc in c), 1)
    m = bpy.data.materials.new('terrain_mat'); m.use_nodes = True
    bsdf = m.node_tree.nodes['Principled BSDF']
    vc = m.node_tree.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Col'
    m.node_tree.links.new(vc.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.96
    assign(o, m)
    bpy.ops.object.shade_smooth()
    return o

def water():
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0.0))
    o = bpy.context.active_object; o.name = 'water'
    o.dimensions = (210, 155, 0); bpy.ops.object.transform_apply(scale=True)
    return assign(o, M['water'])

# ---------------- continuous ribbon roads ----------------
PROFILE = [(-2.55,0.00,2),(-2.48,0.15,2),(-1.78,0.16,2),(-1.70,0.16,3),
           (-1.62,0.02,3),(-1.55,0.015,0),(-1.38,0.04,1),(-1.22,0.04,1),
           (-1.15,0.02,0),(-0.6,0.05,0),(0,0.065,0),(0.6,0.05,0),
           (1.15,0.02,0),(1.22,0.04,1),(1.38,0.04,1),(1.55,0.015,0),
           (1.62,0.02,3),(1.70,0.16,3),(1.78,0.16,2),(2.48,0.15,2),(2.55,0.00,2)]
def ribbon(name, pts, closed, edge_mat):
    verts, faces, fmat = [], [], []
    n = len(pts)
    for i, p in enumerate(pts):
        q = pts[(i+1) % n] if closed else pts[min(i+1, n-1)]
        r = pts[(i-1) % n] if closed else pts[max(i-1, 0)]
        tan = (q-r); tan.z = 0; tan.normalize()
        nor = Vector((-tan.y, tan.x, 0))
        for off, z, _ in PROFILE:
            verts.append((p.x+nor.x*off, p.y+nor.y*off, p.z+0.05+z))
    np_ = len(PROFILE)
    rng = range(n) if closed else range(n-1)
    for i in rng:
        i2 = (i+1) % n
        for k in range(np_-1):
            a, b = i*np_+k, i2*np_+k
            faces.append((a, b, b+1, a+1)); fmat.append(PROFILE[k][2])
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); scene.collection.objects.link(o)
    for m in (M['asphalt'], edge_mat, M['walk'], M['curb']):
        o.data.materials.append(m)
    for poly, mi in zip(me.polygons, fmat):
        poly.material_index = mi; poly.use_smooth = True
    return o

def junction_disc(center, radius=2.5):
    parts = [cyl('jdisc', (center.x, center.y, center.z+0.075), radius, 0.05,
                 M['asphalt'], verts=28)]
    ring = torus('jring', (center.x, center.y, center.z+0.11), radius-0.55, 0.07, M['teal'])
    ring.scale.z = 0.35; bpy.ops.object.transform_apply(scale=True)
    parts.append(ring)
    return join_parts(parts, 'junction', bevel=0.01)

def road_markings():
    parts = []
    for name, pts, closed in ROUTES:
        # arc-length walk for dashes + chevrons
        acc = 0.0; next_dash = 1.2; next_chev = 4.0
        n = len(pts)
        for i in range(n if closed else n-1):
            p, q = pts[i], pts[(i+1) % n]
            seg = (q-p).length; acc += seg
            tan = (q-p); tan.z = 0
            if tan.length == 0: continue
            tan.normalize(); ang = math.atan2(tan.y, tan.x)
            if acc >= next_dash:
                next_dash += 2.7
                d = box('dash', (p.x, p.y, p.z+0.135), (1.15, 0.17, 0.025),
                        M['line'], rot=(0,0,ang))
                parts.append(d)
            if acc >= next_chev:
                next_chev += 6.4
                c = poly('chev', [(0.55,0),(-0.05,0.5),(-0.4,0.5),(0.02,0),
                                  (-0.4,-0.5),(-0.05,-0.5)], 0, 0.025, M['chev'])
                c.location = (p.x, p.y, p.z+0.13); c.rotation_euler.z = ang
                parts.append(c)
    return join_parts(parts, 'road_markings', bevel=0.006)

def bridges_and_tunnel():
    parts = []
    for name, pts, closed in ROUTES:
        for i in range(len(pts)-1):
            p = pts[i]
            if abs(p.x - river_x(p.y)) < 2.3 and -16 < p.y < 16:
                q = pts[i+1]; tan = q-p; tan.z = 0; tan.normalize()
                nor = Vector((-tan.y, tan.x, 0)); ang = math.atan2(tan.y, tan.x)
                for s in (-1, 1):
                    c = p + nor*2.45*s
                    parts.append(box('rail', (c.x, c.y, p.z+0.55),
                                     (0.85, 0.14, 0.5), M['wood_dark'], rot=(0,0,ang)))
                    parts.append(box('rail_top', (c.x, c.y, p.z+0.86),
                                     (0.85, 0.2, 0.1), M['wood'], rot=(0,0,ang)))
                if i % 6 == 0:
                    parts.append(cyl('pier', (p.x, p.y, p.z-0.7), 0.32, 1.8,
                                     M['stone'], verts=12))
    join_parts(parts, 'bridges', bevel=0.02)
    # tunnel portals on branch2 segment 28->29
    a, b = TILE_B[44], TILE_B[45]
    for t in (0.30, 0.72):
        p = a.lerp(b, t); tan = (b-a); tan.z = 0; tan.normalize()
        ang = math.atan2(tan.y, tan.x)
        parts = []
        for s in (-1, 1):
            nor = Vector((-tan.y, tan.x, 0))
            c = p + nor*2.9*s
            parts.append(box('portal_post', (c.x, c.y, p.z+1.5), (0.8,0.8,3.4),
                             M['stone'], rot=(0,0,ang)))
        top = box('portal_top', (p.x, p.y, p.z+3.35), (1.0, 6.6, 0.8),
                  M['stone'], rot=(0,0,ang))
        parts.append(top)
        mound = ico('tunnel_hill', (p.x, p.y, p.z+2.0), 2.6, M['leaf'],
                    scale=(1.15, 1.15, 0.62), sub=2)
        parts.append(mound)
        join_parts(parts, 'tunnel_portal', bevel=0.05)

# ---------------- complete buildings ----------------
def window(parts, cx, cy, cz, w=0.6, h=0.82, warm=False, arch=False, bars=False):
    parts.append(box('win_frame', (cx, cy, cz), (w+0.14, 0.10, h+0.14), M['trim']))
    parts.append(box('win_glass', (cx, cy+0.045, cz), (w, 0.05, h),
                     M['glass_warm'] if warm else M['glass']))
    parts.append(box('win_mull_v', (cx, cy+0.075, cz), (0.045, 0.04, h), M['trim']))
    parts.append(box('win_mull_h', (cx, cy+0.075, cz), (w, 0.04, 0.045), M['trim']))
    parts.append(box('win_sill', (cx, cy+0.03, cz-h/2-0.09), (w+0.24, 0.16, 0.09), M['trim']))
    if arch:
        parts.append(cyl('win_arch', (cx, cy+0.03, cz+h/2), w/2+0.07, 0.10,
                         M['trim'], rot=(math.pi/2,0,0), verts=16))
    if bars:
        for bx in (-0.18, 0, 0.18):
            parts.append(cyl('bar', (cx+bx, cy+0.12, cz), 0.028, h+0.1,
                             M['black'], verts=8))
def door(parts, cx, cy, cz, material=None):
    parts.append(box('door_frame', (cx, cy, cz+0.78), (0.95, 0.12, 1.68), M['trim']))
    parts.append(box('door', (cx, cy+0.03, cz+0.74), (0.78, 0.08, 1.54),
                     material or M['wood']))
    parts.append(box('door_glass', (cx, cy+0.085, cz+1.15), (0.5, 0.04, 0.55), M['glass_warm']))
    parts.append(cyl('knob', (cx+0.28, cy+0.10, cz+0.74), 0.045, 0.08, M['gold'],
                     rot=(math.pi/2,0,0), verts=10))
    parts.append(box('step1', (cx, cy+0.4, cz+0.09), (1.35, 0.6, 0.18), M['stone']))
    parts.append(box('step2', (cx, cy+0.24, cz+0.25), (1.12, 0.38, 0.14), M['stone']))

def building(name, w, d, floors, wall, roof_mat, roof_h=1.15, sign=None,
             sign_mat=None, awning=None, columns=False, cross=False,
             flat_roof=False, arch_win=False, bars=False, detail=None,
             detail_ctx=None):
    """One complete building at origin, front +Y, joined single mesh."""
    parts = []; fh = 1.5; H = floors*fh
    parts.append(box('plinth', (0,0,0.22), (w+0.5, d+0.5, 0.44), M['stone']))
    parts.append(box('walls', (0,0,0.44+H/2), (w, d, H), wall))
    for sx in (-1,1):
        for sy in (-1,1):
            parts.append(box('pilaster', (sx*(w/2-0.02), sy*(d/2-0.02), 0.44+H/2),
                             (0.3,0.3,H), M['trim']))
    for f in range(1, floors):
        parts.append(box('band', (0,0,0.44+f*fh), (w+0.16, d+0.16, 0.16), M['trim']))
    parts.append(box('cornice', (0,0,0.44+H+0.13), (w+0.55, d+0.55, 0.26), M['trim']))
    if flat_roof:
        parts.append(box('roof_slab', (0,0,0.44+H+0.42), (w+0.7, d+0.7, 0.32), roof_mat))
        parts.append(box('roof_box', (0,0,0.44+H+0.85), (w*0.45, d*0.45, 0.55), wall))
    else:
        parts.append(prism('roof', (0,0,0.44+H+0.26), w+0.85, d+0.85, roof_h, roof_mat))
        parts.append(box('ridge', (0,0,0.44+H+0.26+roof_h+0.04), (w+0.9,0.22,0.14), roof_mat))
        parts.append(box('chimney', (w/2-0.7, 0, 0.44+H+roof_h*0.72), (0.42,0.42,0.9), M['stone']))
        parts.append(box('chimney_cap', (w/2-0.7, 0, 0.44+H+roof_h*0.72+0.5), (0.56,0.56,0.14), M['trim']))
    front = d/2
    cols = max(2, int(w//1.3))
    for f in range(floors):
        cz = 0.44 + f*fh + fh*0.55
        for c in range(cols):
            cx = -w/2 + (c+0.5)*(w/cols)
            if f == 0 and abs(cx) < 0.78: continue
            window(parts, cx, front+0.02, cz, warm=(f+c) % 3 == 0,
                   arch=arch_win, bars=bars)
        # side windows
        for sx in (-1,1):
            parts.append(box('side_win', (sx*(w/2+0.02), 0, cz), (0.08, 0.62, 0.82), M['glass']))
            parts.append(box('side_frame', (sx*(w/2+0.01), 0, cz), (0.06, 0.76, 0.96), M['trim']))
    door(parts, 0, front+0.03, 0.44)
    if columns:
        for sx in (-1.5,-0.5,0.5,1.5):
            parts.append(cyl('column', (sx, front+0.85, 1.55), 0.17, 2.7, M['trim'], verts=14))
            parts.append(box('col_base', (sx, front+0.85, 0.28), (0.46,0.46,0.22), M['stone']))
            parts.append(box('col_cap', (sx, front+0.85, 2.98), (0.48,0.48,0.18), M['trim']))
        parts.append(box('portico', (0, front+0.55, 3.22), (w*0.92, 1.7, 0.24), M['trim']))
        parts.append(prism('pediment', (0, front+0.55, 3.34), w*0.92, 1.7, 0.55, roof_mat))
    if awning:
        parts.append(box('awning', (0, front+0.55, 2.3), (w*0.82, 1.15, 0.09),
                         awning, rot=(math.radians(-24),0,0)))
        for i in range(5):
            parts.append(box('awn_stripe', (-w*0.33+i*w*0.165, front+0.56, 2.31),
                             (w*0.082, 1.16, 0.10), M['trim'], rot=(math.radians(-24),0,0)))
    if sign:
        parts.append(box('sign_board', (0, front+0.16, 0.44+H-0.34),
                         (min(w*0.74, 2.8), 0.14, 0.62), sign_mat or M['teal']))
        parts.append(text_mesh(sign, (0, front+0.27, 0.44+H-0.34), 0.4, M['trim']))
    if cross:
        parts.append(cyl('cross_disc', (0, front+0.06, 0.44+H-0.95), 0.78, 0.1,
                         M['trim'], rot=(math.pi/2,0,0), verts=24))
        parts.append(box('cross_v', (0, front+0.14, 0.44+H-0.95), (0.34,0.16,1.05), M['red']))
        parts.append(box('cross_h', (0, front+0.14, 0.44+H-0.95), (1.05,0.16,0.34), M['red']))
    if detail:
        detail(parts, w, d, H, front, detail_ctx or {})
    return join_parts(parts, name)

# ---- country detail touches (integrated into the building mesh) ----
def d_lanterns(parts, w, d, H, front, ctx):
    for i, sx in enumerate((-w/2+0.45, -w/6, w/6, w/2-0.45)):
        parts.append(cyl('lantern_str', (sx, front+0.75, 2.75), 0.02, 0.5, M['black'], verts=6))
        parts.append(sphere('lantern', (sx, front+0.75, 2.32), 0.24,
                            M['red'] if i % 2 else M['orange'], scale=(1,1,0.82), seg=14))
        parts.append(cyl('lantern_cap', (sx, front+0.75, 2.53), 0.1, 0.08, M['gold'], verts=10))
    parts.append(box('stall_counter', (0, front+1.15, 0.75), (w*0.8, 0.7, 0.9), M['wood']))
    parts.append(box('stall_top', (0, front+1.15, 1.26), (w*0.86, 0.85, 0.12), M['red']))
    for i in range(4):
        parts.append(sphere('food', (-w*0.3+i*w*0.2, front+1.15, 1.45), 0.16,
                            [M['orange'],M['pink'],M['mint'],M['gold']][i], seg=10))
def d_thai(parts, w, d, H, front, ctx):
    for sx in (-w/2+0.3, w/2-0.3):
        parts.append(cyl('spire', (sx, 0, 0.44+H+1.5), 0.34, 1.7, M['gold'],
                         verts=12, r2=0.02))
        parts.append(sphere('spire_orb', (sx, 0, 0.44+H+0.72), 0.3, M['gold'], seg=12))
    parts.append(box('gold_trim', (0, front+0.1, 0.44+H+0.05), (w+0.3, 0.14, 0.3), M['gold']))
def d_korean(parts, w, d, H, front, ctx):
    for sx in (-1,1):  # upturned eave tips
        parts.append(box('eave_tip', (sx*(w/2+0.55), front+0.35, 0.44+H+0.62),
                         (0.85, 0.9, 0.14), M['navy'], rot=(0, sx*math.radians(-28), 0)))
    parts.append(box('neon', (0, front+0.3, 2.62), (w*0.7, 0.1, 0.3), M['pink']))
    parts.append(text_mesh('홍대', (0, front+0.4, 2.62), 0.34, M['white']))
def d_indian(parts, w, d, H, front, ctx):
    parts.append(sphere('dome', (0, 0, 0.44+H+0.75), 1.05, M['orange'], scale=(1,1,0.85), seg=18))
    parts.append(cyl('finial', (0, 0, 0.44+H+1.85), 0.16, 0.7, M['gold'], verts=10, r2=0.02))
    for sx in (-w/2+0.5, w/2-0.5):
        parts.append(cyl('minaret', (sx, front-0.3, 1.9), 0.3, 3.4, M['trim'], verts=12))
        parts.append(sphere('minaret_top', (sx, front-0.3, 3.75), 0.42, M['orange'], seg=12))
def d_dubai(parts, w, d, H, front, ctx):
    parts.append(box('wind_tower', (w/2-0.75, -0.4, 0.44+H+1.15), (0.95,0.95,2.3), M['stone']))
    parts.append(prism('wt_roof', (w/2-0.75, -0.4, 0.44+H+2.3), 1.25, 1.25, 0.55, M['wood_dark']))
    for a in (0, math.pi/2):
        parts.append(box('wt_slot', (w/2-0.75, -0.4, 0.44+H+1.7), (0.55,1.0,0.9),
                         M['black'], rot=(0,0,a)))
def d_bazaar(parts, w, d, H, front, ctx):
    for sx in (-w/4, w/4):
        parts.append(sphere('dome', (sx, 0, 0.44+H+0.6), 0.85, M['teal'], scale=(1,1,0.8), seg=16))
        parts.append(cyl('dome_fin', (sx, 0, 0.44+H+1.45), 0.1, 0.55, M['gold'], verts=8, r2=0.02))
    for i in range(3):
        parts.append(cyl('arch', (-w/3+i*w/3, front+0.55, 1.15), 0.42, 0.18,
                         M['trim'], rot=(math.pi/2,0,0), verts=16))
def d_greek(parts, w, d, H, front, ctx):
    parts.append(sphere('blue_dome', (0, 0, 0.44+H+0.62), 0.95, M['navy'], scale=(1,1,0.82), seg=18))
    for sx in (-1.2,-0.4,0.4,1.2):
        parts.append(cyl('greek_col', (sx, front+0.7, 1.35), 0.13, 2.3, M['white'], verts=12))
    parts.append(box('greek_beam', (0, front+0.7, 2.62), (3.1, 0.5, 0.22), M['white']))
def d_roman(parts, w, d, H, front, ctx):
    parts.append(cyl('oculus', (0, front+0.08, 0.44+H-0.75), 0.42, 0.12,
                     M['glass_warm'], rot=(math.pi/2,0,0), verts=18))
    for sx in (-w/2+0.45, w/2-0.45):
        parts.append(cyl('roman_col', (sx, front+0.35, 1.5), 0.16, 2.9, M['stone'], verts=12))
def d_paris(parts, w, d, H, front, ctx):
    # mansard: steep lower roof band + dormers + balcony rails
    parts.append(prism('mansard', (0,0,0.44+H+0.24), w+0.6, d+0.6, 0.85, M['navy']))
    for sx in (-w/4, w/4):
        parts.append(box('dormer', (sx, front-0.25, 0.44+H+0.62), (0.62,0.7,0.85), M['trim']))
        parts.append(prism('dormer_roof', (sx, front-0.25, 0.44+H+1.05), 0.8, 0.85, 0.4, M['navy']))
        parts.append(box('dormer_win', (sx, front+0.12, 0.44+H+0.62), (0.4,0.08,0.55), M['glass_warm']))
    parts.append(box('balcony', (0, front+0.42, 0.44+1.5+0.28), (w*0.8, 0.7, 0.1), M['stone']))
    for i in range(9):
        parts.append(cyl('rail', (-w*0.36+i*w*0.09, front+0.72, 0.44+1.5+0.62),
                         0.025, 0.6, M['black'], verts=6))
def d_london(parts, w, d, H, front, ctx):
    for sx in (-w/2+0.8, 0, w/2-0.8):
        parts.append(box('chimney_stack', (sx, 0, 0.44+H+1.35), (0.55,0.55,1.3), M['red']))
        parts.append(cyl('pot', (sx, 0, 0.44+H+2.15), 0.14, 0.35, M['stone'], verts=10))
    parts.append(box('phone_box', (w/2+0.75, front+0.5, 0.95), (0.62,0.62,1.9), M['red']))
    parts.append(prism('phone_roof', (w/2+0.75, front+0.5, 1.9), 0.78, 0.78, 0.3, M['red']))
def d_brooklyn(parts, w, d, H, front, ctx):
    for f in range(2):
        z = 0.44 + (f+1)*1.5 + 0.15
        parts.append(box('fire_platform', (0.7, front+0.5, z), (2.2, 0.85, 0.09), M['black']))
        for i in range(7):
            parts.append(cyl('fire_rail', (-0.3+i*0.33, front+0.9, z+0.32),
                             0.022, 0.6, M['black'], verts=6))
    parts.append(box('fire_stair', (0.7, front+0.5, 0.44+2.2), (2.0, 0.7, 0.08),
                     M['black'], rot=(math.radians(38),0,0)))
    parts.append(box('stoop', (-1.1, front+0.65, 0.55), (1.0, 1.1, 0.7), M['stone']))
def d_mexican(parts, w, d, H, front, ctx):
    for i, m in enumerate((M['pink'], M['teal'], M['orange'])):
        parts.append(box('color_band', (0, front+0.06, 0.75+i*0.42),
                         (w+0.06, 0.1, 0.36), m))
    for sx in (-w/3, 0, w/3):
        parts.append(cyl('col_arch', (sx, front+0.65, 1.05), 0.4, 0.16,
                         M['trim'], rot=(math.pi/2,0,0), verts=14))
        parts.append(cyl('col_post', (sx, front+0.65, 0.55), 0.11, 1.1, M['trim'], verts=10))
def d_rio(parts, w, d, H, front, ctx):
    parts.append(cyl('umbrella_pole', (w/2+0.7, front+0.9, 0.95), 0.05, 1.9, M['wood'], verts=8))
    parts.append(cyl('umbrella', (w/2+0.7, front+0.9, 1.95), 1.05, 0.42, M['orange'],
                     verts=12, r2=0.06))
    parts.append(box('wave_band', (0, front+0.07, 1.05), (w+0.06, 0.1, 0.4), M['teal']))
def d_toronto(parts, w, d, H, front, ctx):
    parts.append(box('glass_curtain', (0, front+0.05, 0.44+H/2), (w*0.72, 0.1, H*0.86), M['glass']))
    for i in range(4):
        parts.append(box('mullion', (-w*0.27+i*w*0.18, front+0.12, 0.44+H/2),
                         (0.07, 0.06, H*0.86), M['trim']))
    parts.append(text_mesh('🍁', (0, front+0.22, 0.44+H+0.75), 0.7, M['red']))
def d_la(parts, w, d, H, front, ctx):
    for sx in (-w/2-0.55, w/2+0.55):
        parts.append(cyl('palm_trunk', (sx, front+0.4, 1.5), 0.11, 3.0, M['trunk'],
                         rot=(math.radians(7),0,0), verts=9))
        for a in range(6):
            ang = a*math.pi/3
            fr = sphere('palm_frond',
                        (sx+math.cos(ang)*0.8, front+0.4+math.sin(ang)*0.8, 3.15),
                        0.8, M['leaf'], scale=(0.88,0.26,0.14), seg=12)
            fr.rotation_euler = (0, math.radians(24), ang)
            parts.append(fr)
    parts.append(box('star_sign', (0, front+0.18, 0.44+H-0.3), (2.2,0.14,0.55), M['gold']))
    parts.append(text_mesh('★ LA ★', (0, front+0.3, 0.44+H-0.3), 0.36, M['white']))
def d_cairo(parts, w, d, H, front, ctx):
    parts.append(cyl('pyramid', (w/2+1.15, 0.4, 0.95), 1.35, 1.9, M['sand'],
                     verts=4, rot=(0,0,math.pi/4), r2=0.02))
    parts.append(box('obelisk', (-w/2-0.55, front+0.3, 1.35), (0.34,0.34,2.7), M['stone']))
    parts.append(cyl('obelisk_tip', (-w/2-0.55, front+0.3, 2.9), 0.26, 0.42,
                     M['gold'], verts=4, rot=(0,0,math.pi/4), r2=0.02))
def d_nairobi(parts, w, d, H, front, ctx):
    parts.append(cyl('thatch', (0, 0, 0.44+H+0.85), max(w,d)*0.72, 1.15,
                     M['wood'], verts=14, r2=0.25))
    for i, m in enumerate((M['red'], M['orange'], M['teal'], M['gold'])):
        parts.append(box('weave_band', (0, front+0.06, 0.8+i*0.34), (w+0.06, 0.1, 0.28), m))
def d_sydney(parts, w, d, H, front, ctx):
    for i, sx in enumerate((-1.15, 0, 1.15)):
        s = sphere('sail', (sx, 0, 0.44+H+0.55), 1.0, M['white'],
                   scale=(0.62, 0.95, 1.25-i*0.18), seg=16)
        parts.append(s)
    parts.append(box('sail_base', (0, 0, 0.44+H+0.28), (3.6, d*0.8, 0.3), M['stone']))
def d_auckland(parts, w, d, H, front, ctx):
    for i, m in enumerate((M['red'], M['black'], M['white'])):
        parts.append(box('maori_band', (0, front+0.06, 0.85+i*0.36), (w+0.06, 0.1, 0.3), m))
    parts.append(prism('gable_carve', (0, front+0.32, 0.44+H+0.3), 1.5, 0.35, 0.75, M['red']))
def d_honolulu(parts, w, d, H, front, ctx):
    parts.append(cyl('thatch_roof', (0, 0, 0.44+H+0.8), max(w,d)*0.74, 1.1,
                     M['wood'], verts=14, r2=0.3))
    for sx in (-w/2+0.4, w/2-0.4):
        for j in range(3):
            parts.append(sphere('hibiscus', (sx, front+0.55, 0.65+j*0.4), 0.17,
                                M['pink'], scale=(1,0.5,1), seg=10))
    parts.append(box('lei_band', (0, front+0.06, 2.15), (w+0.06, 0.1, 0.3), M['pink']))

COUNTRY = {'台北夜市':d_lanterns,'曼谷市集':d_thai,'首爾弘大':d_korean,'京都祇園':d_korean,
 '胡志明市':d_lanterns,'吉隆坡':d_thai,'新德里市集':d_indian,'杜拜老城':d_dubai,
 '伊斯坦堡大巴扎':d_bazaar,'孟買':d_indian,'開羅尼羅河畔':d_cairo,'奈洛比市集':d_nairobi,
 '雅典衛城區':d_greek,'羅馬競技場區':d_roman,'巴黎左岸':d_paris,'倫敦蘇活區':d_london,
 '馬德里':d_mexican,'柏林':d_london,'維也納':d_paris,'阿姆斯特丹':d_brooklyn,
 '斯德哥爾摩':d_greek,'紐約布魯克林':d_brooklyn,'芝加哥':d_brooklyn,'舊金山':d_la,
 '溫哥華':d_toronto,'多倫多港灣':d_toronto,'洛杉磯市中心':d_la,'里約海灘':d_rio,
 '聖保羅':d_rio,'布宜諾斯艾利斯':d_mexican,'雪梨港灣':d_sydney,'奧克蘭海灣':d_auckland,
 '檀香山海灘':d_honolulu,'墨爾本':d_sydney,'墨西哥城老城':d_mexican}

# ---------------- facilities & landmarks (complete objects) ----------------
def airplane(name, s=1.0):
    parts = []
    parts.append(cyl('fuselage', (0,0,1.05), 0.62, 6.4, M['white'],
                     rot=(0, math.pi/2, 0), verts=20))
    parts.append(sphere('nose', (3.2,0,1.05), 0.62, M['white'], scale=(1.15,1,1), seg=16))
    parts.append(cyl('tail_cone', (-3.45,0,1.25), 0.55, 1.3, M['white'],
                     rot=(0, math.pi/2-0.32, 0), verts=16, r2=0.2))
    parts.append(box('win_strip', (0.5,0.60,1.28), (4.6,0.06,0.3), M['glass']))
    parts.append(box('win_strip2', (0.5,-0.60,1.28), (4.6,0.06,0.3), M['glass']))
    parts.append(box('stripe', (0.2,0.61,0.92), (5.2,0.05,0.2), M['teal']))
    parts.append(box('stripe2', (0.2,-0.61,0.92), (5.2,0.05,0.2), M['teal']))
    for sy in (-1,1):  # swept wings as tapered prisms
        wng = prism('wing', (-0.2, sy*1.85, 0.82), 2.0, 3.1, 0.16, M['white'], ridge_x=False)
        wng.rotation_euler.z = sy*math.radians(-16); parts.append(wng)
        parts.append(cyl('engine', (0.55, sy*1.75, 0.55), 0.34, 1.05, M['navy'],
                         rot=(0, math.pi/2, 0), verts=14))
        parts.append(box('tail_wing', (-3.7, sy*0.85, 1.55), (0.95,1.7,0.12), M['white'],
                         rot=(0,0,sy*math.radians(-14))))
    fin = prism('fin', (-3.75, 0, 1.6), 1.25, 0.16, 1.35, M['teal'])
    parts.append(fin)
    for gx, gy in ((2.2,0), (-0.5,0.55), (-0.5,-0.55)):
        parts.append(cyl('gear', (gx, gy, 0.28), 0.07, 0.55, M['black'], verts=8))
        parts.append(cyl('wheel', (gx, gy, 0.16), 0.17, 0.12, M['black'],
                         rot=(math.pi/2,0,0), verts=12))
    o = join_parts(parts, name, bevel=0.03)
    o.scale = (s,s,s)
    return o

def airport(name, big=True):
    parts = []
    term = building('tmp_term', 6.2 if big else 5.0, 3.6, 2, M['wall_white'] if 'wall_white' in M else M['white'],
                    M['navy'], roof_h=0.7, flat_roof=True, sign='AIRPORT', sign_mat=M['navy'])
    parts.append(term)
    # control tower
    tx = 4.6 if big else 3.9
    parts.append(cyl('tower', (tx, -0.6, 2.6), 0.55, 5.2, M['white'], verts=14, r2=0.42))
    parts.append(cyl('tower_cab', (tx, -0.6, 5.45), 0.95, 0.85, M['glass'], verts=14))
    parts.append(cyl('tower_roof', (tx, -0.6, 6.05), 1.05, 0.4, M['navy'], verts=14, r2=0.5))
    parts.append(cyl('antenna', (tx, -0.6, 6.7), 0.035, 1.1, M['black'], verts=6))
    o = join_parts(parts, name, bevel=0.03)
    return o

def runway(name, length=13.0):
    parts = [box('runway', (0,0,0.07), (length, 3.4, 0.14), M['asphalt'])]
    for i in range(7):
        parts.append(box('rw_dash', (-length/2+1.2+i*(length-2.4)/6, 0, 0.155),
                         (0.95, 0.22, 0.03), M['line']))
    for sy in (-1.45, 1.45):
        parts.append(box('rw_edge', (0, sy, 0.155), (length-0.4, 0.14, 0.03), M['line']))
    for i in range(4):
        parts.append(box('threshold', (-length/2+0.55, -1.05+i*0.7, 0.155),
                         (0.7, 0.34, 0.03), M['line']))
    return join_parts(parts, name, bevel=0.02)

def prison(name):
    b = building('tmp_prison', 5.6, 4.2, 2, M['stone'], M['roof_slate'] if 'roof_slate' in M else M['navy'],
                 roof_h=0.9, sign='PRISON', sign_mat=M['black'], bars=True)
    parts = [b]
    # watchtower + perimeter wall with gate
    parts.append(cyl('watch', (4.1, 2.6, 2.2), 0.75, 4.4, M['stone'], verts=12))
    parts.append(cyl('watch_cab', (4.1, 2.6, 4.75), 1.0, 0.9, M['glass'], verts=12))
    parts.append(cyl('watch_roof', (4.1, 2.6, 5.5), 1.2, 0.65, M['navy'], verts=12, r2=0.15))
    for sx, sy, ln, rot in ((0,4.3,10.4,0), (-5.2,0.6,7.4,math.pi/2), (5.2,0.6,7.4,math.pi/2)):
        parts.append(box('wall', (sx, sy, 0.85), (ln, 0.32, 1.7), M['stone'], rot=(0,0,rot)))
        parts.append(box('wall_cap', (sx, sy, 1.78), (ln, 0.45, 0.16), M['trim'], rot=(0,0,rot)))
    parts.append(box('gate', (0, 4.3, 0.95), (1.9, 0.14, 1.9), M['black']))
    for i in range(6):
        parts.append(cyl('gate_bar', (-0.75+i*0.3, 4.38, 0.95), 0.035, 1.9, M['navy'], verts=6))
    return join_parts(parts, name, bevel=0.03)

def merchant(name):
    parts = []
    parts.append(box('counter', (0,0.5,0.62), (3.4,1.1,1.05), M['wood']))
    parts.append(box('counter_top', (0,0.5,1.2), (3.65,1.3,0.14), M['wood_dark']))
    for sx in (-1.65,1.65):
        for sy in (-0.7,1.15):
            parts.append(cyl('post', (sx,sy,1.55), 0.09, 3.1, M['wood_dark'], verts=10))
    can = prism('canopy', (0,0.22,3.05), 4.3, 2.9, 0.95, M['purple'])
    parts.append(can)
    for i in range(5):
        parts.append(box('can_stripe', (-1.72+i*0.86, 0.95, 3.32), (0.44,1.75,0.1),
                         M['gold'], rot=(math.radians(33),0,0)))
    parts.append(box('sign', (0,1.62,2.55), (2.5,0.12,0.6), M['purple']))
    parts.append(text_mesh('神秘商店', (0,1.72,2.55), 0.4, M['gold']))
    for i,(cx,m) in enumerate(((-1.15,M['red']),( -0.4,M['teal']),(0.4,M['orange']),(1.15,M['mint']))):
        parts.append(sphere('jar', (cx,0.5,1.55), 0.27, m, scale=(1,1,1.15), seg=12))
        parts.append(cyl('jar_lid', (cx,0.5,1.88), 0.17, 0.1, M['gold'], verts=10))
    for sx in (-2.15, 2.15):
        parts.append(box('crate', (sx,0.6,0.42), (0.85,0.85,0.85), M['wood']))
        parts.append(sphere('goods', (sx,0.6,1.05), 0.34, M['orange'], seg=10))
    # merchant figure (stylized statue-like, one mesh with stall)
    parts.append(cyl('robe', (0,-0.55,0.85), 0.52, 1.7, M['purple'], verts=14, r2=0.3))
    parts.append(sphere('head', (0,-0.55,1.98), 0.34, mat('skin',(0.92,0.72,0.56),.7), seg=14))
    parts.append(cyl('hat', (0,-0.55,2.42), 0.42, 0.55, M['navy'], verts=14, r2=0.06))
    parts.append(cyl('hat_brim', (0,-0.55,2.2), 0.58, 0.07, M['navy'], verts=16))
    parts.append(sphere('crystal', (0.55,0.05,1.35), 0.24, M['teal'], seg=14))
    return join_parts(parts, name, bevel=0.03)

def card_prop(name, label, material):
    parts = []
    card = box('card', (0,0,1.75), (1.7,0.14,2.5), material, rot=(math.radians(-9),0,0))
    parts.append(card)
    parts.append(box('card_inner', (0,0.1,1.78), (1.38,0.06,2.14), M['white'],
                     rot=(math.radians(-9),0,0)))
    parts.append(text_mesh('?', (0,0.2,2.05), 1.05, material))
    parts.append(text_mesh(label, (0,0.2,1.05), 0.42, M['black']))
    parts.append(box('stand', (0,-0.25,0.35), (1.5,0.8,0.7), M['stone']))
    return join_parts(parts, name, bevel=0.05)

def ferris(name):
    parts = []
    parts.append(torus('rim', (0,0,4.6), 3.4, 0.13, M['red'], rot=(0,math.pi/2,0)))
    parts.append(torus('rim2', (0.55,0,4.6), 3.4, 0.13, M['red'], rot=(0,math.pi/2,0)))
    for i in range(8):
        a = i*math.pi/4
        y, z = math.cos(a)*3.4, 4.6+math.sin(a)*3.4
        parts.append(cyl('spoke', (0.27,y/2,4.6+(z-4.6)/2), 0.05, 3.4, M['trim'],
                         rot=(a+math.pi/2,0,0), verts=8))
        cab = box('cabin', (0.27, y, z-0.42), (0.85,0.8,0.85),
                  [M['orange'],M['teal'],M['pink'],M['gold']][i%4])
        parts.append(cab)
        parts.append(prism('cabin_roof', (0.27, y, z+0.02), 0.95, 0.9, 0.35, M['white']))
    parts.append(cyl('hub', (0.27,0,4.6), 0.42, 0.9, M['gold'], rot=(0,math.pi/2,0), verts=14))
    for sx in (-0.15, 0.7):
        for sy in (-1,1):
            parts.append(cyl('leg', (sx, sy*1.5, 2.2), 0.13, 5.0, M['navy'],
                             rot=(sy*math.radians(19),0,0), verts=10))
    parts.append(box('ferris_base', (0.27,0,0.3), (1.8,4.6,0.6), M['stone']))
    return join_parts(parts, name, bevel=0.02)

def lighthouse(name):
    parts = []
    for i,(r,m) in enumerate(((1.05,M['red']),(0.92,M['white']),(0.8,M['red']),(0.68,M['white']))):
        parts.append(cyl('lh_seg', (0,0,0.8+i*1.45), r, 1.5, m, verts=18,
                         r2=r-0.11))
    parts.append(cyl('lh_gallery', (0,0,6.55), 0.95, 0.22, M['black'], verts=18))
    parts.append(cyl('lh_lamp', (0,0,7.15), 0.62, 1.0, M['glass_warm'], verts=14))
    parts.append(cyl('lh_roof', (0,0,7.95), 0.85, 0.75, M['red'], verts=14, r2=0.08))
    parts.append(box('lh_door', (0,0.98,0.85), (0.6,0.14,1.3), M['wood_dark']))
    parts.append(cyl('lh_base', (0,0,0.22), 1.5, 0.45, M['stone'], verts=18))
    return join_parts(parts, name, bevel=0.03)

def barn_windmill(name):
    parts = []
    barn = building('tmp_barn', 5.2, 4.0, 1, M['red'], M['wood_dark'], roof_h=1.7)
    parts.append(barn)
    parts.append(box('barn_door', (0,2.06,1.15), (1.9,0.12,2.0), M['wood_dark']))
    parts.append(box('barn_x1', (0,2.14,1.15), (2.3,0.06,0.22), M['white'], rot=(0,0,math.radians(46))))
    parts.append(box('barn_x2', (0,2.14,1.15), (2.3,0.06,0.22), M['white'], rot=(0,0,math.radians(-46))))
    # silo
    parts.append(cyl('silo', (3.9,-0.6,2.4), 0.95, 4.8, M['stone'], verts=16))
    parts.append(sphere('silo_top', (3.9,-0.6,4.8), 0.95, M['navy'], scale=(1,1,0.55), seg=16))
    # windmill
    wx, wy = -4.3, 0.4
    parts.append(cyl('wm_tower', (wx,wy,2.5), 0.95, 5.0, M['white'], verts=14, r2=0.62))
    parts.append(cyl('wm_cap', (wx,wy,5.45), 0.85, 0.95, M['wood_dark'], verts=14, r2=0.2))
    for i in range(4):
        a = i*math.pi/2 + 0.4
        bx, bz = wx+math.cos(a)*1.45, 4.85+math.sin(a)*1.45
        parts.append(box('wm_blade', (bx, wy+0.95, bz), (0.62,0.07,2.7), M['trim'],
                         rot=(0,0,0)))
        parts[-1].rotation_euler = (a, 0, 0)
    parts.append(sphere('wm_hub', (wx,wy+1.0,4.85), 0.3, M['gold'], seg=12))
    return join_parts(parts, name, bevel=0.03)

def tree_obj(name, pine=False, palm=False):
    parts = []
    if palm:
        for i in range(4):
            parts.append(cyl('palm_seg', (i*0.16, 0, 0.55+i*0.95), 0.15-i*0.02, 1.05,
                             M['trunk'], rot=(0,math.radians(-9),0), verts=9))
        for a in range(7):
            ang = a*2*math.pi/7
            fr = sphere('frond', (0.65+math.cos(ang)*0.62, math.sin(ang)*0.62, 4.05),
                        0.62, M['leaf'], scale=(0.82,0.22,0.12), seg=12)
            fr.rotation_euler = (0, math.radians(24), ang)
            parts.append(fr)
        parts.append(sphere('coconut', (0.6,0.25,3.8), 0.2, M['wood'], seg=10))
    elif pine:
        parts.append(cyl('trunk', (0,0,0.6), 0.14, 1.2, M['trunk'], verts=9))
        for i,(r,z) in enumerate(((1.15,1.7),(0.88,2.6),(0.58,3.45))):
            parts.append(cyl('pine', (0,0,z), r, 1.5, M['leaf_pine'], verts=12, r2=0.12))
    else:
        parts.append(cyl('trunk', (0,0,0.7), 0.14, 1.4, M['trunk'], verts=9))
        for dx,dy,dz,r,m in ((0,0,2.0,1.0,'leaf'),(0.58,0.22,1.55,0.68,'leaf2'),
                             (-0.52,-0.18,1.62,0.62,'leaf'),(0.12,-0.5,1.8,0.56,'leaf2')):
            parts.append(ico('canopy', (dx,dy,dz), r, M[m], scale=(1,1,0.9), sub=2))
    return join_parts(parts, name, bevel=0.02)

def lamp_obj(name):
    parts = [cyl('pole', (0,0,1.6), 0.055, 3.2, M['navy'], verts=9),
             cyl('lbase', (0,0,0.2), 0.17, 0.4, M['stone'], verts=11),
             sphere('globe', (0,0,3.35), 0.22, M['glass_warm'], seg=12),
             cyl('lcap', (0,0,3.62), 0.3, 0.26, M['navy'], verts=11, r2=0.05)]
    return join_parts(parts, name, bevel=0.015)
def bench_obj(name):
    parts = []
    for i in range(3):
        parts.append(box('slat', (0,-0.22+i*0.22,0.52), (1.8,0.17,0.07), M['wood']))
        parts.append(box('back', (0,-0.38,0.85+i*0.24), (1.8,0.07,0.17), M['wood'],
                         rot=(math.radians(-12),0,0)))
    for sx in (-0.75,0.75):
        parts.append(box('leg', (sx,0,0.26), (0.12,0.62,0.52), M['black']))
    return join_parts(parts, name, bevel=0.02)

# ---------------- compose map ----------------
def tangent_at(idx):
    t = TILES[idx]
    nxt = TILE_B[t['next'][0]]
    prevs = [x['index'] for x in TILES if idx in x['next']]
    prv = TILE_B[prevs[0]] if prevs else TILE_B[idx]
    tan = nxt - prv; tan.z = 0
    return tan.normalized() if tan.length else Vector((1,0,0))
def side_for(idx):
    tan = tangent_at(idx)
    for s in (Vector((-tan.y, tan.x, 0)), Vector((tan.y, -tan.x, 0))):
        pass
    cands = [Vector((-tan.y, tan.x, 0)), Vector((tan.y, -tan.x, 0))]
    p = TILE_B[idx]
    # prefer side farther from other tiles and outward from center
    def score(s):
        q = p + s*4.2
        dmin = min((q-TILE_B[t['index']]).length for t in TILES if t['index'] != idx)
        ell = math.sqrt((q.x/41.9)**2 + (q.y/28.4)**2)
        return dmin - 0.10*(q.length) - (30 if ell > 0.90 else 0)
    return max(cands, key=score)
def face_rot(front_dir):
    return math.atan2(front_dir.y, front_dir.x) - math.pi/2

terrain(); water()
for name, pts, closed in ROUTES:
    ribbon('roads_'+name, pts, closed, M['line'] if name=='main' else M['teal'])
for idx in (8,26,17,0):
    junction_disc(TILE_B[idx])
road_markings(); bridges_and_tunnel()

placed = {}   # name -> object (for standalone export)
def register(o):
    placed[o.name] = o; return o

ZONE_SIGN = {'harbor':M['teal'],'oldtown':M['orange'],'green':M['leaf'],
             'tech':M['navy'],'arts':M['purple'],'skyline':M['navy']}
def tier_of(price):
    return 1 if price < 1100 else (2 if price < 1600 else 3)
house_examples = {}
for t in TILES:
    idx, p = t['index'], TILE_B[idx]
    side = side_for(idx)
    plot = p + side*4.15
    plot.z = ground_h(plot.x, plot.y)
    rot = face_rot(-side)
    # plot pad + lawn + path (one merged object per tile)
    pad_parts = [box('pad', (0,0,0.09), (4.5,4.0,0.18), M['walk']),
                 box('lawn', (0,0,0.20), (4.15,3.65,0.08),
                     M['leaf2'] if t['type']=='land' else M['stone']),
                 box('path', (0,2.9,0.16), (1.3,1.6,0.1), M['curb'])]
    pad = join_parts(pad_parts, f'plot_{idx:02d}', bevel=0.04)
    place(pad, (plot.x, plot.y, plot.z), rot)
    # tile sign at road edge
    sp = p + side*2.85
    sign_parts = [cyl('sign_post', (0,0,0.75), 0.055, 1.5, M['wood_dark'], verts=8),
                  box('sign_board', (0,0,1.72), (1.85,0.1,0.85),
                      ZONE_SIGN.get(t['zone'], M['navy']))]
    label = t['name'] + (f"\n${t['price']}" if t['price'] else '')
    sign_parts.append(text_mesh(label, (0,0.09,1.72), 0.34, M['white']))
    sign = join_parts(sign_parts, f'tile_sign_{idx:02d}', bevel=0.02)
    place(sign, (sp.x, sp.y, p.z+0.12), rot)
    # dice tile marker ON the road center: numbered disc, countable step by step
    zc = ZONE_SIGN.get(t['zone'], M['gold'])
    mk = [cyl('disc', (0,0,0.10), 0.98, 0.09, zc, verts=26),
          cyl('disc_in', (0,0,0.155), 0.78, 0.03, M['white'], verts=26)]
    for dx,dy in ((-0.42,-0.42),(0.42,-0.42),(-0.42,0.42),(0.42,0.42)):
        mk.append(cyl('stand_dot', (dx,dy,0.175), 0.13, 0.03, zc, verts=12))
    mk.append(text_mesh(str(idx), (0,0,0.20), 0.72, M['navy'], rot=(0,0,0)))
    marker = join_parts(mk, f'tile_marker_{idx:02d}', bevel=0.015)
    place(marker, (p.x, p.y, p.z+0.06), rot_z=math.atan2(side.y, side.x))

    if t['type'] == 'land':
        tier = tier_of(t['price']); zone = t['zone']
        floors = {1:1, 2:2, 3:3}[tier]
        w = {1:3.6, 2:4.1, 3:4.3}[tier]
        b = building(f"house_{idx:02d}_lv{tier}", w, 3.5, floors,
                     M['wall_'+zone], M['roof_'+zone],
                     roof_h={1:1.35,2:1.25,3:1.0}[tier],
                     flat_roof=(tier==3 and zone in ('tech','skyline')),
                     arch_win=(idx in (9,11,12,18)),
                     detail=COUNTRY.get(t['name']))
        if tier == 3:  # gold stars plaque = level readable without UI
            pass
        place(b, (plot.x, plot.y, plot.z+0.22), rot, scale=0.60)
        register(b)
        if tier not in house_examples: house_examples[tier] = b
    elif t['type'] == 'airport':
        big = idx == 17
        ap = airport(f'facility_airport_{idx}', big=big)
        place(ap, (plot.x, plot.y, plot.z+0.22), rot, scale=0.72); register(ap)
        rw = runway(f'runway_{idx}', length=11 if big else 9)
        out = plot + side*4.4
        place(rw, (out.x, out.y, ground_h(out.x,out.y)+0.16), rot+math.pi/2)
        plane = airplane(f'airplane_{idx}', s=0.68 if big else 0.58)
        place(plane, (out.x, out.y, ground_h(out.x,out.y)+0.3), rot+math.pi/2+0.35)
        register(plane)
    elif t['type'] == 'jail':
        pr = prison('facility_prison')
        place(pr, (plot.x, plot.y, plot.z+0.22), rot, scale=0.72); register(pr)
    elif t['type'] == 'rest':
        parts = []
        for a in range(6):
            ang = a*math.pi/3
            parts.append(cyl('gazebo_col', (math.cos(ang)*1.55, math.sin(ang)*1.55, 1.25),
                             0.11, 2.5, M['trim'], verts=10))
        parts.append(cyl('gazebo_roof', (0,0,3.15), 2.25, 1.25, M['teal'], verts=6, r2=0.18))
        parts.append(cyl('gazebo_floor', (0,0,0.14), 2.0, 0.28, M['stone'], verts=6))
        parts.append(box('rest_sign', (0,1.95,2.35), (1.7,0.1,0.5), M['teal']))
        parts.append(text_mesh('休息站', (0,2.03,2.35), 0.36, M['white']))
        gz = join_parts(parts, 'facility_rest', bevel=0.03)
        place(gz, (plot.x, plot.y, plot.z+0.22), rot, scale=0.85); register(gz)
    elif t['type'] == 'tax':
        b = building(f'facility_tax_{idx}', 3.8, 3.3, 1, M['wall_cream'] if 'wall_cream' in M else M['white'],
                     M['navy'], roof_h=0.9, sign='稅金 $', sign_mat=M['navy'])
        place(b, (plot.x, plot.y, plot.z+0.22), rot, scale=0.8); register(b)
    elif t['type'] == 'event':
        chance = t['name'] == '機會'
        c = card_prop(f"card_{'chance' if chance else 'fate'}_{idx}",
                      '機會' if chance else '命運',
                      M['orange'] if chance else M['purple'])
        place(c, (plot.x, plot.y, plot.z+0.22), rot, scale=0.85); register(c)
    elif t['type'] == 'bank':
        b = building('facility_bank', 6.2, 4.4, 2, M['white'], M['navy'],
                     roof_h=1.25, sign='BANK 銀行', sign_mat=M['gold'], columns=True)
        place(b, (plot.x, plot.y, plot.z+0.22), rot, scale=0.72); register(b)
    elif t['type'] == 'hospital':
        b = building('facility_hospital', 5.8, 4.4, 3, M['white'], M['teal'],
                     roof_h=1.05, cross=True)
        place(b, (plot.x, plot.y, plot.z+0.22), rot, scale=0.72); register(b)
    elif t['type'] == 'merchant':
        mobj = merchant('facility_merchant')
        place(mobj, (plot.x, plot.y, plot.z+0.22), rot, scale=0.9); register(mobj)
    elif t['type'] == 'island':
        ip = [cyl('island_sand', (0,0,0.1), 2.6, 0.55, M['sand'], verts=22, r2=2.0),
              cyl('island_grass', (0,0,0.45), 1.85, 0.4, M['leaf2'], verts=20, r2=1.4)]
        isl2 = join_parts(ip, 'facility_island', bevel=0.06)
        place(isl2, (plot.x, plot.y, plot.z+0.1), rot); register(isl2)
        palm = tree_obj('island_tile_palm', palm=True)
        place(palm, (plot.x, plot.y, plot.z+0.65), rot_z=0.7, scale=0.85)
    elif t['type'] == 'start':
        tan = tangent_at(0); nor = Vector((-tan.y, tan.x, 0))
        parts = []
        for s in (-1,1):
            c = p + nor*2.9*s
            parts.append(cyl('arch_pillar', (c.x, c.y, p.z+2.0), 0.34, 4.0, M['red'], verts=12))
            parts.append(sphere('arch_orb', (c.x, c.y, p.z+4.25), 0.42, M['gold'], seg=12))
        beam = box('arch_beam', (p.x, p.y, p.z+4.05), (0.55, 6.6, 0.75), M['red'],
                   rot=(0,0,math.atan2(nor.y, nor.x)-math.pi/2))
        parts.append(beam)
        parts.append(text_mesh('START 起點', (p.x, p.y, p.z+4.05), 0.62, M['white'],
                               rot=(math.pi/2, 0, math.pi-math.atan2(tan.y,tan.x))))
        arch = join_parts(parts, 'landmark_start_arch', bevel=0.04)
        register(arch)

# off-tile facilities (landmarks, as in sample; decision point in INTEGRATION)
def put(obj, godot_x, godot_z, face_godot_dir=(0,1), scale=1.0):
    bx, by = godot_x*MAP_SCALE, -godot_z*MAP_SCALE
    gz = ground_h(bx, by)
    front = Vector((face_godot_dir[0], -face_godot_dir[1], 0))
    place(obj, (bx, by, gz+0.1), face_rot(front), scale)
    return register(obj)
# bank/hospital/merchant are real tiles now (36/39/42)
# desert island offshore west
isl_parts = [cyl('island_sand', (0,0,0.1), 3.1, 0.55, M['sand'], verts=22, r2=2.4),
             cyl('island_grass', (0,0,0.45), 2.2, 0.4, M['leaf2'], verts=20, r2=1.7)]
isl = join_parts(isl_parts, 'offshore_island_deco', bevel=0.06)
place(isl, (-40.5, -9.2, -0.05))
for i,(dx,dy,s) in enumerate(((-0.9,0.5,1.0),(0.9,-0.4,0.85),(0.2,1.0,0.75))):
    palm = tree_obj(f'island_palm_{i}', palm=True)
    place(palm, (-40.5+dx, -9.2+dy, 0.55), rot_z=i*2.1, scale=s)
hut = building('island_hut', 2.2, 2.0, 1, M['wood'], M['wood_dark'], roof_h=0.9)
place(hut, (-40.2, -10.4, 0.55), rot_z=0.6)
# landmarks
put(ferris('landmark_ferris_wheel'), 16.0, 6.0, (0,-1), scale=0.85)
put(lighthouse('landmark_lighthouse'), -33.0, 13.0, (1,0))
put(barn_windmill('landmark_barn_windmill'), -11.0, 3.0, (0,-1), scale=0.85)
museum = building('landmark_museum', 6.4, 4.2, 2, M['white'], M['purple'],
                  roof_h=1.0, sign='MUSEUM', sign_mat=M['purple'], columns=True)
put(museum, -17.0, -8.5, (0,1), scale=0.85)
# snow mountains NE offshore + hills
for i,(mx,my,ms) in enumerate(((38,18,1.25),(44,13,1.0),(35,23,0.85))):
    parts = [cyl('mountain', (0,0,2.2*ms), 3.4*ms, 4.6*ms, mat('rock',(0.45,0.52,0.60),.95), verts=9, r2=0.25),
             cyl('snowcap', (0,0,3.9*ms), 1.35*ms, 1.5*ms, M['white'], verts=9, r2=0.22)]
    mt = join_parts(parts, f'landmark_mountain_{i}', bevel=0.08)
    place(mt, (mx, my, -0.4))
# central plaza fountain + benches
fparts = [cyl('fountain_basin', (0,0,0.35), 2.3, 0.7, M['stone'], verts=22),
          cyl('fountain_water', (0,0,0.72), 2.05, 0.12, M['water'], verts=22),
          cyl('fountain_col', (0,0,1.25), 0.3, 1.3, M['stone'], verts=12),
          cyl('fountain_top', (0,0,2.0), 0.95, 0.28, M['stone'], verts=16, r2=0.55),
          sphere('fountain_orb', (0,0,2.45), 0.34, M['teal'], seg=12)]
fountain = join_parts(fparts, 'landmark_fountain', bevel=0.04)
place(fountain, (-1.4, -1.4, ground_h(-1.4,-1.4)+0.05))
bench_proto = bench_obj('bench_proto')
for i in range(6):
    a = i*math.pi/3 + 0.4
    bx, by = -1.4+math.cos(a)*4.6, -1.4+math.sin(a)*4.6
    b = bench_proto.copy(); scene.collection.objects.link(b)
    b.name = f'bench_{i}'
    place(b, (bx, by, ground_h(bx,by)+0.05), rot_z=a+math.pi/2)
bench_proto.hide_render = True; bench_proto.hide_viewport = True

# trees (linked duplicates of 3 prototypes) + lamps along road
protos = [tree_obj('tree_proto_a'), tree_obj('tree_proto_b', pine=True),
          tree_obj('tree_proto_c', palm=True)]
for pr in protos:
    pr.hide_render = True; pr.hide_viewport = True
placed_xy = [(TILE_B[t['index']].x, TILE_B[t['index']].y) for t in TILES]
count = 0; tries = 0
while count < 52 and tries < 900:
    tries += 1
    x = random.uniform(-38, 38); y = random.uniform(-25, 25)
    if math.sqrt((x/40.5)**2+(y/27.3)**2) > 0.97: continue
    if dist_road(x, y) < 5.2: continue
    if abs(x-river_x(y)) < 2.6: continue
    if min(math.hypot(x-px, y-py) for px,py in placed_xy) < 6.5: continue
    if -14 < x < -3 and -13 < y < -3.5: continue  # farm field
    if math.hypot(x+1.4, y-1.4) < 8: continue  # central clearing
    pr = protos[2] if (x < -24 or y < -19) and random.random() < 0.45 else \
         protos[1] if random.random() < 0.3 else protos[0]
    t = pr.copy(); scene.collection.objects.link(t)
    t.name = f'tree_{count:03d}'; t.hide_render = False; t.hide_viewport = False
    place(t, (x, y, ground_h(x,y)-0.05), rot_z=random.uniform(0,6.28),
          scale=random.uniform(0.7,1.05))
    count += 1
lamp_proto = lamp_obj('lamp_proto')
lamp_proto.hide_render = True; lamp_proto.hide_viewport = True
li = 0
for name, pts, closed in ROUTES:
    acc = 0.0; nxt = 3.0
    for i in range(len(pts)-1):
        p, q = pts[i], pts[i+1]; acc += (q-p).length
        if acc < nxt: continue
        nxt += 8.5
        tan = q-p; tan.z = 0; tan.normalize()
        nor = Vector((-tan.y, tan.x, 0)) * (1 if li % 2 else -1)
        c = p + nor*2.62
        l = lamp_proto.copy(); scene.collection.objects.link(l)
        l.name = f'lamp_{li:02d}'; l.hide_render = False; l.hide_viewport = False
        place(l, (c.x, c.y, p.z+0.2))
        li += 1
print('TREES', count, 'LAMPS', li)

# ---------------- Richman-themed easter eggs (game-related only) ----------------
EGGS = []
def egg(obj, name, godot_x, godot_z, hint, rot=0.0, scale=1.0):
    bx, by = godot_x*MAP_SCALE, -godot_z*MAP_SCALE
    place(obj, (bx, by, ground_h(bx, by)+0.02), rot_z=rot, scale=scale)
    EGGS.append({'name': name, 'godot_position': [round(godot_x*MAP_SCALE,2), round(godot_z*MAP_SCALE,2)], 'hint': hint})
    return obj
# 1 giant gold key monument (real-estate agent / property theme), near start
parts = [cyl('key_pedestal', (0,0,0.45), 1.15, 0.9, M['stone'], verts=18),
         cyl('key_ped_top', (0,0,0.98), 1.32, 0.18, M['trim'], verts=18),
         torus('key_bow', (0,0,3.15), 0.78, 0.21, M['gold']),
         cyl('key_shaft', (0,0,1.95), 0.2, 1.7, M['gold'], verts=14),
         box('key_bit1', (0.42,0,1.45), (0.62,0.34,0.3), M['gold']),
         box('key_bit2', (0.34,0,1.95), (0.48,0.34,0.28), M['gold']),
         sphere('key_gem', (0,0.2,3.15), 0.3, M['teal'], seg=14),
         box('key_plaque', (0,1.12,0.62), (1.5,0.1,0.5), M['navy'])]
parts.append(text_mesh('房仲之鑰', (0,1.2,0.62), 0.34, M['gold']))
egg(join_parts(parts, 'egg_gold_key', bevel=0.035), '巨型金鑰匙紀念碑', -27.0, 20.0,
    '起點西南方，房仲職業的象徵', rot=0.6)
# 2 dice sculpture pair (movement core), central plaza edge
def die(cx, cy, cz, rot, top_pips):
    ps = [box('die', (cx,cy,cz), (1.25,1.25,1.25), M['white'], rot=rot)]
    return ps
parts = []
parts += die(0, 0, 0.85, (0,0,0.5), 5)
parts += die(1.45, 0.55, 0.72, (0.25,0.1,-0.4), 3)
pip_pos = [(-0.36,-0.36),(0.36,-0.36),(0,0),(-0.36,0.36),(0.36,0.36)]
for px,py in pip_pos:
    c,s = math.cos(0.5), math.sin(0.5)
    parts.append(cyl('pip', (px*c-py*s, px*s+py*c, 1.5), 0.13, 0.06, M['red'], verts=12))
for px,py in pip_pos[:3]:
    parts.append(cyl('pip2', (1.45+px, 0.55+py, 1.38), 0.12, 0.06, M['black'], verts=12))
parts.append(cyl('dice_base', (0.7,0.3,0.14), 1.85, 0.28, M['stone'], verts=20))
egg(join_parts(parts, 'egg_dice', bevel=0.09), '骰子雕塑', 3.0, 7.0,
    '中央廣場東側，一對停在 5 與 3 的大骰子', rot=-0.4)
# 3 profession hall of fame: arc wall with 24 mini statues (6 category colors)
parts = []
CAT_COLORS = [M['gold'], M['orange'], M['teal'], M['pink'], M['navy'], M['purple']]
for i in range(24):
    a = math.radians(-66 + i*(132/23))
    x, y = math.sin(a)*5.2, -math.cos(a)*5.2 + 5.2
    parts.append(box(f'hof_ped_{i}', (x,y,0.42), (0.62,0.62,0.84), M['stone'],
                     rot=(0,0,-a)))
    parts.append(cyl(f'hof_body_{i}', (x,y,1.28), 0.27, 0.85,
                     CAT_COLORS[i//4], verts=12, r2=0.19))
    parts.append(sphere(f'hof_head_{i}', (x,y,1.95), 0.24, M['sand'], seg=12))
    parts.append(cyl(f'hof_hat_{i}', (x,y,2.2), 0.3, 0.16,
                     CAT_COLORS[i//4], verts=12, r2=0.16))
parts.append(box('hof_sign', (0,-0.9,1.5), (3.4,0.16,0.85), M['navy']))
parts.append(text_mesh('24 職業名人堂', (0,-0.78,1.5), 0.5, M['gold'],
                       rot=(math.pi/2,0,0)))
egg(join_parts(parts, 'egg_hall_of_fame', bevel=0.03), '24 職業名人堂', -20.0, 5.5,
    '西側弧形雕像牆，24 位小雕像依六大類配色排列', rot=2.2, scale=0.62)
# 4 skill-cooldown clock tower (cooldown turns theme), north inner
parts = [box('clock_tower', (0,0,2.6), (1.7,1.7,5.2), M['stone']),
         prism('clock_roof', (0,0,5.2), 2.25, 2.25, 1.15, M['navy']),
         cyl('clock_face', (0,0.88,4.35), 0.72, 0.14, M['white'],
             rot=(math.pi/2,0,0), verts=22),
         cyl('clock_rim', (0,0.84,4.35), 0.8, 0.1, M['gold'],
             rot=(math.pi/2,0,0), verts=22)]
for i in range(7):  # cooldown pips instead of hour marks
    a = math.radians(90 - i*38)
    parts.append(sphere('cd_pip', (math.cos(a)*0.52, 0.98, 4.35+math.sin(a)*0.52),
                        0.085, M['teal'] if i < 5 else M['red'], seg=9))
parts.append(box('clock_hand', (0.16,0.99,4.55), (0.09,0.05,0.55), M['black'],
                 rot=(0,math.radians(-32),0)))
parts.append(box('clock_door', (0,0.88,0.85), (0.72,0.12,1.55), M['wood_dark']))
parts.append(box('clock_sign', (0,0.92,2.5), (1.45,0.1,0.5), M['teal']))
parts.append(text_mesh('技能冷卻', (0,1.0,2.5), 0.34, M['white']))
egg(join_parts(parts, 'egg_cooldown_clock', bevel=0.035), '技能冷卻時鐘塔', 5.0, -11.0,
    '北側內圈旁，鐘面刻度是技能冷卻回合點', rot=0.15)
# 5 bank vault door (set into a stone frame near bank)
parts = [box('vault_frame', (0,0,1.65), (3.1,0.75,3.3), M['stone']),
         cyl('vault_door', (0,0.42,1.65), 1.28, 0.34, M['navy'],
             rot=(math.pi/2,0,0), verts=26),
         torus('vault_wheel', (0,0.68,1.65), 0.52, 0.09, M['gold'])]
for i in range(4):
    a = i*math.pi/2 + 0.4
    parts.append(box('vault_spoke', (math.cos(a)*0.26,0.68,1.65+math.sin(a)*0.26),
                     (0.62,0.09,0.11), M['gold'], rot=(0,-a,0)))
for i in range(8):
    a = i*math.pi/4
    parts.append(sphere('vault_bolt', (math.cos(a)*1.05,0.62,1.65+math.sin(a)*1.05),
                        0.11, M['gold'], seg=9))
parts.append(box('vault_sign', (0,0.45,3.62), (2.2,0.12,0.55), M['gold']))
parts.append(text_mesh('金庫', (0,0.55,3.62), 0.4, M['black']))
egg(join_parts(parts, 'egg_bank_vault', bevel=0.04), '銀行金庫門', 13.0, -4.0,
    '銀行旁的石牆金庫門，轉輪與鉚釘完整建模', rot=0.0)
# 6 profession skill icon tiles in plaza (6 category emblems as floor inlays)
parts = []
ICONS = [('$',M['gold']),('⌂',M['orange']),('✈',M['teal']),
          ('♪',M['pink']),('✚',M['red']),('★',M['purple'])]
for i,(glyph,m) in enumerate(ICONS):
    a = i*math.pi/3
    x, y = math.cos(a)*2.9, math.sin(a)*2.9
    parts.append(cyl(f'icon_tile_{i}', (x,y,0.09), 0.78, 0.18, m, verts=6))
    parts.append(text_mesh(glyph, (x,y,0.22), 0.72, M['white'],
                           rot=(0,0,0)))
egg(join_parts(parts, 'egg_skill_icons', bevel=0.02), '職業技能圖示地磚', -1.4, 1.4,
    '中央噴泉周圍六塊六角地磚，六大職業類別圖示', rot=0.0)
json.dump(EGGS, open(os.path.join(OUT, 'easter_eggs.json'), 'w'),
          ensure_ascii=False, indent=1)
# dice-play data: scaled tile positions, 4-player stand offsets, spacing stats
_dice_tiles = []
for t in TILES:
    p = TILE_B[t['index']]
    _dice_tiles.append({'index': t['index'], 'name': t['name'], 'type': t['type'],
                        'price': t['price'], 'zone': t['zone'], 'next': t['next'],
                        'position': [round(p.x,2), round(p.z,2), round(-p.y,2)],
                        'stand_offsets': [[-0.42,-0.42],[0.42,-0.42],[-0.42,0.42],[0.42,0.42]]})
_sp = []
for t in TILES:
    for m in t['next']:
        _sp.append(round((TILE_B[m]-TILE_B[t['index']]).length, 2))
json.dump({'map_scale': MAP_SCALE, 'tiles': _dice_tiles,
           'spacing': {'edges': len(_sp), 'min': min(_sp), 'max': max(_sp),
                       'mean': round(sum(_sp)/len(_sp),2)}},
          open(os.path.join(OUT, 'board_dice_data.json'), 'w'), ensure_ascii=False, indent=1)
print('DICE_SPACING min', min(_sp), 'max', max(_sp), 'mean', round(sum(_sp)/len(_sp),2))
print('EGGS', len(EGGS))

# ---------------- light, cameras, renders, export ----------------
sun_data = bpy.data.lights.new('sun', 'SUN')
sun_data.energy = 3.4; sun_data.angle = 0.7
sun = bpy.data.objects.new('sun', sun_data); scene.collection.objects.link(sun)
sun.rotation_euler = (math.radians(54), math.radians(16), math.radians(-40))
world = bpy.data.worlds.new('world'); scene.world = world; world.use_nodes = True
world.node_tree.nodes['Background'].inputs[0].default_value = (0.60,0.75,0.90,1)
world.node_tree.nodes['Background'].inputs[1].default_value = 0.9
scene.render.engine = 'CYCLES'; scene.cycles.samples = 6
scene.cycles.device = 'CPU'; scene.cycles.use_denoising = True
scene.view_settings.view_transform = 'Standard'

def render(name, loc, target, lens=40, res=(1600,1000)):
    cam_data = bpy.data.cameras.new('cam_'+name)
    cam = bpy.data.objects.new('cam_'+name, cam_data)
    scene.collection.objects.link(cam)
    cam.location = loc
    cam.rotation_euler = (Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    cam_data.lens = lens; cam_data.clip_end = 300
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.filepath = os.path.join(PREV, name+'.png')
    bpy.ops.render.render(write_still=True)
    print('RENDERED', name)
    bpy.data.objects.remove(cam)

render('preview_overview', (0,-92,79), (0,0.5,0), lens=36)
import os as _os
if not _os.environ.get('FAST'):
    render('preview_region_city', (34,-24,19), (14,3,1), lens=42, res=(1300,850))
    render('preview_region_farm_merchant', (-15,-17,13), (-5,-4,1), lens=42, res=(1300,850))
    render('preview_first_person', (-5.8,-16.2,2.2), (1.5,-6.5,1.3), lens=24, res=(1300,850))
    render('preview_egg_hall_of_fame', (-8.5,1.5,4.6), (-14.5,6.8,1.2), lens=42, res=(1100,800))
    render('preview_egg_gold_key', (-15.5,-17.5,3.6), (-20,-13,1.8), lens=45, res=(1100,800))

# hide prototypes from export
for o in scene.objects:
    if o.name.endswith('_proto'):
        o.hide_render = True
# whole-map GLB
bpy.ops.object.select_all(action='DESELECT')
export_objs = [o for o in scene.objects if o.type=='MESH' and not o.name.endswith('_proto')]
for o in export_objs: o.select_set(True)
bpy.context.view_layer.objects.active = export_objs[0]
map_glb = os.path.join(ASSETS, 'board', 'board_blender_map.glb')
bpy.ops.export_scene.gltf(filepath=map_glb, export_format='GLB',
                          export_apply=True, use_selection=True)
print('EXPORTED MAP', map_glb, os.path.getsize(map_glb))

# standalone facility / house GLBs (origin at base center, front -Z in Godot)
def export_standalone(obj, path):
    loc, rot, scl = obj.location.copy(), obj.rotation_euler.copy(), obj.scale.copy()
    obj.location = (0,0,0); obj.rotation_euler = (0,0,0); obj.scale = (1,1,1)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True); bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB',
                              export_apply=True, use_selection=True)
    obj.location, obj.rotation_euler, obj.scale = loc, rot, scl
    print('EXPORTED', path, os.path.getsize(path))
for nm, fn in [('facility_bank','bld_fac_bank.glb'),
               ('facility_hospital','bld_fac_hospital.glb'),
               ('facility_prison','bld_fac_prison.glb'),
               ('facility_merchant','bld_fac_merchant.glb'),
               ('facility_island','bld_fac_island.glb'),
               ('facility_airport_10','bld_fac_airport.glb'),
               ('facility_rest','bld_fac_rest.glb')]:
    if nm in placed:
        export_standalone(placed[nm], os.path.join(ASSETS,'facilities',fn))
for tier, obj in sorted(house_examples.items()):
    export_standalone(obj, os.path.join(ASSETS,'buildings',f'house_lv{tier}.glb'))
total_tris = sum(len(o.data.polygons) for o in export_objs)
print('OBJECTS', len(export_objs), 'POLYS', total_tris)
json.dump({'objects': len(export_objs), 'polygons': total_tris,
           'map_glb_bytes': os.path.getsize(map_glb)},
          open(os.path.join(OUT,'build_stats.json'),'w'), indent=1)
