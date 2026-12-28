#!/usr/bin/env python3
"""Draws the towns on the map: godot/data/towns.webp, an atlas of small 3-D models lit from the north-west like the hills.
Columns: five sizes of town, fort, great fort, harbour, workshop, farm. Rows: ages (ancient, medieval, early modern, industrial, modern) x building traditions (west, middle, east); see ROWS.
Usage: python3 tools/gen_towns.py            (needs numpy and Pillow; everything here is made by this script, no outside pictures)"""
import math, os, random
import numpy as np
from PIL import Image, ImageFilter

CW, CH, SS = 176, 132, 4                  # one cell, and how much finer it is drawn before it is made smaller
EL = math.radians(38)                    # how far the eye looks down
COLS = ["t1", "t2", "t3", "t4", "t5", "fort1", "fort2", "port", "work", "farm"]
ROWS = [(a, r) for a in range(4) for r in ("west", "middle", "east")] + [(4, "west")]
L = np.array([-0.55, -0.35, 0.76]); L = L / np.linalg.norm(L)          # toward the light: x right, y toward the eye, z up

class Scene:
    def __init__(s): s.t = []
    def tri(s, a, b, c, col, glow=0.0): s.t.append((np.array(a, float), np.array(b, float), np.array(c, float), np.array(col, float), glow))
    def quad(s, a, b, c, d, col, glow=0.0): s.tri(a, b, c, col, glow); s.tri(a, c, d, col, glow)
    def prism(s, cx, cy, w, d, z0, h, col, top=None, rot=0.0):
        p = corners(cx, cy, w, d, rot); top = top or col
        for i in range(4):
            a, b = p[i], p[(i + 1) % 4]
            s.quad((*a, z0), (*b, z0), (*b, z0 + h), (*a, z0 + h), col)
        s.quad(*[(*q, z0 + h) for q in p], top)
    def gable(s, cx, cy, w, d, z0, h, col, rot=0.0, wall=None, over=0.06):
        p = corners(cx, cy, w * (1 + over), d * (1 + over * 2), rot)
        m0 = ((p[0][0] + p[3][0]) / 2, (p[0][1] + p[3][1]) / 2, z0 + h); m1 = ((p[1][0] + p[2][0]) / 2, (p[1][1] + p[2][1]) / 2, z0 + h)
        s.quad((*p[0], z0), (*p[1], z0), m1, m0, col); s.quad((*p[2], z0), (*p[3], z0), m0, m1, col)
        s.tri((*p[3], z0), (*p[0], z0), m0, wall or col); s.tri((*p[1], z0), (*p[2], z0), m1, wall or col)
    def hip(s, cx, cy, w, d, z0, h, col, rot=0.0, over=0.12, flat=0.0):
        p = corners(cx, cy, w * (1 + over), d * (1 + over), rot); q = corners(cx, cy, w * max(flat, 0.45 if w > d * 1.2 else 0.0), d * flat, rot)
        for i in range(4):
            a, b = p[i], p[(i + 1) % 4]; c, e = q[(i + 1) % 4], q[i]
            s.quad((*a, z0), (*b, z0), (*c, z0 + h), (*e, z0 + h), col)
        if flat > 0: s.quad(*[(*v, z0 + h) for v in q], col)
    def turn(s, cx, cy, prof, col, n=14):                  # a body of revolution: [(radius, z), ...]
        for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
            for i in range(n):
                a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
                P = lambda r, t, z: (cx + r * math.cos(t), cy + r * math.sin(t), z)
                s.quad(P(r0, a, z0), P(r0, b, z0), P(r1, b, z1), P(r1, a, z1), col)
    def cyl(s, cx, cy, r, z0, h, col): s.turn(cx, cy, [(r, z0), (r, z0 + h), (0, z0 + h)], col)
    def cone(s, cx, cy, r, z0, h, col): s.turn(cx, cy, [(r, z0), (0, z0 + h)], col)
    def dome(s, cx, cy, r, z0, col, k=1.0): s.turn(cx, cy, [(r * math.cos(t), z0 + r * k * math.sin(t)) for t in np.linspace(0, math.pi / 2, 7)], col, 16)

def corners(cx, cy, w, d, rot):
    c, s = math.cos(rot), math.sin(rot)
    return [(cx + x * c - y * s, cy + x * s + y * c) for x, y in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))]

def render(sc, scale):
    W, H = CW * SS, CH * SS
    col = np.zeros((H, W, 3), np.float32); zb = np.full((H, W), -1e9, np.float32); shade = np.zeros((H, W), bool)
    ox, oy = W / 2, H * 0.80; k = scale * SS * CW / 128; se, ce = math.sin(EL), math.cos(EL)
    pr = lambda p: (ox + p[0] * k, oy + p[1] * k * se - p[2] * k * ce, p[1] * ce + p[2] * se)
    def fill(P, put):
        (x0, y0, z0), (x1, y1, z1), (x2, y2, z2) = P
        ar = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(ar) < 1e-6: return
        xa, xb = max(0, int(min(x0, x1, x2))), min(W - 1, int(max(x0, x1, x2)) + 1); ya, yb = max(0, int(min(y0, y1, y2))), min(H - 1, int(max(y0, y1, y2)) + 1)
        if xa > xb or ya > yb: return
        X, Y = np.meshgrid(np.arange(xa, xb + 1) + 0.5, np.arange(ya, yb + 1) + 0.5)
        u = ((x1 - X) * (y2 - Y) - (x2 - X) * (y1 - Y)) / ar; v = ((x2 - X) * (y0 - Y) - (x0 - X) * (y2 - Y)) / ar; w = 1 - u - v
        put((slice(ya, yb + 1), slice(xa, xb + 1)), (u >= -1e-4) & (v >= -1e-4) & (w >= -1e-4), u * z0 + v * z1 + w * z2)
    for a, b, c, cl, glow in sc.t:                         # what falls on the ground from each piece
        sh = [pr((p[0] - L[0] / L[2] * p[2] * 0.8, p[1] - L[1] / L[2] * p[2] * 0.8, 0.0)) for p in (a, b, c)]
        def put(sl, ins, z): shade[sl] |= ins
        fill(sh, put)
    for a, b, c, cl, glow in sc.t:
        n = np.cross(b - a, c - a); ln = np.linalg.norm(n)
        if ln < 1e-9: continue
        n = n / ln
        eye = np.array([0, ce, se])
        if n @ eye < 0: n = -n
        lit = 0.50 + 0.62 * max(0.0, float(n @ L)) + 0.10 * max(0.0, float(n[2]))
        tint = np.array([1.05, 1.0, 0.92]) * lit + np.array([0.02, 0.03, 0.07]) * (1.1 - lit)
        cc = np.clip(cl * tint + glow, 0, 1)
        def put(sl, ins, z):
            m = ins & (z > zb[sl]); zb[sl] = np.where(m, z, zb[sl]); col[sl] = np.where(m[..., None], cc, col[sl])
        fill([pr(a), pr(b), pr(c)], put)
    solid = zb > -1e8
    up = zb[np.clip(np.arange(H) + SS, 0, H - 1)]                              # a little darkness where walls meet the ground
    a = Image.fromarray((solid * 255).astype(np.uint8)); size = (CW, CH)
    rgb = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8))
    # the colour runs past the edge so that making it smaller does not pull in black
    rgbp = np.asarray(rgb, np.float32) * solid[..., None]
    def small(arr): return np.asarray(Image.fromarray(arr.astype(np.float32)).resize(size, Image.BOX), np.float32)
    al = small(solid.astype(np.float32)); c3 = np.stack([small(rgbp[..., i]) for i in range(3)], -1) / np.maximum(al, 1e-3)[..., None]
    rim = np.asarray(Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * SS + 1)).filter(ImageFilter.GaussianBlur(SS * 0.5)), np.float32) / 255
    sh = np.asarray(Image.fromarray((shade * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(SS * 0.7)), np.float32) / 255 * 0.42
    under = 1 - (1 - small(rim) * 0.78) * (1 - small(sh))
    ink = np.array([14, 13, 16], np.float32)
    A = al + under * (1 - al)
    C = (c3 * al[..., None] + ink * (under * (1 - al))[..., None]) / np.maximum(A, 1e-3)[..., None]
    return np.dstack([np.clip(C, 0, 255), A * 255]).astype(np.uint8)

def h(x): return tuple(int(x[i:i + 2], 16) / 255 for i in (0, 2, 4))
STONE, MUD, PLASTER, BRICK = h("b9ab90"), h("c9a877"), h("e0d3b6"), h("a5684c")
TILE, SLATE, THATCH, JADE, GREY = h("b4573a"), h("5d6a78"), h("a88a4e"), h("4f7f74"), h("5a5550")
GOLD, WHITE, WOOD, GLASS = h("e0b860"), h("ece5d6"), h("7a5a3c"), h("7fa4b8")

def vary(rng, c, k=0.09): f = 1 + rng.uniform(-k, k); return tuple(min(1, x * f) for x in c)

def house(sc, rng, x, y, w, d, hh, age, reg):
    rot = rng.uniform(-0.22, 0.22) + (0 if rng.random() < 0.6 else math.pi / 2)
    if age == 4:
        if hh > 2.0: tower(sc, rng, x, y, w, hh); return
        c = vary(rng, rng.choice([PLASTER, WHITE, h("c8bda8"), h("b7836a")])); sc.prism(x, y, w, d, 0, hh, c, vary(rng, h("8c8a86")), rot * 0.3); return
    if reg == "middle" or (age == 0 and reg != "east"):
        if age == 0 and reg == "west" and rng.random() < 0.6: sc.prism(x, y, w, d, 0, hh * 0.8, vary(rng, PLASTER), None, rot); sc.gable(x, y, w, d, hh * 0.8, hh * 0.35, vary(rng, TILE), rot, PLASTER); return
        c = vary(rng, rng.choice([MUD, PLASTER, h("d6bd92")])); sc.prism(x, y, w, d, 0, hh, c, vary(rng, h("dcc59a")), rot)
        if rng.random() < 0.3: sc.prism(x + w * 0.1, y - d * 0.1, w * 0.45, d * 0.5, hh, hh * 0.5, c, vary(rng, h("dcc59a")), rot)
        if rng.random() < 0.12 and age > 0: sc.dome(x, y, w * 0.32, hh, vary(rng, WHITE))
        return
    if reg == "east":
        sc.prism(x, y, w, d, 0, hh * 0.75, vary(rng, rng.choice([PLASTER, h("a9764f")])), None, rot); sc.hip(x, y, w, d, hh * 0.75, hh * 0.55, vary(rng, rng.choice([GREY, h("6d6258"), JADE] if age else [THATCH, GREY])), rot, 0.34); return
    wall, roof = [(PLASTER, TILE), (PLASTER, rng.choice([THATCH, TILE, h("8c5a3c")])), (rng.choice([PLASTER, WHITE, h("d9b98a")]), rng.choice([TILE, TILE, SLATE])), (rng.choice([BRICK, h("b98a6a"), PLASTER]), rng.choice([SLATE, h("7a4a3a"), TILE]))][age]
    sc.prism(x, y, w, d, 0, hh, vary(rng, wall), None, rot); sc.gable(x, y, w, d, hh, hh * 0.8, vary(rng, roof), rot, vary(rng, wall))

def tower(sc, rng, x, y, w, hh):
    c = vary(rng, rng.choice([GLASS, h("9db4bf"), h("6f8ca3"), h("c5c0b4"), h("8d9aa0")])); n = max(3, int(hh / 0.55)); r = rng.uniform(-0.15, 0.15)
    for i in range(n):                                         # floors: a light band and a dark one
        z = hh * i / n; sc.prism(x, y, w, w, z, hh / n * 0.62, tuple(v * 0.78 for v in c), None, r); sc.prism(x, y, w * 0.99, w * 0.99, z + hh / n * 0.62, hh / n * 0.38, tuple(min(1, v * 1.18) for v in c), h("aab0b2"), r)
    if hh > 4.5: sc.prism(x, y, w * 0.55, w * 0.55, hh, hh * 0.10, c, None, r); sc.prism(x, y, w * 0.07, w * 0.07, hh * 1.1, hh * 0.17, h("d8d8d8"))

def landmark(sc, rng, x, y, k, age, reg):
    if age == 4: tower(sc, rng, x, y, 1.05 * k, 5.4 * k); return
    if reg == "east":
        n = 3 if k < 1 else 5
        for i in range(n):
            w = (1.5 - i * 0.2) * k; z = i * 0.78 * k
            sc.prism(x, y, w * 0.72, w * 0.72, z, 0.55 * k, h("a8432f")); sc.hip(x, y, w * 0.8, w * 0.8, z + 0.5 * k, 0.34 * k, JADE if age else GREY, 0, 0.4, 0.45 if i < n - 1 else 0.0)
        sc.prism(x, y, 0.08 * k, 0.08 * k, n * 0.78 * k, 0.5 * k, GOLD); return
    if reg == "middle" and age > 0:
        sc.prism(x, y, 1.7 * k, 1.5 * k, 0, 0.95 * k, PLASTER); sc.cyl(x, y, 0.62 * k, 0.95 * k, 0.25 * k, WHITE); sc.dome(x, y, 0.66 * k, 1.2 * k, h("4f97a0") if age < 3 else GOLD, 1.15)
        for sx in (-1, 1): sc.cyl(x + sx * 1.02 * k, y + 0.6 * k, 0.13 * k, 0, 2.5 * k, WHITE); sc.cyl(x + sx * 1.02 * k, y + 0.6 * k, 0.19 * k, 1.9 * k, 0.12 * k, PLASTER); sc.cone(x + sx * 1.02 * k, y + 0.6 * k, 0.16 * k, 2.5 * k, 0.42 * k, h("4f97a0"))
        return
    if age == 0:
        if reg == "middle":                                    # a stepped temple
            for i in range(4): sc.prism(x, y, (2.1 - i * 0.5) * k, (1.8 - i * 0.42) * k, i * 0.5 * k, 0.5 * k, vary(rng, MUD, 0.04), h("dcc59a"))
            return
        sc.prism(x, y, 2.0 * k, 1.4 * k, 0, 0.25 * k, WHITE)     # a temple with columns
        for i in range(5):
            for sy in (-1, 1): sc.cyl(x + (i - 2) * 0.42 * k, y + sy * 0.55 * k, 0.085 * k, 0.25 * k, 0.95 * k, WHITE)
        sc.prism(x, y, 1.2 * k, 0.7 * k, 0.25 * k, 0.95 * k, h("c9b48a")); sc.prism(x, y, 1.95 * k, 1.35 * k, 1.2 * k, 0.14 * k, WHITE); sc.gable(x, y, 1.95 * k, 1.35 * k, 1.34 * k, 0.45 * k, TILE, 0, WHITE); return
    roof = SLATE if age != 2 else h("6f8f86")
    sc.prism(x + 0.3 * k, y, 1.9 * k, 0.85 * k, 0, 1.15 * k, STONE); sc.gable(x + 0.3 * k, y, 1.9 * k, 0.85 * k, 1.15 * k, 0.75 * k, roof, 0, STONE)
    if age == 2: sc.cyl(x + 0.45 * k, y, 0.46 * k, 1.2 * k, 0.7 * k, STONE); sc.dome(x + 0.45 * k, y, 0.5 * k, 1.9 * k, roof, 1.1); sc.prism(x + 0.45 * k, y, 0.07 * k, 0.07 * k, 2.4 * k, 0.45 * k, GOLD)
    sc.prism(x - 0.85 * k, y, 0.6 * k, 0.6 * k, 0, 2.1 * k, vary(rng, STONE, 0.03)); sc.hip(x - 0.85 * k, y, 0.6 * k, 0.6 * k, 2.1 * k, (1.5 if age == 1 else 1.0) * k, roof, 0, 0.1)

def smokestack(sc, x, y, k): sc.turn(x, y, [(0.17 * k, 0), (0.11 * k, 2.6 * k), (0.14 * k, 2.6 * k), (0.14 * k, 2.75 * k), (0.0, 2.75 * k)], BRICK)

def wall_ring(sc, rx, ry, hh, col, n=9, tw=0.34):
    P = [(rx * math.cos(2 * math.pi * (i + 0.5) / n), ry * math.sin(2 * math.pi * (i + 0.5) / n)) for i in range(n)]
    for i in range(n):
        a, b = P[i], P[(i + 1) % n]; L_ = math.hypot(b[0] - a[0], b[1] - a[1]); r = math.atan2(b[1] - a[1], b[0] - a[0])
        sc.prism((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, L_, 0.16, 0, hh, col, None, r)
        m = max(2, int(L_ / 0.34))
        for j in range(m): t = (j + 0.5) / m; sc.prism(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, 0.15, 0.17, hh, 0.14, col, None, r)
        sc.cyl(a[0], a[1], tw * 0.62, 0, hh * 1.45, col)

def town_model(size, age, reg, seed="7"):
    rng = random.Random(f"{size}{age}{reg}{seed}"); sc = Scene()
    n = [5, 11, 22, 38, 60][size]; rx = [1.5, 2.3, 3.3, 4.4, 5.6][size]; ry = rx * 0.66; spots = []
    if size >= 1: landmark(sc, rng, -0.2 if size > 1 else 0.3, -ry * 0.10, [0, 0.72, 0.9, 1.1, 1.3][size], age, reg); spots.append((-0.1, -ry * 0.1, 0.95 + 0.25 * size))
    if size >= 3: landmark(sc, rng, rx * 0.52, ry * 0.18, 0.72, age, reg); spots.append((rx * 0.52, ry * 0.18, 1.2))
    if age == 3 and size >= 2:
        for i in range(size): x = -rx * 0.62 + i * 0.55; smokestack(sc, x, -ry * 0.42 + (i % 2) * 0.3, 1.0); spots.append((x, -ry * 0.42, 0.4))
    tries = 0
    while n > 0 and tries < 4000:
        tries += 1; t = rng.uniform(0, 2 * math.pi); q = math.sqrt(rng.random()); x, y = rx * q * math.cos(t), ry * q * math.sin(t)
        w = rng.uniform(0.55, 0.85)
        if any(math.hypot(x - a, (y - b) * 1.15) < c * 0.5 + w * 0.55 for a, b, c in spots): continue
        hh = rng.uniform(0.42, 0.68) * (1.0 + 0.10 * size)
        if age == 3: hh *= 1.25
        if age == 4 and size >= 1: hh = (0.5 + (1 - q) ** 1.4 * [0, 2.2, 3.6, 5.4, 7.6][size] * rng.uniform(0.55, 1.1)); w *= 0.9
        house(sc, rng, x, y, w, w * rng.uniform(0.7, 0.95), hh, age, reg); spots.append((x, y, w)); n -= 1
    if age in (0, 1) and size >= 2: wall_ring(sc, rx * 1.13, ry * 1.2, 0.5, STONE if reg != "middle" else MUD, 9 + size * 2)
    return sc
def town(size, age, reg): return render(town_model(size, age, reg), [13.0, 11.2, 9.6, 8.4, 7.3][size])

def fort_model(level, age, reg):
    rng = random.Random(f"f{level}{age}{reg}"); sc = Scene(); st = MUD if reg == "middle" else STONE; k = 1.0 + 0.25 * level
    if age <= 1:
        wall_ring(sc, 2.0 * k, 1.35 * k, 0.85, st, 6 + 2 * level, 0.55); sc.prism(0, -0.1, 1.15 * k, 1.0 * k, 0, 1.9 * k, st)
        if reg == "east": sc.hip(0, -0.1, 1.3 * k, 1.1 * k, 1.9 * k, 0.7 * k, GREY, 0, 0.35)
        else:
            for sx in (-1, 1):
                for sy in (-1, 1): sc.cyl(sx * 0.55 * k, -0.1 + sy * 0.48 * k, 0.24 * k, 0, 2.3 * k, st); (sc.cone(sx * 0.55 * k, -0.1 + sy * 0.48 * k, 0.29 * k, 2.3 * k, 0.6 * k, SLATE) if reg == "west" and age == 1 else None)
    elif age <= 3:                                             # a star fort: low, thick, pointed
        n = 5 + level; P = []
        for i in range(n * 2): a = math.pi * i / n + math.pi / 2; r = (2.7 if i % 2 == 0 else 1.55) * k; P.append((r * math.cos(a), r * 0.8 * math.sin(a)))
        for z0, z1, f, c in ((0, 0.45, 1.0, st), (0.45, 0.62, 0.86, h("7f8a5c"))):
            Q = [(x * f, y * f) for x, y in P]
            for i in range(len(Q)): a, b = Q[i], Q[(i + 1) % len(Q)]; sc.quad((*a, z0), (*b, z0), (*b, z1), (*a, z1), c); sc.tri((*a, z1), (*b, z1), (0, 0, z1), c)
        for i in range(4 + level): a = 2 * math.pi * i / (4 + level); sc.prism(1.0 * k * math.cos(a), 0.75 * k * math.sin(a), 0.7, 0.5, 0.62, 0.5, st if age == 2 else BRICK); sc.gable(1.0 * k * math.cos(a), 0.75 * k * math.sin(a), 0.7, 0.5, 1.12, 0.35, SLATE if age == 3 else TILE, 0, st)
        sc.prism(0, 0, 0.6, 0.6, 0.62, 1.2 * k, st); sc.prism(0, 0, 0.06, 0.06, 0.62 + 1.2 * k, 0.9, WOOD); sc.quad((0.03, 0, 1.4 * k + 1.0), (0.62, 0, 1.4 * k + 0.95), (0.62, 0, 1.4 * k + 0.6), (0.03, 0, 1.4 * k + 0.6), h("b03a2e"))
    else:                                                      # bunkers, a radar, a hangar
        C = h("8b9080")
        for x, y, w in ((-1.7, 0.4, 1.3), (1.5, 0.7, 1.2), (0.2, -0.9, 1.4))[:2 + level]: sc.prism(x, y, w, w * 0.8, 0, 0.5, C); sc.dome(x, y, w * 0.42, 0.5, C, 0.6); sc.prism(x + w * 0.45, y + 0.25, w * 0.7, 0.1, 0.62, 0.1, GREY)
        sc.turn(0.1, 0.5, [(0.2, 0), (0.12, 1.5)], h("c4c4bd"), 8); sc.dome(0.1, 0.5, 0.62 * k, 1.45, WHITE, 1.0)
        if level: sc.prism(-0.2, 1.5, 2.6, 0.12, 0, 0.35, STONE)
    return sc
def fort(level, age, reg): return render(fort_model(level, age, reg), 13.2 if level == 0 else 12.0)

def ship(sc, x, y, k, age, reg):
    hull = h("6b4a30") if age < 3 else h("4a4f57")
    P = [(-1.0, 0), (-0.75, 0.26), (0.6, 0.26), (1.05, 0), (0.6, -0.26), (-0.75, -0.26)]; Q = [(p[0] * 0.86, p[1] * 0.7) for p in P]
    for i in range(6):
        a, b, c, d = Q[i], Q[(i + 1) % 6], P[(i + 1) % 6], P[i]
        sc.quad((x + a[0] * k, y + a[1] * k, 0), (x + b[0] * k, y + b[1] * k, 0), (x + c[0] * k, y + c[1] * k, 0.42 * k), (x + d[0] * k, y + d[1] * k, 0.42 * k), hull); sc.tri((x + d[0] * k, y + d[1] * k, 0.42 * k), (x + c[0] * k, y + c[1] * k, 0.42 * k), (x, y, 0.42 * k), h("a3835c"))
    if age < 3:
        for mx, mh in (((0.0, 1.7),) if age < 2 else ((-0.45, 1.5), (0.05, 2.0), (0.52, 1.5))):
            sc.prism(x + mx * k, y, 0.05 * k, 0.05 * k, 0.4 * k, mh * k, WOOD); w = (0.62 if age < 2 else 0.4) * k; sail = h("e9dcc0") if reg != "east" else h("c98a58")
            for z0, z1, f in (((0.55, 1.75, 1.0),) if age < 2 else ((0.55, 1.15, 1.0), (1.22, 1.75, 0.8))): z1 = min(z1, mh + 0.2); sc.quad((x + mx * k - w * f, y + 0.12 * k, z0 * k), (x + mx * k + w * f, y + 0.12 * k, z0 * k), (x + mx * k + w * f * 0.85, y + 0.05 * k, z1 * k), (x + mx * k - w * f * 0.85, y + 0.05 * k, z1 * k), sail, 0.22)
    else:
        sc.prism(x - 0.35 * k, y, 0.6 * k, 0.34 * k, 0.42 * k, 0.4 * k, WHITE); sc.cyl(x - 0.35 * k, y, 0.11 * k, 0.8 * k, 0.5 * k, h("b0402f") if age == 3 else h("d8d8d8"))
        if age == 4:
            for i in range(3): sc.prism(x + (0.12 + i * 0.26) * k, y, 0.22 * k, 0.36 * k, 0.42 * k, 0.3 * k, [h("b0503a"), h("3f6f8f"), h("c9a24b")][i])

def port(age, reg):
    rng = random.Random(f"p{age}{reg}"); sc = Scene(); C = WOOD if age < 3 else h("8f8c86")
    sc.prism(-1.2, -0.2, 0.42, 3.0, 0, 0.18, C); sc.prism(1.0, -0.4, 0.42, 2.4, 0, 0.18, C); sc.prism(-0.1, -1.55, 4.4, 0.7, 0, 0.2, C)
    for x in (-1.7, -0.5, 0.8): house(sc, rng, x, -1.75, 0.95, 0.7, 0.62, min(age, 3), reg)
    if age >= 3: sc.prism(1.75, -1.4, 0.12, 0.12, 0, 2.1, h("c9882f")); sc.prism(1.35, -1.2, 1.5, 0.1, 2.0, 0.1, h("c9882f"), None, 0.25)
    else: sc.cyl(2.0, -1.5, 0.24, 0, 1.6, STONE); sc.cone(2.0, -1.5, 0.3, 1.6, 0.4, TILE)
    ship(sc, -0.1, 0.35, 1.05, age, reg); ship(sc, 2.0, 0.9, 0.7, age, reg)
    return render(sc, 13.0)

def work_model(age, reg):
    rng = random.Random(f"w{age}{reg}"); sc = Scene(); hh = 0.9
    if age < 3:
        house(sc, rng, -0.8, 0, 1.6, 1.15, 0.85, age, reg); house(sc, rng, 1.0, 0.3, 1.2, 0.95, 0.7, age, reg); sc.turn(0.2, -0.6, [(0.32, 0), (0.2, 1.7), (0.26, 1.7), (0.0, 1.72)], BRICK)
        for i in range(3): sc.cyl(1.9, 0.9 - i * 0.35, 0.16, 0, 0.32, WOOD)
    else:
        for i in range(3): sc.prism(-1.3 + i * 1.15, 0, 1.12, 1.7, 0, hh, BRICK if age == 3 else h("b8bcbc")); sc.gable(-1.3 + i * 1.15, 0, 1.7, 1.12, hh, 0.45, SLATE if age == 3 else h("8a9094"), math.pi / 2, h("cfe0e6"))
        for i in range(2 if age == 3 else 1): smokestack(sc, 1.9 + 0.1 * i, -0.5 + i * 0.8, 1.05)
        if age == 4: sc.turn(2.2, 0.6, [(0.62, 0), (0.42, 0.8), (0.5, 1.3)], WHITE)
    return sc
def work(age, reg): return render(work_model(age, reg), 13.5)

def farm(age, reg):
    rng = random.Random(f"a{age}{reg}"); sc = Scene()
    for i, (x, y, w, d) in enumerate(((-1.6, 0.6, 2.3, 1.5), (1.1, 0.8, 2.3, 1.4), (1.6, -0.9, 1.9, 1.2))):
        c = [h("c9a83f"), h("7f9440"), h("a88a3e")][i]
        n = 7
        for j in range(n): sc.prism(x - w / 2 + (j + 0.5) * w / n, y, w / n * 0.72, d, 0, 0.12, vary(rng, c, 0.05))
    house(sc, rng, -1.0, -1.0, 1.25, 0.9, 0.7, min(age, 3), reg); house(sc, rng, 0.2, -1.2, 0.8, 0.7, 0.5, min(age, 3), reg)
    if age >= 1 and reg == "west" and age < 4: sc.turn(-2.3, -0.9, [(0.42, 0), (0.28, 1.4), (0.0, 1.8)], PLASTER); [sc.prism(-2.3 + 0.62 * math.cos(a), -0.55, 0.16 + abs(math.cos(a)) * 0.9, 0.06, 1.35 + 0.62 * math.sin(a) - 0.05 - abs(math.sin(a)) * 0.45, 0.1 + abs(math.sin(a)) * 0.9, WHITE) for a in (0, math.pi / 2, math.pi, -math.pi / 2)]
    if age == 4: sc.cyl(-2.1, -0.9, 0.42, 0, 1.5, h("c4c8c8")); sc.dome(-2.1, -0.9, 0.42, 1.5, h("dfe3e3"), 0.6)
    return render(sc, 13.0)

def cell(c, age, reg):
    if c[0] == "t": return town(int(c[1]) - 1, age, reg)
    if c.startswith("fort"): return fort(int(c[4]) - 1, age, reg)
    return {"port": port, "work": work, "farm": farm}[c](age, reg)

def one(a): return a[0], a[1], cell(COLS[a[1]], *ROWS[a[0]])
if __name__ == "__main__":
    from multiprocessing import Pool
    out = np.zeros((CH * len(ROWS), CW * len(COLS), 4), np.uint8)
    with Pool(3) as pool:
        for r, c, im in pool.imap_unordered(one, [(r, c) for r in range(len(ROWS)) for c in range(len(COLS))]): out[r * CH:(r + 1) * CH, c * CW:(c + 1) * CW] = im
    p = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "godot/data/towns.webp")
    Image.fromarray(out).save(p, quality=90, method=6, exact=True); print(p, out.shape, os.path.getsize(p))
