#!/usr/bin/env python3
"""v13: stop arm/shoulder bones from pulling the neck & central torso.

User feedback on v12 video: arms no longer circle, but rotating the arms
still deforms the body and the neck becomes very thin.

Measured root cause (linear-blend skinning simulation on the GLBs):
central torso vertices at chest height carry 19-43% mean (max 71%)
Shoulder/UpperArm weight, neck-band vertices up to 41%. Raising both arms
sideways 140deg shrinks the lower-neck cross-section by ~17% (23-26% with
torso twist) because the trapezius/shoulder-slope skin is dragged away
with the arms, exposing a thin neck column.

Fix (applied to all 24 models_pro GLBs, bind-pose world coords, ~1.73m tall):
- Core zone |x| <= 0.10, y > 0.55 (neck + central chest/belly):
  arm-bone weight -> 0, redistributed to the vertex's existing non-arm
  bones proportionally (fallback Head/Neck/Torso by height).
- Transition 0.10 < |x| <= 0.175, y > 0.78 (shoulder slope / inner deltoid):
  total arm weight capped by a smooth gradient 0 -> 0.60.
- Opposite-side arm weight removed everywhere.
Keeps <= 4 influences, renormalizes, rewrites JOINTS_0/WEIGHTS_0 in place.

Usage: fix_neck_weights.py [--check] [glob]
  --check: only measure neck-width change before/after, do not write.
"""
import glob
import sys

import numpy as np
from pygltflib import GLTF2

ARM = ('Shoulder', 'UpperArm', 'LowerArm', 'Fist')
CORE_X, OUTER_X, CAP_MAX, Y_MIN = 0.10, 0.175, 0.60, 0.55


def acc_data(g, idx):
    acc = g.accessors[idx]
    bv = g.bufferViews[acc.bufferView]
    dtype = {5126: np.float32, 5123: np.uint16, 5125: np.uint32,
             5121: np.uint8}[acc.componentType]
    ncomp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[acc.type]
    start = (bv.byteOffset or 0) + (acc.byteOffset or 0)
    return np.frombuffer(g.binary_blob(), dtype=dtype,
                         count=acc.count * ncomp, offset=start).reshape(acc.count, ncomp)


def node_matrix(n):
    m = np.eye(4)
    if n.matrix:
        return np.array(n.matrix).reshape(4, 4).T
    if n.translation:
        m[:3, 3] = n.translation
    if n.rotation:
        x, y, z, w = n.rotation
        m[:3, :3] = np.array(
            [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
             [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
             [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    if n.scale:
        m[:3, :3] = m[:3, :3] @ np.diag(n.scale)
    return m


def axis_rot(axis, deg):
    a = np.deg2rad(deg) / 2
    s = np.sin(a)
    q = {'x': (s, 0, 0, np.cos(a)), 'y': (0, s, 0, np.cos(a)),
         'z': (0, 0, s, np.cos(a))}[axis]
    x, y, z, w = q
    m = np.eye(4)
    m[:3, :3] = np.array(
        [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    return m


def euler(x, y, z):
    return axis_rot('x', x) @ axis_rot('y', y) @ axis_rot('z', z)


class Model:
    def __init__(self, path):
        self.path = path
        g = GLTF2().load_binary(path)
        self.g = g
        self.parent = {}
        for i, n in enumerate(g.nodes):
            for c in (n.children or []):
                self.parent[c] = i
        self.local = [node_matrix(n) for n in g.nodes]
        self.skin = g.skins[0]
        self.jnames = [g.nodes[j].name for j in self.skin.joints]
        ibm = acc_data(g, self.skin.inverseBindMatrices).astype(np.float64)
        self.ibm = [ibm[i].reshape(4, 4).T for i in range(len(ibm))]
        self.body_node = [i for i, n in enumerate(g.nodes)
                          if n.mesh is not None and n.skin is not None][0]
        mesh = g.meshes[g.nodes[self.body_node].mesh]
        self.prims = mesh.primitives
        self.materials = [g.materials[p.material].name if p.material is not None
                          else None for p in self.prims]
        P, J, W, PR = [], [], [], []
        for pi, prim in enumerate(self.prims):
            P.append(acc_data(g, prim.attributes.POSITION).astype(np.float64))
            J.append(acc_data(g, prim.attributes.JOINTS_0).astype(int))
            W.append(acc_data(g, prim.attributes.WEIGHTS_0).astype(np.float64))
            PR.append(np.full(len(P[-1]), pi))
        self.P, self.J, self.W, self.PR = (np.vstack(P), np.vstack(J),
                                           np.vstack(W), np.concatenate(PR))
        self.prim_slices = []
        off = 0
        for p in P:
            self.prim_slices.append(slice(off, off + len(p)))
            off += len(p)

    def world(self, overrides=None):
        W = {}

        def comp(i):
            if i in W:
                return W[i]
            m = self.local[i]
            if overrides and i in overrides:
                m = m @ overrides[i]
            if i in self.parent:
                m = comp(self.parent[i]) @ m
            W[i] = m
            return m

        for i in range(len(self.g.nodes)):
            comp(i)
        return W

    def skinned(self, overrides=None, weights=None, joints=None):
        W = self.world(overrides)
        JM = [W[j] @ self.ibm[k] for k, j in enumerate(self.skin.joints)]
        J = joints if joints is not None else self.J
        Wt = weights if weights is not None else self.W
        out = np.zeros_like(self.P)
        Ph = np.hstack([self.P, np.ones((len(self.P), 1))])
        for k in range(4):
            idx = J[:, k]
            for ji in np.unique(idx):
                mask = idx == ji
                if Wt[mask, k].max() <= 0:
                    continue
                out[mask] += Wt[mask, k:k + 1] * ((JM[ji] @ Ph[mask].T).T[:, :3])
        return out

    def joint_pos(self, name):
        return self.world()[self.skin.joints[self.jnames.index(name)]][:3, 3]


def fixed_weights(m, bind):
    jnames = m.jnames
    arm_idx = {i for i, n in enumerate(jnames)
               if any(n.startswith(a) for a in ARM)}
    left_arm = {i for i in arm_idx if jnames[i].endswith('.L')}
    right_arm = {i for i in arm_idx if jnames[i].endswith('.R')}
    torso_i, neck_i, head_i = (jnames.index('Torso'), jnames.index('Neck'),
                               jnames.index('Head'))
    neck_y = m.joint_pos('Neck')[1]
    W = np.zeros((len(bind), len(jnames)))
    for k in range(4):
        np.add.at(W, (np.arange(len(bind)), m.J[:, k]), m.W[:, k])
    x, y, ax = bind[:, 0], bind[:, 1], np.abs(bind[:, 0])
    for idxs, mask in [(right_arm, x > 0.02), (left_arm, x < -0.02)]:
        for i in idxs:
            W[mask, i] = 0
    arm_cols = sorted(arm_idx)
    arm_total = W[:, arm_cols].sum(1)
    cap = np.full(len(bind), 1.0)
    cap[(ax <= CORE_X) & (y > Y_MIN)] = 0.0
    trans = (ax > CORE_X) & (ax <= OUTER_X) & (y > 0.78)
    t = (ax[trans] - CORE_X) / (OUTER_X - CORE_X)
    cap[trans] = CAP_MAX * (t * t * (3 - 2 * t))
    excess = np.maximum(arm_total - cap, 0)
    scale = np.where(arm_total > 1e-9,
                     np.minimum(1.0, cap / np.maximum(arm_total, 1e-9)), 1.0)
    W[:, arm_cols] *= scale[:, None]
    non_arm = [i for i in range(len(jnames)) if i not in arm_idx]
    base = W[:, non_arm].sum(1)
    has = base > 1e-6
    W[np.ix_(has, non_arm)] += (excess[has] / base[has])[:, None] * \
        W[np.ix_(has, non_arm)]
    no = ~has & (excess > 0)
    W[no & (y > neck_y + 0.03), head_i] += excess[no & (y > neck_y + 0.03)]
    mid = no & (y > neck_y - 0.06) & (y <= neck_y + 0.03)
    W[mid, neck_i] += excess[mid]
    low = no & (y <= neck_y - 0.06)
    W[low, torso_i] += excess[low]
    W = np.maximum(W, 0)
    zero = W.sum(1) <= 1e-9
    W[zero, torso_i] = 1.0
    W = W / W.sum(1, keepdims=True)
    J4 = np.argsort(-W, axis=1)[:, :4]
    W4 = np.take_along_axis(W, J4, axis=1)
    W4 = W4 / W4.sum(1, keepdims=True)
    return J4, W4


def thickened_positions(m, bind, factor=1.20):
    """Widen neck skin geometry radially so the neck does not read thin
    once arm weights no longer hold the shoulder slope out. Smooth falloff
    by height; returns new local-space POSITION array."""
    neck = m.joint_pos('Neck')
    head = m.joint_pos('Head')
    skin_prims = [i for i, n in enumerate(m.materials) if n and 'Skin' in n]
    sel = np.isin(m.PR, skin_prims) & (bind[:, 1] > neck[1] - 0.09) & \
        (bind[:, 1] < head[1] + 0.01) & (np.abs(bind[:, 0]) < 0.09)
    yy = bind[:, 1]
    fy = np.clip(1 - np.abs(yy - (neck[1] - 0.01)) / 0.09, 0, 1)
    fy = fy * fy * (3 - 2 * fy)
    k = 1 + (factor - 1) * fy
    delta_world = np.zeros_like(bind)
    delta_world[sel, 0] = bind[sel, 0] * (k[sel] - 1)
    delta_world[sel, 2] = (bind[sel, 2] - neck[2]) * (k[sel] - 1)
    # world delta -> mesh local delta via inverse mesh-node linear part
    Mw = m.world()[m.body_node]
    delta_local = (np.linalg.inv(Mw[:3, :3]) @ delta_world.T).T
    return m.P + delta_local


def pose_overrides(m, sr=0, fr=0, sl=0, fl=0, bow=0, twist=0, lean=0,
                   hbow=0, hturn=0):
    """Replicate character_rig.gd _apply_skill_pose bone offsets."""
    node = {n.name: i for i, n in enumerate(m.g.nodes)}
    return {
        node['UpperArm.R']: euler(sr, 0, fr),
        node['UpperArm.L']: euler(sl, 0, -fl),
        node['Shoulder.R']: euler(sr * 0.08, 0, fr * 0.05),
        node['Shoulder.L']: euler(sl * 0.08, 0, -fl * 0.05),
        node['Hips']: euler(0, twist * 0.20, lean * 0.20),
        node['Abdomen']: euler(bow * 0.35, twist * 0.30, lean * 0.30),
        node['Torso']: euler(bow * 0.65, twist * 0.50, lean * 0.50),
        node['Neck']: euler(hbow * 0.30 - bow * 0.25, hturn * 0.35, -lean * 0.20),
        node['Head']: euler(hbow * 0.70 - bow * 0.35, hturn * 0.65, -lean * 0.30),
    }


def neck_widths(m, P, bind):
    neck_y = m.joint_pos('Neck')[1]
    head_y = m.joint_pos('Head')[1]
    skin_prims = [i for i, n in enumerate(m.materials) if n and 'Skin' in n]
    sel = np.isin(m.PR, skin_prims) & (bind[:, 1] > neck_y - 0.06) & \
        (bind[:, 1] < head_y + 0.02) & (np.abs(bind[:, 0]) < 0.085)
    widths = []
    for lo, hi in [(neck_y - 0.06, neck_y - 0.02),
                   (neck_y - 0.02, neck_y + 0.02)]:
        s = sel & (bind[:, 1] >= lo) & (bind[:, 1] < hi)
        widths.append(float(P[s, 0].max() - P[s, 0].min()) if s.sum() > 3 else 0.0)
    return widths


POSES = {
    'both_side140': dict(sr=140, sl=140),
    'both_front150': dict(fr=150, fl=150),
    'one_side140': dict(sr=140),
    'arms120+twist20+bow15': dict(sr=120, sl=120, twist=20, bow=15),
}


def measure(m):
    bind = m.skinned()
    J4, W4 = fixed_weights(m, bind)
    w0 = neck_widths(m, bind, bind)
    before = {}
    for name, kw in POSES.items():
        ov = pose_overrides(m, **kw)
        before[name] = neck_widths(m, m.skinned(ov), bind)
    m.P = thickened_positions(m, bind)
    bind2 = m.skinned(weights=W4, joints=J4)
    w02 = neck_widths(m, bind2, bind)
    rows = {}
    for name, kw in POSES.items():
        ov = pose_overrides(m, **kw)
        w = before[name]
        w2 = neck_widths(m, m.skinned(ov, weights=W4, joints=J4), bind)
        rows[name] = (
            [round((a / b - 1) * 100, 1) if b else 0 for a, b in zip(w, w0)],
            [round((a / b - 1) * 100, 1) if b else 0 for a, b in zip(w2, w02)])
    return bind, J4, W4, w0, w02, rows


def write_glb(m, J4, W4):
    g = m.g
    blob = bytearray(g.binary_blob())
    for prim, sl in zip(m.prims, m.prim_slices):
        for acc_idx, data, dtype in [
                (prim.attributes.POSITION, m.P[sl], np.float32),
                (prim.attributes.JOINTS_0, J4[sl], np.uint16),
                (prim.attributes.WEIGHTS_0, W4[sl], np.float32)]:
            acc = g.accessors[acc_idx]
            bv = g.bufferViews[acc.bufferView]
            start = (bv.byteOffset or 0) + (acc.byteOffset or 0)
            raw = data.astype(dtype).tobytes()
            assert len(raw) == acc.count * (3 if dtype == np.float32 and data.shape[1] == 3 else 4) * np.dtype(dtype).itemsize
            blob[start:start + len(raw)] = raw
    g.set_binary_blob(bytes(blob))
    g.save_binary(m.path)


def main():
    check = '--check' in sys.argv
    pattern = [a for a in sys.argv[1:] if not a.startswith('--')]
    paths = sorted(glob.glob(pattern[0] if pattern else 'models_pro/*.glb'))
    worst_before = worst_after = 0.0
    for path in paths:
        m = Model(path)
        bind, J4, W4, w0, w02, rows = measure(m)
        print(f"{path.split('/')[-1]} neck_width bind {[round(x,3) for x in w0]}"
              f" -> after-fix bind {[round(x,3) for x in w02]}")
        for name, (before, after) in rows.items():
            print(f"  {name}: before {before}%  after {after}%")
            worst_before = min(worst_before, min(before))
            worst_after = min(worst_after, min(after))
        if not check:
            write_glb(m, J4, W4)
            print("  written")
    print(f"WORST neck shrink: before {worst_before}%  after {worst_after}%")


if __name__ == '__main__':
    main()
