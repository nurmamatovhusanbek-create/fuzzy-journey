#!/usr/bin/env python3
"""Draws the towns on the map: godot/data/towns_<age>.pic, one atlas of small 3-D models for each age, lit from the north-west like the hills.
Columns: five sizes of town, fort, great fort, harbour, workshop, farm. Rows: the twelve ways of building (STYLES). Ages: ancient, medieval, early modern, industrial, mid-century, present day.
The game loads only the atlas of its own age. tools/gen_scenes.py builds its pictures from the same models.
Usage: python3 tools/gen_towns.py [ages, e.g. 1 2]            (needs numpy and Pillow; everything here is made by this script, no outside pictures)"""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageFilter

CW, CH, SS = 176, 132, 4                  # one cell, and how much finer it is drawn before it is made smaller
EL = math.radians(38)                    # how far the eye looks down
FOOT = 0.77                              # where in a cell the middle of a town stands, from the top (TBMapTowns.FOOT)
COLS = ["t1", "t2", "t3", "t4", "t5", "fort1", "fort2", "port", "work", "farm"]
STYLES = ["europe", "med", "rus", "arab", "turan", "india", "china", "japan", "seasia", "africa", "mesoam", "steppe"]      # the order is the game's (TBMapTowns.STYLES)
AGES = 6
L = np.array([-0.55, -0.35, 0.76]); L = L / np.linalg.norm(L)          # toward the light: x right, y toward the eye, z up
# what a surface is made of: drawn point by point by surface()
PLAIN, WALL, TILES, THATCHED, FLOORS, MASON, GLAZE, EARTH = range(8)

def hsh(a, b): return np.abs(np.sin(a * 91.7 + b * 37.3) * 9631.7) % 1
## how dark each point of a surface is (1 = its plain colour) and where the panes of its windows are. m: material, u: along the wall, z: height, up: how much it faces the sky
def surface(m, u, z, up):
    f = np.ones_like(u); wall = up < 0.35; iu, iz = np.floor(u / 0.21), np.floor((z - 0.05) / 0.30)
    pane = (m == WALL) & wall & (np.abs(u / 0.21 % 1 - 0.5) < 0.19) & (np.abs((z - 0.05) / 0.30 % 1 - 0.5) < 0.24) & (z > 0.10) & (hsh(iu, iz) > 0.30)
    fl = (m == FLOORS) & wall; pane = pane | (fl & (np.abs(z / 0.26 % 1 - 0.5) < 0.27) & (np.abs(u / 0.13 % 1 - 0.5) < 0.38))
    f = np.where(pane, np.where(fl, 0.62, 0.44), f); f = np.where((m == WALL) & wall & ~pane, 0.95 + 0.08 * hsh(np.floor(u / 0.07), np.floor(z / 0.06)), f)
    row = np.floor(z / 0.075); t = m == TILES; f = np.where(t, np.where(z / 0.075 % 1 < 0.30, 0.80, 1.0) * np.where((u / 0.10 + 0.5 * row) % 1 < 0.2, 0.88, 1.0), f)
    f = np.where(m == THATCHED, 0.82 + 0.26 * hsh(np.floor(u / 0.045), np.floor(z / 0.16)), f)
    row = np.floor(z / 0.13); f = np.where((m == MASON) & wall, np.where((z / 0.13 % 1 < 0.16) | ((u / 0.24 + 0.5 * row) % 1 < 0.09), 0.80, 0.95 + 0.09 * hsh(np.floor(u / 0.24 + 0.5 * row), row)), f)
    f = np.where((m == GLAZE), np.where(np.abs(((u + z) / 0.16) % 1 - 0.5) < 0.14, 1.22, np.where(np.abs(((u - z) / 0.16) % 1 - 0.5) < 0.12, 0.80, 1.0)), f)
    f = np.where((m == EARTH), 0.90 + 0.16 * hsh(np.floor(u / 0.09), np.floor(z / 0.11)), f)
    return f, pane

class Scene:
    def __init__(s): s.t = []
    def tri(s, a, b, c, col, glow=0.0, m=0): s.t.append((np.array(a, float), np.array(b, float), np.array(c, float), np.array(col, float), glow, m))
    def quad(s, a, b, c, d, col, glow=0.0, m=0): s.tri(a, b, c, col, glow, m); s.tri(a, c, d, col, glow, m)
    def prism(s, cx, cy, w, d, z0, h, col, top=None, rot=0.0, m=0):
        p = corners(cx, cy, w, d, rot); top = top or col
        for i in range(4):
            a, b = p[i], p[(i + 1) % 4]
            s.quad((*a, z0), (*b, z0), (*b, z0 + h), (*a, z0 + h), col, 0.0, m)
        s.quad(*[(*q, z0 + h) for q in p], top)
    def taper(s, cx, cy, w, d, z0, h, k, col, rot=0.0, m=0, top=None):          # walls that lean in: k is the size at the top
        p = corners(cx, cy, w, d, rot); q = corners(cx, cy, w * k, d * k, rot)
        for i in range(4): a, b = p[i], p[(i + 1) % 4]; s.quad((*a, z0), (*b, z0), (*q[(i + 1) % 4], z0 + h), (*q[i], z0 + h), col, 0.0, m)
        s.quad(*[(*v, z0 + h) for v in q], top or col)
    def gable(s, cx, cy, w, d, z0, h, col, rot=0.0, wall=None, over=0.06, m=2):
        p = corners(cx, cy, w * (1 + over), d * (1 + over * 2), rot)
        m0 = ((p[0][0] + p[3][0]) / 2, (p[0][1] + p[3][1]) / 2, z0 + h); m1 = ((p[1][0] + p[2][0]) / 2, (p[1][1] + p[2][1]) / 2, z0 + h)
        s.quad((*p[0], z0), (*p[1], z0), m1, m0, col, 0.0, m); s.quad((*p[2], z0), (*p[3], z0), m0, m1, col, 0.0, m)
        s.tri((*p[3], z0), (*p[0], z0), m0, wall or col); s.tri((*p[1], z0), (*p[2], z0), m1, wall or col)
    def hip(s, cx, cy, w, d, z0, h, col, rot=0.0, over=0.12, flat=0.0, m=2):
        p = corners(cx, cy, w * (1 + over), d * (1 + over), rot); q = corners(cx, cy, w * max(flat, 0.45 if w > d * 1.2 else 0.0), d * flat, rot)
        for i in range(4):
            a, b = p[i], p[(i + 1) % 4]; c, e = q[(i + 1) % 4], q[i]
            s.quad((*a, z0), (*b, z0), (*c, z0 + h), (*e, z0 + h), col, 0.0, m)
        if flat > 0: s.quad(*[(*v, z0 + h) for v in q], col)
    def swoop(s, cx, cy, w, d, z0, h, col, rot=0.0, over=0.30, ridge=None):      # an eastern roof: shallow at the eaves, steep at the ridge, its corners lifted
        r = (0.55 if w > d * 1.15 else 0.12) if ridge is None else ridge; A = corners(cx, cy, w * (1 + over), d * (1 + over), rot); B = corners(cx, cy, w * (0.62 + 0.38 * r), d * 0.62, rot); C = corners(cx, cy, w * r, d * 0.06, rot)
        for i in range(4):
            j = (i + 1) % 4; ma = ((A[i][0] + A[j][0]) / 2, (A[i][1] + A[j][1]) / 2)
            s.tri((*A[i], z0 + h * 0.16), (*ma, z0), (*B[i], z0 + h * 0.36), col, 0.0, 2); s.tri((*ma, z0), (*A[j], z0 + h * 0.16), (*B[j], z0 + h * 0.36), col, 0.0, 2); s.tri((*ma, z0), (*B[j], z0 + h * 0.36), (*B[i], z0 + h * 0.36), col, 0.0, 2)
            s.quad((*B[i], z0 + h * 0.36), (*B[j], z0 + h * 0.36), (*C[j], z0 + h), (*C[i], z0 + h), col, 0.0, 2)
        s.quad(*[(*v, z0 + h) for v in C], tuple(v * 0.8 for v in col))
    def turn(s, cx, cy, prof, col, n=14, m=0, ribs=0.0):                  # a body of revolution: [(radius, z), ...]
        for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
            for i in range(n):
                a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n; c = tuple(v * (1 - ribs * (i % 2)) for v in col) if ribs else col
                P = lambda r, t, z: (cx + r * math.cos(t), cy + r * math.sin(t), z)
                s.quad(P(r0, a, z0), P(r0, b, z0), P(r1, b, z1), P(r1, a, z1), c, 0.0, m)
    def cyl(s, cx, cy, r, z0, h, col, m=0): s.turn(cx, cy, [(r, z0), (r, z0 + h), (0, z0 + h)], col, 14, m)
    def cone(s, cx, cy, r, z0, h, col, m=0): s.turn(cx, cy, [(r, z0), (0, z0 + h)], col, 14, m)
    def dome(s, cx, cy, r, z0, col, k=1.0, m=0): s.turn(cx, cy, [(r * math.cos(t), z0 + r * k * math.sin(t)) for t in np.linspace(0, math.pi / 2, 7)], col, 16, m)
    def melon(s, cx, cy, r, z0, col, k=1.35, ribs=0.22):                         # a dome that swells over its drum and comes to a point, ribbed: Samarkand
        s.turn(cx, cy, [(r * a, z0 + r * k * b) for a, b in ((0.94, 0), (1.06, 0.16), (1.06, 0.34), (0.93, 0.56), (0.66, 0.78), (0.30, 0.93), (0, 1.03))], col, 24, 0, ribs)
    def onion(s, cx, cy, r, z0, col): s.turn(cx, cy, [(r * a, z0 + r * b) for a, b in ((0.60, 0), (0.98, 0.42), (1.04, 0.78), (0.78, 1.22), (0.34, 1.66), (0.08, 2.1), (0, 2.5))], col, 16)
    def arch(s, cx, y, w, z0, hh, col):                                          # a pointed niche on a front that faces the eye
        P = [(-0.5, 0), (0.5, 0), (0.5, 0.58), (0.30, 0.84), (0, 1), (-0.30, 0.84), (-0.5, 0.58)]; Q = [(cx + a * w, y, z0 + b * hh) for a, b in P]
        for i in range(1, 6): s.tri(Q[0], Q[i], Q[i + 1], col)

def corners(cx, cy, w, d, rot):
    c, s = math.cos(rot), math.sin(rot)
    return [(cx + x * c - y * s, cy + x * s + y * c) for x, y in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))]

def render(sc, scale, ground=None, seed=1):
    W, H = CW * SS, CH * SS
    col = np.zeros((H, W, 3), np.float32); zb = np.full((H, W), -1e9, np.float32); shade = np.zeros((H, W), bool)
    ox, oy = W / 2, H * FOOT; k = scale * SS * CW / 128; se, ce = math.sin(EL), math.cos(EL)
    pr = lambda p: (ox + p[0] * k, oy + p[1] * k * se - p[2] * k * ce, p[1] * ce + p[2] * se)
    def fill(P, put):
        (x0, y0, z0), (x1, y1, z1), (x2, y2, z2) = P
        ar = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(ar) < 1e-6: return
        xa, xb = max(0, int(min(x0, x1, x2))), min(W - 1, int(max(x0, x1, x2)) + 1); ya, yb = max(0, int(min(y0, y1, y2))), min(H - 1, int(max(y0, y1, y2)) + 1)
        if xa > xb or ya > yb: return
        X, Y = np.meshgrid(np.arange(xa, xb + 1) + 0.5, np.arange(ya, yb + 1) + 0.5)
        u = ((x1 - X) * (y2 - Y) - (x2 - X) * (y1 - Y)) / ar; v = ((x2 - X) * (y0 - Y) - (x0 - X) * (y2 - Y)) / ar; w = 1 - u - v
        put((slice(ya, yb + 1), slice(xa, xb + 1)), (u >= -1e-4) & (v >= -1e-4) & (w >= -1e-4), u * z0 + v * z1 + w * z2, (u, v, w))
    for a, b, c, cl, glow, m in sc.t:                         # what falls on the ground from each piece
        sh = [pr((p[0] - L[0] / L[2] * p[2] * 0.8, p[1] - L[1] / L[2] * p[2] * 0.8, 0.0)) for p in (a, b, c)]
        def put(sl, ins, z, uvw): shade[sl] |= ins
        fill(sh, put)
    for a, b, c, cl, glow, m in sc.t:
        n = np.cross(b - a, c - a); ln = np.linalg.norm(n)
        if ln < 1e-9: continue
        n = n / ln
        if n @ np.array([0, ce, se]) < 0: n = -n
        lit = 0.46 + 0.66 * max(0.0, float(n @ L)) + 0.12 * max(0.0, float(n[2]))
        tint = np.array([1.06, 1.0, 0.91]) * lit + np.array([0.02, 0.03, 0.08]) * (1.1 - lit)
        def put(sl, ins, z, uvw):
            q = ins & (z > zb[sl])
            if not q.any(): return
            u, v, w = uvw; pz = u * a[2] + v * b[2] + w * c[2]; along = (u * a[1] + v * b[1] + w * c[1]) if abs(n[0]) > 0.75 else (u * a[0] + v * b[0] + w * c[0])
            f, _ = surface(np.full(pz.shape, m), along, pz, np.full(pz.shape, abs(n[2]))); f = f * (0.80 + 0.20 * np.clip(pz / 0.45, 0, 1))          # darker where a wall meets the ground
            cc = np.clip(cl * tint * f[..., None] + glow, 0, 1); zb[sl] = np.where(q, z, zb[sl]); col[sl] = np.where(q[..., None], cc, col[sl])
        fill([pr(a), pr(b), pr(c)], put)
    solid = zb > -1e8; size = (CW, CH)
    rgb = np.asarray(Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)), np.float32) * solid[..., None]
    def small(arr): return np.asarray(Image.fromarray(arr.astype(np.float32)).resize(size, Image.BOX), np.float32)
    al = small(solid.astype(np.float32)); c3 = np.stack([small(rgb[..., i]) for i in range(3)], -1) / np.maximum(al, 1e-3)[..., None]
    rim = np.asarray(Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * SS + 1)).filter(ImageFilter.GaussianBlur(SS * 0.5)), np.float32) / 255
    sh = np.asarray(Image.fromarray((shade * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(SS * 0.7)), np.float32) / 255 * 0.42
    under = 1 - (1 - small(rim) * 0.70) * (1 - small(sh)); ink = np.array([14, 13, 16], np.float32); ga = np.zeros((CH, CW), np.float32); gc = np.zeros((CH, CW, 3), np.float32)
    if ground:                                              # trodden earth and gardens that the town stands on, thinning out into the land
        rx, ry, gcol = ground; Y, X = np.mgrid[0:CH, 0:CW]; ux = (X + 0.5 - CW / 2) / (rx * scale * CW / 128); uy = (Y + 0.5 - CH * FOOT) / (ry * scale * CW / 128 * se); rs = np.random.RandomState(seed)
        nz = lambda q: np.asarray(Image.fromarray(rs.rand(CH // q + 2, CW // q + 2).astype(np.float32)).resize((CW, CH), Image.BICUBIC))
        n1, n2 = nz(9), nz(3); ga = np.clip(1.32 - np.hypot(ux, uy) - 0.55 * n1, 0, 1) ** 1.2 * 0.62; g0 = np.array(gcol) * 255; gc = g0[None, None] * (0.78 + 0.34 * n2)[..., None]; gc = np.where((n1 > 0.60)[..., None], np.array(h("5c6b3a")) * 255 * (0.8 + 0.4 * n2)[..., None], gc)
    A1 = under + ga * (1 - under); C1 = (ink * under[..., None] + gc * (ga * (1 - under))[..., None]) / np.maximum(A1, 1e-3)[..., None]
    A = al + A1 * (1 - al); C = (c3 * al[..., None] + C1 * (A1 * (1 - al))[..., None]) / np.maximum(A, 1e-3)[..., None]
    return np.dstack([np.clip(C, 0, 255), A * 255]).astype(np.uint8)

def h(x): return tuple(int(x[i:i + 2], 16) / 255 for i in (0, 2, 4))
STONE, MUD, PLASTER, BRICK = h("b9ab90"), h("c9a877"), h("e0d3b6"), h("a5684c")
TILE, SLATE, THATCH, JADE, GREY = h("b4573a"), h("5d6a78"), h("a88a4e"), h("4f7f74"), h("5a5550")
GOLD, WHITE, WOOD, GLASS = h("e0b860"), h("ece5d6"), h("7a5a3c"), h("7fa4b8")
TURQ, LAPIS, BAKED, SANDS, LOG = h("2fa3a6"), h("2c5f93"), h("c79a68"), h("b9694a"), h("80603f")
EARTHS = {"europe": h("8a7a54"), "med": h("a68f62"), "rus": h("7d7050"), "arab": h("bfa06c"), "turan": h("b59660"), "india": h("a98454"), "china": h("94845c"), "japan": h("7f7a56"), "seasia": h("8a7648"), "africa": h("b0804c"), "mesoam": h("a09468"), "steppe": h("8f8850")}

def vary(rng, c, k=0.09): f = 1 + rng.uniform(-k, k); return tuple(min(1, x * f) for x in c)

# ================================================================================================ the houses of ordinary people
def house(sc, rng, x, y, w, d, hh, age, st):
    rot = rng.uniform(-0.16, 0.16) + (0 if rng.random() < 0.6 else math.pi / 2); R = rng.random; pick = lambda *a: vary(rng, rng.choice(a))
    if age >= 4:                                                  # blocks of flats among the old houses; towers only in the middle of a great city of today
        if hh > 2.0: tower(sc, rng, x, y, w, hh, age, st); return
        if R() < (0.45 if age == 4 else 0.75):
            wall = {"arab": (WHITE, PLASTER, h("d8c09a")), "turan": (PLASTER, h("d9c49c"), h("cdb48c")), "rus": (h("c9bda6"), h("b0a898"), h("c08a70")), "india": (h("e0c8a0"), h("d79a78"), WHITE), "africa": (h("d8b888"), h("c89a68"), WHITE)}.get(st, (PLASTER, h("c8bda8"), h("b7836a")))
            sc.prism(x, y, w, d, 0, hh * (1.25 if age == 4 else 1.45), pick(*wall), vary(rng, h("8c8a86")), rot * 0.3, FLOORS if R() < 0.6 else WALL); return
        age = 3
    if st == "steppe":
        if age < 3 or R() < 0.35: yurt(sc, rng, x, y, w * 0.55); return
        st = "rus"
    if st == "arab":
        c = pick(MUD, PLASTER, WHITE, h("d6bd92")); sc.prism(x, y, w, d, 0, hh, c, vary(rng, h("dcc59a")), rot, WALL)
        if R() < 0.35: sc.prism(x + w * 0.1, y - d * 0.1, w * 0.45, d * 0.5, hh, hh * 0.5, c, vary(rng, h("dcc59a")), rot, WALL)
        if R() < 0.16 and age > 0: sc.dome(x, y, w * 0.32, hh, vary(rng, WHITE))
        return
    if st == "turan":                                             # sun-dried brick round a yard: flat roofs, small brick domes, a poplar by the wall
        c = pick(MUD, BAKED, h("cdae7c")); sc.prism(x, y, w * 1.05, d, 0, hh * 0.85, c, vary(rng, h("d2b684")), rot, WALL)
        if R() < 0.34 and age > 0: sc.dome(x, y, w * 0.34, hh * 0.85, pick(BAKED, h("bd9566")), 0.95, EARTH)
        elif R() < 0.3: sc.prism(x, y - d * 0.2, w * 0.9, d * 0.4, hh * 0.85, hh * 0.42, c, vary(rng, h("d2b684")), rot, WALL)
        return
    if st == "india":
        c = pick(h("d9b98a"), h("d28d6a"), h("e4d2b0"), SANDS if age > 0 else MUD)
        if R() < 0.3: sc.prism(x, y, w, d, 0, hh * 0.7, pick(MUD), None, rot, EARTH); sc.hip(x, y, w, d, hh * 0.7, hh * 0.6, pick(THATCH), rot, 0.2, 0.0, THATCHED); return
        sc.prism(x, y, w, d, 0, hh, c, vary(rng, h("d8b890")), rot, WALL)
        if R() < 0.4: sc.prism(x, y, w * 0.4, d * 0.4, hh, hh * 0.35, c, None, rot); sc.dome(x, y, w * 0.24, hh * 1.35, pick(WHITE, h("e4c090")))
        return
    if st == "china":
        sc.prism(x, y, w * 1.05, d * 0.85, 0, hh * 0.68, pick(PLASTER, h("cfc4ae"), h("a9764f")) if age else pick(MUD, h("a9764f")), None, rot, WALL); sc.swoop(x, y, w * 1.05, d * 0.85, hh * 0.68, hh * 0.62, pick(GREY, h("6b6a68"), h("5b5f60")) if age else pick(THATCH, GREY), rot); return
    if st == "japan":
        sc.prism(x, y, w, d * 0.85, 0, hh * 0.62, pick(h("6b4e38"), h("e6dfcf"), h("8a6a4c")), None, rot, WALL); (sc.swoop(x, y, w, d * 0.85, hh * 0.62, hh * 0.72, pick(h("4a5058"), h("5a5f66"), h("6a5a46")), rot, 0.34) if age else sc.gable(x, y, w, d * 0.85, hh * 0.5, hh * 0.95, pick(THATCH), rot, WOOD, 0.16, THATCHED)); return
    if st == "seasia":
        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)): sc.prism(x + a * w * 0.36, y + b * d * 0.32, 0.06, 0.06, 0, hh * 0.35, WOOD)
        sc.prism(x, y, w, d * 0.8, hh * 0.3, hh * 0.42, pick(h("8e6a44"), h("a5794c")), None, rot, WALL); sc.gable(x, y, w, d * 0.8, hh * 0.72, hh * 0.95, pick(THATCH, h("9a5a3a"), h("8a7040")), rot, WOOD, 0.14, THATCHED if age < 3 else TILES); return
    if st == "africa":
        if R() < (0.62 if age < 3 else 0.4): r = w * 0.40; sc.turn(x, y, [(r, 0), (r, hh * 0.6)], pick(MUD, h("b98a58")), 12, EARTH); sc.turn(x, y, [(r * 1.32, hh * 0.52), (0, hh * 1.42)], pick(THATCH, h("96793f")), 12, THATCHED); return
        c = pick(h("c08a54"), MUD); sc.taper(x, y, w, d, 0, hh, 0.86, c, rot, WALL, vary(rng, h("cfa06c"))); return
    if st == "mesoam":
        if R() < 0.45: sc.prism(x, y, w, d * 0.8, 0, hh * 0.55, pick(PLASTER, MUD), None, rot, WALL); sc.hip(x, y, w, d * 0.8, hh * 0.55, hh * 0.75, pick(THATCH), rot, 0.2, 0.0, THATCHED); return
        sc.prism(x, y, w, d, 0, hh * 0.75, pick(WHITE, PLASTER, h("d49a7a")), vary(rng, h("e2d6ba")), rot, WALL); return
    if st == "rus":
        if age < 2 or R() < 0.45: sc.prism(x, y, w, d, 0, hh * 0.8, pick(LOG, h("8f6c48"), h("6f553a")), None, rot, MASON); sc.gable(x, y, w, d, hh * 0.8, hh * 1.0, pick(h("6d5a48"), h("7a6850"), THATCH), rot, LOG, 0.12); return
        sc.prism(x, y, w, d, 0, hh, pick(h("e6d8a8"), WHITE, h("d8a88a"), h("b8c4b0")), None, rot, WALL); sc.hip(x, y, w, d, hh, hh * 0.55, pick(h("5f7d64"), h("7a4a3a"), h("66707a")), rot, 0.08); return
    if st == "med":
        if age == 0 and R() < 0.25: sc.prism(x, y, w, d, 0, hh, pick(PLASTER, h("d6bd92")), vary(rng, h("dcc59a")), rot, WALL); return
        sc.prism(x, y, w, d, 0, hh, pick(PLASTER, h("e2c79a"), h("d9ab84"), WHITE), None, rot, WALL); sc.hip(x, y, w, d, hh, hh * 0.38, pick(TILE, h("c0694a"), h("a85a40")), rot, 0.14); return
    wall, roof = [(h("a58a62"), THATCH), (PLASTER, rng.choice([THATCH, TILE, h("8c5a3c")])), (rng.choice([PLASTER, WHITE, h("d9b98a")]), rng.choice([TILE, TILE, SLATE])), (rng.choice([BRICK, h("b98a6a"), PLASTER]), rng.choice([SLATE, h("7a4a3a"), TILE]))][age]
    sc.prism(x, y, w, d, 0, hh, vary(rng, wall), None, rot, WALL); sc.gable(x, y, w, d, hh, hh * 0.85, vary(rng, roof), rot, vary(rng, wall), 0.08, THATCHED if roof is THATCH else TILES)
    if age >= 1 and R() < 0.5: c, s = math.cos(rot), math.sin(rot); sc.prism(x + c * w * 0.28, y + s * w * 0.28, 0.11, 0.11, hh * 1.2, hh * 0.85, BRICK)

def yurt(sc, rng, x, y, r, col=None, band=None):
    c = vary(rng, col or rng.choice([WHITE, h("d8cdb4"), h("cfc2a4")]), 0.05); sc.turn(x, y, [(r, 0), (r * 1.02, r * 0.72)], c, 14, EARTH); sc.turn(x, y, [(r * 1.03, r * 0.70), (r * 1.03, r * 0.84)], band or h("a8452f"), 14); sc.turn(x, y, [(r * 1.04, r * 0.84), (r * 0.62, r * 1.18), (r * 0.16, r * 1.40), (0, r * 1.42)], c, 14)
    sc.quad((x - r * 0.22, y + r * 1.0, 0), (x + r * 0.22, y + r * 1.0, 0), (x + r * 0.22, y + r * 1.0, r * 0.58), (x - r * 0.22, y + r * 1.0, r * 0.58), h("7a3526"))

def tower(sc, rng, x, y, w, hh, age=5, st="europe"):
    r = rng.uniform(-0.15, 0.15)
    if age == 4:                                                  # stone and brick, stepped back toward the top: the towers of 1940
        hh = min(hh, 3.6) * 0.8; c = vary(rng, rng.choice([PLASTER, h("c2b494"), h("b98a6a")])); z = 0
        for f, k in ((0.58, 1.0), (0.27, 0.74), (0.15, 0.46)): sc.prism(x, y, w * 1.15 * k, w * 1.15 * k, z, hh * f, c, None, r, FLOORS); z += hh * f
        return
    c = vary(rng, rng.choice([GLASS, h("9db4bf"), h("6f8ca3"), h("c5c0b4"), h("8d9aa0")] if st != "turan" else [h("8fb4bd"), h("d9cbb0"), h("7fa4b8")])); sc.prism(x, y, w, w, 0, hh, c, h("aab0b2"), r, FLOORS)
    if hh > 4.0: sc.prism(x, y, w * 0.6, w * 0.6, hh, hh * 0.10, c, None, r, FLOORS); sc.prism(x, y, w * 0.07, w * 0.07, hh * 1.1, hh * 0.17, h("d8d8d8"))

# ================================================================================================ the great building
def minaret(sc, x, y, k, z=2.5, r=0.13, col=WHITE, cap=TURQ, thick=False):
    if thick:
        R = lambda t: r * (1.35 - 0.42 * t) * k
        for i in range(7): a, b = i / 7, (i + 1) / 7; sc.turn(x, y, [(R(a), z * k * a), (R(b), z * k * b)], (col, col, h("b08850"))[i % 3], 16, GLAZE); sc.turn(x, y, [(R(b) * 1.03, z * k * (b - 0.022)), (R(b) * 1.03, z * k * b)], TURQ if i % 2 else LAPIS, 16)
        sc.turn(x, y, [(R(1), z * k), (r * 1.22 * k, (z + 0.12) * k), (r * 1.22 * k, (z + 0.19) * k), (0, (z + 0.19) * k)], col, 16); sc.turn(x, y, [(r * 0.62 * k, (z + 0.19) * k), (r * 0.60 * k, (z + 0.34) * k)], col, 12); sc.melon(x, y, r * 0.70 * k, (z + 0.34) * k, cap, 1.35); return
    sc.cyl(x, y, r * k, 0, z * k, col); sc.cyl(x, y, r * 1.5 * k, z * 0.74 * k, 0.12 * k, col); sc.cone(x, y, r * 1.2 * k, z * k, 0.46 * k, cap)

def portal(sc, x, y, w, hh, d, face=BAKED, niche=LAPIS):          # a pishtaq: a tall framed front with a deep pointed arch
    sc.prism(x, y, w, d, 0, hh, face, None, 0, EARTH); f = y + d / 2 + 0.012
    sc.quad((x - w * 0.46, f, hh * 0.04), (x + w * 0.46, f, hh * 0.04), (x + w * 0.46, f, hh * 0.96), (x - w * 0.46, f, hh * 0.96), TURQ, 0.0, GLAZE)
    sc.quad((x - w * 0.36, f + 0.01, 0), (x + w * 0.36, f + 0.01, 0), (x + w * 0.36, f + 0.01, hh * 0.86), (x - w * 0.36, f + 0.01, hh * 0.86), niche, 0.0, GLAZE); sc.arch(x, f + 0.02, w * 0.52, 0, hh * 0.78, tuple(v * 0.42 for v in niche)); sc.arch(x, f + 0.03, w * 0.20, 0, hh * 0.34, h("2a1c12"))

def landmark(sc, rng, x, y, k, age, st):
    P = lambda dx, dy, w, d, z, hh, c, top=None, m=0: sc.prism(x + dx * k, y + dy * k, w * k, d * k, z * k, hh * k, c, top, 0, m)
    old = min(age, 3)
    if st == "turan":
        if old == 0:                                              # a fire temple on a stepped platform
            for i in range(3): sc.taper(x, y, (2.3 - i * 0.55) * k, (1.9 - i * 0.45) * k, i * 0.34 * k, 0.34 * k, 0.92, vary(rng, BAKED, 0.04), 0, EARTH)
            P(0, 0, 0.8, 0.7, 1.02, 0.62, MUD, None, WALL); sc.dome(x, y, 0.36 * k, 1.64 * k, BAKED, 1.0, EARTH); return
        P(0, -0.35, 2.1, 1.25, 0, 0.95, BAKED, h("d2b684"), WALL); sc.turn(x, y - 0.45 * k, [(0.52 * k, 0.95 * k), (0.52 * k, 1.45 * k)], BAKED, 20, GLAZE); [sc.turn(x, y - 0.45 * k, [(0.53 * k, z * k), (0.53 * k, (z + 0.10) * k)], c, 20) for z, c in ((1.02, LAPIS), (1.30, TURQ))]; sc.melon(x, y - 0.45 * k, 0.60 * k, 1.45 * k, TURQ); P(0, -0.45, 0.05, 0.05, 2.25, 0.32, GOLD)
        portal(sc, x, y + 0.38 * k, 1.05 * k, 1.62 * k, 0.34 * k)
        for sx in (-1, 1): minaret(sc, x + sx * 1.18 * k, y + 0.36 * k, k, 2.15, 0.15, BAKED, TURQ, True); sc.melon(x + sx * 0.78 * k, y - 0.05 * k, 0.22 * k, 0.95 * k, TURQ)
        return
    if st == "arab":
        if old == 0:                                              # a temple gate and its needles of stone
            for sx in (-1, 1): sc.taper(x + sx * 0.62 * k, y, 0.95 * k, 0.6 * k, 0, 1.75 * k, 0.80, h("d6b98a"), 0, MASON); sc.taper(x + sx * 1.0 * k, y + 0.75 * k, 0.16 * k, 0.16 * k, 0, 1.7 * k, 0.6, h("cfa06c")); sc.cone(x + sx * 1.0 * k, y + 0.75 * k, 0.08 * k, 1.7 * k, 0.16 * k, GOLD)
            P(0, 0, 0.4, 0.5, 0, 1.15, h("c9a877")); P(0, -0.9, 1.7, 1.2, 0, 0.8, h("d6b98a"), None, MASON); return
        P(0, 0, 1.7, 1.5, 0, 0.95, WHITE, h("e8dcc0"), WALL); sc.cyl(x, y, 0.62 * k, 0.95 * k, 0.25 * k, WHITE, WALL); sc.dome(x, y, 0.68 * k, 1.2 * k, h("e9e3d2") if old < 2 else (h("7f9aa0") if old == 2 else GOLD), 1.0); P(0, 0, 0.05, 0.05, 1.85, 0.4, GOLD)
        for dx, dy in ((-0.6, 0.55), (0.6, 0.55), (-0.6, -0.5), (0.6, -0.5)): sc.dome(x + dx * k, y + dy * k, 0.22 * k, 0.95 * k, WHITE)
        for sx in (-1, 1): minaret(sc, x + sx * 1.02 * k, y + 0.6 * k, k, 2.5, 0.12, WHITE, h("6d7f88"))
        return
    if st == "india":
        if old == 0: sc.cyl(x, y, 1.05 * k, 0, 0.22 * k, h("c9a47a"), MASON); sc.dome(x, y, 0.92 * k, 0.22 * k, h("e2d3b2"), 0.86, MASON); P(0, 0, 0.3, 0.3, 1.0, 0.18, STONE); [sc.cyl(x, y, (0.26 - i * 0.06) * k, (1.2 + i * 0.12) * k, 0.05 * k, GOLD) for i in range(3)]; return
        if old == 1:
            sc.taper(x, y, 1.9 * k, 1.3 * k, 0, 0.45 * k, 0.94, SANDS, 0, MASON); pr = [(0.62, 0.45), (0.60, 0.9), (0.52, 1.5), (0.36, 2.05), (0.20, 2.35), (0.26, 2.42), (0.18, 2.55), (0, 2.62)]; sc.turn(x - 0.35 * k, y, [(a * k, b * k) for a, b in pr], h("c98a62"), 8, MASON, 0.10); sc.turn(x + 0.62 * k, y, [(a * 0.62 * k, (0.45 + (b - 0.45) * 0.5) * k) for a, b in pr], h("c98a62"), 8, MASON, 0.10); P(-0.35, 0, 0.04, 0.04, 2.6, 0.4, GOLD); return
        P(0, 0, 2.3, 1.9, 0, 0.18, h("d8c8b0"), None, MASON); P(0, 0, 1.35, 1.1, 0.18, 0.92, WHITE, None, WALL); sc.arch(x, y + 0.56 * k, 0.5 * k, 0.18 * k, 0.72 * k, h("8a8078")); sc.cyl(x, y, 0.42 * k, 1.1 * k, 0.24 * k, WHITE); sc.melon(x, y, 0.52 * k, 1.34 * k, WHITE, 1.35, 0.03); P(0, 0, 0.05, 0.05, 2.05, 0.3, GOLD)
        for sx in (-1, 1): sc.dome(x + sx * 0.46 * k, y + 0.3 * k, 0.17 * k, 1.1 * k, WHITE, 1.1); minaret(sc, x + sx * 1.05 * k, y + 0.8 * k, k, 1.75, 0.09, WHITE, WHITE); minaret(sc, x + sx * 1.05 * k, y - 0.8 * k, k, 1.75, 0.09, WHITE, WHITE)
        return
    if st == "china":
        if old == 0: sc.taper(x, y, 2.2 * k, 1.7 * k, 0, 0.55 * k, 0.86, MUD, 0, EARTH); P(0, 0, 1.4, 0.9, 0.55, 0.5, h("a8432f"), None, WALL); sc.swoop(x, y, 1.4 * k, 0.9 * k, 1.05 * k, 0.6 * k, GREY); return
        sc.prism(x + 0.85 * k, y + 0.1 * k, 1.5 * k, 0.95 * k, 0, 0.26 * k, STONE, None, 0, MASON); sc.prism(x + 0.85 * k, y + 0.1 * k, 1.25 * k, 0.75 * k, 0.26 * k, 0.5 * k, h("a8432f"), None, 0, WALL); sc.swoop(x + 0.85 * k, y + 0.1 * k, 1.25 * k, 0.75 * k, 0.76 * k, 0.62 * k, h("c99a3a") if old > 1 else JADE)
        n = 5 if k < 1 else 7; px = x - 0.75 * k
        for i in range(n): w = (0.92 - i * 0.075) * k; z = i * 0.42 * k; sc.prism(px, y, w * 0.72, w * 0.72, z, 0.32 * k, h("b08a6a") if i % 2 else h("a8432f"), None, 0, WALL); sc.swoop(px, y, w * 0.8, w * 0.8, z + 0.28 * k, 0.22 * k, JADE if old else GREY, 0, 0.34, 0.5 if i < n - 1 else 0.05)
        sc.prism(px, y, 0.06 * k, 0.06 * k, (n * 0.42 + 0.02) * k, 0.45 * k, GOLD); return
    if st == "japan":
        if old == 0: P(0, 0, 1.8, 1.0, 0.25, 0.5, WOOD, None, WALL); [P(a, b, 0.09, 0.09, 0, 0.3, WOOD) for a in (-0.8, 0, 0.8) for b in (-0.4, 0.4)]; sc.gable(x, y, 1.9 * k, 1.1 * k, 0.75 * k, 1.05 * k, THATCH, 0, WOOD, 0.14, THATCHED); return
        if old == 1:
            for i in range(5): w = (1.1 - i * 0.10) * k; z = i * 0.46 * k; sc.prism(x, y, w * 0.66, w * 0.66, z, 0.36 * k, h("a8432f") if i % 2 == 0 else WHITE, None, 0, WALL); sc.swoop(x, y, w * 0.78, w * 0.78, z + 0.32 * k, 0.22 * k, h("4a5058"), 0, 0.42, 0.5 if i < 4 else 0.05)
            sc.prism(x, y, 0.06 * k, 0.06 * k, 2.4 * k, 0.6 * k, GOLD); return
        sc.taper(x, y, 2.3 * k, 1.9 * k, 0, 0.75 * k, 0.78, h("8f8a80"), 0, MASON)          # a white keep on its stone foot
        for i in range(4): w = (1.55 - i * 0.30) * k; z = (0.75 + i * 0.50) * k; sc.prism(x, y, w, w * 0.8, z, 0.38 * k, WHITE, None, 0, WALL); sc.swoop(x, y, w, w * 0.8, z + 0.34 * k, (0.24 if i < 3 else 0.5) * k, h("4f6660"), 0, 0.26, 0.62 if i < 3 else 0.5)
        return
    if st == "seasia":
        G = GOLD if old else h("cdb68c")
        for i in range(3): sc.taper(x, y, (2.2 - 0.5 * i) * k, (1.8 - 0.4 * i) * k, i * 0.24 * k, 0.24 * k, 0.92, h("a89070") if old < 2 else WHITE, 0, MASON)
        sc.turn(x, y, [(a * k, b * k) for a, b in ((0.58, 0.72), (0.56, 0.95), (0.40, 1.35), (0.20, 1.65), (0.11, 2.1), (0.05, 2.6), (0, 2.8))], G, 16)
        for dx, dy in ((-0.75, 0.55), (0.75, 0.55), (-0.75, -0.55), (0.75, -0.55)): sc.turn(x + dx * k, y + dy * k, [(a * k, b * k) for a, b in ((0.24, 0.3), (0.22, 0.6), (0.10, 1.0), (0, 1.45))], G if old > 1 else h("a89070"), 10)
        return
    if st == "africa":
        c = h("bf8a52"); sc.taper(x, y, 2.1 * k, 1.2 * k, 0, 0.95 * k, 0.94, c, 0, EARTH)
        for dx, hh in ((-0.72, 1.55), (0, 1.9), (0.72, 1.55)):
            sc.taper(x + dx * k, y + 0.5 * k, 0.46 * k, 0.42 * k, 0, hh * k, 0.62, c, 0, EARTH); sc.cone(x + dx * k, y + 0.5 * k, 0.16 * k, hh * k, 0.30 * k, h("d8b080"))
            for i in range(3): sc.prism(x + dx * k, y + 0.5 * k, 0.62 * k, 0.05 * k, (0.55 + 0.32 * i) * k, 0.045 * k, WOOD)
        for i in range(6): sc.cone(x + (-0.95 + i * 0.38) * k, y - 0.45 * k, 0.09 * k, 0.94 * k, 0.24 * k, c)
        return
    if st == "mesoam" and old < 2:
        n = 5
        for i in range(n): sc.taper(x, y, (2.3 - i * 0.38) * k, (2.0 - i * 0.33) * k, i * 0.36 * k, 0.36 * k, 0.90, vary(rng, h("cbbd98"), 0.03), 0, MASON)
        sc.quad((x - 0.26 * k, y + 1.12 * k, 0), (x + 0.26 * k, y + 1.12 * k, 0), (x + 0.20 * k, y + 0.34 * k, n * 0.36 * k), (x - 0.20 * k, y + 0.34 * k, n * 0.36 * k), h("e2d6ba"), 0.0, TILES)
        P(0, 0, 0.62, 0.46, n * 0.36, 0.42, h("b8553c"), None, WALL); P(0, 0, 0.5, 0.2, n * 0.36 + 0.42, 0.34, h("d8a04a")); return
    if st == "steppe":
        yurt(sc, rng, x, y, 0.95 * k, h("efe6d0"), h("c9a03c")); [yurt(sc, rng, x + dx * k, y + 0.35 * k, 0.5 * k) for dx in (-1.45, 1.45)]
        for dx in (-0.75, 0.75): P(dx, 1.05, 0.05, 0.05, 0, 1.9, WOOD); sc.quad((x + dx * k, y + 1.05 * k, 1.85 * k), (x + (dx + 0.5) * k, y + 1.05 * k, 1.78 * k), (x + (dx + 0.5) * k, y + 1.05 * k, 1.42 * k), (x + dx * k, y + 1.05 * k, 1.4 * k), h("2f7a94"), 0.1)
        return
    if st == "rus" and old > 0:
        W1 = WHITE; O = GOLD if old != 2 else h("4f8a6a"); P(0, 0, 1.5, 1.2, 0, 1.25, W1, h("8a9a80"), WALL)
        for dx, dy, r, z in ((0, 0, 0.30, 1.0), (-0.48, 0.36, 0.19, 0.55), (0.48, 0.36, 0.19, 0.55), (-0.48, -0.36, 0.19, 0.55), (0.48, -0.36, 0.19, 0.55)): sc.cyl(x + dx * k, y + dy * k, r * 0.72 * k, 1.25 * k, z * 0.72 * k, W1); sc.onion(x + dx * k, y + dy * k, r * k, (1.25 + z * 0.72) * k, O if r > 0.2 else (h("3f6f9a") if old == 1 else O))
        P(-1.25, 0.1, 0.5, 0.5, 0, 1.55, W1, None, WALL); sc.hip(x - 1.25 * k, y + 0.1 * k, 0.5 * k, 0.5 * k, 1.55 * k, 0.75 * k, h("5f7d64")); sc.onion(x - 1.25 * k, y + 0.1 * k, 0.12 * k, 2.22 * k, GOLD); return
    if old == 0 and st in ("europe", "rus"):                      # the hall of a chief
        P(0, 0, 2.4, 1.0, 0, 0.6, LOG, None, MASON); sc.gable(x, y, 2.4 * k, 1.0 * k, 0.6 * k, 1.05 * k, THATCH, 0, WOOD, 0.10, THATCHED); [P(sx * 1.27, 0, 0.06, 0.06, 1.2, 0.75, WOOD) for sx in (-1, 1)]; return
    if old == 0:                                                  # a temple with columns
        P(0, 0, 2.2, 1.5, 0, 0.14, WHITE); P(0, 0, 2.0, 1.35, 0.14, 0.13, WHITE); P(0, 0, 1.2, 0.7, 0.25, 0.95, h("c9b48a"))
        for i in range(6): [sc.cyl(x + (i - 2.5) * 0.345 * k, y + sy * 0.55 * k, 0.075 * k, 0.27 * k, 0.95 * k, WHITE) for sy in (-1, 1)]
        P(0, 0, 1.95, 1.35, 1.2, 0.14, WHITE); sc.gable(x, y, 1.95 * k, 1.35 * k, 1.34 * k, 0.45 * k, TILE, 0, WHITE); return
    if st in ("med", "mesoam"):
        P(0.3, 0, 1.9, 0.62, 0, 1.15, h("e2cfa8"), None, WALL); sc.gable(x + 0.3 * k, y, 1.9 * k, 0.62 * k, 1.15 * k, 0.32 * k, TILE, 0, h("e2cfa8")); P(0.3, 0, 1.9, 1.05, 0, 0.72, h("e2cfa8"), h("b4573a"), WALL)
        if old >= 2: sc.cyl(x + 0.55 * k, y, 0.42 * k, 1.2 * k, 0.40 * k, WHITE, WALL); sc.dome(x + 0.55 * k, y, 0.50 * k, 1.6 * k, TILE, 1.15, TILES); sc.cyl(x + 0.55 * k, y, 0.10 * k, 2.12 * k, 0.24 * k, WHITE); sc.cone(x + 0.55 * k, y, 0.11 * k, 2.36 * k, 0.24 * k, GOLD)
        P(-1.0, 0.1, 0.44, 0.44, 0, 2.25, h("d3a77c") if old == 1 else WHITE, None, WALL); sc.hip(x - 1.0 * k, y + 0.1 * k, 0.44 * k, 0.44 * k, 2.25 * k, 0.42 * k, TILE, 0, 0.16); return
    roof = SLATE if old != 2 else h("6f8f86")                      # northern Europe: a long nave and two towers
    P(0.35, 0, 2.0, 0.62, 0, 1.45, STONE, None, WALL); sc.gable(x + 0.35 * k, y, 2.0 * k, 0.62 * k, 1.45 * k, 0.62 * k, roof, 0, STONE); P(0.35, 0, 1.9, 1.05, 0, 0.75, STONE, roof, WALL); P(0.45, 0, 0.6, 1.35, 0, 1.4, STONE, None, WALL); sc.gable(x + 0.45 * k, y, 1.35 * k, 0.6 * k, 1.4 * k, 0.6 * k, roof, math.pi / 2, STONE)
    if old == 2: sc.cyl(x + 0.45 * k, y, 0.32 * k, 1.8 * k, 0.4 * k, STONE); sc.dome(x + 0.45 * k, y, 0.38 * k, 2.2 * k, roof, 1.1); P(0.45, 0, 0.06, 0.06, 2.55, 0.4, GOLD)
    for sy in (-1, 1):
        P(-0.80, sy * 0.30, 0.44, 0.44, 0, 2.15, vary(rng, STONE, 0.03), None, WALL)
        if old == 2: sc.dome(x - 0.80 * k, y + sy * 0.30 * k, 0.25 * k, 2.15 * k, roof, 1.2); P(-0.80, sy * 0.30, 0.05, 0.05, 2.4, 0.35, GOLD)
        else: sc.hip(x - 0.80 * k, y + sy * 0.30 * k, 0.44 * k, 0.44 * k, 2.15 * k, 1.25 * k, roof, 0, 0.06)

def smokestack(sc, x, y, k): sc.turn(x, y, [(0.17 * k, 0), (0.11 * k, 2.6 * k), (0.14 * k, 2.6 * k), (0.14 * k, 2.75 * k), (0.0, 2.75 * k)], BRICK, 12, MASON)

def garden(sc, rng, x, y, k, st):                                 # a tree between the houses
    if st in ("turan", "rus", "med") and rng.random() < 0.7: sc.turn(x, y, [(0.02, 0.1 * k), (0.13 * k, 0.4 * k), (0.12 * k, 0.9 * k), (0, 1.35 * k)], vary(rng, h("55703a") if st != "med" else h("3f5a36")), 7); return
    if st in ("arab", "seasia", "africa", "india") and rng.random() < 0.6:
        sc.prism(x, y, 0.05 * k, 0.05 * k, 0, 0.75 * k, WOOD)
        for i in range(6): a = i * 1.05 + rng.random(); sc.tri((x, y, 0.80 * k), (x + 0.34 * k * math.cos(a), y + 0.34 * k * math.sin(a), 0.62 * k), (x + 0.30 * k * math.cos(a + 0.5), y + 0.30 * k * math.sin(a + 0.5), 0.72 * k), vary(rng, h("5f7d3a")))
        return
    if st in ("japan", "steppe") and rng.random() < 0.6: sc.cone(x, y, 0.22 * k, 0.12 * k, 0.85 * k, vary(rng, h("3f5f3c"))); return
    sc.dome(x, y, 0.24 * k, 0.14 * k, vary(rng, h("5a7238")), 1.3)

def wall_ring(sc, rx, ry, hh, col, n=9, tw=0.34, square=False, roof=None, m=MASON):
    if square: P = [(sx * rx * a, sy * ry * b) for sx, sy, a, b in ((-1, 1, 1, 1), (0, 1, 1, 1), (1, 1, 1, 1), (1, 0, 1, 1), (1, -1, 1, 1), (0, -1, 1, 1), (-1, -1, 1, 1), (-1, 0, 1, 1))]; n = 8
    else: P = [(rx * math.cos(2 * math.pi * (i + 0.5) / n), ry * math.sin(2 * math.pi * (i + 0.5) / n)) for i in range(n)]
    for i in range(n):
        a, b = P[i], P[(i + 1) % n]; L_ = math.hypot(b[0] - a[0], b[1] - a[1]); r = math.atan2(b[1] - a[1], b[0] - a[0])
        sc.prism((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, L_, 0.18, 0, hh, col, None, r, m); q = max(2, int(L_ / 0.34))
        for j in range(q): t = (j + 0.5) / q; sc.prism(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, 0.15, 0.19, hh, 0.14, col, None, r)
        if square or roof: sc.prism(a[0], a[1], tw * 1.5, tw * 1.3, 0, hh * 1.25, col, None, 0, m); sc.swoop(a[0], a[1], tw * 1.4, tw * 1.1, hh * 1.25, tw * 0.9, roof or GREY)
        else: sc.turn(a[0], a[1], [(tw * 0.66, 0), (tw * 0.56, hh * 1.45), (0, hh * 1.45)], col, 12, m)

def town_model(size, age, st, seed="7"):
    rng = random.Random(f"{size}{age}{st}{seed}"); sc = Scene(); nomad = st == "steppe" and age < 3
    n = [5, 11, 22, 38, 60][size]; rx = [1.5, 2.3, 3.3, 4.4, 5.6][size]; ry = rx * 0.66; spots = []
    if nomad: n = int(n * 0.55)
    if size >= 1: k = [0, 0.78, 1.0, 1.25, 1.5][size]; landmark(sc, rng, -0.2 if size > 1 else 0.3, -ry * 0.10, k, age, st); spots.append((-0.1, -ry * 0.1, 1.05 + 1.75 * k))
    if size >= 3: landmark(sc, rng, rx * 0.56, ry * 0.22, 0.72, age, st); spots.append((rx * 0.56, ry * 0.22, 2.1))
    if size >= 4: landmark(sc, rng, -rx * 0.56, ry * 0.26, 0.64, age, st); spots.append((-rx * 0.56, ry * 0.26, 1.9))
    if age in (3, 4) and size >= 2:
        for i in range(size): x = -rx * 0.62 + i * 0.55; smokestack(sc, x, -ry * 0.62 + (i % 2) * 0.3, 1.0); spots.append((x, -ry * 0.62, 0.4))
    tries = 0; sq = st == "china" and age < 3
    while n > 0 and tries < 5000:
        tries += 1; t = rng.uniform(0, 2 * math.pi); q = math.sqrt(rng.random()); x, y = rx * q * math.cos(t), ry * q * math.sin(t)
        if sq: x, y = rx * rng.uniform(-0.95, 0.95), ry * rng.uniform(-0.92, 0.92); q = max(abs(x) / rx, abs(y) / ry); x, y = round(x / 0.95) * 0.95, round(y / 0.78) * 0.78          # streets that cross at right angles
        w = rng.uniform(0.55, 0.85)
        if any(math.hypot(x - a, (y - b) * 1.15) < c * 0.5 + w * 0.55 for a, b, c in spots): continue
        hh = rng.uniform(0.42, 0.68) * (1.0 + 0.10 * size)
        if age == 3: hh *= 1.25
        far = math.hypot(x + 0.1, y + ry * 0.1) / rx                # the towers of today stand behind the old town, not on top of it
        if age >= 4 and size >= 1 and y < ry * 0.15: hh = (0.5 + max(0.0, 1 - abs(far - 0.45) * 2.2) ** 1.2 * [0, 1.4, 2.6, 4.2, 6.4][size] * rng.uniform(0.4, 1.1) * {"europe": 0.8, "med": 0.6, "rus": 0.75, "turan": 0.45, "africa": 0.5, "steppe": 0.45, "arab": 0.8}.get(st, 1.0)); w *= 0.9
        house(sc, rng, x, y, w, w * rng.uniform(0.7, 0.95), hh, age, st); spots.append((x, y, w)); n -= 1
    for i in range([2, 4, 8, 13, 20][size]):
        for _ in range(20):
            t = rng.uniform(0, 2 * math.pi); q = rng.uniform(0.3, 1.18); x, y = rx * q * math.cos(t), ry * q * math.sin(t)
            if not any(math.hypot(x - a, (y - b) * 1.15) < c * 0.5 + 0.12 for a, b, c in spots): garden(sc, rng, x, y, 0.9, st); spots.append((x, y, 0.2)); break
    if age in (0, 1) and size >= 2 and not nomad and st not in ("seasia", "mesoam"):
        c = {"arab": h("cdb182"), "turan": MUD, "africa": h("bf8a52"), "china": h("8f8a7c") if age else MUD, "rus": LOG if age == 0 else WHITE, "europe": LOG if age == 0 else STONE, "india": SANDS}.get(st, STONE)
        wall_ring(sc, rx * 1.14, ry * 1.22, 0.5 if st != "turan" else 0.62, c, 9 + size * 2, 0.34 if st != "turan" else 0.42, st == "china", None, EARTH if c in (MUD, h("bf8a52")) else MASON)
    return sc
SCALE = [13.0, 11.2, 9.6, 8.4, 7.3]
def town(size, age, st): rx = [1.5, 2.3, 3.3, 4.4, 5.6][size]; return render(town_model(size, age, st), SCALE[size], (rx * 1.35, rx * 0.95, EARTHS[st]), size * 7 + age)

def fort_model(level, age, st):
    rng = random.Random(f"f{level}{age}{st}"); sc = Scene(); k = 1.0 + 0.25 * level
    s1 = {"turan": MUD, "arab": h("cdb182"), "africa": h("bf8a52"), "india": SANDS, "rus": LOG if age < 1 else WHITE, "europe": LOG if age == 0 else STONE, "steppe": LOG, "china": h("8f8a7c") if age else MUD, "japan": h("8f8a80")}.get(st, STONE); mt = EARTH if st in ("turan", "arab", "africa") else MASON
    if age <= 1 or (age == 2 and st in ("china", "japan", "turan", "india", "africa", "steppe", "arab")):
        if st == "japan": landmark(sc, rng, 0, -0.1, 0.95 * k, 2, "japan"); wall_ring(sc, 2.1 * k, 1.45 * k, 0.5, WHITE, 6, 0.4, True, h("4f6660"))
        elif st == "china": wall_ring(sc, 2.1 * k, 1.4 * k, 0.9, s1, 8, 0.5, True); sc.taper(0, 0.1, 1.5 * k, 1.0 * k, 0, 1.0 * k, 0.86, s1, 0, MASON); sc.prism(0, 0.1, 1.05 * k, 0.65 * k, 1.0 * k, 0.45 * k, h("a8432f"), None, 0, WALL); sc.swoop(0, 0.1, 1.05 * k, 0.65 * k, 1.45 * k, 0.5 * k, GREY)
        elif st == "turan":                                       # an ark: a hill of brick with leaning walls and a gate between two drums
            sc.taper(0, 0, 3.6 * k, 2.5 * k, 0, 1.0 * k, 0.84, MUD, 0, EARTH); [sc.turn(sx * 0.42 * k, 1.12 * k, [(0.30 * k, 0), (0.22 * k, 1.35 * k), (0, 1.35 * k)], BAKED, 12, EARTH) for sx in (-1, 1)]; sc.arch(0, 1.22 * k, 0.42 * k, 0, 0.75 * k, h("2a1c12")); [sc.turn(sx * 1.5 * k, sy * 1.02 * k, [(0.34 * k, 0), (0.24 * k, 1.25 * k), (0, 1.25 * k)], MUD, 12, EARTH) for sx in (-1, 1) for sy in (-1, 1)]
            sc.prism(-0.5 * k, -0.2 * k, 1.1 * k, 0.8 * k, 1.0 * k, 0.55 * k, BAKED, None, 0, WALL); sc.melon(0.65 * k, -0.2 * k, 0.32 * k, 1.05 * k, TURQ if age else BAKED)
        else:
            wall_ring(sc, 2.0 * k, 1.35 * k, 0.85, s1, 6 + 2 * level, 0.55, False, None, mt); sc.prism(0, -0.1, 1.15 * k, 1.0 * k, 0, 1.7 * k, s1, None, 0, mt)
            for sx in (-1, 1):
                for sy in (-1, 1):
                    q = (sx * 0.55 * k, -0.1 + sy * 0.48 * k); sc.cyl(*q, 0.24 * k, 0, 2.1 * k, s1, mt)
                    if st == "europe" and age == 1: sc.cone(*q, 0.29 * k, 2.1 * k, 0.6 * k, SLATE)
                    elif st in ("rus", "steppe"): sc.cone(*q, 0.31 * k, 2.1 * k, 0.75 * k, h("5f7d64") if age else THATCH)
                    elif st == "india": sc.dome(*q, 0.26 * k, 2.1 * k, h("e4c090"), 1.0)
    elif age <= 3:                                             # a star fort: low, thick, pointed
        s1 = {"turan": BAKED, "arab": h("cdb182"), "africa": h("bf8a52"), "india": SANDS}.get(st, STONE); n = 5 + level; P = []
        for i in range(n * 2): a = math.pi * i / n + math.pi / 2; r = (2.7 if i % 2 == 0 else 1.55) * k; P.append((r * math.cos(a), r * 0.8 * math.sin(a)))
        for z0, z1, f, c in ((0, 0.45, 1.0, s1), (0.45, 0.62, 0.86, h("7f8a5c"))):
            Q = [(x * f, y * f) for x, y in P]
            for i in range(len(Q)): a, b = Q[i], Q[(i + 1) % len(Q)]; sc.quad((*a, z0), (*b, z0), (*b, z1), (*a, z1), c, 0.0, MASON); sc.tri((*a, z1), (*b, z1), (0, 0, z1), c)
        for i in range(4 + level): a = 2 * math.pi * i / (4 + level); sc.prism(1.0 * k * math.cos(a), 0.75 * k * math.sin(a), 0.7, 0.5, 0.62, 0.5, s1 if age == 2 else BRICK, None, 0, WALL); sc.gable(1.0 * k * math.cos(a), 0.75 * k * math.sin(a), 0.7, 0.5, 1.12, 0.35, SLATE if age == 3 else TILE, 0, s1)
        sc.prism(0, 0, 0.6, 0.6, 0.62, 1.2 * k, s1, None, 0, WALL); sc.prism(0, 0, 0.06, 0.06, 0.62 + 1.2 * k, 0.9, WOOD); sc.quad((0.03, 0, 1.4 * k + 1.0), (0.62, 0, 1.4 * k + 0.95), (0.62, 0, 1.4 * k + 0.6), (0.03, 0, 1.4 * k + 0.6), h("b03a2e"))
    else:                                                      # bunkers, then a radar
        C = h("8b9080")
        for x, y, w in ((-1.7, 0.4, 1.3), (1.5, 0.7, 1.2), (0.2, -0.9, 1.4))[:2 + level]: sc.prism(x, y, w, w * 0.8, 0, 0.5, C); sc.dome(x, y, w * 0.42, 0.5, C, 0.6); sc.prism(x + w * 0.45, y + 0.25, w * 0.7, 0.1, 0.62, 0.1, GREY)
        if age == 5: sc.turn(0.1, 0.5, [(0.2, 0), (0.12, 1.5)], h("c4c4bd"), 8); sc.dome(0.1, 0.5, 0.62 * k, 1.45, WHITE, 1.0)
        else: sc.prism(0.1, 0.4, 0.8, 0.7, 0, 1.3, h("a09a88"), None, 0, WALL); sc.prism(0.1, 0.4, 0.05, 0.05, 1.3, 1.1, GREY)
        if level: sc.prism(-0.2, 1.5, 2.6, 0.12, 0, 0.35, STONE)
    return sc
def fort(level, age, st): return render(fort_model(level, age, st), 13.2 if level == 0 else 12.0, (3.4, 2.4, EARTHS[st]), 5)

def ship(sc, x, y, k, age, st):
    hull = h("6b4a30") if age < 3 else h("4a4f57")
    P = [(-1.0, 0), (-0.75, 0.26), (0.6, 0.26), (1.05, 0), (0.6, -0.26), (-0.75, -0.26)]; Q = [(p[0] * 0.86, p[1] * 0.7) for p in P]; T3 = lambda p, z: (x + p[0] * k, y + p[1] * k, z * k)
    for i in range(6): a, b, c, d = Q[i], Q[(i + 1) % 6], P[(i + 1) % 6], P[i]; sc.quad(T3(a, 0), T3(b, 0), T3(c, 0.42), T3(d, 0.42), hull); sc.tri(T3(d, 0.42), T3(c, 0.42), (x, y, 0.42 * k), h("a3835c"))
    if age < 3:
        for mx, mh in (((0.0, 1.7),) if age < 2 else ((-0.45, 1.5), (0.05, 2.0), (0.52, 1.5))):
            sc.prism(x + mx * k, y, 0.05 * k, 0.05 * k, 0.4 * k, mh * k, WOOD); w = (0.62 if age < 2 else 0.4) * k; sail = h("e9dcc0") if st not in ("china", "japan") else h("c98a58"); X, Y = x + mx * k, y + 0.1 * k
            if st in ("arab", "turan", "india", "africa"): sc.tri((X - w * 1.1, Y, 0.55 * k), (X + w * 1.2, Y, 0.6 * k), (X + w * 0.5, Y, (0.4 + mh) * k), sail, 0.2); continue
            for z0, z1, f in (((0.55, 1.75, 1.0),) if age < 2 else ((0.55, 1.15, 1.0), (1.22, 1.75, 0.8))): z1 = min(z1, mh + 0.2); sc.quad((X - w * f, Y, z0 * k), (X + w * f, Y, z0 * k), (X + w * f * 0.85, Y - 0.06 * k, z1 * k), (X - w * f * 0.85, Y - 0.06 * k, z1 * k), sail, 0.2, TILES if st in ("china", "japan") else 0)
    else:
        sc.prism(x - 0.35 * k, y, 0.6 * k, 0.34 * k, 0.42 * k, 0.4 * k, WHITE, None, 0, WALL); sc.cyl(x - 0.35 * k, y, 0.11 * k, 0.8 * k, 0.5 * k, h("b0402f") if age == 3 else h("d8d8d8"))
        if age == 5: [sc.prism(x + (0.12 + i * 0.26) * k, y, 0.22 * k, 0.36 * k, 0.42 * k, 0.3 * k, [h("b0503a"), h("3f6f8f"), h("c9a24b")][i]) for i in range(3)]

def port(age, st):
    rng = random.Random(f"p{age}{st}"); sc = Scene(); C = WOOD if age < 3 else h("8f8c86")
    sc.prism(-1.2, -0.2, 0.42, 3.0, 0, 0.18, C); sc.prism(1.0, -0.4, 0.42, 2.4, 0, 0.18, C); sc.prism(-0.1, -1.55, 4.4, 0.7, 0, 0.2, C)
    for x in (-1.7, -0.5, 0.8): house(sc, rng, x, -1.75, 0.95, 0.7, 0.62, min(age, 3), st)
    if age >= 3: sc.prism(1.75, -1.4, 0.12, 0.12, 0, 2.1, h("c9882f")); sc.prism(1.35, -1.2, 1.5, 0.1, 2.0, 0.1, h("c9882f"), None, 0.25)
    else: sc.cyl(2.0, -1.5, 0.24, 0, 1.6, {"turan": BAKED, "arab": WHITE}.get(st, STONE), MASON); sc.cone(2.0, -1.5, 0.3, 1.6, 0.4, {"turan": TURQ, "china": GREY, "japan": GREY}.get(st, TILE))
    ship(sc, -0.1, 0.35, 1.05, age, st); ship(sc, 2.0, 0.9, 0.7, age, st)
    return render(sc, 13.0)

def work_model(age, st):
    rng = random.Random(f"w{age}{st}"); sc = Scene(); hh = 0.9
    if age < 3:
        house(sc, rng, -0.8, 0, 1.6, 1.15, 0.85, age, st if st != "steppe" else "rus"); house(sc, rng, 1.0, 0.3, 1.2, 0.95, 0.7, age, st if st != "steppe" else "rus"); sc.turn(0.2, -0.6, [(0.32, 0), (0.2, 1.7), (0.26, 1.7), (0.0, 1.72)], BRICK if st not in ("turan", "arab", "africa") else BAKED, 12, MASON)
        for i in range(3): sc.cyl(1.9, 0.9 - i * 0.35, 0.16, 0, 0.32, WOOD)
    else:
        for i in range(3): sc.prism(-1.3 + i * 1.15, 0, 1.12, 1.7, 0, hh, BRICK if age < 5 else h("b8bcbc"), None, 0, WALL); sc.gable(-1.3 + i * 1.15, 0, 1.7, 1.12, hh, 0.45, SLATE if age < 5 else h("8a9094"), math.pi / 2, h("cfe0e6"))
        for i in range(2 if age < 5 else 1): smokestack(sc, 1.9 + 0.1 * i, -0.5 + i * 0.8, 1.05)
        if age == 5: sc.turn(2.2, 0.6, [(0.62, 0), (0.42, 0.8), (0.5, 1.3)], WHITE)
    return sc
def work(age, st): return render(work_model(age, st), 13.5, (2.9, 1.9, EARTHS[st]), 3)

def farm(age, st):
    rng = random.Random(f"a{age}{st}"); sc = Scene(); wet = st in ("china", "japan", "seasia"); C = [h("7fa05a"), h("6f9a86"), h("8aa84e")] if wet else [h("c9a83f"), h("7f9440"), h("a88a3e")]
    if st == "steppe" and age < 3:                                # herds, not fields
        [yurt(sc, rng, x, y, 0.5) for x, y in ((-1.2, -0.6), (0.2, -1.0))]
        for i in range(16): x, y = rng.uniform(-2.2, 2.4), rng.uniform(0.1, 1.5); sc.prism(x, y, 0.26, 0.13, 0.08, 0.15, vary(rng, rng.choice([WHITE, h("6a4a34"), h("d8cdb4")]))); sc.prism(x + 0.16, y, 0.09, 0.09, 0.18, 0.12, h("4a3626"))
        return render(sc, 13.0)
    for i, (x, y, w, d) in enumerate(((-1.6, 0.6, 2.3, 1.5), (1.1, 0.8, 2.3, 1.4), (1.6, -0.9, 1.9, 1.2))):
        if wet: sc.prism(x, y, w, d, 0, 0.06, h("7a6a44"), h("5f8a8a")); w *= 0.94; d *= 0.92
        n = 11
        for j in range(n): sc.prism(x - w / 2 + (j + 0.5) * w / n, y, w / n * 0.62, d, 0, 0.14, vary(rng, C[i], 0.08))
    s2 = st if st != "steppe" else "rus"; house(sc, rng, -1.0, -1.0, 1.25, 0.9, 0.7, min(age, 3), s2); house(sc, rng, 0.2, -1.2, 0.8, 0.7, 0.5, min(age, 3), s2); [garden(sc, rng, x, y, 1.0, st) for x, y in ((-2.6, -0.4), (2.8, -0.2), (0.0, -0.3))]
    if 1 <= age < 4 and st in ("europe", "med"): sc.turn(-2.3, -0.9, [(0.42, 0), (0.28, 1.4), (0.0, 1.8)], PLASTER); [sc.quad((-2.3 - 0.06 * math.sin(a), -0.5, 1.35 + 0.06 * math.cos(a)), (-2.3 + 0.06 * math.sin(a), -0.5, 1.35 - 0.06 * math.cos(a)), (-2.3 + 1.0 * math.cos(a) + 0.10 * math.sin(a), -0.5, 1.35 + 1.0 * math.sin(a) - 0.10 * math.cos(a)), (-2.3 + 1.0 * math.cos(a) - 0.10 * math.sin(a), -0.5, 1.35 + 1.0 * math.sin(a) + 0.10 * math.cos(a)), WHITE, 0.1) for a in np.arange(0.4, 6.6, math.pi / 2)]
    if age >= 4: sc.cyl(-2.1, -0.9, 0.42, 0, 1.5, h("c4c8c8")); sc.dome(-2.1, -0.9, 0.42, 1.5, h("dfe3e3"), 0.6)
    return render(sc, 13.0)

def cell(c, age, st):
    if c[0] == "t": return town(int(c[1]) - 1, age, st)
    if c.startswith("fort"): return fort(int(c[4]) - 1, age, st)
    return {"port": port, "work": work, "farm": farm}[c](age, st)

def one(a): return a[0], a[1], a[2], cell(COLS[a[2]], a[0], STYLES[a[1]])
if __name__ == "__main__":
    from multiprocessing import Pool
    root = os.environ.get("OUT") or os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "godot/data"); ages = [int(v) for v in sys.argv[1:]] or list(range(AGES)); out = {a: np.zeros((CH * len(STYLES), CW * len(COLS), 4), np.uint8) for a in ages}
    with Pool(int(os.environ.get("JOBS", 4))) as pool:
        for a, r, c, im in pool.imap_unordered(one, [(a, r, c) for a in ages for r in range(len(STYLES)) for c in range(len(COLS))], 4): out[a][r * CH:(r + 1) * CH, c * CW:(c + 1) * CW] = im
    for a in ages: p = os.path.join(root, f"towns_{a}.pic"); Image.fromarray(out[a]).save(p, "WEBP", quality=90, method=6, exact=True); print(p, out[a].shape, os.path.getsize(p))
