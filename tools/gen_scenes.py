#!/usr/bin/env python3
"""Paints the pictures in the game's windows (events, battles, war, victory, defeat): godot/data/scenes/<kind>_<age>_<land>.webp: six ages; the land is one of the twelve ways of building (gen_towns.STYLES) for the scenes of a city (CITY), one of three (west, middle, east) for the others.
Every picture is a small 3-D scene made here: land from noise, buildings from tools/gen_towns.py, people, ships, trees; sun with shadows, haze, water that mirrors, fire and smoke; then a brush filter.
No outside pictures. Usage: python3 tools/gen_scenes.py [out dir] [name ...]     (needs numpy, scipy, Pillow; about 9 s a picture on one core, four at a time)"""
import math, os, random, sys, zlib
import numpy as np
from scipy import ndimage as ndi
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_towns as T
from gen_towns import Scene, h

W, H, SS = 896, 304, 2
WIDE = ("triumph", "ruin", "war")                        # these also fill a whole screen: painted half as large again
FOCAL = 0.80 * W                                        # a lens of about 64 degrees
V = lambda *a: np.array(a, np.float32)

# ---------------------------------------------------------------- noise
def vnoise(x, y, seed):
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64); fx, fy = x - xi, y - yi; fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    def hsh(a, b): n = (a * 374761393 + b * 668265263 + seed * 1274126177) & 0xffffffff; n = ((n ^ (n >> 13)) * 1103515245) & 0xffffffff; return ((n ^ (n >> 16)) & 0xffff) / 65535.0
    return (hsh(xi, yi) * (1 - fx) + hsh(xi + 1, yi) * fx) * (1 - fy) + (hsh(xi, yi + 1) * (1 - fx) + hsh(xi + 1, yi + 1) * fx) * fy
def fbm(x, y, seed, n=5, ridge=False):
    s = 0; a = 0.5; t = 0
    for i in range(n):
        v = vnoise(x, y, seed + i); s = s + a * ((1 - np.abs(2 * v - 1)) if ridge else v); t += a; a *= 0.5; x = x * 2.03 + 17.1; y = y * 2.03 + 9.7
    return s / t
def mix(a, b, k): return a + (b - a) * k
def sst(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ---------------------------------------------------------------- the land: a height map over x -60..60, y -120..16 (the eye looks toward -y)
GX, GY = np.meshgrid(np.linspace(-60, 60, 600), np.linspace(-120, 16, 680))
def gmap(a, x, y): return ndi.map_coordinates(a, [(y + 120) / 136 * 679, (x + 60) / 120 * 599], order=1, mode="nearest", prefilter=False)

class Pic:
    def __init__(s, name, seed):
        s.name = name; s.rng = random.Random(seed); s.seed = seed % 9973; s.sc = Scene(); s.mat = []; s.over = []       # over: painted after the light (fire, smoke, rays)
        s.eye = V(0, 13, 4.2); s.look = V(0, -12, 2.4); s.sun = V(-0.55, -0.62, 0.42); s.sunc = V(1.0, 0.86, 0.62) * 1.5; s.amb = V(0.42, 0.50, 0.62) * 0.75
        s.top = V(0.30, 0.45, 0.66); s.hor = V(0.93, 0.80, 0.60); s.fog = 0.0068; s.clouds = 0.5; s.cloudc = V(1.0, 0.93, 0.84); s.stars = 0.0; s.disc = 1.0; s.wind = 1.0
        s.ground = (h("6f7f3e"), h("8d8a4a"), h("7a6a4c")); s.snow = 9.0; s.fields = 0.0; s.water = None; s.waterc = V(0.10, 0.22, 0.28); s.alps = 1.0; s.lights = 0.0; s.expo = 1.0; s.sat = 1.0; s.tint = V(1, 1, 1)
        s.z = 0.55 * fbm(GX * 0.09, GY * 0.09, s.seed, 4) - 0.2
        far = sst(-34, -110, GY); s.z = s.z + far * s.alps * (2 + 17 * fbm(GX * 0.030, GY * 0.05, s.seed + 5, 6, True) ** 2.2 * (0.45 + 1.1 * fbm(GX * 0.018, GY * 0.0 + 3.3, s.seed + 6, 2)))
        s.z = s.z - 0.35 * sst(-18, 8, GY) * 0
    def coast(s, f):                                    # f(x, y) > 0 is land
        k = f(GX, GY) + 2.4 * (fbm(GX * 0.16, GY * 0.16, s.seed + 9, 4) - 0.5); s.z = np.where(k > 0, s.z * sst(0, 6, k) + 0.12 + 0.05 * np.minimum(k, 6), -0.6); s.water = 0.0
    def flat(s, x, y, r, z=None):                       # level ground to build on
        d = np.hypot(GX - x, GY - y); z0 = float(gmap(s.z, np.array([x]), np.array([y]))[0]) if z is None else z
        k = 1 - sst(r * 0.75, r * 1.25, d); s.z = s.z * (1 - k) + z0 * k; return z0
    def hz(s, x, y): return float(gmap(s.z, np.array([x], float), np.array([y], float))[0])
    def put(s, m, x, y, k=1.0, rot=0.0, z=None, mat=0):        # a model on the land
        z = s.hz(x, y) if z is None else z; c, n = math.cos(rot), math.sin(rot); R = np.array([[c, -n, 0], [n, c, 0], [0, 0, 1.0]]); o = np.array([x, y, z - 0.03])
        for a, b, d, col, g, mt in m.t: s.sc.t.append((R @ a * k + o, R @ b * k + o, R @ d * k + o, col, g, mt)); s.mat.append((mat, o[0], o[1], z, k, c, n))
    def town(s, size, age, reg, x, y, k=1.0, rot=0.0, z=None, seed="7", level=True):
        rx = [1.5, 2.3, 3.3, 4.4, 5.6][size]
        if level and z is None: s.flat(x, y, rx * k * 1.15)
        s.put(T.town_model(size, age, reg, seed), x, y, k, rot, z, 1 if age < 4 else 2)
    def tree(s, x, y, k=1.0, kind=None):
        r = s.rng; z = s.hz(x, y)
        if s.water is not None and z < 0.08: return
        kind = kind or s.trees; m = Scene(); g = r.uniform(0.8, 1.15)
        if kind == "pine":
            m.prism(0, 0, 0.07, 0.07, 0, 0.3, h("4b3a2a"))
            for i in range(7 if k > 1.9 else 4): q = i / (6 if k > 1.9 else 3); w = (0.44 - 0.33 * q) * r.uniform(0.9, 1.1); m.turn(r.uniform(-0.02, 0.02), 0, [(w, 0.22 + 1.05 * q), (w * 0.45, 0.40 + 1.05 * q), (0, 0.72 + 1.0 * q)], tuple(v * g * (0.85 + 0.25 * q) for v in h("3c5a38")), 11, 0, 0.18)
        elif kind == "palm":
            m.prism(0, 0, 0.07, 0.07, 0, 1.3, h("7d6242"))
            for i in range(7): a = i * 0.9 + r.random(); d = np.array([math.cos(a), math.sin(a)]); q = np.array([-d[1], d[0]]) * 0.09; m.tri((*(q), 1.3), (*(-q), 1.3), (*(d * 0.62), 1.02), tuple(v * g for v in h("5d7a3a"))); m.tri((*(q), 1.3), (*(-q), 1.3), (*(d * 0.36), 1.42), tuple(v * g for v in h("6f8a42")))
        elif kind == "poplar":
            m.prism(0, 0, 0.06, 0.06, 0, 0.3, h("5a4632")); f0 = r.uniform(0.9, 1.15)
            big = k > 1.9
            for i in range(80 if big else 0): zz = 0.25 + 1.65 * r.random(); a = r.uniform(0, 6.3); of = 0.19 * math.sin(math.pi * min(1, 0.12 + zz / 2.15)) * f0; rr = r.uniform(0.035, 0.07); m.turn(of * math.cos(a), of * math.sin(a), [(0.01, zz - rr), (rr, zz), (0, zz + rr * 1.9)], tuple(v * g * r.uniform(0.75, 1.2) for v in h(s.leaf)), 6)
            for i in range(9): a = i * 2.4; zz = 0.28 + i * 0.17; rr = (0.14 if big else 0.17) * math.sin(math.pi * (0.16 + i / 11)) * f0; m.turn(0.04 * math.cos(a), 0.04 * math.sin(a), [(0.02, zz - 0.12), (rr, zz + 0.04), (rr * 0.7, zz + 0.20), (0, zz + 0.32)], tuple(v * g * r.uniform(0.85, 1.12) for v in h(s.leaf)), 7)
        elif kind == "dead":
            bark = tuple(v * g for v in h("4a3d30"))
            def limb(p, d, L, w, n):                      # a branch, and the branches it carries
                q = p + d * L; sd = np.cross(d, V(0.1, 1, 0.1)); sd = sd / max(1e-6, np.linalg.norm(sd)); sb = np.cross(d, sd)
                for e in (sd, sb): m.quad(tuple(p - e * w), tuple(p + e * w), tuple(q + e * w * 0.6), tuple(q - e * w * 0.6), bark)
                if n: [limb(q, (lambda t: t / np.linalg.norm(t))(d + V(r.uniform(-0.8, 0.8), r.uniform(-0.6, 0.6), r.uniform(-0.15, 0.45))), L * r.uniform(0.62, 0.82), w * 0.6, n - 1) for _ in range(3 if n > 1 else 2)]
            limb(V(0, 0, 0), V(r.uniform(-0.12, 0.12), 0, 1), 0.46, 0.055, 4)
        else:
            m.prism(0, 0, 0.09, 0.09, 0, 0.45, h("4b3a2a")); c = [h("5f7a38"), h("6f8238"), h("4f6e38")] if kind == "oak" else [h("b9772c"), h("a85a2a"), h("c79a3a")]
            big = k > 1.9; n = 95 if big else 7
            for i in range(n):
                a = i * 1.6 + r.random(); rr = r.uniform(0.055, 0.12) if big else r.uniform(0.15, 0.25); of = 0.50 * r.random() ** 0.5 if big else 0.24 * r.random() ** 0.5; zz = 0.82 + r.uniform(-0.30, 0.44) * (1 - of * 1.1) if big else 0.66 + r.uniform(-0.12, 0.26)
                m.turn(of * math.cos(a), of * math.sin(a), [(0.02, zz - rr * 0.8), (rr, zz), (rr * 0.8, zz + rr * 0.7), (0, zz + rr)], tuple(v * g * (0.6 if big else 1) * r.uniform(0.85, 1.15) for v in r.choice(c)), 7)
        s.put(m, x, y, k, r.uniform(0, 6))
    trees = "oak"; leaf = "5a7238"; way = "west"
    def wood(s, n, x0, x1, y0, y1, k=1.0, kind=None, keep=None):
        i = 0
        while i < n:
            x, y = s.rng.uniform(x0, x1), s.rng.uniform(y0, y1); i += 1
            if fbm(np.array([x * 0.22]), np.array([y * 0.22]), s.seed + 40, 3)[0] < 0.42 or (keep and keep(x, y)): continue
            s.tree(x, y, k * s.rng.uniform(0.75, 1.25), kind)
    def body(s, m, coat, arm, z0=0.0, legs=True, dx=0.0):          # one figure: his dress and arms are those of his land (way) and his age
        r = s.rng; c = coat; way = s.way; old = s.age < 3; robe = old and (way == "middle" or (way == "east" and arm is None)); T3 = lambda q: [(a, b + z0) for a, b in q]
        if legs and not robe: [m.prism(dx + sx, r.uniform(-0.06, 0.06), 0.12, 0.13, z0, 0.45, h("3a3230")) for sx in (-0.085, 0.085)]
        m.turn(dx, 0, T3([(0.23, 0.10), (0.17, 0.60), (0.20, 0.84), (0.13, 0.95), (0.05, 0.98)] if robe and legs else [(0.19, 0.36), (0.155, 0.62), (0.20, 0.84), (0.13, 0.95), (0.05, 0.98)]), c, 9); m.turn(dx, 0, T3([(0.172, 0.58), (0.176, 0.64)]), h("3a2a1e") if way != "middle" else h("c8a040"), 9)
        m.turn(dx, 0, T3([(0.03, 0.95), (0.095, 1.02), (0.105, 1.10), (0.07, 1.18), (0, 1.2)]), h("c79a78") if way != "south" else h("6a4630"), 8)
        for sx in (-0.21, 0.21): m.quad((dx + sx, 0.05, z0 + 0.88), (dx + sx * 0.86, 0.05, z0 + 0.88), (dx + sx * 0.92, 0.14, z0 + 0.50), (dx + sx * 1.08, 0.14, z0 + 0.50), tuple(v * 0.88 for v in c))
        iron, war = h("a8aeb2"), arm in ("spear", "lance", "bow")
        if s.age >= 3 and arm: m.turn(dx, 0, T3([(0.17, 1.08), (0.13, 1.20), (0, 1.26)]), tuple(v * 0.8 for v in c), 8)
        elif way == "middle":
            if war and r.random() < 0.6: m.turn(dx, 0, T3([(0.125, 1.08), (0.115, 1.18), (0.05, 1.30), (0.015, 1.44), (0, 1.46)]), h("c9b070") if r.random() < 0.3 else iron, 8); m.turn(dx, 0, T3([(0.13, 1.0), (0.132, 1.10)]), tuple(v * 0.7 for v in iron), 8)
            else: w = r.choice([T.WHITE, h("e6dcc4"), h("d8c8a0"), h("7fa0a8")]); m.turn(dx, 0, T3([(0.09, 1.12), (0.155, 1.17), (0.15, 1.25), (0.08, 1.30)]), w, 8); m.turn(dx, 0, T3([(0.08, 1.28), (0, 1.38)]), h("a8402e"), 7)
        elif way == "east":
            if war and s.age > 0: m.turn(dx, 0, T3([(0.17, 1.10), (0.11, 1.18), (0.04, 1.30), (0, 1.40)]), h("5a5550"), 8)
            else: m.turn(dx, 0, T3([(0.24, 1.12), (0, 1.32)]), h("c8a860"), 9)
        elif war: m.turn(dx, 0, T3([(0.125, 1.06), (0.12, 1.16), (0.06, 1.27), (0, 1.31)]), iron if s.age else h("c09a50"), 8); (m.quad((dx - 0.02, -0.12, z0 + 1.30), (dx + 0.02, -0.12, z0 + 1.30), (dx + 0.02, 0.12, z0 + 1.40), (dx - 0.02, 0.12, z0 + 1.40), h("a83428")) if s.age == 0 else None)
        elif arm == "musket": m.cyl(dx, 0, 0.10, z0 + 1.12, 0.24, h("23222a")); m.prism(dx, 0.10, 0.05, 0.02, z0 + 1.22, 0.08, h("d8b860"))
        else: m.turn(dx, -0.01, T3([(0.125, 1.10), (0.10, 1.2), (0, 1.245)]), r.choice([h("3a2a20"), h("5a4028"), h("2a2422"), h("7a6040")]), 7)
        if arm == "spear":
            m.prism(dx + 0.2, 0, 0.035, 0.035, z0 + 0.1, 2.0, h("6a5238")); m.cone(dx + 0.2, 0, 0.05, z0 + 2.1, 0.22, h("cfd2d4")); L = [(0.20, 0.23) if way != "west" or s.age == 0 else (0.17, 0.27)][0]; b = tuple(min(1, v * 1.3) for v in c)
            [m.tri((dx - 0.16, 0.20, z0 + 0.66), (dx - 0.16 + L[0] * math.cos(q), 0.17, z0 + 0.66 + L[1] * math.sin(q) * (1.25 if math.sin(q) < 0 and way == "west" and s.age == 1 else 1)), (dx - 0.16 + L[0] * math.cos(q + 0.52), 0.17, z0 + 0.66 + L[1] * math.sin(q + 0.52) * (1.25 if math.sin(q + 0.52) < 0 and way == "west" and s.age == 1 else 1)), b) for q in np.arange(0, 6.28, 0.52)]; m.dome(dx - 0.16, 0.20, 0.04, z0 + 0.64, h("e0c070"))
        elif arm == "lance": m.quad((dx + 0.16, 0.12, z0 + 0.62), (dx + 0.16, 0.12, z0 + 0.66), (dx + 1.45, 0.10, z0 + 0.92), (dx + 1.45, 0.10, z0 + 0.90), h("6a5238")); m.tri((dx + 1.42, 0.10, z0 + 0.88), (dx + 1.42, 0.10, z0 + 0.94), (dx + 1.62, 0.10, z0 + 0.945), h("dfe2e4"))
        elif arm == "bow": [m.quad((dx + 0.30 - 0.12 * abs(a) ** 1.5, 0.14, z0 + 0.80 + a * 0.34), (dx + 0.33 - 0.12 * abs(a) ** 1.5, 0.14, z0 + 0.80 + a * 0.34), (dx + 0.33 - 0.12 * abs(a + 0.5) ** 1.5, 0.14, z0 + 0.80 + (a + 0.5) * 0.34), (dx + 0.30 - 0.12 * abs(a + 0.5) ** 1.5, 0.14, z0 + 0.80 + (a + 0.5) * 0.34), h("4a3020")) for a in (-1, -0.5, 0, 0.5)]
        elif arm == "sabre": m.quad((dx + 0.22, 0.10, z0 + 0.85), (dx + 0.26, 0.10, z0 + 0.85), (dx + 0.52, 0.10, z0 + 1.42), (dx + 0.50, 0.10, z0 + 1.44), h("e6eaee"), 0.15)
        elif arm == "musket": m.prism(dx + 0.17, 0.05, 0.04, 0.04, z0 + 0.55, 1.15, h("4a3626")); m.quad((dx - 0.17, 0.17, z0 + 0.90), (dx - 0.12, 0.17, z0 + 0.92), (dx + 0.16, 0.18, z0 + 0.46), (dx + 0.11, 0.18, z0 + 0.44), h("ddd6c4"))
        elif arm == "rifle": m.prism(dx + 0.15, 0.08, 0.04, 0.04, z0 + 0.6, 0.85, h("3a332c"))
        elif arm == "torch": m.prism(dx + 0.2, 0, 0.04, 0.04, z0 + 0.6, 0.75, h("4a3626"))
    def man(s, x, y, k=0.5, coat=None, arm=None, rot=0.0, z=None):
        r = s.rng; m = Scene(); s.body(m, coat or r.choice({"middle": [h("5a7a88"), h("a86a3a"), h("d8c8a0"), h("8a4a3a"), h("6a7a4a")], "east": [h("4a5a70"), h("7a6a50"), h("8a8a80"), h("5a4a4a")]}.get(s.way, [h("7b5a3e"), h("5a4a3a"), h("8a6a48"), h("6a5a52"), h("94724c")])), arm); s.put(m, x, y, k, rot + r.uniform(-0.2, 0.2), z)
        if arm == "torch": s.over.append(("glow", (x + 0.2 * k, y, s.hz(x, y) + 1.42 * k), 0.40 * k, V(1.0, 0.55, 0.18) * 1.2)); s.over.append(("flame", (x + 0.2 * k, y, s.hz(x, y) + 1.36 * k), 0.34 * k, 1.0))
    def rider(s, x, y, k, coat, arm="lance", left=False, run=1.0):       # a horseman at the gallop; he rides to the right, or to the left
        r = s.rng; m = Scene(); hc = tuple(v * r.uniform(0.85, 1.15) for v in r.choice([h("6a4228"), h("4a3020"), h("8a6440"), h("d8c4a0"), h("2e2622")])); dk = tuple(v * 0.6 for v in hc)
        def blob(c, a, b, q, col, n=8):                             # an egg between two points, thick q
            a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); d = d / L; u = np.cross(d, (0, 1.0, 0)); u /= np.linalg.norm(u); w = np.cross(d, u); P = [(0, 0), (0.12, 0.7), (0.4, 1.0), (0.75, 0.9), (0.94, 0.55), (1, 0)]
            for (t0, r0), (t1, r1) in zip(P, P[1:]):
                for i in range(n): e, f = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n; F = lambda t, rr, g: tuple(a + d * L * t + (u * math.cos(g) * c + w * math.sin(g) * q) * rr); m.quad(F(t0, r0, e), F(t0, r0, f), F(t1, r1, f), F(t1, r1, e), col)
        blob(0.21, (-0.62, 0, 0.80), (0.56, 0, 0.84), 0.19, hc); blob(0.13, (0.36, 0, 0.84), (0.86, 0, 1.32), 0.09, hc); blob(0.085, (0.76, 0, 1.32), (1.16, 0, 1.10), 0.065, hc); m.quad((0.34, 0, 1.02), (0.42, 0, 1.00), (0.84, 0, 1.44), (0.74, 0, 1.44), dk); m.quad((-0.58, 0, 0.92), (-0.58, 0.03, 0.86), (-1.02, 0.03, 0.62), (-1.0, 0, 0.74), dk)
        g = r.uniform(0, 1)
        for lx, ly, a in ((0.42, 0.10, 0.75), (0.36, -0.10, 0.35), (-0.46, 0.10, -0.75), (-0.40, -0.10, -0.40)):
            a = a * run * (0.7 + 0.6 * g); kx, kz = lx + 0.34 * math.sin(a), 0.72 - 0.34 * math.cos(a); fx, fz = kx + 0.36 * math.sin(a - 0.7 if a > 0 else a + 0.1), max(0.0, kz - 0.36 * math.cos(a - 0.7 if a > 0 else a + 0.1))
            for (x0, z0, x1, z1, w) in ((lx, 0.76, kx, kz, 0.075), (kx, kz, fx, fz, 0.045)): m.quad((x0 - w, ly, z0), (x0 + w, ly, z0), (x1 + w * 0.7, ly, z1), (x1 - w * 0.7, ly, z1), hc if w > 0.05 else dk)
        cl = tuple(v * 0.85 for v in coat); [m.quad((-0.30, sy * 0.215, 1.0), (0.24, sy * 0.215, 1.0), (0.28, sy * 0.235, 0.58), (-0.34, sy * 0.235, 0.58), cl) for sy in (-1, 1)] if s.age < 3 else None
        s.body(m, coat, arm, 0.62, False); [m.quad((-0.02, sy * 0.24, 1.02), (0.14, sy * 0.24, 1.02), (0.22, sy * 0.25, 0.55), (0.10, sy * 0.25, 0.55), h("3a3230")) for sy in (-1, 1)]
        if left: m.t = [(a * (-1, 1, 1), b * (-1, 1, 1), c * (-1, 1, 1), d, g, q) for a, b, c, d, g, q in m.t]
        s.put(m, x, y, k, r.uniform(-0.12, 0.12)); s.smoke(x + (0.6 if left else -0.6) * k, y, s.hz(x, y) + 0.05, 0.35 * k, 0.8 * k, V(0.80, 0.68, 0.50), 0.34) if run > 0.5 and r.random() < 0.6 else None
    def ranks(s, x, y, cols, rows, k, coat, arm, dx=0.52, dy=0.85, rot=0.0, flag=None):
        for j in range(rows):
            for i in range(cols):
                px, py = (i - (cols - 1) / 2) * dx * k * 2 + s.rng.uniform(-0.05, 0.05), j * dy * k * 1.7 + s.rng.uniform(-0.05, 0.05); c, n = math.cos(rot), math.sin(rot); s.man(x + px * c - py * n, y + px * n + py * c, k, tuple(v * s.rng.uniform(0.86, 1.1) for v in coat), arm, rot)
        if flag: s.flag(x, y - 0.2, 3.6 * k, flag)
    def flag(s, x, y, hh, col, w=None, z=None):
        z = s.hz(x, y) if z is None else z; m = Scene(); m.prism(0, 0, 0.022 * hh, 0.022 * hh, 0, hh, h("8a7048")); m.turn(0, 0, [(0.03 * hh, hh), (0, hh * 1.05)], h("e0b860"), 6); w = w or hh * 0.42; n = 18
        for i in range(n):
            a, b = i / n, (i + 1) / n; f = lambda t: (0.02 * hh + w * t, 0.07 * hh * math.sin(t * 5.2 + x) * t, -0.03 * hh * t); A, B = f(a), f(b); f0 = hh * 0.30; sh = 0.62 + 0.13 * math.cos((a + b) * 2.6 + x)
            m.quad((A[0], A[1], hh * 0.97 + A[2]), (B[0], B[1], hh * 0.97 + B[2]), (B[0], B[1], hh * 0.97 - f0 * (1 - 0.34 * b * (1 if True else 0)) + B[2]), (A[0], A[1], hh * 0.97 - f0 * (1 - 0.34 * a) + A[2]), tuple(min(1, v * sh) for v in col), 0.42 * sh)
        s.put(m, x, y, 1.0, 0.0, z)
    def fire(s, x, y, k=1.0, smoke=True, z=None):
        z = s.hz(x, y) if z is None else z; s.over.append(("glow", (x, y, z + 0.6 * k), 2.6 * k, V(1.0, 0.42, 0.12) * 0.9)); s.over.append(("flame", (x, y, z), 1.5 * k, 1.0))
        if smoke: s.smoke(x, y, z + 1.1 * k, 1.1 * k, 6.5 * k, V(0.13, 0.11, 0.11), 0.9)
    def smoke(s, x, y, z, r, up, col, a): s.over.append(("smoke", (x, y, z), r, up, V(*col), a))

    # ---------------------------------------------------------------- the picture
    def view(s):
        f = s.look - s.eye; f = f / np.linalg.norm(f); r = np.cross(f, V(0, 0, 1)); r /= np.linalg.norm(r); u = np.cross(r, f); return r, u, f
    def proj(s, P, k):
        r, u, f = s.view(); q = P - s.eye; d = q @ f; dd = np.maximum(d, 0.05); return np.stack([W * k / 2 + (q @ r) / dd * FOCAL * k, H * k / 2 - (q @ u) / dd * FOCAL * k, d], -1)
    def sky(s, D, wh):
        el = D[..., 2]; t = np.clip(el / 0.42, 0, 1) ** 0.62; c = mix(s.hor, s.top, t[..., None]); sd = s.sun / np.linalg.norm(s.sun); cs = np.clip(D @ sd, 0, 1)
        c = c + s.sunc * (0.22 * cs ** 6 + 0.30 * cs ** 48)[..., None] * s.disc
        if s.stars > 0:
            rs = np.random.RandomState(s.seed); st = (rs.rand(*wh) > 0.9988) * rs.rand(*wh) ** 2; st = ndi.gaussian_filter(st, 0.8) * 9; c = c + (st * s.stars * sst(0.0, 0.25, el))[..., None]
        if s.clouds > 0:
            px, py = D[..., 0] / (el + 0.16), 1.0 / np.maximum(el + 0.16, 0.02); px = np.clip(px, -60, 60); n = fbm(px * 1.3 + s.seed, py * 2.3, s.seed + 20, 6); n2 = fbm(px * 1.3 + s.seed + sd[0] * 0.16, py * 2.3 - 0.10, s.seed + 20, 6)
            a = sst(0.62 - 0.34 * s.clouds, 0.86 - 0.24 * s.clouds, n) * sst(-0.02, 0.10, el); lit = np.clip(0.55 + (n - n2) * 4.2, 0, 1.25)
            cc = s.cloudc * (0.42 + 0.72 * lit)[..., None] * (0.55 * (s.hor + s.sunc * 0.25) + 0.42); c = mix(c, cc, (a * 0.93)[..., None])
        if s.disc > 0: c = c + s.sunc * (sst(0.99935, 0.99965, cs) * 1.3 * s.disc)[..., None]
        return c
    def light(s, P, N, C, shadow, fog=True, D=None, dist=None):
        sd = s.sun / np.linalg.norm(s.sun); nl = np.clip(N @ sd, 0, 1) * shadow; up = 0.55 + 0.45 * N[..., 2]
        c = C ** 1.55 * (s.sunc * nl[..., None] + s.amb * up[..., None] + s.hor * 0.16 * np.clip(-(N @ sd), 0, 1)[..., None]) * 1.25; return c
    def haze(s, c, dist, D):
        sd = s.sun / np.linalg.norm(s.sun); cs = np.clip(D @ sd, 0, 1); f = 1 - np.exp(-np.maximum(dist - 14, 0) * s.fog); hz = mix(s.hor * 0.86, s.top * 1.05 + 0.10, 0.42) + s.sunc * (0.22 * cs ** 5)[..., None] * s.disc; return mix(c, hz, (f * 0.90)[..., None])

    def paint(s):
        k = SS; w, hh = W * k, H * k; r, u, f = s.view()
        X, Y = np.meshgrid(np.arange(w) + 0.5, np.arange(hh) + 0.5); D = (f + ((X - w / 2) / (FOCAL * k))[..., None] * r - ((Y - hh / 2) / (FOCAL * k))[..., None] * u).astype(np.float32); D /= np.linalg.norm(D, axis=-1, keepdims=True)
        # the land, by marching every second ray
        d2 = D[::2, ::2]; tt = np.full(d2.shape[:2], 1e9, np.float32); done = np.zeros(tt.shape, bool); prev = np.zeros(tt.shape, np.float32); t0 = 1.0
        steps = 1.0 * (150 / 1.0) ** (np.arange(1, 190) / 189); last = 1.0
        for t in steps:
            P = s.eye + d2 * t; g = gmap(s.z, P[..., 0], P[..., 1]) - P[..., 2]
            if s.water is not None: g = np.maximum(g, s.water - P[..., 2])
            hit = (g > 0) & ~done; fr = np.where(hit, prev / np.minimum(prev - g, -1e-6), 0); tt = np.where(hit, last + (t - last) * np.clip(np.abs(fr), 0, 1), tt); done |= hit; prev = g; last = t
        gt = np.repeat(np.repeat(np.where(done, tt, 1e9), 2, 0), 2, 1)[:hh, :w]; near = np.minimum(gt, 400); sm = ndi.gaussian_filter(near, 1.0); gt = np.where((gt < 1e8) & (np.abs(sm - near) < near * 0.02), sm, gt).astype(np.float32)
        # everything that stands on it
        tr = s.sc.t; A = np.array([t[:3] for t in tr], np.float32).reshape(-1, 3, 3); C = np.array([t[3] for t in tr], np.float32).reshape(-1, 3); G = np.array([t[4] for t in tr], np.float32); MM = np.array([t[5] for t in tr], np.int32)
        N = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); mid = A.mean(1); flip = ((s.eye - mid) * N).sum(1) < 0; N[flip] *= -1
        ids, zb = raster(s.proj(A.reshape(-1, 3), k).reshape(-1, 3, 3), w, hh, True)
        dist = zb / np.maximum(D @ f, 0.2)                                       # depth along the view -> distance along the ray
        sd = s.sun / np.linalg.norm(s.sun); la = np.cross(sd, V(0, 0, 1)); la /= np.linalg.norm(la); lb = np.cross(la, sd); SM = 1500; ext = 46.0; cen = V(0, -14, 0)
        lp = lambda P: np.stack([((P - cen) @ la) / ext * SM + SM / 2, ((P - cen) @ lb) / ext * SM + SM / 2, 60 - (P - cen) @ sd], -1)
        _, sz = raster(lp(A.reshape(-1, 3)).reshape(-1, 3, 3), SM, SM, False)
        def shade_at(P):
            q = lp(P); out = np.zeros(P.shape[:-1], np.float32)
            for ox, oy in ((0, 0), (1.6, 0.6), (-1.2, 1.4), (0.5, -1.7)):
                xi, yi = np.clip((q[..., 0] + ox).astype(int), 0, SM - 1), np.clip((q[..., 1] + oy).astype(int), 0, SM - 1); out += (sz[yi, xi] > q[..., 2] - 0.09)
            return out / 4
        img = s.sky(D, (hh, w)); depth = np.minimum(dist, gt)
        # ground
        gm = (gt < 1e8) & (gt <= dist); P = s.eye + D[gm] * gt[gm][:, None]; e = 0.12 + gt[gm] * 0.012
        zx = gmap(s.z, P[:, 0] + e, P[:, 1]) - gmap(s.z, P[:, 0] - e, P[:, 1]); zy = gmap(s.z, P[:, 0], P[:, 1] + e) - gmap(s.z, P[:, 0], P[:, 1] - e); n = np.stack([-zx, -zy, 2 * e], -1); n /= np.linalg.norm(n, axis=1, keepdims=True)
        x, y = P[:, 0], P[:, 1]; a = fbm(x * 0.5, y * 0.5, s.seed + 60, 5); b = fbm(x * 2.6, y * 2.6, s.seed + 61, 4); c1, c2, c3 = [np.array(v, np.float32) for v in s.ground]
        col = mix(c1, c2, sst(0.35, 0.65, a)[:, None]) * (0.62 + 0.76 * b)[:, None]; c4 = fbm(x * 0.13, y * 0.13, s.seed + 63, 3); col = col * (0.72 + 0.56 * c4)[:, None]; col = mix(col, c3, (sst(0.80, 0.55, n[:, 2]) * 0.9)[:, None])
        if s.fields > 0:
            cx, cy = np.floor((x + 0.35 * y) / 3.4), np.floor((y - 0.2 * x) / 2.6); q = np.abs(np.sin(cx * 12.9898 + cy * 78.233) * 43758.5453) % 1; row = 0.5 + 0.5 * np.sin((np.where(q > 0.5, x, y)) * 9.0); pal = np.array([h("caa23c"), h("8f9a44"), h("b98f38"), h("6f8238"), h("d8b854")], np.float32)
            fm = s.fields * (1 - sst(-30, -44, y)) * sst(-0.6, -0.2, -np.abs(np.hypot(x * 0.8, y + 12) - 99) + 98); col = mix(col, pal[(q * 4.99).astype(int)] * (0.80 + 0.28 * row * np.exp(-gt[gm] * 0.03) + 0.12 * b)[:, None], (fm * sst(0.93, 0.985, n[:, 2]))[:, None])
        col = mix(col, V(0.93, 0.95, 1.0), (sst(s.snow - 0.8, s.snow + 1.4, P[:, 2] + 1.6 * (a - 0.5)) * sst(0.35, 0.75, n[:, 2]))[:, None])
        n2 = n + np.stack([b - 0.5, a - 0.5, 0 * a], -1) * 0.35; n2 /= np.linalg.norm(n2, axis=1, keepdims=True); gc = s.light(P, n2, np.clip(col, 0, 1), shade_at(P))
        wet = None
        if s.water is not None:
            wt = P[:, 2] < s.water + 0.02; R = D[gm][wt].copy(); wx, wy = x[wt], y[wt]; ds = gt[gm][wt]; rp = (fbm(wx * 1.6, wy * 5.0, s.seed + 70, 4) - 0.5) * s.wind; rp2 = (fbm(wx * 0.5, wy * 1.7, s.seed + 71, 3) - 0.5) * s.wind
            R[:, 2] = np.abs(R[:, 2]) + 0.05 * np.abs(rp) + 0.02; R[:, 0] += 0.22 * rp + 0.10 * rp2; R /= np.linalg.norm(R, axis=1, keepdims=True)
            sk = s.sky(R[None], (1, len(R)))[0]; fr = 0.22 + 0.78 * (1 - np.clip(R[:, 2], 0, 1)) ** 4; body = s.waterc * (0.75 + 0.9 * np.clip(rp + rp2, -0.3, 0.6))[:, None]
            spark = s.sunc * (np.clip(R @ sd, 0, 1) ** 220 * 1.3 * s.disc)[:, None]; gc[wt] = mix(body, sk * 0.92, fr[:, None]) + spark; wet = np.zeros(gm.shape, bool); wet[gm] = wt
        gc *= (0.42 + 0.58 * sst(-0.2, 9.0, gt[gm] - 5.0))[:, None] if s.water is None else 1.0                # the foreground lies in shade and leads the eye in
        img[gm] = s.haze(gc, gt[gm], D[gm])
        # things
        om = (dist < gt) & (ids >= 0); I = ids[om]; P = s.eye + D[om] * dist[om][:, None]; tex = 0.90 + 0.2 * fbm(P[:, 0] * 7 + P[:, 1] * 3, P[:, 2] * 7, s.seed + 80, 2)
        oc = s.light(P, N[I], np.clip(C[I] * tex[:, None], 0, 1), shade_at(P + N[I] * 0.05)) + (C[I] ** 1.5) * G[I][:, None] * 2.2
        MT = np.array(s.mat, np.float32).reshape(-1, 7)[I]; q = P - MT[:, 1:4]; cc, sn = MT[:, 5], MT[:, 6]; lx, ly, zz = (cc * q[:, 0] + sn * q[:, 1]) / MT[:, 4], (cc * q[:, 1] - sn * q[:, 0]) / MT[:, 4], q[:, 2] / MT[:, 4]
        along = np.where(np.abs(cc * N[I][:, 0] + sn * N[I][:, 1]) > 0.72, ly, lx); f, pane = T.surface(MM[I], along, zz, np.abs(N[I][:, 2])); fl = MM[I] == T.FLOORS; wq = np.where(fl, T.hsh(np.floor(along / 0.13), np.floor(zz / 0.26)), T.hsh(np.floor(along / 0.21), np.floor((zz - 0.05) / 0.30))); oc = oc * f[:, None]
        oc = oc * (0.78 + 0.22 * sst(0.0, 0.35, zz))[:, None]                                      # darker toward the ground
        if s.lights > 0:                                                         # lamps in the windows of an evening
            oc = oc + (V(1.0, 0.62, 0.25) * 1.5 * s.lights)[None] * (pane & (wq > 0.52))[:, None]
        img[om] = s.haze(oc, dist[om], D[om])
        # darkness gathers where near things meet far ones
        ld = np.log(np.minimum(depth, 300)); img *= np.clip(1 + (ndi.gaussian_filter(ld, 5 * k) - ld) * -0.0 - np.clip(ld - ndi.gaussian_filter(ld, 2.2 * k), 0, 0.5) * 0.34, 0.45, 1)[..., None]
        if wet is not None:                                                      # the picture stands on its head in the water
            wl = np.where(om.any(0), 0, 0); Q = s.sc.t
            RA = A.copy(); RA[..., 2] = 2 * s.water - RA[..., 2]; rid, rz = raster(s.proj(RA.reshape(-1, 3), k).reshape(-1, 3, 3), w, hh, True); m = wet & (rid >= 0)
            jig = (fbm(X * 0.02, Y * 0.16, s.seed + 75, 3) - 0.5) * 16 * k * s.wind; xs = np.clip((X + jig).astype(int), 0, w - 1); ys = np.arange(hh)[:, None]; rid2 = np.where(wet[ys, xs], rid[ys, xs], rid); m = wet & (rid2 >= 0); I = rid2[m]
            nn = N[I]; cc = C[I] ** 1.55 * (s.sunc * np.clip(nn @ sd, 0, 1)[:, None] * 0.8 + s.amb * (0.55 + 0.45 * nn[:, 2])[:, None]) * 1.1
            if s.lights > 0: cc = cc + V(0.9, 0.5, 0.2) * 0.18 * s.lights
            img[m] = mix(img[m], s.haze(cc * 0.8 + s.waterc * 0.15, gt[m], D[m]), 0.62)
        s.depth, s.X, s.Y, s.k = depth, X, Y, k
        for o in s.over: img = s.overlay(img, o)
        # out of the lens: bloom, exposure, grading
        im = np.stack([img[..., i].reshape(hh // k, k, w // k, k).mean((1, 3)) for i in range(3)], -1); im = np.maximum(im, 0) * s.expo
        gl = np.stack([ndi.gaussian_filter(np.maximum(im[..., i] - 0.85, 0), 9) + 0.6 * ndi.gaussian_filter(np.maximum(im[..., i] - 0.85, 0), 26) for i in range(3)], -1); im = im + gl * 0.65
        im = im * s.tint * 0.84; im = (im * (2.51 * im + 0.03)) / (im * (2.43 * im + 0.59) + 0.14); im = np.clip(im, 0, 1) ** (1 / 1.16)
        g = im @ V(0.30, 0.56, 0.14); g = g[..., None]; im = mix(g, im, 0.86 * s.sat); im = im + (1 - g) ** 3 * V(-0.012, 0.004, 0.030) + g * (1 - g) * V(0.05, 0.012, -0.045); im = np.clip(mix(im, sst(0.0, 1.0, im), 0.42), 0, 1)
        return brush(im, s.seed)

    def overlay(s, img, o):
        k = s.k; c = s.proj(np.array([o[1]], np.float32), k)[0]
        if c[2] < 0.5: return img
        px = FOCAL * k / c[2]; hh, w = img.shape[:2]
        if o[0] == "glow":
            r = o[2] * px; x0, x1, y0, y1 = box(c, r, w, hh)
            if x1 <= x0 or y1 <= y0: return img
            d = np.hypot(s.X[y0:y1, x0:x1] - c[0], s.Y[y0:y1, x0:x1] - c[1]) / r; img[y0:y1, x0:x1] += o[3] * (np.clip(1 - d, 0, 1) ** 2.4)[..., None]
        elif o[0] == "flame":
            r = o[2] * px; x0, x1 = max(0, int(c[0] - r * 0.8)), min(w, int(c[0] + r * 0.8)); y0, y1 = max(0, int(c[1] - r * 1.5)), min(hh, int(c[1] + r * 0.12))
            if x1 - x0 < 2 or y1 - y0 < 2: return img
            u, v = (s.X[y0:y1, x0:x1] - c[0]) / r, (c[1] - s.Y[y0:y1, x0:x1]) / r; q = o[1][0] * 7.7; n = fbm(u * 5 + q, v * 3.0 - q, s.seed + 90, 4); wv = (n - 0.5) * (0.25 + 0.7 * v); b = np.clip(1 - np.abs(u + wv) / (0.52 * np.clip(1.25 - v * 0.95, 0.02, 1)), 0, 1) * sst(1.4, 0.35, v + (n - 0.5) * 1.1) * sst(-0.10, 0.02, v)
            vis = s.depth[y0:y1, x0:x1] > c[2] - 1.2; b = b * vis; fc = mix(V(1.0, 0.22, 0.03), V(1.0, 0.80, 0.32), np.clip(b * 1.7 - 0.35, 0, 1)[..., None]) * 2.1; img[y0:y1, x0:x1] = mix(img[y0:y1, x0:x1], fc, np.clip(b * 2.3, 0, 1)[..., None])
        elif o[0] == "smoke":
            _, p, r0, up, col, al = o; top = s.proj(np.array([[p[0], p[1], p[2] + up]], np.float32), k)[0]; L = max(4.0, c[1] - top[1]); R0 = r0 * px; dr = 0.55 * s.wind; x0, x1 = max(0, int(c[0] - R0 * 2.4 - L * 0.2)), min(w, int(c[0] + R0 * 3.2 + L * (0.45 + dr))); y0, y1 = max(0, int(top[1] - R0)), min(hh, int(c[1] + R0 * 0.5))
            if x1 - x0 < 2 or y1 - y0 < 2: return img
            v = (c[1] - s.Y[y0:y1, x0:x1]) / L; cx = c[0] + L * dr * np.clip(v, 0, 2) ** 1.5; wd = R0 * (0.42 + 1.35 * np.clip(v, 0, 2) ** 0.8); u = (s.X[y0:y1, x0:x1] - cx) / wd; q = p[0] * 3.1 + p[1]
            n = fbm(u * 1.9 + q, v * L / R0 * 0.9 - q, s.seed + 95, 5); n2 = fbm(u * 1.9 + q - 0.14, v * L / R0 * 0.9 - q + 0.14, s.seed + 95, 5); a = sst(0.30, 0.62, n * 1.15 - 0.34 * np.abs(u) ** 2) * sst(1.08, 0.45, v) * sst(-0.12, 0.10, v) * al; a = a * (s.depth[y0:y1, x0:x1] > c[2] - 2.0)
            lit = np.clip(0.62 + (n - n2) * 2.6 - 0.22 * u, 0.35, 1.4); f = 1 - math.exp(-max(c[2] - 14, 0) * s.fog); cc = mix(col * (s.sunc * 0.55 + s.amb * 1.1) * 1.0, s.hor * 0.92, f * 0.8) * lit[..., None]; img[y0:y1, x0:x1] = mix(img[y0:y1, x0:x1], cc, np.clip(a, 0, 0.97)[..., None])
        elif o[0] == "rays":                                                      # shafts of light from a point in the sky
            dx, dy = s.X - c[0], s.Y - c[1]; an = np.arctan2(dx, np.maximum(dy, 1)); n = fbm(an * 9 + 3, an * 0 + 1.5, s.seed + 97, 4); img += o[2] * (sst(0.45, 0.75, n) * sst(1.25, 0.2, np.hypot(dx, dy) / (hh * 1.3)) * (dy > 0) * np.clip(1 - np.abs(an) / 1.0, 0, 1))[..., None] * 0.5
        elif o[0] == "bolt":
            rr = random.Random(int(c[0])); x, y = c[0], 0.0; gy = c[1]
            while y < gy:
                nx, ny = x + rr.uniform(-14, 14) * k, y + rr.uniform(8, 18) * k; d = np.abs(s.X - (x + (nx - x) * np.clip((s.Y - y) / (ny - y), 0, 1))); m = (s.Y >= y) & (s.Y < ny); img += (V(0.75, 0.82, 1.0) * 2.4)[None, None] * (m * (np.exp(-(d / (1.1 * k)) ** 2) + 0.22 * np.exp(-(d / (9 * k)) ** 2)))[..., None]; x, y = nx, ny
        elif o[0] == "rain":
            rs = np.random.RandomState(3); n = rs.rand(hh, w).astype(np.float32); n = (n > 0.985).astype(np.float32); K = np.zeros((25, 25), np.float32)
            for i in range(25): K[i, int(12 - (i - 12) * 0.28)] = 1
            img += (ndi.convolve(n, K / 25) * 0.55 * o[2])[..., None] * V(0.7, 0.78, 0.9)
        elif o[0] == "embers":
            rr = random.Random(5)
            for i in range(int(o[2])):
                a, b = c[0] + rr.gauss(0, 1) * w * 0.22, c[1] - rr.random() ** 0.8 * hh * 0.75; q = rr.uniform(0.7, 1.7) * k; xx, yy = int(a), int(b)
                if 4 < xx < w - 5 and 4 < yy < hh - 5: img[yy - 4:yy + 5, xx - 4:xx + 5] += V(1.6, 0.7, 0.2) * np.exp(-((s.X[yy - 4:yy + 5, xx - 4:xx + 5] - a) ** 2 + (s.Y[yy - 4:yy + 5, xx - 4:xx + 5] - b) ** 2) / (q * q))[..., None]
        elif o[0] == "birds":
            rr = random.Random(9)
            for i in range(int(o[2])):
                a, b, z = c[0] + rr.gauss(0, 1) * 90 * k, c[1] + rr.gauss(0, 1) * 26 * k, rr.uniform(2.2, 4.6) * k; d = np.abs((s.Y - b) + np.abs(s.X - a) * 0.35 - 0.06 * (s.X - a) ** 2 / k * 0.4); m = np.exp(-(d / (0.55 * k)) ** 2) * (np.abs(s.X - a) < z); img = mix(img, V(0.10, 0.09, 0.11) if len(o) < 4 else o[3], np.clip(m * 0.85, 0, 1)[..., None])
        return img

def box(c, r, w, hh): return max(0, int(c[0] - r)), min(w, int(c[0] + r) + 1), max(0, int(c[1] - r)), min(hh, int(c[1] + r) + 1)

def raster(P, w, hh, persp):
    ids = np.full((hh, w), -1, np.int32); zb = np.full((hh, w), 1e9, np.float32)
    x, y, z = P[..., 0], P[..., 1], P[..., 2]; x0, x1, y0, y1 = x.min(1), x.max(1), y.min(1), y.max(1); ok = (z.min(1) > 0.6) & (x1 > 0) & (x0 < w) & (y1 > 0) & (y0 < hh) if persp else (x1 > 0) & (x0 < w) & (y1 > 0) & (y0 < hh)
    ar = (x[:, 1] - x[:, 0]) * (y[:, 2] - y[:, 0]) - (x[:, 2] - x[:, 0]) * (y[:, 1] - y[:, 0]); ok &= np.abs(ar) > 0.02; iz = 1.0 / np.maximum(z, 0.05) if persp else z
    for i in np.nonzero(ok)[0]:
        a, b, c, d = max(0, int(x0[i])), min(w - 1, int(x1[i]) + 1), max(0, int(y0[i])), min(hh - 1, int(y1[i]) + 1); X = np.arange(a, b + 1, dtype=np.float32) + 0.5; Y = (np.arange(c, d + 1, dtype=np.float32) + 0.5)[:, None]; r = 1.0 / ar[i]
        u = ((x[i, 1] - X) * (y[i, 2] - Y) - (x[i, 2] - X) * (y[i, 1] - Y)) * r; v = ((x[i, 2] - X) * (y[i, 0] - Y) - (x[i, 0] - X) * (y[i, 2] - Y)) * r; q = 1 - u - v
        m = (u >= -1e-3) & (v >= -1e-3) & (q >= -1e-3)
        if not m.any(): continue
        zz = u * iz[i, 0] + v * iz[i, 1] + q * iz[i, 2]
        if persp: zz = 1.0 / np.maximum(zz, 1e-6)
        s = zb[c:d + 1, a:b + 1]; m &= zz < s; s[m] = zz[m]; ids[c:d + 1, a:b + 1][m] = i
    return ids, zb

## a painter's finish: colours run together inside a shape and stop at its edge, with the weave of a canvas
def brush(im, seed, r=2):
    P = 8; im = np.pad(im, ((P, P), (P, P), (0, 0)), "edge")
    lum = im.mean(-1); best = None
    offs = [(-r, -r), (-r, 0), (-r, r), (0, -r), (0, r), (r, -r), (r, 0), (r, r)]; n = 2 * r - 1
    m = np.stack([ndi.uniform_filter(im[..., i], n) for i in range(3)], -1); v = ndi.uniform_filter(lum * lum, n) - ndi.uniform_filter(lum, n) ** 2; num = 0; den = 0
    for dy, dx in offs:
        mm = np.roll(m, (dy, dx), (0, 1)); vv = np.maximum(np.roll(v, (dy, dx), (0, 1)), 0); wgt = 1.0 / (1e-5 + vv) ** 2.2; num = num + mm * wgt[..., None]; den = den + wgt
    p = num / den[..., None]; out = mix(im, p, 0.80)[P:-P, P:-P]; Y, X = np.mgrid[0:H, 0:W]
    st = fbm(X * 0.05 + Y * 0.02, Y * 0.35, seed + 200, 3) - 0.5; wv = 0.010 * (np.sin(X * 2.1) * np.sin(Y * 2.1)); out = out * (1 + 0.10 * st[..., None]) + wv[..., None]
    vg = 1 - 0.50 * np.clip(np.hypot((X / W - 0.5) * 1.55, (Y / H - 0.5) * 1.25) - 0.42, 0, 1) * 1.6; return (np.clip(out * vg[..., None], 0, 1) * 255).astype(np.uint8)

# ================================================================================================ the scenes
COATS = {"west": [h("9a3a2e"), h("8a4030"), h("34507a"), h("5a6048"), h("5f6a4c"), h("66704e")], "middle": [h("a8743a"), h("2f6f86"), h("a83a2e"), h("8a7a52"), h("7a7048"), h("8a7c58")], "east": [h("3a3a42"), h("a83a2e"), h("2f5a8a"), h("4a5470"), h("6a6844"), h("56684c")]}
COATS2 = {"west": [h("3f5a78"), h("4a6a4a"), h("9a3a30"), h("6a6a6e"), h("8a7a58"), h("7a6a50")], "middle": [h("6a4a6a"), h("b8863a"), h("4a6a4a"), h("5a6a7a"), h("5f6a4c"), h("5a6048")], "east": [h("8a5a2a"), h("4a5a48"), h("c08a30"), h("8a4a3a"), h("8a7a58"), h("7a7a70")]}
FLAG = {"europe": h("a83428"), "med": h("a83428"), "rus": h("8a2430"), "arab": h("2f7a4c"), "turan": h("2b8094"), "india": h("d0842a"), "china": h("d8a82c"), "japan": h("b02c34"), "seasia": h("c87a28"), "africa": h("b8722c"), "mesoam": h("2f8a6a"), "steppe": h("3a7aa0")}
WAY = {"europe": "west", "med": "west", "rus": "west", "mesoam": "west", "arab": "middle", "turan": "middle", "india": "middle", "africa": "middle", "steppe": "middle", "china": "east", "japan": "east", "seasia": "east"}
ARM = ["spear", "spear", "musket", "rifle", "rifle", "rifle"]; COAT = COATS["west"]; COAT2 = COATS2["west"]
def day(p): p.sun = V(-0.70, 0.30, 0.62); p.sunc = V(1.0, 0.93, 0.80) * 1.55; p.top = V(0.22, 0.42, 0.70); p.hor = V(0.80, 0.86, 0.90); p.amb = V(0.45, 0.56, 0.72) * 0.75
def gold(p): p.sun = V(-0.86, 0.16, 0.30); p.sunc = V(1.0, 0.68, 0.34) * 1.75; p.top = V(0.28, 0.38, 0.56); p.hor = V(1.0, 0.72, 0.42); p.amb = V(0.44, 0.46, 0.58) * 0.75; p.cloudc = V(1.0, 0.84, 0.70)
def dusk(p): p.sun = V(0.55, -0.82, 0.09); p.sunc = V(1.0, 0.42, 0.20) * 1.25; p.top = V(0.10, 0.12, 0.25); p.hor = V(0.72, 0.34, 0.24); p.amb = V(0.30, 0.30, 0.46) * 0.62; p.cloudc = V(0.9, 0.55, 0.46); p.stars = 0.35
def night(p): p.sun = V(-0.70, 0.10, 0.52); p.sunc = V(0.50, 0.62, 0.92) * 0.62; p.top = V(0.02, 0.035, 0.09); p.hor = V(0.10, 0.16, 0.28); p.amb = V(0.16, 0.22, 0.40) * 0.62; p.cloudc = V(0.42, 0.50, 0.66); p.stars = 1.0; p.lights = 1.0; p.expo = 1.35
def grim(p): p.sun = V(-0.5, -0.4, 0.55); p.sunc = V(0.80, 0.82, 0.72) * 0.55; p.top = V(0.34, 0.37, 0.38); p.hor = V(0.62, 0.62, 0.54); p.amb = V(0.50, 0.54, 0.54) * 0.85; p.clouds = 0.95; p.cloudc = V(0.8, 0.82, 0.78); p.disc = 0.12; p.fog = 0.018; p.sat = 0.72
def land(p, reg, age=0):                                 # the soil and the trees of a land
    G = {"arab": ("bb9c62", "ac905a", "9a7a50", "palm"), "turan": ("a89a5c", "b09a62", "97805a", "poplar"), "india": ("8f8a48", "a08c50", "8a6a48", "palm"), "africa": ("a8843c", "b08a4a", "95603a", "palm"), "steppe": ("8f8c48", "9c9450", "7f7450", "pine"), "med": ("8a8a4a", "a0905a", "8f7a58", "poplar"),
         "china": ("6f8046", "808a4c", "76705a", "pine"), "japan": ("5f7a44", "74864c", "6a6654", "pine"), "seasia": ("5a7a3a", "6f843e", "705a40", "palm"), "mesoam": ("6a8040", "8a8a4c", "80684a", "palm"), "rus": ("6a7a42", "86864a", "706450", "pine")}.get(reg, ("6f7f3e", "8d8a4a", "7a6a4c", "oak"))
    p.ground = tuple(h(v) for v in G[:3]); p.trees = G[3]; p.leaf = "4a6238" if reg == "med" else "5f7838"; p.fl = FLAG.get(reg, h("a83428"))

def court(p, age, reg):                                  # the seat of power on its hill, in the morning
    gold(p); land(p, reg); p.eye = V(0, 13, 2.2); p.look = V(0, -12, 4.3); d = np.hypot((GX - 0) * 0.62, GY + 7); p.z = p.z + 2.2 * (1 - sst(3.6, 8.0, d)); p.town(3, age, reg, 0, -7, 1.2); p.town(1, age, reg, -11, -5, 1.0); p.town(1, age, reg, 11.0, -7, 1.0, 0, None, "3")
    for x in (-4.6, -3.7, 3.0, 3.9): p.flag(x, -1.2 + abs(x) * 0.1, 2.1, p.fl)
    frame(p); p.wood(260, -34, 34, -46, 4, 1.1, None, lambda x, y: math.hypot(x * 0.8, y + 7) < 7.5 or (abs(x) < 7 and y > -3) or math.hypot(abs(x) - 11, y + 6) < 3); p.over.append(("birds", (5, -30, 13), 9))
def burn(p, age, reg):                                   # a city on fire by night
    night(p); land(p, reg); p.stars = 0.2; p.hor = V(0.42, 0.18, 0.10); p.top = V(0.05, 0.04, 0.07); p.amb = V(0.34, 0.20, 0.18) * 0.8; p.lights = 0.35; p.look = V(0, -12, 3.4); p.eye = V(0, 13, 3.6); p.town(4, age, reg, 0, -5, 1.05); p.clouds = 0.8; p.cloudc = V(0.7, 0.34, 0.24)
    for x, y, k in ((-3.6, -3.4, 1.0), (-1.0, -6.4, 1.5), (1.9, -3.8, 1.1), (4.1, -6, 1.3), (-5.0, -6, 1.0), (0.4, -2.6, 0.7)): p.fire(x, y, k)
    p.over.append(("embers", (0, -8, 2), 130)); [p.man(p.rng.uniform(-7, 7), p.rng.uniform(2.5, 6), 0.55) for _ in range(16)]
def faith(p, age, reg):                                  # a great house of worship, light falling on it
    gold(p); land(p, reg); p.eye = V(-2.5, 12, 1.9); p.look = V(0.4, -10, 4.4); p.clouds = 0.75; p.flat(0, -8, 9); m = Scene(); T.landmark(m, p.rng, 0, 0, 3.0, min(age, 3), reg); p.put(m, 0.6, -9, 1.0, 0.18 if reg not in ("china", "japan", "turan") else 0.0, None, 3); p.over.append(("rays", (-7, -20, 19), V(1.0, 0.82, 0.52) * 0.85))
    p.town(1, min(age, 3), reg, -9.5, -9, 0.9); p.town(1, min(age, 3), reg, 10.5, -8, 1.0, 0, None, "4")
    for i in range(34): a = p.rng.uniform(-1, 1); p.man(a * 5.0, p.rng.uniform(-3.4, 4.2), 0.55)
    p.wood(160, -34, 34, -46, -3, 1.2, None, lambda x, y: abs(x) < 7.5); p.over.append(("birds", (3, -14, 9), 8))
def trade(p, age, reg):                                  # a harbour toward evening
    gold(p); land(p, reg); p.sun = V(0.30, -0.90, 0.17); p.eye = V(0, 13, 2.6); p.look = V(0, -12, 3.0); p.coast(lambda x, y: -4 - y + 0.030 * (x + 4) ** 2 * (x < -4) + 0.10 * np.maximum(-x - 7, 0) ** 2); p.town(3, age, reg, -4, -10.5, 1.15, 0, 0.35); p.town(1, age, reg, 9, -10, 1.1, 0, 0.3, "2")
    q = Scene(); [q.prism(x, 0, 0.5, 3.4, 0, 0.22, T.WOOD if age < 3 else h("8f8c86")) for x in (-4.2, -0.6, 3.0)]; p.put(q, 0, -4.4, 1.0, 0, 0.0)
    for x, y, k, r in ((-2.3, -2.6, 1.0, 0.2), (3.6, -1.6, 1.25, -0.25), (-6.4, 1.0, 1.15, 0.15), (7.6, 0.4, 1.2, 0.3), (1.0, -4.0, 0.8, 0.1)): q = Scene(); ship(q, age, reg, p.rng); p.put(q, x, y, k, r, -0.05)
    p.over.append(("birds", (1, -4, 6.0), 9, V(0.95, 0.93, 0.88)))
def unrest(p, age, reg):                                 # torches in the streets
    dusk(p); land(p, reg); p.lights = 0.8; p.look = V(0, -12, 2.9); p.town(3, age, reg, 0, -9.6, 1.25); p.fire(-3.9, -6.4, 0.9); p.fire(4.3, -8.0, 1.15); p.expo = 1.42
    for i in range(70): x = p.rng.gauss(0, 1) * 3.6; p.man(x, p.rng.uniform(-5.0, 6.0), 0.62, None, "torch" if p.rng.random() < 0.30 else ("spear" if p.rng.random() < 0.3 and age < 2 else None))
def triumph(p, age, reg):                                # the army comes home
    day(p); land(p, reg); p.eye = V(0, 13, 2.7); p.look = V(0, -12, 3.05); p.flat(0, -4, 12); p.town(4, age, reg, 0, -10.5, 1.15); c = COATS[p.way][age]
    for sx in (-1, 1): p.ranks(sx * 2.4, -2.8, 4, 6, 0.62, c, ARM[age])
    if age < 4: [p.rider(x, y, 0.95, tuple(v * p.rng.uniform(0.9, 1.15) for v in c), "sabre" if age > 1 else "spear", x > 0, 0.35) for x, y in ((-4.3, 4.2), (-2.6, 5.0), (3.0, 5.0), (4.6, 4.3))]
    else: [p.put(tank(), x, y, 1.0, r) for x, y, r in ((-4.4, 3.2, 0.5), (4.6, 3.0, 2.6))]
    for i, x in enumerate((-5.6, -4.6, 3.9, 4.9)): p.flag(x, 0.6 - (i % 3) * 0.6, 2.7, p.fl, 1.0)
    for x in (-8, 8): [p.man(x + p.rng.uniform(-2.0, 2.0), p.rng.uniform(-6, 5), 0.55, p.rng.choice([h("b08a4a"), h("5a7a8a"), h("a0503a"), h("d8c8a0")])) for _ in range(26)]
    p.over.append(("birds", (0, -20, 11), 16, V(0.96, 0.95, 0.92))); frame(p); p.wood(160, -34, 34, -46, -10, 1.2, None, lambda x, y: abs(x) < 8.5)
def war(p, age, reg="west"):                             # two armies meet
    gold(p); p.fog = 0.010; land(p, reg); p.clouds = 0.8; p.eye = V(0, 13, 2.5); p.look = V(0, -12, 2.05); c, d = COATS[p.way][age], COATS2[p.way][age]; p.flat(0, -4, 13); p.wood(120, -34, 34, -46, -14, 1.3)
    if age < 4:
        for x in (-7.4, -4.6, -1.8): p.ranks(x, 2.6 + (x + 4) * 0.12, 4, 4, 0.74, c, ARM[age], rot=-0.35, flag=c)
        for x in (2.6, 5.4, 8.2): p.ranks(x, -2.6 - (x - 5) * 0.12, 5, 4, 0.72, d, ARM[age], rot=0.3, flag=d)
        p.ranks(-9, -9, 6, 4, 0.6, c, ARM[age], flag=c); n = 9 if p.way == "middle" else (7 if age == 1 else 4); arm = ["lance", "lance", "sabre", "sabre"][age]
        for i in range(n): p.rider(-7.6 + (i % 5) * 1.45 + p.rng.uniform(-0.3, 0.3), 4.6 + (i // 5) * 1.6 - (i % 5) * 0.35, 0.92, tuple(v * p.rng.uniform(0.85, 1.15) for v in c), "bow" if p.way == "middle" and age < 2 and i % 3 == 0 else arm); (p.rider(7.8 - (i % 5) * 1.35 + p.rng.uniform(-0.3, 0.3), 3.8 + (i // 5) * 1.5 - (i % 5) * 0.3, 0.88, tuple(v * p.rng.uniform(0.85, 1.15) for v in d), arm, True) if i < n - 1 else None)
        if age >= 2:
            for x, y in ((-6.0, 1.4), (-3.4, 1.0), (-0.8, 1.2), (2.8, 0.4), (5.4, 0.0), (8.2, -0.6), (-8.8, -5.5)): p.smoke(x, y, p.hz(x, y) + 0.35, 0.8, 1.7, V(1.05, 1.0, 0.94), 0.55); p.over.append(("glow", (x, y + 0.2, p.hz(x, y) + 0.5), 0.75, V(1.0, 0.6, 0.25) * 1.0))
        else: [p.smoke(x, y, p.hz(x, y), 1.3, 1.9, V(0.85, 0.70, 0.50), 0.42) for x, y in ((-2, -3), (2, -4), (5, -5), (-6, -3))]
    if age < 2:
        rr = p.rng
        for i in range(46): t = rr.random(); x = mix(-7, 7, t) + rr.uniform(-1, 1); z = 1.4 + 4.6 * math.sin(t * math.pi) + rr.uniform(-0.5, 0.5); m = Scene(); a = math.atan2(4.6 * math.pi * math.cos(t * math.pi), 14); dx, dz = 0.42 * math.cos(a), 0.42 * math.sin(a); m.quad((-dx, 0, -dz), (dx, 0, dz), (dx, 0, dz + 0.03), (-dx, 0, -dz + 0.03), h("3a2c20")); p.put(m, x, -0.5 + rr.uniform(-1.5, 1.5), 1.0, 0, z)
    if age >= 3:
        for x, y, k in ((-8.0, -12, 1.4), (4.5, -13, 1.7), (9.5, -10, 1.2)): p.fire(x, y, k)
    if age >= 4:
        dusk(p); p.expo = 1.62; p.amb = p.amb * 1.35; p.stars = 0
        for x, y, r in ((-5.4, 1.0, 0.25), (-1.0, -2.2, 0.1), (3.4, 1.6, 0.3), (7.6, -3.0, 0.15)): p.put(tank(), x, y, 1.15, r)
        [p.man(p.rng.uniform(-9, 9), p.rng.uniform(-1, 6), 0.62, c, "rifle") for _ in range(22)]
def ship(m, age, reg, rng):
    W1, W2 = h("5a3d26"), h("7a5636")
    if age >= 3:                                              # iron: a long hull, a bridge, funnels
        C = h("3c434d") if age == 3 else h("7f8a92"); L = 1.9
        pr = [(-L, 0.0), (-L * 0.9, 0.30), (L * 0.55, 0.32), (L * 1.02, 0.0)]; full = pr + [(x, -y) for x, y in pr[-2:0:-1]]; nn = len(full)
        for i in range(nn): a, b = full[i], full[(i + 1) % nn]; f = lambda q: 0.46 + 0.16 * max(0, q[0] / L) ** 2; m.quad((a[0] * 0.95, a[1] * 0.7, 0), (b[0] * 0.95, b[1] * 0.7, 0), (*b, f(b)), (*a, f(a)), C); m.tri((*a, f(a)), (*b, f(b)), (0, 0, 0.46), h("8a7a62"))
        m.prism(-0.1, 0, 1.3, 0.40, 0.46, 0.26, T.WHITE); m.prism(0.28, 0, 0.42, 0.34, 0.72, 0.30, T.WHITE); m.prism(0.28, 0, 0.5, 0.40, 1.02, 0.05, C)
        for i in range(3 if age == 3 else 1): m.cyl(-0.55 + 0.32 * i, 0, 0.10, 0.70, 0.62, h("a8402e") if age == 3 else C); m.cyl(-0.55 + 0.32 * i, 0, 0.105, 1.24, 0.10, h("1c1c20"))
        for x, hh in ((0.95, 1.3), (-1.2, 1.2)): m.prism(x, 0, 0.035, 0.035, 0.46, hh, h("4a4238"))
        for x in (1.05, -1.35): m.prism(x, 0, 0.34, 0.28, 0.48, 0.17, C); m.prism(x + (0.36 if x > 0 else -0.36), 0, 0.5, 0.05, 0.56, 0.05, h("2c3036"))
        return
    n = 12; L = 1.15 if age < 2 else 1.35; bm = 0.32; dk = lambda t: 0.36 + 0.34 * abs(t - 0.45) ** 1.8 * (2.2 if t < 0.45 else 1.7) + (0.16 if age == 2 and t < 0.24 else 0.0); wd = lambda t: bm * (math.sin(math.pi * min(1, 0.16 + 0.84 * t)) ** 0.6 if t < 0.999 else 0.02)
    for i in range(n):
        a, b = i / n, (i + 1) / n; xa, xb = (a * 2 - 1) * L, (b * 2 - 1) * L
        for sg in (-1, 1):
            for z0, z1, w0, w1, c in ((0.0, 0.55, 0.55, 0.95, W1), (0.55, 0.72, 0.95, 1.0, h("b08a4a") if age == 2 else W2), (0.72, 1.0, 1.0, 0.98, W1)):
                m.quad((xa * 0.93, sg * wd(a) * w0, dk(a) * z0), (xb * 0.93, sg * wd(b) * w0, dk(b) * z0), (xb, sg * wd(b) * w1, dk(b) * z1), (xa, sg * wd(a) * w1, dk(a) * z1), c)
        m.quad((xa, -wd(a), dk(a) * 0.9), (xb, -wd(b), dk(b) * 0.9), (xb, wd(b), dk(b) * 0.9), (xa, wd(a), dk(a) * 0.9), W2)
    if age < 2 and reg not in ("arab", "turan", "china", "japan", "india", "africa"): [m.quad((x, 0.28, 0.30), (x + 0.03, 0.28, 0.30), (x - 0.12, 0.75, 0.0), (x - 0.15, 0.75, 0.0), W2) for x in np.arange(-0.8, 0.8, 0.14)]
    sail = h("eadfc6") if reg not in ("china", "japan", "seasia") else h("b8703f"); masts = [(0.05, 1.75, 0.62)] if age == 0 else ([(-0.5, 1.35, 0.42), (0.18, 1.8, 0.56)] if age == 1 else [(-0.72, 1.75, 0.40), (-0.05, 2.2, 0.52), (0.62, 1.95, 0.44)])
    def cloth(x, w, zb, zt, k, col):                                     # a sail full of wind
        g = 7
        for i in range(g):
            for j in range(4):
                a, b = i / g, (i + 1) / g; c, d = j / 4, (j + 1) / 4; F = lambda u, v: (x + (u * 2 - 1) * w * (1 - 0.14 * v) + 0.10 * k, 0.05 + 0.26 * math.sin(math.pi * u) * math.sin(math.pi * (0.12 + 0.8 * v)), zb + (zt - zb) * v - 0.05 * math.sin(math.pi * u) * (1 - v)); sh = 0.80 + 0.22 * math.sin(math.pi * (a + b) / 2) * (0.7 + 0.3 * v0(c)); m.quad(F(a, c), F(b, c), F(b, d), F(a, d), tuple(min(1, q * sh) for q in col), 0.06)
                if reg in ("china", "japan") and i == 0: m.quad(F(0, c), F(1, c), F(1, c + 0.05), F(0, c + 0.05), h("5a3a24"))
    v0 = lambda c: 1 - c
    for i, (x, hh, w) in enumerate(masts):
        m.prism(x, 0, 0.045, 0.045, 0.3, hh + 0.12, h("4a3626"))
        if reg in ("arab", "turan", "india", "africa") and age < 3: g = [(x - 0.62, 0.1, 0.62), (x + 0.75, 0.1, 0.55), (x + 0.34, 0.1, 0.34 + hh)]; m.tri(*g, sail, 0.10); m.tri((x - 0.62, 0.14, 0.62), (x + 0.1, 0.30, 0.55), (x + 0.34, 0.12, 0.34 + hh), tuple(v * 0.94 for v in sail), 0.10)
        elif age == 2: z = 0.52; [cloth(x, w * f, z + a * hh, z + b * hh, 1, sail) for f, a, b in ((1.0, 0.0, 0.40), (0.86, 0.43, 0.70), (0.66, 0.73, 0.92))]
        else: cloth(x, w * (1.15 if age == 0 else 1.0), 0.58, 0.30 + hh * 0.92, 1, sail); m.prism(x, 0.04, w * 2.2, 0.04, 0.30 + hh * 0.92, 0.04, h("4a3626"))
        m.quad((x, 0, 0.42 + hh), (x + 0.02, 0, 0.36 + hh), (x + 0.42, 0.05, 0.40 + hh), (x + 0.42, 0.05, 0.42 + hh), h("b83428"), 0.2)
    if age == 2: m.quad((L * 0.9, 0, 0.62), (L * 0.9, 0, 0.67), (L * 1.42, 0, 0.92), (L * 1.42, 0, 0.90), h("4a3626")); m.tri((0.70, 0.02, 1.7), (L * 1.38, 0.02, 0.92), (0.78, 0.10, 0.80), sail, 0.12)
def frame(p, kind=None):                                    # dark trees at the picture's sides lead the eye to the middle
    for x, y, k in ((-4.7, 5.4, 2.3), (-6.9, 2.6, 2.5), (5.0, 5.0, 2.4), (7.4, 1.9, 2.6), (-8.8, -0.6, 2.4), (9.3, -1.4, 2.4)): p.tree(x, y, k, kind)
def tank():
    m = Scene(); C = h("5f6848"); D = h("3a3c34")
    for y in (-0.62, 0.62): m.prism(0, y, 2.5, 0.42, 0.06, 0.5, D); m.prism(0, y, 2.9, 0.42, 0.24, 0.24, D)
    m.prism(0, 0, 2.5, 1.0, 0.36, 0.42, C); m.prism(-0.1, 0, 1.2, 0.95, 0.78, 0.40, tuple(v * 1.08 for v in C)); m.prism(1.15, 0, 1.6, 0.11, 0.94, 0.11, D); m.cyl(-0.3, 0.1, 0.2, 1.18, 0.1, C); return m
def ruin(p, age, reg="west"):                            # after a defeat: smoke over a broken field
    land(p, reg); dusk(p); p.sun = V(0.3, -0.9, 0.13); p.fog = 0.013; p.sat = 0.9; p.ground = tuple(tuple(v * 0.66 for v in c) for c in p.ground); p.trees = "dead"; p.town(2, age, reg, -5, -15, 1.0); p.expo = 1.15; p.stars = 0
    for x, y, k in ((-6.5, -13, 1.2), (6.5, -11, 1.0)): p.fire(x, y, k)
    for x, y in ((2, -6), (-3, -3), (8, -4), (-9, -6)): p.smoke(x, y, p.hz(x, y), 0.9, 6.0, V(0.24, 0.20, 0.19), 0.72)
    f = Scene(); p.flag(1.2, 3.0, 3.0, h("6a2a24"), 1.5); p.wood(26, -14, 14, -12, 2, 1.9, "dead"); rr = p.rng
    for i in range(46): x, y = rr.uniform(-9, 9), rr.uniform(-5, 7); m = Scene(); a = rr.uniform(-0.9, 0.9); L = rr.uniform(0.5, 1.1); m.quad((0, 0, 0), (0.05, 0, 0), (0.05 + L * math.sin(a), 0, L * math.cos(a)), (L * math.sin(a), 0, L * math.cos(a)), h("2f2820")); p.put(m, x, y, 1.0, rr.uniform(0, 3))
    [p.man(rr.uniform(-6, 6), rr.uniform(-1, 4), 0.62, h("4a4440"), None) for _ in range(7)]; p.over.append(("birds", (-2, -10, 7.5), 15))
def plague(p, age, reg="west"):
    land(p, reg); grim(p); p.tint = V(0.96, 1.02, 0.86); p.ground = (h("6a6a48"), h("747050"), h("5e5644")); p.trees = "dead"; p.town(2, age, reg, 0.5, -10, 1.15); frame(p, "dead"); p.wood(40, -20, 20, -24, 2, 1.7, "dead", lambda x, y: abs(x) < 5); rr = p.rng
    for i in range(24): x, y = rr.uniform(-8.5, 8.5), rr.uniform(-3.5, 6); m = Scene(); m.prism(0, 0, 0.09, 0.09, 0, 1.0, T.WOOD); (m.prism(0, 0, 0.5, 0.09, 0.62, 0.09, T.WOOD) if reg not in ("arab", "turan", "china", "japan", "india", "africa") and age > 0 else m.prism(0, 0, 0.4, 0.14, 0, 0.75, T.STONE)); p.put(m, x, y, 0.75, rr.uniform(-0.2, 0.2))
    for x, y in ((-5.5, -5), (6, -6)): p.fire(x, y, 0.7); p.smoke(x, y, p.hz(x, y) + 0.4, 1.2, 9, V(0.20, 0.21, 0.18), 0.85)
    [p.man(rr.uniform(-3.5, 3.5), rr.uniform(-2, 4), 0.62, h("3a3634"), None) for _ in range(8)]; p.over.append(("birds", (2, -10, 7), 13))
def harvest(p, age, reg="west"):
    land(p, reg); gold(p); p.fields = 1.0; p.eye = V(0, 13, 3.6); p.town(1, age, reg, 4.5, -11, 1.25); p.town(0, age, reg, -9, -14, 1.2); rr = p.rng; p.wood(80, -30, 30, -40, -9, 1.0, None, lambda x, y: abs(x - 4.5) < 5 and y > -16)
    for i in range(16): x, y = rr.uniform(-8, 6), rr.uniform(-5, 5); m = Scene(); m.turn(0, 0, [(0.30, 0), (0.16, 0.42), (0.30, 0.75), (0, 0.8)], h("d8ae4a"), 8); p.put(m, x, y, 0.8)
    frame(p)
    [p.man(rr.uniform(-6, 7), rr.uniform(-4, 4), 0.6, rr.choice([h("a8885a"), h("5a7088"), h("b0a080")]), None) for _ in range(14)]
def drought(p, age, reg="west"):
    land(p, reg); day(p); p.sun = V(0.12, -0.80, 0.42); p.sunc = V(1.0, 0.85, 0.60) * 2.0; p.top = V(0.62, 0.58, 0.46); p.hor = V(0.98, 0.84, 0.60); p.clouds = 0.05; p.ground = (h("b0905a"), h("a07a4a"), h("8a6a48")); p.fog = 0.013; p.trees = "dead"; p.sat = 0.9; p.town(1, age, reg, -4, -11, 1.1); p.wood(34, -14, 14, -14, 4, 1.9, "dead", lambda x, y: math.hypot(x + 4, y + 11) < 4); rr = p.rng
    [p.man(rr.uniform(-1.5, 6), rr.uniform(-4, 4), 0.62) for _ in range(9)]; p.over.append(("birds", (3, -10, 8.5), 6))
def voyage(p, age, reg="west"):                          # ships on the open sea
    land(p, reg); day(p); gold(p) if age % 2 else None; p.eye = V(0, 13, 2.4); p.look = V(0, -12, 2.8); p.z = p.z * 0 - 0.6 + 9 * sst(-85, -112, GY) * fbm(GX * 0.07, GY * 0.05, p.seed, 5); p.water = 0.0; p.wind = 1.5; p.clouds = 0.65; p.waterc = V(0.05, 0.20, 0.27)
    for x, y, k, r in ((-2.6, 0.6, 1.7, 0.22), (4.6, -5.0, 1.7, 0.12), (-9.0, -9, 1.7, 0.2), (12, -15, 1.7, 0.1), (1.0, -20, 1.7, 0.1)): q = Scene(); ship(q, age, reg, p.rng); p.put(q, x, y, k, r, -0.12)
    p.over.append(("birds", (3, -6, 6.4), 8, V(0.96, 0.95, 0.92)))
def learn(p, age, reg="west"):                           # an observatory under the stars
    land(p, reg); night(p); p.clouds = 0.25; p.stars = 1.7; p.eye = V(0, 13, 1.7); p.look = V(0, -10, 4.0); d = np.hypot((GX - 2.4) * 0.7, GY + 6); p.z = p.z + 1.7 * (1 - sst(1.6, 7.0, d)); p.flat(2.4, -6, 2.4); m = Scene(); a = min(age, 4); st = ({"turan": T.BAKED, "arab": T.PLASTER, "china": T.PLASTER}.get(reg, T.STONE)) if a < 4 else T.WHITE
    if age == 5: m.prism(0, 0, 1.6, 1.4, 0, 0.9, T.WHITE, None, 0, T.WALL); m.taper(0, 0, 0.9, 0.9, 0.9, 0.8, 0.5, h("b8bcc0")); RR = 1.75; D3 = lambda a, t: (RR * t * math.cos(a), 0.55 - 0.62 * t * t + RR * t * math.sin(a) * 0.45, 2.7 + RR * t * math.sin(a) * 0.86 + 0.30 * t * t); [m.quad(D3(i * 0.3142, t), D3(i * 0.3142 + 0.3142, t), D3(i * 0.3142 + 0.3142, t + 0.25), D3(i * 0.3142, t + 0.25), tuple(v * (0.92 if i % 2 else 1.0) for v in h("e8ecf0")), 0.05) for i in range(20) for t in (0, 0.25, 0.5, 0.75)]; m.prism(0, 1.3, 0.06, 0.06, 2.6, 0.9, h("8a8f96")); m.prism(-2.4, 0.2, 2.0, 1.4, 0, 0.8, T.WHITE, None, 0, T.FLOORS)
    else: m.cyl(0, 0, 1.25, 0, 1.6, st, T.WALL); m.cyl(0, 0, 1.42, 1.55, 0.14, st); (m.melon(0, 0, 1.12, 1.69, T.TURQ, 1.15) if reg == "turan" else m.dome(0, 0, 1.2, 1.69, h("8a6a3a") if a < 2 else (h("5f8f84") if a < 4 else T.WHITE))); m.prism(0.2, 0.55, 0.22, 2.2, 2.3, 0.22, h("c9a24b")); m.prism(-2.2, 0.2, 2.4, 1.5, 0, 1.1, st, None, 0, T.WALL); (m.swoop(-2.2, 0.2, 2.4, 1.5, 1.1, 0.7, T.GREY) if reg == "china" else (None if reg in ("turan", "arab") else m.gable(-2.2, 0.2, 2.4, 1.5, 1.1, 0.6, T.TILE if a < 3 else T.SLATE)))
    p.put(m, 2.4, -6, 1.0, 0.0, None, 1); p.over.append(("glow", (2.4, -5.0, p.hz(2.4, -6) + 2.4), 2.6, V(1.0, 0.72, 0.36) * 0.30)); p.town(2 if a < 4 else 3, age, reg, -9, -17, 1.0); p.wood(70, -24, 24, -26, 3, 1.2, None, lambda x, y: math.hypot(x - 2, y + 6) < 4.4 or math.hypot(x + 9, y + 17) < 5)
    [p.man(x, -1.2 + 0.4 * i, 0.62, h("5a4a6a"), None) for i, x in enumerate((0.2, 1.0, 4.6))]
def pact(p, age, reg="west"):                            # envoys meet between two camps, by a river at dawn
    land(p, reg); gold(p); p.sun = V(0.5, -0.82, 0.24); p.sunc = V(1.0, 0.78, 0.56) * 1.5; p.hor = V(0.98, 0.80, 0.66); p.top = V(0.40, 0.55, 0.74); p.coast(lambda x, y: np.abs(y + 15 + 1.8 * np.sin(x * 0.22)) - 2.4); c, d = COATS[p.way][age], COATS2[p.way][age]; p.eye = V(0, 13, 2.7)
    for sx, col in ((-1, c), (1, d)):
        for x, y, k in ((5.4, -3.6, 1.5), (8.2, -5.4, 1.4), (10.8, -3.0, 1.5)): m = Scene(); (m.hip(0, 0, 2.0, 1.7, 0.7, 1.0, h("e8dcc0"), 0, 0.10), m.prism(0, 0, 2.0, 1.7, 0, 0.7, h("dccfae")), m.prism(0, 0, 0.05, 0.05, 1.7, 0.5, T.WOOD)) if age < 4 else (m.prism(0, 0, 2.2, 1.6, 0, 0.9, h("6a7058")),); p.put(m, sx * x, y, k * 0.8)
        p.flag(sx * 2.6, 0.4, 3.2, col); [p.man(sx * p.rng.uniform(1.0, 4.2), p.rng.uniform(-1.6, 1.8), 0.66, tuple(v * p.rng.uniform(0.85, 1.15) for v in col)) for _ in range(9)]
    m = Scene(); m.prism(0, 0, 1.3, 0.7, 0.42, 0.08, T.WOOD); [m.prism(a, b, 0.08, 0.08, 0, 0.42, T.WOOD) for a in (-0.55, 0.55) for b in (-0.27, 0.27)]; m.prism(0.1, 0, 0.5, 0.35, 0.50, 0.02, T.WHITE); p.put(m, 0, 0.2, 1.0); p.wood(90, -30, 30, -42, -10, 1.0, None, None); p.over.append(("birds", (0, -14, 7), 7, V(0.98, 0.96, 0.92)))
def storm(p, age, reg="west"):
    land(p, reg); grim(p); p.sat = 0.95; p.top = V(0.10, 0.12, 0.17); p.hor = V(0.34, 0.38, 0.42); p.cloudc = V(0.42, 0.46, 0.54); p.amb = V(0.34, 0.40, 0.50) * 0.85; p.disc = 0; p.fog = 0.016; p.coast(lambda x, y: -x * 0.9 - 1.5 + 0.2 * (y + 8)); p.wind = 2.6; p.waterc = V(0.06, 0.13, 0.17); p.town(2, age, reg, -8, -11, 1.1, 0, 0.45); q = Scene(); ship(q, age, reg, p.rng)
    R = np.array([[math.cos(0.3), 0, math.sin(0.3)], [0, 1, 0], [-math.sin(0.3), 0, math.cos(0.3)]]); q.t = [(R @ a, R @ b, R @ c, d, g, m) for a, b, c, d, g, m in q.t]; p.put(q, 2.6, -2.2, 1.45, 0.2, -0.1); p.over += [("bolt", (6.5, -40, 1.0),), ("glow", (6.5, -40, 9), 22, V(0.5, 0.6, 0.85) * 0.5), ("rain", (0, -10, 0), 1.0)]; p.wood(30, -18, -3, -20, 2, 1.3, None, lambda x, y: math.hypot(x + 8, y + 11) < 4.5)
def frontier(p, age, reg="west"):                        # a wall and a fort against the mountains
    land(p, reg); day(p); p.eye = V(0, 13, 4.0); p.look = V(0, -12, 2.5); p.z = p.z + 1.6 * (1 - sst(2.0, 8.0, np.abs(GY + 10 + 1.6 * np.sin(GX * 0.25)))) + 7 * sst(-20, -60, GY) * fbm(GX * 0.06, GY * 0.06, p.seed + 3, 5, True); p.snow = 7.5
    if age < 2 or (reg in ("china", "japan") and age < 4):
        m = lambda: None
        for i in range(-16, 17):
            x = i * 1.25; y = -10 - 1.6 * math.sin(x * 0.25); r = math.atan2(-1.6 * 0.25 * math.cos(x * 0.25), 1); q = Scene(); q.prism(0, 0, 1.4, 0.5, -0.6, 1.75, T.STONE, None); [q.prism(a, 0.2, 0.2, 0.1, 1.15, 0.2, T.STONE) for a in (-0.5, -0.1, 0.3)]
            if i % 5 == 0: q.prism(0, 0, 1.0, 1.0, -0.6, 2.7, T.STONE); [q.prism(a, b, 0.22, 0.22, 2.1, 0.22, T.STONE) for a in (-0.4, 0.4) for b in (-0.4, 0.4)]
            p.put(q, x, y, 1.0, r)
    p.flat(0.5, -8.4, 3.4); p.put(T.fort_model(1, age, reg), 0.5, -8.4, 1.1); p.ranks(-3.8, 0.6, 7, 2, 0.6, COATS[p.way][age], ARM[age], flag=p.fl); p.wood(120, -30, 30, -34, 3, 1.3, None, lambda x, y: math.hypot(x, y + 8) < 5 or (abs(x + 3.8) < 5 and y > -1) or abs(y + 10 + 1.6 * math.sin(x * 0.25)) < 1.5)
def industry(p, age, reg="west"):                        # work: smithies, mills, then factories
    land(p, reg); gold(p) if age < 3 else dusk(p); p.lights = 0.0 if age < 3 else 0.9; p.expo = 1.0 if age < 3 else 1.3; p.coast(lambda x, y: np.abs(y + 2.5 + 1.2 * np.sin(x * 0.2)) - 1.5); p.town(2, age, reg, 6.5, -14, 1.0)
    for x, y, k in ((-6.5, -9.5, 1.5), (-1.2, -11, 1.5), (3.4, -9.0, 1.2)): p.flat(x, y, 3.0); p.put(T.work_model(age, reg), x, y, k, 0.0, None, 1); q = (1.9 * k, -0.5 * k, 2.8 * k) if age >= 3 else (0.2 * k, -0.6 * k, 1.75 * k); p.smoke(x + q[0], y + q[1], p.hz(x, y) + q[2], 0.42 * k, 5.5, V(0.34, 0.30, 0.29) if age >= 3 else V(0.75, 0.72, 0.68), 0.85)
    [p.man(p.rng.uniform(-8, 8), p.rng.uniform(-7, -5), 0.6) for _ in range(14)]; p.wood(40, -30, 30, -36, -14, 1.0, None, lambda x, y: abs(x) < 10 and y > -18)

CITY = {"court": court, "faith": faith, "trade": trade, "triumph": triumph}                       # drawn for each of the twelve ways of building
LANDS = {"burn": burn, "unrest": unrest, "war": war, "ruin": ruin, "plague": plague, "harvest": harvest, "drought": drought, "voyage": voyage, "learn": learn, "pact": pact, "storm": storm, "frontier": frontier, "industry": industry}       # drawn for three lands
def names(): return [f"{k}_{a}_{r}" for k in CITY for a in range(T.AGES) for r in T.STYLES] + [f"{k}_{a}_{r}" for k in LANDS for a in range(T.AGES) for r in ("west", "middle", "east")]
def make(job):
    global W, H, FOCAL
    out, name = job; k, a, r = name.split("_"); a = int(a); W, H = (1344, 456) if k in WIDE else (896, 304); FOCAL = 0.80 * W; p = Pic(name, zlib.crc32((k + str(min(a, 4))).encode())); p.age = a; p.way = WAY.get(r, r); st = {"west": "europe", "east": "china", "middle": "turan" if a > 0 else "arab"}.get(r, r); p.fl = FLAG[st]
    (CITY.get(k) or LANDS[k])(p, a, st); im = Image.fromarray(p.paint()); im.save(os.path.join(out, name + ".webp"), quality=80, method=6); return name
if __name__ == "__main__":
    from multiprocessing import Pool
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "godot/data/scenes"); os.makedirs(out, exist_ok=True); todo = sys.argv[2:] or names()
    with Pool(int(os.environ.get("JOBS", 4))) as pool:
        for n in pool.imap_unordered(make, [(out, n) for n in todo]): print(n, flush=True)
