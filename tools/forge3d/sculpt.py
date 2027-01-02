"""Sculpting: round shapes melted into and carved out of each other (signed distances on a grid, then marching cubes: scikit-image).
  c = Clay(); c.ell((0,0,0),(1,1,1)); c.cap(a, b, .1, .08, k=.1); c.ell(..., cut=True); c.mesh("bone", .02)
k: how softly a piece melts into what is there. Same axes as kit3d: +Z to the eye, +Y up."""
import math
import numpy as np
import bpy
from mathutils import Euler
from skimage.measure import marching_cubes
import kit3d as K

def _rot(r): return np.array(Euler([math.radians(a) for a in r]).to_matrix())
def smin(a, b, k):
    if k <= 0: return np.minimum(a, b)
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)

class Clay:
    def __init__(s, mirror=False): s.ops = []; s.mirror = mirror                    # mirror: everything is made on both sides of x = 0
    def _put(s, f, lo, hi, k, cut): s.ops.append((f, np.array(lo, float), np.array(hi, float), k, cut)); return s
    def ell(s, c, r, k=.05, rot=None, cut=False):
        c, r = np.array(c, float), np.array(r if isinstance(r, (tuple, list)) else (r, r, r), float); R = _rot(rot) if rot else None
        def f(P):
            q = P - c
            if R is not None: q = q @ R
            a = np.sqrt(((q / r) ** 2).sum(-1)); b = np.sqrt(((q / r ** 2) ** 2).sum(-1)); return np.where(a < 1e-6, -r.min(), a * (a - 1) / np.maximum(b, 1e-9))
        m = r.max() if rot else r; return s._put(f, c - m, c + m, k, cut)
    def cap(s, a, b, ra, rb=None, k=.05, flat=None, cut=False):
        """a limb from a to b; flat: (axis, factor) makes it thin along that axis"""
        rb = ra if rb is None else rb; a, b = np.array(a, float), np.array(b, float); w = np.ones(3); 
        if flat: w["xyz".index(flat[0])] = 1 / flat[1]
        def f(P):
            d = (b - a) * w; q = (P - a) * w; h = np.clip((q @ d) / max(d @ d, 1e-9), 0, 1); return (np.sqrt(((q - h[..., None] * d) ** 2).sum(-1)) - (ra + (rb - ra) * h)) * (flat[1] if flat else 1)
        m = max(ra, rb); return s._put(f, np.minimum(a, b) - m, np.maximum(a, b) + m, k, cut)
    def path(s, pts, rs, k=.05, flat=None, cut=False):
        rs = rs if isinstance(rs, (tuple, list)) else [rs] * len(pts)
        for i in range(len(pts) - 1): s.cap(pts[i], pts[i + 1], rs[i], rs[i + 1], k if i == 0 else min(k, max(rs) * .6) if not cut else k, flat, cut)
        return s
    def box(s, c, h, r=.02, k=.02, rot=None, cut=False):
        c, h = np.array(c, float), np.array(h, float); R = _rot(rot) if rot else None
        def f(P):
            q = P - c
            if R is not None: q = q @ R
            q = np.abs(q) - (h - r); return np.sqrt((np.maximum(q, 0) ** 2).sum(-1)) + np.minimum(q.max(-1), 0) - r
        m = np.linalg.norm(h) if rot else h; return s._put(f, c - m, c + m, k, cut)
    def fn(s, f, lo, hi, k=.02, cut=False): return s._put(f, lo, hi, k, cut)
    def mesh(s, m, vox=.02, warp=None):
        """warp(P, d) -> d: folds and wear over the whole"""
        add = [o for o in s.ops if not o[4]]; pad = vox * 3 + .04
        lo = np.min([o[1] for o in add], 0) - pad; hi = np.max([o[2] for o in add], 0) + pad
        if s.mirror: lo[0] = min(lo[0], -hi[0]); hi[0] = -lo[0]
        n = np.ceil((hi - lo) / vox).astype(int) + 1; P = np.stack(np.meshgrid(*[lo[i] + vox * np.arange(n[i]) for i in range(3)], indexing="ij"), -1).astype(np.float32); Q = P.copy()
        if s.mirror: Q[..., 0] = np.abs(Q[..., 0])
        d = None
        for f, a, b, k, cut in s.ops:
            # only the part of the room that this piece can touch
            e = k + .05; i0 = np.clip(np.floor((a - e - lo) / vox).astype(int), 0, n); i1 = np.clip(np.ceil((b + e - lo) / vox).astype(int) + 1, 0, n)
            if s.mirror: i0[0] = 0; i1[0] = n[0]
            sl = tuple(slice(i0[i], i1[i]) for i in range(3))
            if d is None: d = np.full(tuple(n), .5, np.float32)
            v = f(Q[sl])
            d[sl] = -smin(-d[sl], v, k) if cut else smin(d[sl], v, k)
        if warp: d = warp(P, d)
        vs, fs, _, _ = marching_cubes(d, 0.0, spacing=(vox,) * 3); vs = vs + lo
        me = bpy.data.meshes.new("clay"); me.from_pydata([tuple(map(float, v)) for v in vs], [], [(int(a), int(c), int(b)) for a, b, c in fs]); me.update()
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        o = K._add(me, m, smooth=False)
        for p in me.polygons: p.use_smooth = True
        md = o.modifiers.new("s", "SMOOTH"); md.iterations = 2; md.factor = .5; return o
