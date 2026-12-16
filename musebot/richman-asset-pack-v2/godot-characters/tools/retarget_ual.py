#!/usr/bin/env python3
"""把 Quaternius Universal Animation Library (CC0) 的專業動畫片段
重定向（retarget）到本專案 chunky 角色骨架，烘焙成 GLB 內的新動畫。

原理（業界標準 rotation retarget）：
  q_tgt_world(t) = q_src_world(t) * q_src_world_rest^-1 * q_tgt_world_rest
即保留來源動作相對其 rest pose 的世界旋轉變化，套到目標 rest pose 上。
肩帶/肘/腕的協同時序完全來自專業關鍵幀，不做程序化 FK 擺姿勢。

用法: retarget_ual.py <target.glb> <out.glb> clip1 clip2 ...
clip 來自 anim_sources/UAL1_Standard.glb 或 UAL2_Standard.glb（自動找）。
烘焙命名: ual_<ClipName 去掉 _Loop 後綴>（Godot 匯入會吃掉 _Loop，預先去掉避免混淆）。
改名: clip 可寫成 來源名=別名，如 Sprint_Loop=Run -> ual_Run；
      OverhandThrow=DiceThrow -> ual_DiceThrow；Interact=Special -> ual_Special。
"""
import json, struct, sys, os
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SRC_FILES = [os.path.join(HERE, "..", "anim_sources", "UAL1_Standard.glb"),
             os.path.join(HERE, "..", "anim_sources", "UAL2_Standard.glb")]

# 來源骨 -> 目標骨
BONE_MAP = {
    "pelvis": "Hips", "spine_01": "Abdomen", "spine_03": "Torso",
    "neck_01": "Neck", "Head": "Head",
    "clavicle_l": "Shoulder.L", "upperarm_l": "UpperArm.L",
    "lowerarm_l": "LowerArm.L", "hand_l": "Fist.L",
    "clavicle_r": "Shoulder.R", "upperarm_r": "UpperArm.R",
    "lowerarm_r": "LowerArm.R", "hand_r": "Fist.R",
    "thigh_l": "UpperLeg.L", "calf_l": "LowerLeg.L", "foot_l": "Foot.L",
    "thigh_r": "UpperLeg.R", "calf_r": "LowerLeg.R", "foot_r": "Foot.R",
}
FPS = 30.0

# ---------- quaternion helpers (x,y,z,w) ----------
def qmul(a, b):
    ax, ay, az, aw = a; bx, by, bz, bw = b
    return np.array([
        aw*bx + ax*bw + ay*bz - az*by,
        aw*by - ax*bz + ay*bw + az*bx,
        aw*bz + ax*by - ay*bx + az*bw,
        aw*bw - ax*bx - ay*by - az*bz])

def qinv(q):
    return np.array([-q[0], -q[1], -q[2], q[3]]) / np.dot(q, q)

def qnorm(q):
    return q / np.linalg.norm(q)

def qslerp(a, b, t):
    d = np.dot(a, b)
    if d < 0:
        b = -b; d = -d
    if d > 0.9995:
        return qnorm(a + t * (b - a))
    th = np.arccos(np.clip(d, -1, 1)); s = np.sin(th)
    return (np.sin((1-t)*th)*a + np.sin(t*th)*b) / s

def qrot(q, v):
    u = q[:3]; s = q[3]
    return 2*np.dot(u, v)*u + (s*s - np.dot(u, u))*v + 2*s*np.cross(u, v)


def qswing(a, b):
    """shortest-arc quaternion rotating unit a to unit b"""
    a = a/np.linalg.norm(a); b = b/np.linalg.norm(b)
    d = np.dot(a, b)
    if d < -0.9999:
        axis = np.cross(a, [1,0,0])
        if np.linalg.norm(axis) < 0.1: axis = np.cross(a, [0,0,1])
        axis = axis/np.linalg.norm(axis)
        return np.array([axis[0],axis[1],axis[2],0.0])
    axis = np.cross(a, b)
    q = np.array([axis[0],axis[1],axis[2],1+d])
    return qnorm(q)

ARM_BONES = {"upperarm_l","lowerarm_l","upperarm_r","lowerarm_r"}

# ---------- GLB io ----------
class GLB:
    def __init__(self, path):
        d = open(path, "rb").read()
        ln = struct.unpack("<I", d[12:16])[0]
        self.g = json.loads(d[20:20+ln])
        off = 20 + ln
        bln = struct.unpack("<I", d[off:off+4])[0]
        self.bin = bytearray(d[off+8:off+8+bln])
        self.parent = {}
        for i, n in enumerate(self.g["nodes"]):
            for c in n.get("children", []):
                self.parent[c] = i
        self.by_name = {}
        for i, n in enumerate(self.g["nodes"]):
            self.by_name.setdefault(n.get("name"), []).append(i)

    def accessor(self, idx):
        a = self.g["accessors"][idx]
        bv = self.g["bufferViews"][a["bufferView"]]
        comp = {5126: "f4", 5123: "u2", 5125: "u4", 5121: "u1"}[a["componentType"]]
        ncomp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        arr = np.frombuffer(bytes(self.bin), dtype=comp, count=a["count"]*ncomp, offset=off)
        return arr.reshape(a["count"], ncomp).astype(np.float64)

    def rest_local_q(self, i):
        r = self.g["nodes"][i].get("rotation", [0, 0, 0, 1])
        return qnorm(np.array(r, dtype=np.float64))

    def rest_local_t(self, i):
        return np.array(self.g["nodes"][i].get("translation", [0, 0, 0]), dtype=np.float64)

    def chain(self, i):
        out = []
        while i is not None:
            out.append(i); i = self.parent.get(i)
        return list(reversed(out))

    def rest_world_q(self, i):
        q = np.array([0, 0, 0, 1.0])
        for j in self.chain(i):
            q = qmul(q, self.rest_local_q(j))
        return qnorm(q)

    def rest_world_pos(self, i):
        p = np.zeros(3); q = np.array([0, 0, 0, 1.0])
        for j in self.chain(i):
            n = self.g["nodes"][j]
            sc = np.array(n.get("scale", [1, 1, 1]), dtype=np.float64)
            p = p + qrot(q, self.rest_local_t(j) * 1.0)
            q = qnorm(qmul(q, self.rest_local_q(j)))
            # scale 只影響子節點位移；本專案骨架 scale≈1，mesh 節點不在骨鏈上
            _ = sc
        return p

    def save(self, path):
        js = json.dumps(self.g, separators=(",", ":")).encode()
        js += b" " * ((4 - len(js) % 4) % 4)
        binb = bytes(self.bin)
        binb += b"\x00" * ((4 - len(binb) % 4) % 4)
        total = 12 + 8 + len(js) + 8 + len(binb)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total))
            f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
            f.write(struct.pack("<II", len(binb), 0x004E4942)); f.write(binb)

    def add_accessor(self, arr, type_):
        arr = np.asarray(arr, dtype=np.float32)
        while len(self.bin) % 4:
            self.bin.append(0)
        off = len(self.bin)
        self.bin += arr.tobytes()
        self.g["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": arr.nbytes})
        acc = {"bufferView": len(self.g["bufferViews"]) - 1, "componentType": 5126,
               "count": len(arr), "type": type_,
               "min": arr.min(axis=0).tolist(), "max": arr.max(axis=0).tolist()}
        self.g["accessors"].append(acc)
        return len(self.g["accessors"]) - 1

# ---------- source clip sampling ----------
def sample_clip(src: GLB, clip_name: str):
    anim = next(a for a in src.g["animations"] if a["name"] == clip_name)
    rot_tracks = {}   # node idx -> (times, quats)
    trans_tracks = {}
    dur = 0.0
    for ch in anim["channels"]:
        s = anim["samplers"][ch["sampler"]]
        times = src.accessor(s["input"])[:, 0]
        vals = src.accessor(s["output"])
        dur = max(dur, times[-1])
        if ch["target"]["path"] == "rotation":
            rot_tracks[ch["target"]["node"]] = (times, vals)
        elif ch["target"]["path"] == "translation":
            trans_tracks[ch["target"]["node"]] = (times, vals)
    n = max(2, int(round(dur * FPS)) + 1)
    ts = np.linspace(0, dur, n)

    def interp(times, vals, t, is_quat):
        if t <= times[0]:
            return vals[0]
        if t >= times[-1]:
            return vals[-1]
        i = np.searchsorted(times, t) - 1
        f = (t - times[i]) / max(1e-9, times[i+1] - times[i])
        if is_quat:
            return qslerp(qnorm(vals[i]), qnorm(vals[i+1]), f)
        return vals[i] * (1-f) + vals[i+1] * f

    # 每幀每個來源節點的 local rotation（無軌道 = rest）
    frames = []
    for t in ts:
        local = {}
        for i in range(len(src.g["nodes"])):
            if i in rot_tracks:
                local[i] = qnorm(interp(*rot_tracks[i], t, True))
            else:
                local[i] = src.rest_local_q(i)
        frames.append(local)
    # pelvis translation 軌道
    pelvis = src.by_name["pelvis"][0]
    pelvis_trans = []
    for t in ts:
        if pelvis in trans_tracks:
            pelvis_trans.append(interp(*trans_tracks[pelvis], t, False))
        else:
            pelvis_trans.append(src.rest_local_t(pelvis))
    return ts, frames, pelvis_trans, dur

def world_qs(glb: GLB, local: dict):
    out = {}
    def compute(i):
        if i in out:
            return out[i]
        p = glb.parent.get(i)
        pq = compute(p) if p is not None else np.array([0, 0, 0, 1.0])
        out[i] = qnorm(qmul(pq, local[i]))
        return out[i]
    for i in range(len(glb.g["nodes"])):
        compute(i)
    return out

def retarget_clip(src: GLB, clip_name: str, tgt: GLB):
    ts, frames, pelvis_trans, dur = sample_clip(src, clip_name)
    # 目標骨節點（skin joints，避免同名 mesh 節點）
    joints = tgt.g["skins"][0]["joints"]
    tgt_node = {}
    for j in joints:
        tgt_node[tgt.g["nodes"][j].get("name")] = j
    pairs = []  # (src_idx, tgt_idx)
    for sname, tname in BONE_MAP.items():
        pairs.append((src.by_name[sname][0], tgt_node[tname]))
    src_rest_w = {s: src.rest_world_q(s) for s, _ in pairs}
    tgt_rest_w = {t: tgt.rest_world_q(t) for _, t in pairs}
    # 骨盆位移縮放：目標髖高 / 來源骨盆高
    src_pelvis = src.by_name["pelvis"][0]
    tgt_hips = tgt_node["Hips"]
    scale = tgt.rest_world_pos(tgt_hips)[1] / max(1e-6, src.rest_world_pos(src_pelvis)[1])
    # 來源骨盆 local translation -> 世界位移（父鏈 root 旋轉）
    src_pelvis_parent_w = src.rest_world_q(src.parent[src_pelvis])
    tgt_hips_parent_w = tgt.rest_world_q(tgt.parent[tgt_hips])
    hips_rest_t = tgt.rest_local_t(tgt_hips)
    pelvis_rest_t = src.rest_local_t(src_pelvis)

    # 來源每幀世界位置（手臂方向對齊用）
    src_child = {}
    for sname in ARM_BONES:
        si = src.by_name[sname][0]
        kids = [c for c in src.g["nodes"][si].get("children", [])
                if not src.g["nodes"][c].get("name","").endswith("_leaf")]
        src_child[si] = kids[0]
    tgt_child_dir = {}
    joints_t = tgt.g["skins"][0]["joints"]
    tgt_name = {tgt.g["nodes"][j].get("name"): j for j in joints_t}
    for sname in ARM_BONES:
        t = tgt_name[BONE_MAP[sname]]
        kids = [c for c in tgt.g["nodes"][t].get("children", []) if c in joints_t]
        d = tgt.rest_world_pos(kids[0]) - tgt.rest_world_pos(t)
        tgt_child_dir[t] = d/np.linalg.norm(d)
    # 快取：目標 rest 世界旋轉（每幀查父鏈時用，避免重算 chain）
    tgt_rest_w_all = {i: tgt.rest_world_q(i) for i in range(len(tgt.g["nodes"]))}
    def src_world_pos(local, pelvis_t, src_w):
        # src_w 由呼叫端每幀算一次傳入（舊版每節點重算 world_qs，非常慢）
        pos = {}
        def comp(i):
            if i in pos: return pos[i]
            par = src.parent.get(i)
            if par is None:
                pos[i] = src.rest_local_t(i); return pos[i]
            pp = comp(par)
            pw = src_w[par]
            lt = pelvis_t if i == src_pelvis else src.rest_local_t(i)
            pos[i] = pp + qrot(pw, lt)
            return pos[i]
        for i in range(len(src.g["nodes"])): comp(i)
        return pos
    out_rot = {t: [] for _, t in pairs}
    out_hips_t = []
    # 目標節點拓樸順序（父先於子）
    order = sorted([t for _, t in pairs], key=lambda t: len(tgt.chain(t)))
    pair_by_tgt = {t: s for s, t in pairs}
    for fi, local in enumerate(frames):
        src_w = world_qs(src, local)
        desired_w = {}
        spos = src_world_pos(local, pelvis_trans[fi], src_w)
        for s, t in pairs:
            sname = src.g["nodes"][s].get("name")
            if sname in ARM_BONES:
                d = spos[src_child[s]] - spos[s]
                d = d/np.linalg.norm(d)
                desired_w[t] = qnorm(qmul(qswing(tgt_child_dir[t], d), tgt_rest_w[t]))
            else:
                desired_w[t] = qnorm(qmul(qmul(tgt_rest_w[t], qinv(src_rest_w[s])), src_w[s]))
        # 目標 local = 父世界^-1 * 期望世界；父若未映射用 rest 世界
        anim_w = {}
        for t in order:
            p = tgt.parent.get(t)
            if p in anim_w:
                pw = anim_w[p]
            elif p is not None and p in desired_w:
                pw = desired_w[p]
            elif p is not None:
                pw = tgt_rest_w_all[p]
            else:
                pw = np.array([0, 0, 0, 1.0])
            # 若父鏈中間有未映射骨（如 Body），其 rest 已含在 rest_world_q(p)，
            # 但映射祖先的動畫變化需傳遞：用「映射祖先期望世界 * 其 rest 世界^-1 * 父 rest 世界」
            anc = p
            while anc is not None and anc not in desired_w:
                anc = tgt.parent.get(anc)
            if anc is not None and anc != p:
                pw = qnorm(qmul(qmul(desired_w[anc], qinv(tgt_rest_w[anc])),
                                tgt_rest_w_all[p]))
            anim_w[t] = desired_w[t]
            out_rot[t].append(qnorm(qmul(qinv(pw), desired_w[t])))
        # 骨盆位移：世界 delta -> Hips local
        d_local = pelvis_trans[fi] - pelvis_rest_t
        d_world = qrot(src_pelvis_parent_w, d_local) * scale
        d_world[0] *= 0.0; d_world[2] *= 0.0  # 原地動作，不漂移
        hips_parent_anim_w = qnorm(qmul(qmul(desired_w[tgt_hips], qinv(tgt_rest_w[tgt_hips])),
                                        tgt_hips_parent_w)) \
            if False else tgt_hips_parent_w
        out_hips_t.append(hips_rest_t + qrot(qinv(hips_parent_anim_w), d_world))
    return ts, out_rot, out_hips_t, tgt_node

def bake_name(spec):
    """'Idle_Loop' -> 'ual_Idle'；'Sprint_Loop=Run' -> 'ual_Run'。"""
    if "=" in spec:
        _, alias = spec.split("=", 1)
        return alias if alias.startswith("ual_") else "ual_" + alias
    base = spec[:-len("_Loop")] if spec.endswith("_Loop") else spec
    return "ual_" + base

def bake(tgt_path, out_path, clip_names, sources):
    tgt = GLB(tgt_path)
    existing = {a["name"] for a in tgt.g.get("animations", [])}
    for spec in clip_names:
        clip = spec.split("=", 1)[0]
        name = bake_name(spec)
        if name in existing:
            print("skip existing", name); continue
        src = next(s for s in sources if any(a["name"] == clip for a in s.g["animations"]))
        ts, out_rot, out_hips_t, tgt_node = retarget_clip(src, clip, tgt)
        time_acc = tgt.add_accessor(ts.reshape(-1, 1), "SCALAR")
        samplers, channels = [], []
        for t, quats in out_rot.items():
            # 連續性：相鄰四元數同半球
            qs = [quats[0]]
            for q in quats[1:]:
                qs.append(q if np.dot(q, qs[-1]) >= 0 else -q)
            acc = tgt.add_accessor(np.array(qs), "VEC4")
            samplers.append({"input": time_acc, "output": acc, "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers)-1,
                             "target": {"node": t, "path": "rotation"}})
        acc = tgt.add_accessor(np.array(out_hips_t), "VEC3")
        samplers.append({"input": time_acc, "output": acc, "interpolation": "LINEAR"})
        channels.append({"sampler": len(samplers)-1,
                         "target": {"node": tgt_node["Hips"], "path": "translation"}})
        tgt.g.setdefault("animations", []).append(
            {"name": name, "samplers": samplers, "channels": channels})
        print(f"baked {name} <- {clip}: {len(ts)} frames, {ts[-1]:.2f}s")
    tgt.save(out_path)
    print("wrote", out_path)

if __name__ == "__main__":
    sources = [GLB(p) for p in SRC_FILES]
    bake(sys.argv[1], sys.argv[2], sys.argv[3:], sources)
