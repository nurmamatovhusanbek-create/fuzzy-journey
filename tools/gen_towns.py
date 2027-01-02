#!/usr/bin/env python3
"""Draws the towns on the map: godot/data/towns_<age>.pic, one atlas of small 3-D models for each age, lit from the north-west like the hills.
Columns: five sizes of town, fort, great fort, harbour, workshop, farm. Rows: the fourteen ways of building (STYLES). Ages: ancient, medieval, early modern, industrial, mid-century, present day.
The game loads only the atlas of its own age. tools/gen_scenes.py builds its pictures from the same models.
Usage: python3 tools/gen_towns.py [ages, e.g. 1 2]            (needs numpy and Pillow; everything here is made by this script, no outside pictures)"""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageFilter

CW, CH, SS = 176, 132, 4                  # one cell, and how much finer it is drawn before it is made smaller
EL = math.radians(38)                    # how far the eye looks down
FOOT = 0.77                              # where in a cell the middle of a town stands, from the top (TBMapTowns.FOOT)
COLS = ["t1", "t2", "t3", "t4", "t5", "fort1", "fort2", "port", "work", "farm"]
STYLES = ["europe", "med", "rus", "arab", "turan", "india", "china", "japan", "seasia", "africa", "mesoam", "steppe", "woods", "isles"]      # woods: the peoples of North America and the Arctic, isles: of the Pacific and the Amazon, both until settlers build there. The order is the game's (TBMapTowns.STYLES)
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

HOOK = None                               # tools/forge3d/towns.py: takes the models away to be lit in the studio
def render(sc, scale, ground=None, seed=1, light=None):
    if HOOK and light is None: return HOOK(sc, scale, ground, seed)
    W, H = CW * SS, CH * SS
    col = np.zeros((H, W, 3), np.float32); zb = np.full((H, W), -1e9, np.float32); shade = np.zeros((H, W), bool); gl = np.zeros((H, W), bool)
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
    for a, b, c, cl, glow, m in sc.t if light is None else ():          # what falls on the ground from each piece
        sh = [pr((p[0] - L[0] / L[2] * p[2] * 0.8, p[1] - L[1] / L[2] * p[2] * 0.8, 0.0)) for p in (a, b, c)]
        def put(sl, ins, z, uvw): shade[sl] |= ins
        fill(sh, put)
    for a, b, c, cl, glow, m in sc.t:
        n = np.cross(b - a, c - a); ln = np.linalg.norm(n)
        if ln < 1e-9: continue
        n = n / ln
        if n @ np.array([0, ce, se]) < 0: n = -n
        lit = 0.46 + 0.66 * max(0.0, float(n @ L)) + 0.12 * max(0.0, float(n[2]))
        tint = np.array([1.06, 1.0, 0.91]) * lit + np.array([0.02, 0.03, 0.08]) * (1.1 - lit) if light is None else np.ones(3)
        def put(sl, ins, z, uvw):
            q = ins & (z > zb[sl])
            if not q.any(): return
            u, v, w = uvw; pz = u * a[2] + v * b[2] + w * c[2]; along = (u * a[1] + v * b[1] + w * c[1]) if abs(n[0]) > 0.75 else (u * a[0] + v * b[0] + w * c[0])
            f, _ = surface(np.full(pz.shape, m), along, pz, np.full(pz.shape, abs(n[2]))); f = f * (0.80 + 0.20 * np.clip(pz / 0.45, 0, 1)) if light is None else f          # darker where a wall meets the ground
            cc = np.clip(cl * tint * f[..., None] + glow, 0, 1); zb[sl] = np.where(q, z, zb[sl]); col[sl] = np.where(q[..., None], cc, col[sl]); gl[sl] = np.where(q, glow > 0, gl[sl])
        fill([pr(a), pr(b), pr(c)], put)
    solid = zb > -1e8; size = (CW, CH)
    if light is not None: light = np.where(gl[..., None], light * .35 + np.array([1.04, 1.0, .92]) * .70, light); col = col * light;                 # cloth lets the sun through
    if light is not None: shade = np.where(solid, 0, np.clip(1.06 - light.mean(-1), 0, 1))          # the studio's light on each point, and how dark the ground is
    rgb = np.asarray(Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)), np.float32) * solid[..., None]
    def small(arr): return np.asarray(Image.fromarray(arr.astype(np.float32)).resize(size, Image.BOX), np.float32)
    al = small(solid.astype(np.float32)); c3 = np.stack([small(rgb[..., i]) for i in range(3)], -1) / np.maximum(al, 1e-3)[..., None]
    rim = np.asarray(Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * SS + 1)).filter(ImageFilter.GaussianBlur(SS * 0.5)), np.float32) / 255
    sh = np.asarray(Image.fromarray((shade * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(SS * (0.7 if light is None else 0.3))), np.float32) / 255 * (0.42 if light is None else 0.80)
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
EARTHS = {"europe": h("8a7a54"), "med": h("a68f62"), "rus": h("7d7050"), "arab": h("bfa06c"), "turan": h("b59660"), "india": h("a98454"), "china": h("94845c"), "japan": h("7f7a56"), "seasia": h("8a7648"), "africa": h("b0804c"), "mesoam": h("a09468"), "steppe": h("8f8850"), "woods": h("7c7a4e"), "isles": h("9c9058")}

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
    if st == "woods": (tipi(sc, rng, x, y, w * 0.56) if R() < 0.5 else longhouse(sc, rng, x, y, w * 1.25, d * 0.85, hh * 1.1, rot * 0.5)); return
    if st == "isles": fale(sc, rng, x, y, w * 1.05, d * 0.95, hh * 1.15, rot); return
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

def tipi(sc, rng, x, y, r, col=None):                              # hides over a cone of poles that cross above the smoke hole; a painted band at the foot
    c = vary(rng, col or rng.choice([h("e0d2ae"), h("d2bd92"), h("c8ac7c")]), 0.05); H = r * 2.35; b = rng.choice([h("a8452f"), h("35607a"), h("8a5a34")])
    sc.turn(x, y, [(r, 0), (r * 0.80, H * 0.20)], b, 12); sc.turn(x, y, [(r * 0.80, H * 0.20), (r * 0.10, H * 0.90), (0, H * 0.90)], c, 12)
    for i in range(6):
        a = i * 1.047 + 0.3; u, v = math.cos(a), math.sin(a); sc.quad((x - u * r * 0.06 - 0.015, y - v * r * 0.06, H * 0.86), (x - u * r * 0.06 + 0.015, y - v * r * 0.06, H * 0.86), (x + u * r * 0.26 + 0.012, y + v * r * 0.26, H * 1.16), (x + u * r * 0.26 - 0.012, y + v * r * 0.26, H * 1.16), h("6a4a2e"))
    sc.tri((x - r * 0.24, y + r * 1.0, 0), (x + r * 0.24, y + r * 1.0, 0), (x, y + r * 0.62, H * 0.38), h("3a281c"))
def longhouse(sc, rng, x, y, w, d, hh, rot):                       # bent poles under sheets of elm bark: a round roof, doors at the ends, smoke holes along the ridge
    c = vary(rng, rng.choice([h("8a6a48"), h("7a5c3e"), h("96774f")])); ca, sa = math.cos(rot), math.sin(rot); n = 8
    T = lambda u, v, z: (x + u * ca - v * sa, y + u * sa + v * ca, z); P = [(-d / 2, 0.0)] + [(-d / 2 * math.cos(math.pi * i / n), hh * (0.45 + 0.75 * math.sin(math.pi * i / n))) for i in range(n + 1)] + [(d / 2, 0.0)]
    m = max(2, int(w / 0.30))
    for j in range(m):
        a, b = -w / 2 + w * j / m, -w / 2 + w * (j + 1) / m; cc = vary(rng, c, 0.07)
        for (v0, z0), (v1, z1) in zip(P, P[1:]): sc.quad(T(a, v0, z0), T(b, v0, z0), T(b, v1, z1), T(a, v1, z1), cc, 0.0, THATCHED)
    for s in (-1, 1):
        for (v0, z0), (v1, z1) in zip(P, P[1:]): sc.tri(T(s * w / 2, v0, z0), T(s * w / 2, v1, z1), T(s * w / 2, 0, 0), vary(rng, h("6b4e34")))
    sc.quad(T(-0.09, d / 2 + .01, 0), T(0.09, d / 2 + .01, 0), T(0.09, d / 2 + .01, hh * 0.5), T(-0.09, d / 2 + .01, hh * 0.5), h("2a1c12"))
    for j in range(max(1, int(w / 0.7))): u = (j + 0.5) / max(1, int(w / 0.7)) * w - w / 2; q = T(u, 0, 0); sc.prism(q[0], q[1], 0.16, 0.12, hh * 1.17, 0.05, h("3a281c"), None, rot)
def fale(sc, rng, x, y, w, d, hh, rot):                            # an open house: a ring of posts on a floor of stones, a tall thatch rounded at its ends
    sc.prism(x, y, w * 1.08, d * 1.08, 0, 0.07, h("a89f88"), None, rot, MASON); ca, sa = math.cos(rot), math.sin(rot)
    for i in range(10): a = i * math.pi / 5; u, v = w * 0.44 * math.cos(a), d * 0.44 * math.sin(a); sc.prism(x + u * ca - v * sa, y + u * sa + v * ca, 0.05, 0.05, 0.05, hh * 0.52, WOOD)
    sc.prism(x, y, w * 0.55, d * 0.5, 0.06, hh * 0.42, h("7c5a38"), None, rot, WALL); R = []
    for k, z in ((1.16, 0.42), (1.0, 0.78), (0.74, 1.16), (0.42, 1.44), (0.16, 1.52)):
        R.append([(x + u * ca - v * sa, y + u * sa + v * ca, hh * z) for u, v in ((math.copysign(abs(math.cos(a)) ** 0.7, math.cos(a)) * w * 0.5 * (k * 0.62 + 0.38), math.sin(a) * d * 0.5 * k) for a in np.linspace(0, 2 * math.pi, 16, endpoint=False))])
    loft(sc, R, vary(rng, rng.choice([THATCH, h("a98c50"), h("8f7440")])), THATCHED)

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
    if st == "woods":                                            # the council house, on a mound of earth where the river peoples raised them
        z = 0.0
        if old < 2: sc.taper(x, y, 2.9 * k, 2.0 * k, 0, 0.52 * k, 0.74, h("8a8a52"), 0, EARTH); sc.quad((x - .2 * k, y + 1.12 * k, 0), (x + .2 * k, y + 1.12 * k, 0), (x + .16 * k, y + .74 * k, .52 * k), (x - .16 * k, y + .74 * k, .52 * k), h("b89a6c")); z = 0.52 * k
        up = Scene(); longhouse(up, rng, x, y, 2.0 * k, 0.85 * k, 0.80 * k, 0.0); q = np.array([0, 0, z]); sc.t += [(a + q, b + q, c + q, cl, gl, m) for a, b, c, cl, gl, m in up.t]
        for s in (-1, 1): sc.prism(x + s * 1.2 * k, y + .55 * k, .06 * k, .06 * k, 0, 1.9 * k, h("6a4a2e")); [sc.tri((x + s * 1.2 * k, y + .56 * k, (1.84 - .13 * i) * k), (x + s * 1.2 * k, y + .56 * k, (1.76 - .13 * i) * k), (x + (s * 1.2 + .26) * k, y + .56 * k, (1.74 - .13 * i) * k), (h("ece5d6"), h("a8452f"))[i % 2], .05) for i in range(4)]
        [tipi(sc, rng, x + dx * k, y + 0.75 * k, 0.40 * k, h("ece2c8")) for dx in (-1.75, 1.75)]; return
    if st == "isles":                                            # the meeting house on a terrace of fitted stones, two carved posts before it
        for i in range(2): sc.taper(x, y, (2.7 - .5 * i) * k, (1.9 - .35 * i) * k, i * .22 * k, .22 * k, .94, h("958f80"), 0, MASON)
        up = Scene(); fale(up, rng, x, y, 1.8 * k, 1.2 * k, 1.05 * k, 0.0); q = np.array([0, 0, .44 * k]); sc.t += [(a + q, b + q, c + q, cl, gl, m) for a, b, c, cl, gl, m in up.t]
        for s in (-1, 1): sc.prism(x + s * 1.2 * k, y + .95 * k, .17 * k, .15 * k, 0, 1.0 * k, h("7a4a30")); sc.prism(x + s * 1.2 * k, y + .96 * k, .24 * k, .20 * k, .66 * k, .34 * k, h("8a5636")); sc.prism(x + s * 1.2 * k, y + 1.07 * k, .15 * k, .02, .80 * k, .05 * k, h("2a1a12"))
        return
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
    if st in ("arab", "seasia", "africa", "india", "isles") and rng.random() < 0.6:
        sc.prism(x, y, 0.05 * k, 0.05 * k, 0, 0.75 * k, WOOD)
        for i in range(6): a = i * 1.05 + rng.random(); sc.tri((x, y, 0.80 * k), (x + 0.34 * k * math.cos(a), y + 0.34 * k * math.sin(a), 0.62 * k), (x + 0.30 * k * math.cos(a + 0.5), y + 0.30 * k * math.sin(a + 0.5), 0.72 * k), vary(rng, h("5f7d3a")))
        return
    if st in ("japan", "steppe", "woods") and rng.random() < 0.6: sc.cone(x, y, 0.22 * k, 0.12 * k, 0.85 * k, vary(rng, h("3f5f3c"))); return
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
    if nomad or st in ("woods", "isles"): n = int(n * 0.62)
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
    if age in (0, 1) and size >= 2 and not nomad and st not in ("seasia", "mesoam", "isles"):
        c = {"arab": h("cdb182"), "turan": MUD, "africa": h("bf8a52"), "china": h("8f8a7c") if age else MUD, "rus": LOG if age == 0 else WHITE, "europe": LOG if age == 0 else STONE, "india": SANDS, "woods": LOG}.get(st, STONE)
        wall_ring(sc, rx * 1.14, ry * 1.22, 0.5 if st != "turan" else 0.62, c, 9 + size * 2, 0.34 if st != "turan" else 0.42, st == "china", None, EARTH if c in (MUD, h("bf8a52")) else MASON)
    return sc
SCALE = [13.0, 11.2, 9.6, 8.4, 7.3]
def town(size, age, st): rx = [1.5, 2.3, 3.3, 4.4, 5.6][size]; return render(town_model(size, age, st), SCALE[size], (rx * 1.35, rx * 0.95, EARTHS[st]), size * 7 + age)

def fort_model(level, age, st):
    rng = random.Random(f"f{level}{age}{st}"); sc = Scene(); k = 1.0 + 0.25 * level
    s1 = {"turan": MUD, "arab": h("cdb182"), "africa": h("bf8a52"), "india": SANDS, "rus": LOG if age < 1 else WHITE, "europe": LOG if age == 0 else STONE, "steppe": LOG, "woods": LOG, "isles": h("958f80"), "china": h("8f8a7c") if age else MUD, "japan": h("8f8a80")}.get(st, STONE); mt = EARTH if st in ("turan", "arab", "africa") else MASON
    if age <= 1 or (age == 2 and st in ("china", "japan", "turan", "india", "africa", "steppe", "arab", "woods", "isles")):
        if st in ("woods", "isles"):                              # a palisade round the chief's house; in the isles on terraces cut into a hill
            z = 0.0
            if st == "isles": [sc.taper(0, -.1, (3.5 - .9 * i) * k, (2.5 - .7 * i) * k, i * .34 * k, .34 * k, .90, h("7f8a50"), 0, EARTH) for i in range(2)]; z = .68 * k
            a_, b_ = (2.0, 1.35) if not z else (1.1, .72); n_ = int(44 * k) if not z else 30; up = Scene()
            for i in range(n_): a = 2 * math.pi * i / n_; up.turn(a_ * k * math.cos(a), b_ * k * math.sin(a), [(.085, 0), (.075, rng.uniform(.72, .88)), (0, 1.0)], vary(rng, LOG), 6)
            (longhouse(up, rng, 0, -.1, 1.7 * k, .7 * k, .9 * k, 0) if not z else fale(up, rng, 0, -.1, 1.1 * k, .8 * k, 1.0 * k, 0)); q = np.array([0, -.1 if z else 0, z]); sc.t += [(a + q, b + q, c + q, cl, gl, m) for a, b, c, cl, gl, m in up.t]
            for s in (-1, 1): sc.prism(s * (a_ + .18) * k, .25, .10, .10, z * .5, 1.7 * k, WOOD); sc.prism(s * (a_ + .18) * k, .25, .46, .36, z * .5 + 1.3 * k, .07, h("8a6238")); sc.hip(s * (a_ + .18) * k, .25, .46, .36, z * .5 + 1.7 * k, .26, THATCH, 0, .1, 0.0, THATCHED)
            return sc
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
    else:                                                      # a base: a fence, casemates with their guns, barracks, a tower or a radar, and what stands ready
        C = h("9a9c86") if age == 4 else h("a9ada2"); dark = h("23251f"); asphalt = h("77766e"); hull = h("6f7448") if st not in ("arab", "turan", "africa", "india") else h("b39a68"); X, Y = 2.75, 1.75
        sc.prism(0, .05, 5.0, 1.0, 0, .02, asphalt); [sc.prism(-2.1 + i * .6, .05, .30, .05, .02, .01, h("d8d2b8")) for i in range(8)]
        for x0, y0, x1, y1 in ((-X, -Y, X, -Y), (X, -Y, X, Y), (-X, Y, -.5, Y), (.5, Y, X, Y), (-X, -Y, -X, Y)):           # posts and wire
            n = max(2, int(math.hypot(x1 - x0, y1 - y0) / .36))
            for i in range(n + 1): sc.prism(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, .045, .045, 0, .36, h("c8c6b8"))
            for z in (.14, .24, .33): dx, dy = (0, .012) if y0 == y1 else (.012, 0); sc.quad((x0, y0, z), (x1, y1, z), (x1 + dx, y1 + dy, z + .022), (x0 + dx, y0 + dy, z + .022), h("a8a698"))
        for x, y in ((-X, -Y), (X, -Y), (-X, Y), (X, Y)):                                                                  # a watchtower at each corner
            [sc.prism(x + a, y + b, .04, .04, 0, .85, h("6a6a5c")) for a in (-.13, .13) for b in (-.13, .13)]; sc.prism(x, y, .36, .36, .82, .22, C); sc.prism(x, y, .38, .38, .90, .08, dark); sc.hip(x, y, .42, .42, 1.04, .14, h("5c6048"))
        for x, y, w in ((-1.72, 1.12, 1.15), (1.72, 1.12, 1.15), (-1.95, -.62, 1.0))[:2 + level]:                              # casemates: a slope of concrete, a slit, a gun
            sc.taper(x, y, w, w * .72, 0, .46, .74, C); sc.prism(x, y, w * .84, w * .58, .46, .06, tuple(v * .9 for v in C)); sc.quad((x - w * .30, y + w * .345, .20), (x + w * .30, y + w * .345, .20), (x + w * .29, y + w * .325, .32), (x - w * .29, y + w * .325, .32), dark)
            sc.cyl(x, y, .17, .52, .15, hull); sc.dome(x, y, .17, .67, hull, .5); sc.quad((x - .03, y + .10, .66), (x + .03, y + .10, .66), (x + .03, y + .62, .76), (x - .03, y + .62, .76), dark); sc.quad((x - .03, y + .10, .60), (x - .03, y + .10, .66), (x - .03, y + .62, .76), (x - .03, y + .62, .70), dark)
        for i in range(2 + level): x = -.72 + i * .88; sc.prism(x, -1.15, .72, .95, 0, .42, h("b0a58a") if age == 4 else h("c2c5bd"), None, 0, WALL); sc.t += vault(x, -1.15, .76, 1.0, .42, .26, h("69704c") if age == 4 else h("7f8678"))      # barracks under round roofs
        def lorry(x, y): sc.prism(x, y, .46, .24, .10, .07, dark); sc.prism(x - .07, y, .32, .25, .17, .20, hull); sc.prism(x + .18, y, .13, .23, .15, .17, tuple(v * 1.1 for v in hull)); sc.prism(x + .215, y, .07, .19, .25, .05, h("9fb4b8")); [sc.cyl(x + a, y + .12, .05, 0, .11, dark) for a in (-.16, .0, .17)]
        lorry(-.95, .12); lorry(-.30, .12)
        if age == 4: sc.prism(.55, .75, .46, .46, 0, 1.45, C, None, 0, WALL); sc.prism(.55, .75, .66, .66, 1.45, .28, h("9fc0c8")); sc.prism(.55, .75, .72, .72, 1.73, .07, C); sc.prism(.55, .75, .035, .035, 1.8, .75, h("c0402f"))
        else:
            sc.turn(.55, .72, [(.42, 0), (.38, .30), (.21, .34), (.16, 1.25), (.30, 1.32), (.30, 1.40)], h("d0d3cc"), 16); sc.turn(.55, .72, [(.50 * math.sin(t), 1.84 - .50 * math.cos(t)) for t in np.linspace(.55, math.pi, 12)], h("eceeea"), 20, 0, .05)
        hx = 1.90; sc.turn(hx, -.45, [(.56, .02), (.56, .05), (0, .05)], h("5f605a"), 22); sc.turn(hx, -.45, [(.46, .052), (.40, .056)], WHITE, 22); [sc.prism(hx + a, -.45, .06, .36, .05, .012, WHITE) for a in (-.12, .12)]; sc.prism(hx, -.45, .20, .06, .05, .012, WHITE)
        if level:                                              # what makes a great fort: missiles on their rails, aimed at the sky
            for x in (-.25, .20):
                sc.prism(x, 1.12, .30, .55, 0, .14, hull)
                for a in (-.08, .08): sc.quad((x + a - .035, 1.36, .20), (x + a + .035, 1.36, .20), (x + a + .035, .86, .86), (x + a - .035, .86, .86), h("e4e2d6")); sc.cone(x + a, .84, .045, .84, .14, h("c0402f"))
    return sc
def vault(x, y, w, d, z, hh, col, n=8):                          # a round roof along y
    s = Scene(); P = [(x - w / 2 * math.cos(math.pi * i / n), z + hh * math.sin(math.pi * i / n)) for i in range(n + 1)]; a, b = y - d / 2, y + d / 2
    for (x0, z0), (x1, z1) in zip(P, P[1:]): s.quad((x0, b, z0), (x1, b, z1), (x1, a, z1), (x0, a, z0), col, 0, TILES); s.tri((x0, b, z0), (x1, b, z1), (x, b, z), tuple(v * 1.15 for v in col))
    return s.t
def fort(level, age, st): return render(fort_model(level, age, st), 13.2 if level == 0 else 12.0, (3.4, 2.4, EARTHS[st]), 5)

def loft(sc, rings, col, m=0, close=True):                          # skin over rings of points, each ring the same length
    for A, B in zip(rings, rings[1:]):
        n = len(A)
        for i in range(n if close else n - 1): j = (i + 1) % n; sc.quad(A[i], A[j], B[j], B[i], col, 0.0, m)

def canoe(sc, x, y, k, st):                                        # birch bark with paddlers; in the isles two hulls under a claw of matting
    T3 = lambda a, b, c: (x + a * k, y + b * k, c * k); N = 11; bark = h("c8a06a") if st == "woods" else h("7a5233")
    def hull(off, w, L):
        lo, hi = [], []
        for i in range(N): t = i / (N - 1); a = (t - .5) * 2 * L; f = (1 - abs(2 * t - 1) ** 2.6); z = .24 + .26 * abs(2 * t - 1) ** 3; lo.append((a * .94, w * .45 * f, 0)); hi.append((a, w * max(f, .03), z))
        for s in (1, -1): loft(sc, [[T3(a, off + s * b, c) for a, b, c in r] for r in (lo, hi)], bark, 0, False); loft(sc, [[T3(a, off + s * b, c + d) for a, b, c in hi] for d in (0, .035)], h("5e3e26"), 0, False)
        for p, q in zip(hi, hi[1:]): sc.quad(T3(p[0], off + p[1] * .9, p[2] - .06), T3(q[0], off + q[1] * .9, q[2] - .06), T3(q[0], off - q[1] * .9, q[2] - .06), T3(p[0], off - p[1] * .9, p[2] - .06), h("4a3222"))
    men = lambda off: [(sc.turn(x + a * k, y + off * k, [(.07 * k, .18 * k), (.085 * k, .36 * k), (.05 * k, .44 * k), (0, .46 * k)], h("8a5636"), 8), sc.dome(x + a * k, y + off * k, .052 * k, .47 * k, h("3a2418"), 1.3), sc.quad(T3(a + .05, off + .10, .46), T3(a + .08, off + .10, .46), T3(a - .06, off + .36, .04), T3(a - .11, off + .36, .04), h("d0aa74"))) for a in (-.62, -.22, .22, .62)]
    if st == "woods": hull(0, .22, 1.2); men(0); return
    hull(-.24, .13, 1.2); hull(.24, .13, 1.2); sc.prism(x, y, 1.1 * k, .52 * k, .30 * k, .05 * k, h("b08a58"), None, 0, TILES); sc.cyl(x - .05 * k, y, .026 * k, .3 * k, 1.35 * k, h("6a4a2e"))
    G = [T3(-.35, .05, .42), T3(.35, .10, .95), T3(.62, .05, 1.85), T3(.12, .14, 1.40), T3(-.48, .05, 1.70)]; [sc.tri(G[0], G[i], G[i + 1], (h("d8bd84"), h("cbae72"), h("d8bd84"))[i - 1], .05) for i in (1, 2, 3)]
    for a in (-.75, .78): sc.turn(x + a * k, y + .24 * k, [(.07 * k, .18 * k), (.085 * k, .36 * k), (.05 * k, .44 * k), (0, .46 * k)], h("8a5636"), 8); sc.dome(x + a * k, y + .24 * k, .052 * k, .47 * k, h("3a2418"), 1.3)

def ship(sc, x, y, k, age, st):
    """a hull with a sheer and a deck, its rig or its engines true to the age; the bow points east"""
    if st in ("woods", "isles") and age < 3: canoe(sc, x, y, k, st); return
    east = st in ("china", "japan", "seasia"); lateen = st in ("arab", "turan", "india", "africa"); iron = age >= 3
    wood = h("7a5233") if not iron else (h("3e434c") if age == 3 else h("4b5661") if age == 4 else h("8e3a30")); rail = h("a87c4c") if not iron else h("d9d5c8"); deck = h("c09a66") if not iron else h("8a7f70")
    T3 = lambda a, b, c: (x + a * k, y + b * k, c * k); N = 13; keel, side, top = [], [], []
    for i in range(N):
        t = i / (N - 1); a = -1.15 + 2.4 * t; full = (1 - max(0, (t - .52) / .48) ** 2.2) * (.66 + .34 * min(1, t / .22)) if not iron else (1 - max(0, (t - .80) / .20) ** 2) * (.78 + .22 * min(1, t / .1)); b = .32 * max(full, .02)
        z = (.36 + .26 * abs(2 * t - .92) ** 2.4) if not iron else .40 + .10 * max(0, t - .8) * 5
        keel.append((a * .88, b * .55, 0.0)); side.append((a * .97, b * 1.02, z * .55)); top.append((a, b, z))
    for s in (1, -1):
        R = [[T3(p[0], s * p[1], p[2]) for p in row] for row in (keel, side, top)]
        loft(sc, R[:2], wood if not iron or age == 5 else h("8a3b30"), 0, False); loft(sc, R[1:], wood if age != 5 else h("2f4a5f"), TILES if not iron else 0, False)
        loft(sc, [R[2], [T3(p[0], s * p[1], p[2] + .05) for p in top]], rail, 0, False)
    sc.quad(T3(*keel[0]), T3(keel[0][0], -keel[0][1], 0), T3(top[0][0], -top[0][1], top[0][2]), T3(*top[0]), wood)
    for p, q in zip(top, top[1:]): sc.quad(T3(p[0], p[1] * .94, p[2] - .05), T3(q[0], q[1] * .94, q[2] - .05), T3(q[0], -q[1] * .94, q[2] - .05), T3(p[0], -p[1] * .94, p[2] - .05), deck)
    box = lambda a, b, w, d, z, hh, c, top=None, m=0: sc.prism(x + a * k, y + b * k, w * k, d * k, z * k, hh * k, c, top, 0, m)
    def sail(mx, z0, z1, w, col, lean=0.0, n=5):                     # cloth with wind in it: the belly swells toward the eye
        G = [[T3(mx + (u - .5) * w * (1 - .18 * v) + lean * v, .10 + .24 * math.sin(math.pi * (.12 + .76 * u)) * math.sin(math.pi * (.10 + .8 * v)), z0 + (z1 - z0) * v) for u in np.linspace(0, 1, n + 1)] for v in np.linspace(0, 1, n + 1)]
        for r0 in range(n):
            for c0 in range(n): f = .90 + .12 * math.sin(math.pi * (c0 + .5) / n); sc.quad(G[r0][c0], G[r0][c0 + 1], G[r0 + 1][c0 + 1], G[r0 + 1][c0], tuple(min(1, q * f) for q in col), .04, TILES if east else 0)
        sc.prism(x + (mx + lean) * k, y + .10 * k, w * .86 * k, .035 * k, z1 * k, .035 * k, WOOD)
    def mast(mx, hh, r=.028): sc.cyl(x + mx * k, y, r * k, .3 * k, (hh - .3) * k, h("6a4a2e"))
    def flag(mx, z, c): sc.tri(T3(mx, 0, z), T3(mx, 0, z + .14), T3(mx - .34, .05, z + .09), c, .05)
    cloth = h("c98a58") if east else h("ecdfc4"); red = h("b04a3a")
    if age == 0:
        mast(.1, 1.62); sail(.1, .62, 1.46, 1.15, cloth if east else h("e6d3ac")); flag(.1, 1.62, red)
        for i in range(8): a = -.72 + i * .19; sc.quad(T3(a, .28, .30), T3(a + .035, .28, .30), T3(a - .05, .66, .02), T3(a - .09, .66, .02), h("d0aa74"))
        box(-.95, 0, .28, .30, .48, .16, rail)
    elif age < 3:
        box(-.86, 0, .46, .46, .46, .20, h("8c6039"), deck, TILES); box(.86, 0, .30, .24, .52, .12, h("8c6039"), deck)
        rig = [(.06, 1.95, 1.05)] if age == 1 else [(-.56, 1.55, .58), (.02, 2.05, .84), (.58, 1.70, .64)]
        if age == 1 and (lateen or east): rig = [(-.42, 1.5, .62), (.24, 1.95, .92)]
        for mx, mh, w in rig:
            mast(mx, mh + .06)
            if lateen:
                P = [T3(mx - w * .85, .12, .70), T3(mx + w * .55, .12, .62), T3(mx + w * .18, .10, mh)]; M = T3(mx - w * .05, .40, .98)
                for i in range(3): sc.tri(P[i], P[(i + 1) % 3], M, tuple(q * (1, .92, .96)[i] for q in cloth), .05)
            elif age == 1 or east: sail(mx, .70, mh - .08, w, cloth, 0.0)
            else: sail(mx, .70, .70 + (mh - .7) * .52, w, cloth); sail(mx, .76 + (mh - .7) * .52, mh - .05, w * .74, cloth)
            flag(mx, mh + .04, red)
        if age == 2: sc.quad(T3(1.15, 0, .60), T3(1.15, 0, .64), T3(1.62, 0, .86), T3(1.62, 0, .83), WOOD); sc.tri(T3(1.56, .02, .84), T3(.72, .02, 1.45), T3(.98, .05, .68), cloth, .05)
    elif age < 5:
        box(-.30, 0, .78, .40, .40, .20, WHITE, h("d8d2c2"), FLOORS); box(-.22, 0, .44, .32, .60, .16, WHITE, h("cfc8b6"), FLOORS)
        for i in range(2 if age == 3 else 1): cx = -.42 + i * .30; sc.turn(x + cx * k, y, [(.085 * k, .76 * k), (.08 * k, 1.16 * k)], red if age == 3 else h("d8a040"), 12); sc.turn(x + cx * k, y, [(.084 * k, 1.16 * k), (.084 * k, 1.25 * k), (0, 1.25 * k)], h("2a2a2c"), 12)
        for mx in (.55, -.92): sc.cyl(x + mx * k, y, .02 * k, .4 * k, .85 * k, h("c8a860"))
        box(.62, 0, .36, .26, .44, .07, h("6a5a48"))
    else:
        box(-.88, 0, .24, .46, .42, .62, WHITE, h("e8e8e4"), FLOORS); box(-.88, 0, .30, .52, .98, .07, WHITE); box(-1.02, 0, .10, .14, 1.04, .22, h("c0503a")); rng = random.Random(int(x * 100) + 7)
        for i in range(6):
            for j in range(3):
                for l in range(rng.choice([1, 2, 2, 3])): box(-.60 + i * .255, (j - 1) * .17, .235, .155, .42 + l * .14, .135, vary(rng, rng.choice([h("b0503a"), h("3f6f8f"), h("c9a24b"), h("5f7f5a"), h("d8d4c8")]), .06), None, TILES)

def pier(sc, x0, y0, x1, y1, w, z=.24, col=None):                    # planks on piles, over the water
    col = col or h("a07c50"); L0 = math.hypot(x1 - x0, y1 - y0); n = max(3, int(L0 / .17)); ux, uy = (x1 - x0) / L0, (y1 - y0) / L0; rng = random.Random(int(x0 * 90 + y1 * 70)); rot = math.atan2(uy, ux)
    for i in range(n): t = (i + .5) * L0 / n; sc.prism(x0 + ux * t, y0 + uy * t, L0 / n * .90, w * rng.uniform(.97, 1.05), z - .05, .05, vary(rng, col, .12), None, rot)
    for i in range(0, n + 1, 4):
        for s in (-1, 1): t = i * L0 / n; sc.cyl(x0 + ux * t - uy * s * w * .46, y0 + uy * t + ux * s * w * .46, .045, 0, z + .09, h("5e452e"))

def goods(sc, rng, x, y, z, n, sp=.5):                               # crates, barrels and sacks
    for _ in range(n):
        a, b = x + rng.uniform(-sp, sp), y + rng.uniform(-.14, .14); q = rng.random()
        if q < .45: sc.prism(a, b, .17, .15, z, .15, vary(rng, h("b48a55")), None, rng.uniform(-.4, .4), TILES)
        elif q < .8: sc.turn(a, b, [(.06, z), (.078, z + .09), (.06, z + .18), (0, z + .18)], vary(rng, h("8a5a34")), 10)
        else: sc.dome(a, b, .09, z, vary(rng, h("d8c8a0")), .9)

def port(age, st):
    rng = random.Random(f"p{age}{st}"); sc = Scene(); new = age >= 3; quay = h("b5a688") if st not in ("turan", "arab", "africa") else h("c8a878"); z = .26
    if new: quay = h("a9a69e")
    sc.prism(0, -1.62, 5.1, 1.15, 0, z, quay, tuple(v * .93 for v in quay), 0, MASON)
    if new: sc.prism(-1.35, -.35, .74, 1.7, 0, z, quay, tuple(v * .93 for v in quay), 0, MASON)
    else: pier(sc, -1.35, -1.05, -1.35, 1.25, .46); pier(sc, 1.35, -1.05, 1.35, .55, .42)
    s2 = st if st != "steppe" else "rus"; up = Scene(); age3 = min(age, 3)
    for hx, w, hh in ((-2.0, .95, .62), (-.95, 1.0, .76), (.05, .9, .58), (.95, .9, .70))[:4 if not new else 2]: house(up, rng, hx, -1.80, w, .68, hh, age3, s2)
    if new: up.prism(.55, -1.86, 1.7, .55, 0, .46, h("b9a88c") if age < 5 else h("c9ccca"), None, 0, WALL); up.gable(.55, -1.86, 1.7, .55, .46, .24, h("7a5a48") if age < 5 else h("7f8f98"), 0, h("b9a88c"))
    if new:                                                      # the crane that lifts the cargo: a gantry on four legs, its arm over the water
        for cx in ((-.25, 1.15) if age == 5 else (.75,)):
            c = h("d0902c") if age < 5 else h("e0e2dc"); R = .30; top = 1.55
            for a in (-R, R):
                for b in (-1.32, -.80): up.prism(cx + a, b, .065, .065, 0, top, c)
                up.prism(cx + a, -1.06, .05, .6, .55, .05, c)
            up.prism(cx, -1.06, .74, .62, top, .09, c); up.prism(cx, -.62, .10, 2.3, top + .09, .10, c); up.prism(cx, -1.10, .07, .07, top, .75, c); up.prism(cx, -1.05, .26, .24, top + .10, .22, WHITE)
            for e in (.48, -1.66): a, b = (cx, -1.10, top + .74), (cx, e, top + .2); up.quad((a[0] - .022, a[1], a[2]), (a[0] + .022, a[1], a[2]), (b[0] + .022, b[1], b[2]), (b[0] - .022, b[1], b[2]), h("55514a"))
            up.prism(cx, .25, .018, .018, .62, top - .5, h("33312e")); up.prism(cx, .25, .24, .17, .48, .15, h("3f6f8f") if age == 5 else h("b48a55"))
    else:                                                        # a wooden treadwheel crane and a light
        up.prism(.52, -1.22, .10, .10, 0, .95, WOOD); up.quad((.49, -1.25, .85), (.55, -1.25, .85), (1.02, -.55, 1.30), (.96, -.55, 1.30), h("8a6238")); up.prism(.99, -.56, .016, .016, .55, .72, h("3a2c20")); up.prism(.99, -.56, .16, .14, .44, .14, h("b48a55"))
    lx = 2.25; white = {"turan": BAKED, "africa": BAKED, "india": SANDS}.get(st, h("e6ddca") if age > 1 or st == "arab" else STONE); cap = {"turan": TURQ, "china": GREY, "japan": GREY, "arab": h("5f8f8a")}.get(st, h("b0503a"))
    if st in ("woods", "isles"): [up.prism(lx + a, -1.62 + b, .06, .06, 0, 1.0, WOOD) for a in (-.16, .16) for b in (-.14, .14)]; up.prism(lx, -1.62, .50, .42, 1.0, .06, h("8a6238")); up.turn(lx, -1.62, [(.12, 1.06), (.05, 1.28), (0, 1.34)], h("ffb04a"), 8)          # a fire on a platform
    else:
        up.turn(lx, -1.62, [(.30, 0), (.27, .28), (.235, .30), (.17, 1.55), (.235, 1.58), (.235, 1.66), (.13, 1.66)], white, 16, MASON); up.turn(lx, -1.62, [(.12, 1.66), (.12, 1.90)], h("ffd98a"), 12); up.turn(lx, -1.62, [(.19, 1.88), (.10, 2.04), (0, 2.16)], cap, 14)
    if new: up.turn(lx, -1.62, [(.222, .55), (.196, .92)], h("b0503a"), 16)
    goods(up, rng, -1.0, -1.28, 0, 5); goods(up, rng, 1.4, -1.28, 0, 4, .35)
    for a, b, c, cl, gl, m in up.t: q = np.array([0, 0, z]); sc.t.append((a + q, b + q, c + q, cl, gl, m))
    ship(sc, .10, .20, 1.12 if age < 5 else 1.22, age, st)
    if age < 3: ship(sc, 2.45, .72, .66, min(age, 1), st); rowboat(sc, -2.05, .55, .5, h("8a5a34")); rowboat(sc, -2.15, 1.10, .46, h("6f8a86"))
    else: ship(sc, 2.3, 1.02, .62, 3, st); rowboat(sc, -2.3, .55, .5, h("c8c4b8"))
    return render(sc, 12.4)

def rowboat(sc, x, y, k, col):
    P = [(x + a * k, y + b * k) for a, b in ((-.9, -.18), (-.9, .18), (-.2, .36), (.5, .27), (.98, 0), (.5, -.27), (-.2, -.36))]; c = (x, y); n = len(P)
    for i in range(n):
        a, b = P[i], P[(i + 1) % n]; l = lambda p, f: (c[0] + (p[0] - c[0]) * f, c[1] + (p[1] - c[1]) * f); sc.quad((*l(a, .74), 0), (*l(b, .74), 0), (*b, .30 * k), (*a, .30 * k), col); sc.quad((*a, .30 * k), (*b, .30 * k), (*l(b, .84), .30 * k), (*l(a, .84), .30 * k), h("d0aa74")); sc.tri((*l(a, .84), .12 * k), (*l(b, .84), .12 * k), (*c, .12 * k), h("6a4a2e"))
    for s in (-.3, .25): sc.prism(x + s * k, y, .12 * k, .52 * k, .20 * k, .03 * k, h("c09a66"))

def work_model(age, st):
    rng = random.Random(f"w{age}{st}"); sc = Scene(); s2 = st if st != "steppe" else "rus"
    if age < 3:                                                  # a yard of craftsmen: a long house, a furnace, an open forge, a saw pit, a cart
        brick = BAKED if st in ("turan", "arab", "africa", "india") else BRICK if age else MUD; roof = {"turan": h("b58a58"), "arab": h("c0a070"), "africa": THATCH, "mesoam": THATCH, "seasia": THATCH, "woods": h("7a5c3e"), "isles": THATCH, "china": GREY, "japan": h("5a5f66"), "rus": h("6d5a48"), "steppe": h("6d5a48")}.get(st, TILE if age else THATCH); rm = THATCHED if roof == THATCH else TILES
        house(sc, rng, -1.45, -.75, 1.75, 1.05, .82, age, s2); house(sc, rng, 1.75, -.85, 1.15, .90, .66, age, s2)
        sc.taper(.28, -.80, .74, .70, 0, .72, .62, brick, 0, MASON); sc.turn(.28, -.80, [(.22, .70), (.15, 1.95), (.20, 1.98), (.20, 2.08), (.0, 2.08)] if st not in ("woods", "isles") else [(.24, .70), (.13, .92), (.0, .92)], brick, 14, MASON); sc.arch(.28, -.38, .32, 0, .36, h("2a1a14")); sc.arch(.28, -.37, .20, .02, .22, h("ff9a3c")); sc.t[-5:] = [(*t[:4], .25, 0) for t in sc.t[-5:]]          # the fire in its mouth
        for a in (-1.55, -.45):
            for b in (.28, .98): sc.cyl(a, b, .05, 0, .62 if b < .5 else .50, WOOD)
        sc.quad((-1.72, 1.08, .48), (-.28, 1.08, .48), (-.28, .16, .70), (-1.72, .16, .70), roof, 0, rm); sc.quad((-1.72, 1.08, .44), (-.28, 1.08, .44), (-.28, 1.08, .49), (-1.72, 1.08, .49), WOOD)
        sc.prism(-1.0, .68, .22, .16, 0, .16, WOOD); sc.prism(-1.0, .68, .30, .12, .16, .08, h("4a4d52"))
        for l, n in ((0, 5), (1, 4), (2, 3)):                         # logs, piled
            for i in range(n): y = .35 + (i + l * .5) * .17; sc.prism(1.25, y, .95, .13, l * .14, .13, vary(rng, h("94683e"), .10)); sc.prism(1.73, y, .015, .11, l * .14 + .01, .11, h("d8b480"))
        cx, cy = 2.25, .75; sc.prism(cx, cy, .62, .38, .17, .16, h("9a7044"), h("6a4a2e"), 0, TILES); goods(sc, rng, cx, cy, .28, 4, .2)
        for s in (-1, 1): sc.quad((cx - .17, cy + s * .22, .17), (cx, cy + s * .22, 0), (cx + .17, cy + s * .22, .17), (cx, cy + s * .22, .34), h("5a3e28")); sc.quad((cx - .12, cy + s * .225, .05), (cx + .12, cy + s * .225, .05), (cx + .12, cy + s * .225, .29), (cx - .12, cy + s * .225, .29), h("7a5636"))
        goods(sc, rng, -2.25, .75, 0, 7, .30); goods(sc, rng, .2, .85, 0, 5, .30); garden(sc, rng, -2.75, -.25, 1.0, st)
        return sc
    wall = BRICK if age == 3 else h("b0705a") if age == 4 else h("c6cac8"); n = 4; w = .84                                      # the works: a hall with a saw-tooth roof of glass, chimneys, a yard with its railway
    sc.prism(-.95, -.45, n * w, 1.45, 0, .78, wall, None, 0, WALL if age < 5 else FLOORS); glass = h("bfe0ea") if age == 5 else h("a8c4cc")
    for i in range(n):
        x0 = -.95 - n * w / 2 + i * w; x1 = x0 + w; a, b = .30, -1.20; sc.quad((x0, a, .78), (x0, b, .78), (x0, b, 1.20), (x0, a, 1.20), glass, .05); sc.quad((x0, a, 1.20), (x0, b, 1.20), (x1, b, .78), (x1, a, .78), SLATE if age < 5 else h("7f8f98"), 0, TILES)
        sc.tri((x0, a, .78), (x1, a, .78), (x0, a, 1.20), wall)
        for j in range(3): yy = b + (a - b) * (j + .5) / 3; sc.prism(x0 + .01, yy, .02, .03, .78, .42, h("4a4d52"))
    sc.prism(-.95, .31, .62, .05, 0, .50, h("3a3f45")); sc.prism(-.95, .33, .78, .10, .50, .05, h("d8d4c8"))
    sc.prism(1.35, -.70, 1.05, .95, 0, 1.05, wall if age < 5 else h("dfe2de"), h("8c8a86"), 0, FLOORS if age > 3 else WALL); sc.prism(1.35, -.70, 1.13, 1.03, 1.05, .07, h("d8d0bc") if age < 5 else WHITE)
    def stack(x, y, k, c):
        sc.turn(x, y, [(.21 * k, 0), (.19 * k, .30), (.12 * k, 2.35 * k), (.16 * k, 2.40 * k), (.16 * k, 2.52 * k)], c, 16, MASON); sc.turn(x, y, [(.16 * k, 2.52 * k), (.10 * k, 2.52 * k), (.10 * k, 2.42 * k), (0, 2.42 * k)], h("26231f"), 16)
        if age > 3: sc.turn(x, y, [(.148 * k, 1.75 * k), (.136 * k, 2.02 * k)], h("c0402f"), 16); sc.turn(x, y, [(.16 * k, 1.48 * k), (.149 * k, 1.75 * k)], WHITE, 16)
    if age < 5: stack(-2.2, -1.35, 1.0, BRICK if age == 3 else h("c8b8a4")); stack(-1.45, -1.40, .90, BRICK if age == 3 else h("c8b8a4"))
    if age == 3: stack(.35, -1.35, .80, BRICK)
    if age >= 4: sc.turn(2.45, -.85, [(.56, 0), (.44, .45), (.37, .90), (.40, 1.30), (.35, 1.30), (.33, 1.1), (0, 1.1)], h("dcdad2"), 22)
    if age == 5:
        for i in range(3):
            for j in range(2): x, y = 1.0 + i * .36, -.92 + j * .40; sc.quad((x - .15, y + .14, 1.14), (x + .15, y + .14, 1.14), (x + .15, y - .14, 1.30), (x - .15, y - .14, 1.30), h("2f4f7a"))
    for x in (1.15, 1.62, 2.09): sc.cyl(x, .20, .19, 0, .46, h("cfd2cf") if age > 3 else h("8a8f92"), MASON); sc.dome(x, .20, .19, .46, h("e0e2de") if age > 3 else h("9aa0a2"), .35)
    for y in (.82, 1.02): sc.prism(0, y, 5.0, .03, .02, .05, h("6a6e74"))
    for i in range(20): sc.prism(-2.4 + i * .253, .92, .07, .36, .02, .025, h("5a442f"))
    if age == 3:                                                 # an engine with its wagons, or the lorries of a later day
        sc.prism(1.55, .92, .55, .20, .12, .06, h("2a2c30")); sc.t += lying(1.50, .92, .11, .27, .44, h("2f4a3a")); sc.prism(1.90, .92, .20, .24, .14, .32, h("2f4a3a"), h("8a3b30")); sc.cyl(1.36, .92, .04, .34, .20, h("26262a"))
    else: sc.prism(1.60, .92, .62, .22, .12, .24, h("d0902c") if age == 4 else h("3f6f8f")); sc.prism(1.98, .92, .10, .22, .12, .18, h("3a3f45"))
    for i in range(3): x = .85 - i * .62; c = [h("7a4a34"), h("5a5f66"), h("7a4a34")][i]; sc.prism(x, .92, .52, .24, .12, .17, c, h("2a2826") if i < 2 else h("b48a55"), 0, TILES); [sc.cyl(x + q, 1.02, .05, .03, .07, h("26262a")) for q in (-.16, .16)]
    for i in range(26): a = rng.uniform(0, 6.3); r = .34 * rng.random() ** .6; sc.dome(-2.25 + r * 1.2 * math.cos(a), .48 + r * .7 * math.sin(a), .12, max(0, .20 * (1 - r / .34)), vary(rng, h("3a3632") if age < 5 else h("b09a78"), .2), .9)
    garden(sc, rng, 2.75, .25, 1.0, st); garden(sc, rng, -2.75, -.5, .9, st)
    return sc

def lying(x, y, r, z, l, col, n=12):                             # a drum on its side, along x
    s = Scene(); P = [(y + r * math.cos(2 * math.pi * i / n), z + r * math.sin(2 * math.pi * i / n)) for i in range(n)]
    for i in range(n): a, b = P[i], P[(i + 1) % n]; s.quad((x - l / 2, *a), (x + l / 2, *a), (x + l / 2, *b), (x - l / 2, *b), col); s.tri((x + l / 2, *a), (x + l / 2, *b), (x + l / 2, y, z), col); s.tri((x - l / 2, *a), (x - l / 2, *b), (x - l / 2, y, z), col)
    return s.t

def work(age, st): return render(work_model(age, st), 13.0, (3.3, 2.5, EARTHS[st]), 3)

def farm(age, st):
    rng = random.Random(f"a{age}{st}"); sc = Scene(); wet = st in ("china", "japan", "seasia"); dry = st in ("arab", "turan", "africa", "mesoam", "woods"); s2 = st if st != "steppe" else "rus"
    if st == "steppe" and age < 3:                                # herds, not fields
        for x, y, r in ((-1.5, -.85, .56), (-.1, -1.15, .50), (1.0, -.75, .44)): yurt(sc, rng, x, y, r)
        for i in range(9): a = i * .36 - .1; sc.cyl(1.75 + .78 * math.cos(a * 2), .35 + .55 * math.sin(a * 2), .03, 0, .24, WOOD)
        for i in range(20):
            x, y = rng.uniform(-2.5, 2.5), rng.uniform(-.1, 1.7); s = rng.choice([-1, 1]); q = rng.random()
            if q < .7: c = vary(rng, rng.choice([WHITE, h("d8cdb4"), h("e4dcc8"), h("5a4636")])); sc.dome(x, y, .115, .07, c, .95); sc.dome(x + .07 * s, y, .085, .08, c, 1.0); sc.prism(x + .17 * s, y, .075, .06, .12, .08, h("3c2e26")); [sc.prism(x + a, y + b, .022, .022, 0, .10, h("3c2e26")) for a in (-.05, .09) for b in (-.04, .05)]
            else: c = vary(rng, rng.choice([h("7a4a2c"), h("4a3426"), h("b08a5c")])); sc.prism(x, y, .32, .11, .20, .15, c); sc.quad((x + .12 * s, y - .03, .30), (x + .18 * s, y + .03, .30), (x + .28 * s, y + .03, .52), (x + .22 * s, y - .03, .52), c); sc.prism(x + .30 * s, y, .13, .06, .46, .07, c); [sc.prism(x + a, y + b, .03, .03, 0, .21, c) for a in (-.13, .13) for b in (-.035, .035)]
        return render(sc, 13.0)
    def at(f, u, v): (x, y, w, d, r) = f; a, b = (u - .5) * w, (v - .5) * d; return x + a * math.cos(r) - b * math.sin(r), y + a * math.sin(r) + b * math.cos(r)
    def soil(f, c, z=.03): sc.prism(f[0], f[1], f[2], f[3], 0, z, tuple(v * .8 for v in c), c, f[4])
    def corn(f, c, cut=0.0):                                      # ripe grain: ragged rows that wave, part of it already reaped and standing in stooks
        soil(f, tuple(v * .72 for v in c)); n, m = int(f[2] / .115), int(f[3] / .15)
        for i in range(n):
            for j in range(m):
                u, v = (i + .5) / n, (j + .5) / m; x, y = at(f, u, v)
                if u < cut:
                    if i % 3 == 1 and j % 3 == 1: sc.cone(x, y, .10, .03, .26, vary(rng, h("dcb860"), .05))
                    continue
                hh = .17 + .035 * math.sin(i * .9 + j * .6) + rng.uniform(-.015, .015); sc.prism(x, y, f[2] / n * .80, f[3] / m * 1.02, .02, hh, tuple(q * .80 for q in c), vary(rng, c, .07), f[4])
    def rows(f, c, n, r=.065):                                       # beds of green with the dark earth between
        soil(f, h("6e5238")); m = int(f[2] / .17)
        for j in range(n):
            for i in range(m): x, y = at(f, (i + .5) / m, (j + .5) / n); sc.dome(x, y, r * rng.uniform(.9, 1.2), .03, vary(rng, c, .10), 1.15)
    def orchard(f, c, n, m, fruit=None):
        soil(f, h("7f8a4a"))
        for i in range(n):
            for j in range(m):
                x, y = at(f, (i + .5) / n, (j + .5) / m); sc.prism(x, y, .05, .05, 0, .18, WOOD); sc.dome(x, y, .165, .14, vary(rng, c, .1), 1.15); sc.dome(x + .05, y + .05, .12, .16, tuple(min(1, q * 1.12) for q in c), 1.1)
                if fruit: [sc.dome(x + .13 * math.cos(a), y + .13 * math.sin(a), .03, .24, fruit) for a in (.8, 1.9, 2.8)]
    def paddy(f, c, grown):
        bank = h("8a7648"); soil(f, bank, .09); x, y, w, d, r = f; sc.prism(x, y, w - .14, d - .14, .03, .065, bank, h("6f9aa0"), r); n, m = int(w / .17), int(d / .17)
        if grown:
            for i in range(n):
                for j in range(m): a, b = at(f, .06 + .88 * (i + .5) / n, .06 + .88 * (j + .5) / m); sc.cone(a, b, .05, .09, .13, vary(rng, c, .1))
    def fence(x0, y0, x1, y1):
        n = max(2, int(math.hypot(x1 - x0, y1 - y0) / .30)); P = [(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n) for i in range(n + 1)]
        for a in P: sc.prism(*a, .035, .035, 0, .20, h("7a5a3c"))
        for a, b in zip(P, P[1:]): [sc.quad((*a, z), (*b, z), (*b, z + .03), (*a, z + .03), h("94714a")) for z in (.08, .15)]
    A, B, C = (-1.55, .78, 2.15, 1.45, .07), (1.12, 1.02, 2.5, 1.10, -.05), (1.95, -.45, 1.75, 1.15, -.10)
    if wet: paddy(A, h("86b04c"), True); paddy(B, h("9ab852"), True); paddy(C, h("86b04c"), False)
    else:
        corn(A, h("d8ae48") if not dry else h("cfa24a"), .30); rows(B, h("6f9440") if st != "mesoam" else h("7f9a3c"), 6)
        {"med": lambda: orchard(C, h("7d8c5a"), 4, 3), "turan": lambda: orchard(C, h("5f8240"), 4, 3, h("d88a3c")), "arab": lambda: orchard(C, h("5f8240"), 4, 3, h("d88a3c")), "europe": lambda: orchard(C, h("5f8240"), 4, 3, h("c0402f"))}.get(st, lambda: corn(C, h("b8a040")))()
    yd = h("b09468"); sc.prism(-.55, -1.05, 2.9, 1.0, 0, .02, yd, yd, .03)                                              # the yard, with its houses and ricks
    house(sc, rng, -.95, -1.15, 1.25, .85, .68, min(age, 3), s2); house(sc, rng, .22, -1.28, .85, .70, .50, min(age, 3), s2)
    if not wet: fence(-2.62, .02, -.52, .16); fence(.05, -.62, .98, -.68)
    for x, y, r in ((-1.75, -.62, .22), (.78, -.95, .18)): sc.turn(x, y, [(r * .82, 0), (r, r * .9), (r * .55, r * 1.8), (0, r * 2.2)], vary(rng, h("d0aa54"), .05), 12, THATCHED)
    for x, y, k in ((-2.75, -.35, 1.15), (.98, -1.45, 1.05), (-.15, -.35, .8), (2.85, .28, .9)): garden(sc, rng, x, y, k, st)
    if 1 <= age < 4 and st in ("europe", "med"):                 # the windmill: a tower, a cap that turns, four latticed sails
        mx, my = -2.35, -1.15; sc.turn(mx, my, [(.44, 0), (.30, 1.25)], h("e2d8c4"), 16, MASON); sc.turn(mx, my, [(.36, 1.25), (.27, 1.48), (0, 1.66)], h("7a4a34") if st == "europe" else TILE, 16); sc.prism(mx, my + .36, .05, .22, 1.32, .05, WOOD)
        for a in np.arange(.45, 6.6, math.pi / 2):
            ca, sa = math.cos(a), math.sin(a); Q = lambda u, v, e=0.0: (mx + u * ca - v * sa, my + .48 + e, 1.35 + u * sa + v * ca); sc.quad(Q(0, -.022), Q(1.06, -.022), Q(1.06, .022), Q(0, .022), h("6a4a2e")); sc.quad(Q(.24, .022, -.01), Q(1.04, .022, -.01), Q(1.04, .24, -.01), Q(.24, .24, -.01), h("ece2cc"), .05)
            for u in (.24, .44, .64, .84, 1.02): sc.quad(Q(u, .02, .01), Q(u + .022, .02, .01), Q(u + .022, .24, .01), Q(u, .24, .01), h("8a6238"))
    if age >= 4:
        for x, k in ((-2.30, 1.0), (-1.90, .82)): sc.cyl(x, -1.25, .24 * k, 0, 1.25 * k, h("c4c8c8"), MASON); sc.dome(x, -1.25, .24 * k, 1.25 * k, h("dfe3e3"), .7)
        if wet: return render(sc, 12.6)
        x, y = A[0] - .25, A[1] - .1; sc.prism(x, y, .34, .20, .14, .14, h("b8402c")); sc.prism(x - .10, y, .14, .18, .28, .15, h("2f3a40"), h("b8402c")); [sc.prism(x + a, y + b, r, .05, 0, r, h("26262a")) for a, r in ((-.11, .22), (.13, .14)) for b in (-.12, .12)]
    return render(sc, 12.6)

def cell(c, age, st):
    if age >= 3 and st in ("woods", "isles"): st = "europe"      # by then the towns there are the settlers' (the game does not ask for these)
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
