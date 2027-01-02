"""The wonders of the world, modelled on the bench (wonder_kit, kit3d, sculpt) and lit by one sun: data/wonders.pic, 8 x 5 cells of 256, and data/wonders/<name>.pic, 512 each.
  python wonders.py render <dir> [names]   one picture each (1024 px; SAMPLES, SCALE in percent for drafts)      python wonders.py sheet <dir>   the sheet and the large pictures
Needs bpy, numpy, scikit-image; the sheet needs pillow. +Y is up, +Z the front; a model stands on y = 0 and is about 2 wide."""
import math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
CELL, COLS, FOOT, SHOT = 256, 8, .93, 1024; BIG = os.path.join(ROOT, "godot/data/wonders")
# the cells in order: TBWonders.LIST first, then the second state of four of them (TBMapWonders.PIC)
ORDER = ["giza", "stonehenge", "gardens", "zeus", "parthenon", "mausoleum", "artemis", "colossus", "pharos", "sanchi", "greatwall", "petra", "colosseum", "teotihuacan", "sophia", "borobudur", "chichen", "angkor", "lalibela", "notredame",
         "djenne", "zimbabwe", "pisa", "forbidden", "registan", "machu", "basil", "himeji", "taj", "potala", "liberty", "eiffel", "redeemer", "goldengate", "opera", "burj", "parthenon_ruin", "colosseum_ruin", "sophia_minarets", "registan_first"]
SIN, COS, PI, TAU = math.sin, math.cos, math.pi, 2 * math.pi

if len(sys.argv) > 1 and sys.argv[1] == "render":
    from wonder_kit import *
    import wonder_kit as W_

    # ------------------------------------------------------------ figures
    def man(c, J, s=1.0, heavy=1.0):
        """a body from its joints: J has pelvis, chest, head, and l / r of shoulder, elbow, hand, knee, foot (any may be missing)"""
        V = {k: np.array(v, float) for k, v in J.items()}; q = s * heavy; P, H = V["pelvis"], V["chest"]; up = (H - P) / np.linalg.norm(H - P)
        c.ell(tuple(P), (.088 * q, .075 * q, .070 * q), k=.03 * s); c.cap(tuple(P), tuple(H), .070 * q, .092 * q, k=.04 * s); c.ell(tuple(H), (.110 * q, .095 * q, .076 * q), k=.04 * s)
        if "head" in V: N = H + up * .10 * s; c.cap(tuple(N), tuple(V["head"]), .036 * q, .034 * q, k=.03 * s)
        for d in "lr":
            if d + "shoulder" in V:
                S_ = V[d + "shoulder"]; c.ell(tuple(S_), .046 * q, k=.04 * s); c.cap(tuple(H + up * .04 * s), tuple(S_), .045 * q, .042 * q, k=.04 * s)
                if d + "elbow" in V: E = V[d + "elbow"]; c.cap(tuple(S_), tuple(E), .036 * q, .027 * q, k=.02 * s); c.ell(tuple(S_ * .6 + E * .4), .036 * q, k=.02 * s)
                if d + "hand" in V: D = V[d + "hand"]; c.cap(tuple(E), tuple(D), .028 * q, .017 * q, k=.015 * s); c.ell(tuple(D + (D - E) / np.linalg.norm(D - E) * .03 * s), (.022 * q, .022 * q, .022 * q), k=.012 * s)
            if d + "knee" in V:
                E = V[d + "knee"]; hip = P + np.array([(1 if J[d + "knee"][0] > J["pelvis"][0] else -1) * .045 * s, 0, 0]); c.cap(tuple(hip), tuple(E), .062 * q, .040 * q, k=.03 * s)
                if d + "foot" in V: D = V[d + "foot"]; c.cap(tuple(E), tuple(D), .041 * q, .023 * q, k=.015 * s); c.ell(tuple(E * .68 + D * .32 + np.array([0, 0, -.006 * s])), .043 * q, k=.02 * s); c.ell((D[0], D[1] - .010 * s, D[2] + .035 * s), (.024 * q, .020 * q, .058 * q), k=.02 * s)
        return c
    def face(c, h, s=1.0, beard=False):                                                                                                 # a head of height .13 s, looking along +z
        x, y, z = h; E = lambda p, r, **k: c.ell((x + p[0] * s, y + p[1] * s, z + p[2] * s), tuple(a * s for a in r), **{**k, "k": k.get("k", .012) * s})
        E((0, .006, -.004), (.044, .056, .052), k=.02); E((0, -.026, .010), (.034, .036, .038), k=.02); c.cap((x, y + .012 * s, z + .046 * s), (x, y - .012 * s, z + .058 * s), .006 * s, .010 * s, k=.008 * s); E((0, .017, .043), (.032, .006, .012), k=.008)
        for q in (-1, 1): E((q * .017, .004, .052), (.012, .008, .011), k=.005, cut=True); E((q * .017, .004, .041), (.010, .006, .009), k=.003); E((q * .045, -.002, -.004), (.008, .016, .010), k=.005)
        E((0, -.030, .046), (.014, .004, .007), k=.004); E((0, -.037, .044), (.011, .004, .007), k=.004); E((0, -.052, .034), (.016, .012, .014), k=.01)
        if beard: [E((q * .012, -.058 - .004 * (2 - abs(q)), .030 - .005 * abs(q)), (.013, .026, .014), k=.008) for q in (-2, -1, 0, 1, 2)]
        return c
    def locks(c, h, s=1.0, n=13, r=.050, y=.02, size=.017):                                                                              # curls in rows round a head, the face left free
        for j, (yy, rr, k) in enumerate(((y + .030, .62, n - 4), (y + .010, .92, n), (y - .012, 1.0, n), (y - .034, .98, n - 2))):
            for i in range(k): a = PI * .80 + (i + .5 * (j % 2)) / k * PI * 1.40; c.ell((h[0] + r * rr * COS(a) * s, h[1] + yy * s, h[2] - .004 * s + r * 1.02 * rr * SIN(a) * s), size * s, k=.005 * s)
    _F = {}
    def folk(x, y, z, h, m, ry=0, k=0):
        """a small robed figure, one of three"""
        key = (m, k)
        if key not in _F or _F[key].name not in bpy.data.objects:
            c = Clay(); c.cap((0, .02, 0), (0, .52, 0), .135, .085, k=.05); c.ell((0, .68, 0), (.125, .14, .085), k=.06); c.cap((0, .78, 0), (0, .88, .01), .04); c.ell((0, .92, .012), (.058, .075, .065), k=.02)
            for i in range(9): a = TAU * i / 9; c.cap((.13 * COS(a), .01, .13 * SIN(a)), (.07 * COS(a + .3), .55, .06 * SIN(a + .3)), .022, .010, k=.02)
            if k == 0: c.cap((.11, .76, 0), (.17, .56, .04), .034, .028); c.cap((.17, .56, .04), (.08, .50, .13), .028, .02); c.cap((-.11, .76, 0), (-.16, .54, .02), .034, .028); c.cap((-.16, .54, .02), (-.15, .36, .07), .026, .02)
            elif k == 1: c.cap((.11, .76, 0), (.22, .88, .03), .034, .028); c.cap((.22, .88, .03), (.20, 1.06, .05), .026, .02); c.cap((-.11, .76, 0), (-.18, .58, .05), .034, .028); c.cap((-.18, .58, .05), (-.05, .58, .13), .026, .02)
            else: c.cap((.11, .76, 0), (.15, .55, .08), .034, .028); c.cap((.15, .55, .08), (.05, .62, .14), .026, .02); c.cap((-.11, .76, 0), (-.20, .66, .05), .034, .028); c.cap((-.20, .66, .05), (-.26, .84, .06), .026, .02)
            o = c.mesh(m, .022); _F[key] = o; o.location = (x, y, z); o.scale = (h,) * 3; o.rotation_euler = (0, math.radians(ry), 0); return o
        o = copy(_F[key], x, y, z, ry, h); return o
    def palmette(x, y, z, h, m): B(x, y, z, h * .5, h * .12, h * .34, m, .002); [box((x + .42 * h * SIN(a), y + h * .12 + .42 * h * COS(a) * (1.15 - .25 * abs(a)), z), (h * .15, h * .78 * (1 - .22 * abs(a)), h * .10), m, h * .045, (0, 0, -math.degrees(a))) for a in np.linspace(-1.15, 1.15, 7)]
    # ------------------------------------------------------------ the temples of the Greeks
    def temple(w, d, nx, nz, h, r, steps=3, roof="tile", stone="marble", ruin=False, deep=False, gold=False, order="dor", sh=.026):
        for i in range(steps): s = (steps - i) * .034; B(0, i * sh, 0, w + .03 + s, sh, d + .03 + s, stone, .003)
        y = steps * sh; c0 = column(0, -5, 0, r, h, "marble_s", 16, order); gone = set()
        if ruin: gone = {(nx - 1, j) for j in range(6, 11)} | {(0, j) for j in range(7, 10)}
        px = lambda i: -w / 2 + r * 1.3 + i * (w - 2.6 * r) / (nx - 1); pz = lambda j: d / 2 - r * 1.3 - j * (d - 2.6 * r) / (nz - 1)
        for i in range(nx):
            for j in range(nz):
                if (i in (0, nx - 1) or j in (0, nz - 1) or (deep and (i in (1, nx - 2) or j in (1, 2, nz - 2)))) and (i, j) not in gone: copy(c0, px(i), y, pz(j))
                elif (i, j) in gone and j % 3 == 1: C(px(i), y, pz(j), r, h * R.uniform(.12, .45), "marble_s", r * .97, 16)
        cw = w * (.60 if not deep else .50); cd = d * (.74 if not deep else .66)
        if not deep:
            for j in (1,): [copy(c0, px(i) * .80, y + .01, s * (d / 2 - r * 6.2), 0, .96) for i in range(1, nx - 1) for s in (-1, 1)]
        t = y + h; A = r * 2.2; eh = h * .13; fr = h * .15
        if not ruin:
            B(0, y, 0, cw, h, cd - .10, stone); B(0, y, cd / 2 - .048, cw * .30, h * .80, .012, "dark"); [B(s * cw * .17, y, cd / 2 - .045, cw * .04, h * .84, .016, "marble_s") for s in (-1, 1)]; B(0, y + h * .84, cd / 2 - .045, cw * .42, h * .05, .018, "marble_s"); B(0, y, cd / 2 - .036, cw * .24, h * .78, .01, "bronze")
            B(0, t, 0, w, eh, d, "marble_s", .002); B(0, t + eh, 0, w + .006, h * .02, d + .006, "marble_s", .001); f = t + eh + h * .02; B(0, f, 0, w - .006, fr, d - .006, "red" if order == "dor" else "blue", .001)
            n1, n2 = (nx - 1) * 2 + 1, (nz - 1) * 2 + 1; tw = r * 1.05
            if order == "dor":
                P = []
                for i in range(n1): x = -w / 2 + tw / 2 + i * (w - tw) / (n1 - 1); P += [(x + e * tw * .34, f, s * (d / 2), 0) for e in (-1, 0, 1) for s in (-1, 1)]
                for i in range(n2): z = -d / 2 + tw / 2 + i * (d - tw) / (n2 - 1); P += [(s * (w / 2), f, z + e * tw * .34, 90) for e in (-1, 0, 1) for s in (-1, 1)]
                many(tw * .24, fr * .97, .008, "blue", P, .0008)
                for i in range(n1 - 1): x = -w / 2 + tw / 2 + (i + .5) * (w - tw) / (n1 - 1); folk(x, f + fr * .04, d / 2 - .002, fr * .86, "marble_s", 0, i % 3)                                # the carved squares between
                for i in range(n2 - 1): z = d / 2 - tw / 2 - (i + .5) * (d - tw) / (n2 - 1); folk(w / 2 - .002, f + fr * .04, z, fr * .86, "marble_s", 90, i % 3)
            else:
                n = int(w / .062); [folk(-w / 2 + (i + .5) * w / n, f + fr * .05, d / 2, fr * .9, "marble_s", 0, i % 3) for i in range(n)]; n = int(d / .062); [folk(w / 2, f + fr * .05, d / 2 - (i + .5) * d / n, fr * .9, "marble_s", 90, i % 3) for i in range(n)]
            g = f + fr; B(0, g, 0, w + .05, h * .035, d + .05, "marble_s", .002); many(.012, h * .022, .03, "marble_s", [(-w / 2 + (i + .5) * w / (n1 * 2), g - h * .022, d / 2 + .010, 0) for i in range(n1 * 2)] + [(w / 2 + .010, g - h * .022, d / 2 - (i + .5) * d / (n2 * 2), 90) for i in range(n2 * 2)], 0)
            g += h * .035; p = w * .155; ext([(-w / 2, 0), (w / 2, 0), (0, p)], .02, "red" if order == "dor" else "blue", (0, g, d / 2 - .022), .001); ext([(-w / 2, 0), (w / 2, 0), (0, p)], d - .10, stone, (0, g, 0), .001)
            a = math.degrees(math.atan2(p, w / 2)); L = math.hypot(p, w / 2)
            for s in (-1, 1): box((s * (w / 4 + .004), g + p / 2 + .006, d / 2 - .006), (L + .03, .020, .050), "marble_s", .002, (0, 0, -s * a)); box((s * (w / 4 + .004), g + p / 2 + .006, -d / 2 + .006), (L + .03, .020, .050), "marble_s", .002, (0, 0, -s * a))
            slopes(0, g + .006, 0, w, p, d + .03, roof, 0, .012, .028)
            for i in range(11):                                                                                                        # the gods in the gable: standing in the middle, seated, then lying in the corners
                x = (i - 5) * w * .077; hh = (p - .022) * (1 - abs(x) / (w * .5)) * .96 - .004
                if abs(i - 5) < 4: folk(x, g, d / 2 + .004, hh, "marble_s", -12 * (i - 5) / 5, i % 3)
                else: c = Clay(); q = 1 if x > 0 else -1; c.cap((x - q * .03, g + .016, d / 2 + .004), (x + q * .035, g + .010, d / 2 + .004), .012, .007); c.ell((x - q * .035, g + .028, d / 2 + .004), .009, k=.008); c.mesh("marble_s", .004)
            for s in (-1, 1): [C(s * (w / 2 + .024), g + .01, d / 2 - .03 - i * (d - .06) / (n2 - 1), .009, .016, "marble_s", .004, 8) for i in range(n2)]                                       # the heads of the lowest tiles
            for x, yy in ((0, p + .012), (-w / 2 - .01, .004), (w / 2 + .01, .004)): palmette(x, g + yy, d / 2, .070, "gold" if gold else "marble_s")
        else:
            E = lambda x, z, lx, lz, hh=eh, yy=t: B(x, yy, z, lx, hh, lz, stone, .004)
            for s, runs in ((1, ((d / 2, pz(5)), (pz(11), -d / 2))), (-1, ((d / 2, pz(6)), (pz(10), -d / 2)))):
                for z0, z1 in runs:
                    E(s * (w / 2 - r * 1.3), (z0 + z1) / 2, A, abs(z0 - z1)); E(s * (w / 2 - r * 1.3), (z0 + z1) / 2 + .03 * (1 if z0 > 0 else -1), A, abs(z0 - z1) - .10, fr, t + eh)
                    n = int(abs(z0 - z1) / .075); many(.022, fr * .96, .008, "marble_s", [(s * (w / 2 + .002), t + eh, z1 + .05 + (i + .5) * (abs(z0 - z1) - .1) / n, 90) for i in range(n)], .001)
            for s in (-1, 1): E(0, s * (d / 2 - r * 1.3), w, A); E(0, s * (d / 2 - r * 1.3), w, A, fr, t + eh); many(.022, fr * .96, .008, "marble_s", [(-w / 2 + .02 + i * (w - .04) / 14, t + eh, s * (d / 2 - r * 1.3 + A / 2 + .002), 0) for i in range(15)], .001); B(0, t + eh + fr, s * (d / 2 - r * 1.3), w + .03, .014, A + .03, "marble_s")
            g = t + eh + fr + .014; p = w * .155; ext([(-w / 2, 0), (w / 2, 0), (w * .36, p * .28), (w * .33, p * .16), (w * .24, p * .22), (w * .15, p * .50), (w * .10, p * .46), (0, p * .58), (-w * .05, p * .9), (-w * .13, p * .73), (-w * .22, p * .55), (-w * .30, p * .40)], .035, stone, (0, g, d / 2 - .05), .003); ext([(-w / 2, 0), (w / 2, 0), (w * .22, p * .55), (w * .08, p * .84), (0, p), (-w * .12, p * .76)], .035, stone, (0, g, -d / 2 + .05), .003)
            for x, z, lx, lz, q in ((-cw / 2, .30, .035, .62, .92), (-cw / 2, -.38, .035, .46, .55), (cw / 2, .46, .035, .30, .75), (cw / 2, -.50, .035, .30, .40), (0, -.62, cw, .035, .62), (-.12, .62, cw * .45, .035, .85)): B(x, y, z, lx, h * q, lz, stone, .004); B(x + (0 if lx < .1 else -lx * .2), y + h * q, z + (0 if lz < .1 else -lz * .15), lx if lx < .1 else lx * .5, h * .10, lz if lz < .1 else lz * .55, stone, .004)
            rubble(46, (-w * .42, w * .44), (-d * .42, d * .40), .030, "marble_s", y); rubble(26, (-w * .6, w * .85), (d / 2 + .07, d / 2 + .25), .034, "marble_s"); rubble(20, (w / 2 + .08, w / 2 + .28), (-d / 2, d / 2), .034, "marble_s")
            for x, z, q in ((w / 2 + .16, .12, 20), (w / 2 + .20, -.25, 75), (.20, d / 2 + .16, 100)): K.cyl((x, r, z), r, .09, "marble_s", bev=.002, seg=16).rotation_euler = (PI / 2, math.radians(q), 0)
        drop(c0)
    def parthenon(): ground("stone", 1.02, 1.5); temple(.94, 2.02, 8, 17, .36, .0265, roof="tile_m", gold=True); rubble(20, (-.8, .9), (-1.2, 1.25), .02, "rock")
    def parthenon_ruin(): ground("stone", 1.05, 1.5); temple(.94, 2.02, 8, 17, .36, .0265, ruin=True); scrub(lambda x, z: 0, 14, .95, 1.35, .030, lambda x, z: abs(x) > .66 or abs(z) > 1.2)
    def artemis(): ground("pave", 1.05, 1.45); temple(1.08, 1.98, 8, 17, .47, .0235, steps=9, roof="tile", deep=True, gold=True, order="ion", sh=.018); [tree(x, 0, z, .05, "cypress") for x, z in ((-.80, 1.10), (.80, 1.12), (.86, .62), (.86, .1), (.86, -.42))]
    def zeus():
        ground("pave", 1.15, .95); w = 1.46; zc = -.34
        for i in range(3): B(0, i * .035, 0, w + .22 - i * .075, .035, 1.16 - i * .075, "marble", .003)
        y = .105; H = 1.20; c0 = column(0, -5, 0, .060, H, "marble_s", 18, "dor")
        for i in range(6): copy(c0, -w / 2 + .08 + i * (w - .16) / 5, y, zc)
        for z in (-.02,): [copy(c0, s * (w / 2 - .08), y, z) for s in (-1, 1)]
        drop(c0); t = y + H; B(0, t, zc, w, .075, .17, "marble_s"); B(0, t + .075, zc, w + .01, .012, .18, "marble_s"); B(0, t + .087, zc, w - .01, .095, .155, "blue"); n = 21
        for s in (-1, 1): B(s * (w / 2 - .08), t, -.14, .15, .075, .40, "marble_s"); B(s * (w / 2 - .08), t + .087, -.14, .14, .095, .40, "blue"); B(s * (w / 2 - .08), t + .182, -.14, .20, .03, .44, "marble_s")
        many(.015, .090, .012, "marble_s", [(-w / 2 + .03 + i * (w - .06) / (n - 1) + e * .020, t + .088, zc + .078, 0) for i in range(n) for e in (-1, 0, 1) if i % 2 == 0], .001); [folk(-w / 2 + .03 + i * (w - .06) / (n - 1), t + .090, zc + .078, .085, "gold", 0, i % 3) for i in range(1, n, 2)]
        g = t + .182; B(0, g, zc, w + .07, .028, .25, "marble_s"); p = .25; ext([(-w / 2, 0), (w / 2, 0), (0, p)], .12, "red", (0, g + .028, zc - .01), .001); a = math.degrees(math.atan2(p, w / 2)); L = math.hypot(p, w / 2)
        for s in (-1, 1): box((s * (w / 4 + .01), g + .028 + p / 2 + .012, zc), (L + .06, .034, .27), "marble_s", .004, (0, 0, -s * a)); box((s * (w / 4 + .01), g + .028 + p / 2 + .034, zc), (L + .07, .014, .29), "tile", .002, (0, 0, -s * a))
        for i in range(11): x = (i - 5) * w * .078; folk(x, g + .028, zc + .070, (p - .03) * (1 - abs(x) / (w / 2)) * .92, "gold", 0, i % 3)
        for x, yy in ((0, p + .05), (-w / 2, .05), (w / 2, .05)): palmette(x, g + yy, zc + .08, .135, "gold")
        B(0, y, .09, .80, .05, .74, "marble_s"); B(0, y + .05, .09, .74, .10, .68, "dark"); [folk(-.33 + i * .060, y + .055, .432, .085, "gold", 0, i % 3) for i in range(12)]; [folk(.372, y + .055, .39 - i * .060, .085, "gold", 90, i % 3) for i in range(11)]; B(0, y + .15, .09, .78, .022, .72, "gold")       # the plinth of black stone with its golden frieze
        b = y + .172; x0 = .285; B(0, b + .28, -.06, .56, .05, .42, "gold", .006); B(0, b + .02, -.06, .50, .26, .36, "blue"); B(0, b + .33, -.245, .56, .52, .035, "ivory"); B(0, b + .40, -.228, .44, .36, .012, "gold")                     # the throne
        for s in (-1, 1):
            lathe([(0, 0), (.030, 0), (.020, .03), (.030, .10), (.018, .16), (.028, .24), (.028, .30), (.020, .32), (.026, .46), (0, .46)], "gold", (s * x0, b, .13), seg=14); B(s * x0, b, -.245, .05, .92, .05, "gold"); B(s * x0, b + .46, -.06, .055, .035, .44, "ivory", .006); sph((s * x0, b + .97, -.245), .038, "gold"); folk(s * x0, b + .495, .10, .13, "gold", 0, 1)
        B(0, b + .85, -.245, .60, .035, .055, "gold", .004); [folk(-.20 + i * .10, b + .885, -.245, .12, "gold", 0, i % 3) for i in range(5)]; B(0, b, .32, .40, .07, .20, "gold", .006)
        s = 1.28; J = dict(pelvis=(0, b + .40, -.10), chest=(0, b + .76, -.13), head=(0, b + .99, -.10), lshoulder=(-.19, b + .855, -.12), rshoulder=(.19, b + .855, -.12), lelbow=(-.34, b + .70, .0), lhand=(-.355, b + .90, .14), relbow=(.33, b + .62, .02), rhand=(.36, b + .68, .24), lknee=(-.13, b + .39, .25), rknee=(.13, b + .40, .25), lfoot=(-.115, b + .10, .29), rfoot=(.125, b + .10, .33))
        c = man(Clay(), J, s, 1.05); [c.ell((q * .058, b + .815, -.045), (.066, .050, .035), k=.03) for q in (-1, 1)]; [c.ell((q * .026, b + .70 - i * .055, -.028), (.026, .025, .022), k=.018) for q in (-1, 1) for i in range(3)]; h = (0, b + 1.04, -.085); face(c, h, 1.42); c.mesh("ivory", .0075)
        c = Clay(); locks(c, h, 1.42, 13, .047, .012, .019); [c.ell((q * .020, h[1] - .092 - .010 * (2 - abs(q)), h[2] + .048 - .010 * abs(q)), (.017, .036, .019), k=.010) for q in (-2, -1, 0, 1, 2)]; [c.ell((q * .045, h[1] - .060, h[2] + .035), (.016, .032, .018), k=.01) for q in (-1, 1)]; c.mesh("gold", .006); tube([(h[0] + .070 * COS(t), h[1] + .045, h[2] - .004 + .072 * SIN(t)) for t in np.linspace(0, TAU, 13)[:-1]], .008, "leaf3", cyclic=True)
        for i in range(18): t = TAU * i / 18; box((h[0] + .074 * COS(t), h[1] + .052 + .006 * (i % 2), h[2] - .004 + .076 * SIN(t)), (.018, .008, .034), "leaf2", .002, (30, 90 - math.degrees(t), 20))
        c = Clay(); q = lambda v: (v[0], b + v[1], v[2])                                                                                # the cloak: over the left shoulder, across the lap, falling to the feet in folds
        c.ell(q((0, .43, -.02)), (.20, .085, .16), k=.05); [c.cap(q((e * .10, .42, -.02)), q((e * .13, .41, .24)), .088, .070, k=.04) for e in (-1, 1)]; [c.cap(q((e * .13, .40, .25)), q((e * .125, .13, .29)), .066, .070, k=.04) for e in (-1, 1)]; c.box(q((0, .27, .22)), (.12, .14, .045), .03, .05)
        for i in range(21): e = (i - 10) / 10; c.path([q((e * .10, .495 - .05 * abs(e), .05)), q((e * .165, .44 - .05 * abs(e), .30 - .05 * abs(e))), q((e * .185, .25, .345 - .07 * abs(e))), q((e * .20, .085, .350 - .08 * abs(e)))], [.008, .012, .013, .017], k=.012)
        for i in range(6): u_ = i * .022; c.path([q((-.185 - u_ * .2, .905 - u_ * .4, -.10)), q((-.13 + u_, .74 - u_ * .6, .00)), q((.02 + u_, .56 - u_ * .5, .03)), q((.19, .47 - u_ * .3, .02))], [.016, .020, .020, .015], k=.014)
        for i in range(5): c.path([q((-.20 - i * .012, .90, -.15 + i * .01)), q((-.245 - i * .010, .66, -.12 + i * .02)), q((-.25 - i * .010, .42, -.06 + i * .03)), q((-.25, .30, -.03 + i * .03))], [.016, .020, .020, .014], k=.014)
        c.mesh("gold", .0085); lathe([(0, 0), (.012, 0), (.012, 1.28), (.018, 1.29), (.012, 1.31), (0, 1.31)], "gold", (-.365, b + .02, .165), seg=12); c = Clay(); e = (-.365, b + 1.36, .165); c.ell(e, (.022, .038, .024)); c.ell((e[0], e[1] + .042, e[2] + .010), .014, k=.01); [c.cap((e[0], e[1] + .01, e[2] - .01), (e[0] + f_ * .060, e[1] + .035, e[2] - .02), .012, .006, k=.01) for f_ in (-1, 1)]; c.mesh("gold", .005)
        folk(.375, b + .725, .275, .23, "gold", -40, 1); [box((.375 + e * .035, b + .90, .255), (.075, .075, .006), "gold", .002, (0, e * 25, e * 30)) for e in (-1, 1)]; [lathe([(0, 0), (.05, 0), (.014, .03), (.012, .22), (.045, .25), (.05, .29), (0, .27)], "bronze", (e * .52, y, .45), seg=16) for e in (-1, 1)]; [sph((e * .52, y + .305, .45), .030, "fire", (1, 1.5, 1)) for e in (-1, 1)]
    def horse(x, y, z, k, m, ry=0):
        c = Clay(); c.ell((0, .56, 0), (.125, .140, .30)); c.ell((0, .60, -.20), (.125, .14, .15), k=.06); c.ell((0, .58, .22), (.115, .15, .13), k=.06); c.cap((0, .66, .28), (0, .95, .46), .095, .055, k=.07); c.cap((0, .98, .46), (0, .84, .66), .058, .034, k=.03); [c.cap((s * .03, 1.02, .44), (s * .035, 1.09, .44), .014, .006, k=.01) for s in (-1, 1)]; [c.ell((0, .72 + i * .055, .26 + i * .030), (.018, .045, .05), k=.02) for i in range(6)]
        for s, fx, fz in ((-1, .30, .42), (1, .12, .34)): c.cap((s * .07, .50, .24), (s * .075, fx, fz), .048, .032); c.cap((s * .075, fx, fz), (s * .075, fx - .24 if fx > .2 else .02, fz - .05), .028, .022); 
        for s in (-1, 1): c.cap((s * .08, .52, -.22), (s * .085, .28, -.20), .065, .036); c.cap((s * .085, .28, -.20), (s * .085, .02, -.28 + s * .04), .030, .024)
        c.path([(0, .68, -.33), (0, .60, -.44), (0, .30, -.47)], [.03, .04, .015]); o = c.mesh(m, .022); o.location = (x, y, z); o.scale = (k,) * 3; o.rotation_euler = (0, math.radians(ry), 0); return o
    def lion(x, y, z, k, m, ry=0):
        c = Clay(); c.ell((0, .30, -.10), (.11, .13, .28)); c.ell((0, .36, .18), (.13, .17, .14), k=.06); c.ell((0, .52, .28), (.14, .15, .11), k=.05); c.ell((0, .53, .38), (.075, .08, .08), k=.03); c.ell((0, .50, .45), (.045, .04, .05), k=.02)
        for s in (-1, 1): c.cap((s * .08, .30, .22), (s * .08, .03, .26), .045, .035); c.cap((s * .09, .25, -.28), (s * .10, .03, -.28), .06, .035); c.ell((s * .08, .02, .30), (.035, .025, .05), k=.02)
        o = c.mesh(m, .022); o.location = (x, y, z); o.scale = (k,) * 3; o.rotation_euler = (0, math.radians(ry), 0); return o
    def mausoleum():
        ground("pave", 1.25, 1.10); B(0, 0, 0, 1.60, .030, 1.36, "marble"); B(0, .03, 0, 1.54, .030, 1.30, "marble"); L = [(1.44, 1.20, .25), (1.34, 1.10, .20), (1.24, 1.00, .18)]; y = .06
        for i, (w, d, h) in enumerate(L):
            B(0, y, 0, w, h, d, "lime2"); B(0, y + h - .020, 0, w + .02, .022, d + .02, "marble_s")
            if i < 2:
                n = 12 + 0 * i; hh = .135 if i == 0 else .12; w2, d2 = L[i + 1][:2]; zz, xx = (d + d2) / 4 + .004, (w + w2) / 4 + .004; [folk(-w / 2 + .06 + k * (w - .12) / (n - 1), y + h, zz, hh, "marble_s", 0, k % 3) for k in range(n)]; [folk(xx, y + h, d / 2 - .06 - k * (d - .12) / (n - 3), hh, "marble_s", 90, k % 3) for k in range(n - 2)]
            else: B(0, y + .045, 0, w + .004, .085, d + .004, "blue", .001); n = 22; [folk(-w / 2 + .03 + k * (w - .06) / (n - 1), y + .05, d / 2 + .004, .075, "marble_s", 0, k % 3) for k in range(n)]; [folk(w / 2 + .004, y + .05, d / 2 - .03 - k * (d - .06) / 17, .075, "marble_s", 90, k % 3) for k in range(18)]
            y += h
        W, D, h = 1.16, .92, .47; B(0, y, 0, W + .05, .022, D + .05, "marble_s"); y += .022; c0 = column(0, -5, 0, .024, h, "marble_s", 14); nx, nz = 10, 8
        for i in range(nx):
            for j in range(nz):
                if i in (0, nx - 1) or j in (0, nz - 1): copy(c0, -W / 2 + .03 + i * (W - .06) / (nx - 1), y, D / 2 - .03 - j * (D - .06) / (nz - 1))
        drop(c0); B(0, y, 0, W * .74, h, D * .70, "lime2"); [folk(-W / 2 + .03 + (i + .5) * (W - .06) / (nx - 1), y, D / 2 - .075, .25, "marble_s", 0, i % 3) for i in range(nx - 1)]; [folk(W / 2 - .075, y, D / 2 - .03 - (j + .5) * (D - .06) / (nz - 1), .25, "marble_s", 90, j % 3) for j in range(nz - 1)]
        y += h; B(0, y, 0, W + .01, .045, D + .01, "marble_s"); B(0, y + .045, 0, W, .055, D, "red", .001); n = 24; [folk(-W / 2 + .03 + k * (W - .06) / (n - 1), y + .048, D / 2, .050, "marble_s", 0, k % 3) for k in range(n)]; [folk(W / 2, y + .048, D / 2 - .03 - k * (D - .06) / 17, .050, "marble_s", 90, k % 3) for k in range(18)]; B(0, y + .10, 0, W + .07, .028, D + .07, "marble_s"); y += .128
        for i in range(7): lion(-W / 2 + .05 + i * (W - .10) / 6, y, D / 2 - .01, .13, "marble_s", 0)
        for i in range(5): lion(W / 2 - .01, y, D / 2 - .14 - i * (D - .24) / 4, .13, "marble_s", 90)
        N = 24
        for i in range(N): f = 1 - i / N * .80; B(0, y + i * .019, 0, (W - .09) * f, .020, (D - .09) * f, "marble", .002)
        y += N * .019; B(0, y, 0, .27, .05, .25, "marble_s"); y += .05
        for i in range(4): horse(-.090 + i * .060, y, .050 + .012 * (i in (1, 2)), .175, "gold")
        B(0, y + .045, -.085, .15, .012, .11, "gold"); ext([(-.055, 0), (.055, 0), (.055, .05), (.03, .085), (-.055, .085)], .012, "gold", (.072, y + .055, -.085), .002, (0, 90, 0)); ext([(-.055, 0), (.055, 0), (.055, .05), (.03, .085), (-.055, .085)], .012, "gold", (-.072, y + .055, -.085), .002, (0, 90, 0))
        for s in (-1, 1): K.torus((s * .088, y + .042, -.085), .040, .006, "gold", (0, 90, 0)); rods([((s * .088, y + .042, -.085), (s * .088, y + .042 + .04 * COS(a), -.085 + .04 * SIN(a))) for a in np.linspace(0, TAU, 9)[:-1]], .003, "gold")
        folk(-.030, y + .055, -.095, .21, "gold", 0, 0); folk(.034, y + .055, -.095, .20, "gold", 0, 2)
    def colossus():
        # as every age we play saw it: broken at the knees in 226 BC. The shins stand on their base at the harbour mouth, the giant lies along the shore before it
        ground("sea", 1.42, 1.15, solid=.60); hill(lambda x, z: .050 + .020 * SIN(4 * x + z), "rock", 1.20, .92, 110, .05, .14); ground("dust", 1.02, .76, y=.050, solid=.5); x0, z0 = -.28, -.42
        for w, h, yy in ((.70, .06, .03), (.60, .17, .09), (.66, .035, .26)): B(x0, yy, z0, w, h, w * .84, "marble", .004)
        y = .295; c = Clay()
        for s in (-1, 1): J = dict(f=(x0 + s * .115, y + .05, z0 + .02)); f = J["f"]; c.cap((f[0], f[1], f[2]), (f[0] + s * .008, f[1] + .36, f[2] + .01), .044, .074, k=.03); c.ell((f[0] + s * .006, f[1] + .24, f[2] - .030), (.076, .13, .066), k=.05); c.ell((f[0] + s * .008, f[1] + .40, f[2] + .018), (.068, .066, .068), k=.03); c.ell((f[0] + s * .012, f[1] - .018, f[2] + .075), (.050, .036, .120), k=.035); [c.ell((f[0] + s * .012 + (q - 2) * .019, f[1] - .030, f[2] + .190 - .010 * abs(q - 1)), (.012, .014, .024), k=.008) for q in range(5)]; c.cap((f[0] + s * .008, f[1] + .40, f[2] + .01), (f[0] + s * .01, f[1] + .50, f[2] - .005), .066, .074, k=.03)
        c.fn(lambda P: y + .50 + .030 * np.sin(P[..., 0] * 47) + .022 * np.sin(P[..., 2] * 61) - P[..., 1], (x0 - .3, y + .42, z0 - .2), (x0 + .3, y + .66, z0 + .3), k=.002, cut=True); c.mesh("verd", .0095)
        k = 1.55; q = lambda a, b_, d: (a * k - .10, .08 + b_ * k, .36 + d * k); J = dict(pelvis=q(-.10, .075, .02), chest=q(.20, .085, .0), head=q(.355, .095, .0), lshoulder=q(.245, .07, .125), rshoulder=q(.245, .09, -.125), lelbow=q(.12, .03, .225), lhand=q(-.05, .03, .255), relbow=q(.40, .06, -.20), rhand=q(.56, .05, -.13))       # lying on his back, his head to the east, one arm thrown up
        c = man(Clay(), J, k, 1.02)
        for s in (-1, 1): a, b_ = q(-.10, .07, .02 + s * .050), q(-.345, .075 + .05 * (s < 0), .02 + s * .085); c.cap(a, b_, .062 * k, .046 * k, k=.03 * k)
        [c.ell(q(.235, .150, s * .052), (.046 * k, .026 * k, .052 * k), k=.03 * k) for s in (-1, 1)]; [c.ell(q(.145 - i * .050, .142 - .006 * i, s * .024), (.022 * k, .016 * k, .022 * k), k=.016 * k) for s in (-1, 1) for i in range(3)]
        c.fn(lambda P: P[..., 0] - (-.10 - .335 * k) + .025 * np.sin(P[..., 1] * 50) + .02 * np.sin(P[..., 2] * 43), (-.10 - .46 * k, 0, 0), (-.10 - .31 * k, .5, .8), k=.002, cut=True); c.mesh("verd", .0115)
        c = Clay(); face(c, (0, 0, 0), 2.1); locks(c, (0, 0, 0), 2.1, 14, .050, .010, .020); o = [c.mesh("verd", .0095), tube([(.105 * COS(t), .055, -.01 + .110 * SIN(t)) for t in np.linspace(0, TAU, 13)[:-1]], .011, "gold", cyclic=True)]
        for i in range(9): t = PI * (i - 4) / 9; o.append(box((.20 * SIN(t), .075 + .165 * COS(t), .03), (.022, .17, .010), "gold", .003, (0, 0, -math.degrees(t))))
        h = q(.395, .105, 0); group(o, h, (-58, 0, -62)); cloth = lambda u, v: (lambda a, r_: q(-.190 + .165 * u + (.050 * (1 - u) - .012) * SIN(5.5 * v + .6), max(.0, .070 + r_ * .98 * COS(a)), .018 + r_ * 1.16 * SIN(a)))(PI * 1.10 * (v - .5), .104 + .016 * (1 - u) + .0050 * SIN(15 * u + 9 * v) + .0030 * SIN(8 * u - 15 * v + 1)); sheet(cloth, "verd", 90, 50, .012)
        rubble(24, (-.72, .86), (.02, .56), .034, "marble_s", .06); rubble(12, (-.75, .25), (-.1, .7), .030, "verd", .06); [tree(x, .05, z, .06, "cypress") for x, z in ((.72, -.42), (.84, -.30), (.62, -.55))]; scrub(lambda x, z: .05, 12, .95, .74, .034, lambda x, z: z < -.1 and abs(x - x0) > .5)
    def pharos():
        ground("sea", 1.02, .92, solid=.56); hill(lambda x, z: .10 + .03 * SIN(6 * x) * COS(5 * z), "rock", .86, .76, 110, .07, .15); y = .10; W, D = 1.04, .90
        B(0, y - .03, 0, W, .16, D, "lime2"); B(0, y + .13, 0, W + .02, .014, D + .02, "marble_s"); n = 22; many(.026, .028, .018, "lime_s", [(-W / 2 + (i + .5) * W / n, y + .144, s * D / 2, 0) for i in range(n) for s in (-1, 1)] + [(s * W / 2, y + .144, -D / 2 + (i + .5) * D / 19, 90) for i in range(19) for s in (-1, 1)])
        for i in range(9): ext(arch(.045, .085), .012, "dark", (-W / 2 + .09 + i * (W - .18) / 8, y + .015, D / 2 + .001), .001)
        for i in range(8): ext(arch(.045, .085), .012, "dark", (W / 2 + .001, y + .015, -D / 2 + .09 + i * (D - .18) / 7), .001, (0, 90, 0))
        for sx in (-1, 1):
            for sz in (-1, 1): B(sx * W / 2, y - .03, sz * D / 2, .13, .25, .13, "lime2"); B(sx * W / 2, y + .22, sz * D / 2, .15, .014, .15, "marble_s"); many(.022, .024, .022, "lime_s", [(sx * W / 2 + a * .057, y + .234, sz * D / 2 + b_ * .057) for a in (-1, 0, 1) for b_ in (-1, 0, 1) if a or b_])
        a0, a1, H0 = .46, .345, .86; frus(0, y + .13, 0, a0, a0, H0, a1, a1, "lime2"); P = []
        for k in range(9):
            f = (k + .7) / 9.4; hw = (a0 + (a1 - a0) * f) / 2; yy = y + .13 + H0 * f; n = 5 if k < 5 else 4
            for i in range(n): x = (i - (n - 1) / 2) * hw * .36; P += [(x, yy, hw + .001, 0), (hw + .001, yy, x, 90)]
        many(.017, .036, .010, "dark", P, 0); B(0, y + .13, a0 / 2, .10, .17, .03, "lime_s"); ext(arch(.055, .12), .02, "dark", (0, y + .13, a0 / 2 + .012), .001)
        for f in (.34, .68): hw = a0 + (a1 - a0) * f; B(0, y + .13 + H0 * f, 0, hw + .014, .012, hw + .014, "marble_s", .001)
        t = y + .13 + H0; B(0, t, 0, a1 + .055, .024, a1 + .055, "marble_s"); B(0, t + .024, 0, a1 + .075, .014, a1 + .075, "marble_s"); t += .038; n = 9; q = a1 / 2 + .030; many(.020, .030, .012, "lime_s", [((i - 4) * q / 4.3, t, s * q, 0) for i in range(n) for s in (-1, 1)] + [(s * q, t, (i - 4) * q / 4.3, 90) for i in range(n) for s in (-1, 1)])
        for sx in (-1, 1):
            for sz in (-1, 1): c = Clay(); c.cap((0, .01, 0), (0, .07, 0), .020, .016); c.ell((0, .095, .003), .013, k=.008); c.cap((0, .075, 0), (sx * .035, .085, sz * .035), .008); c.cap((sx * .033, .085, sz * .033), (sx * .065, .105, sz * .065), .005, .012); o = c.mesh("bronze", .006); o.location = (sx * q, t + .01, sz * q)                     # tritons blowing their horns
        K.cyl((0, t + .22, 0), .135, .44, "lime2", bev=.002, seg=8, r2=.115); P = []
        for k in range(4):
            for i in range(8): a = TAU * (i + .5) / 8; r = (.135 - .02 * (k + .5) / 4) * COS(PI / 8) + .001; P.append((r * COS(a), t + .05 + k * .098, r * SIN(a), 90 - math.degrees(a)))
        many(.014, .034, .008, "dark", P, 0); t += .44; K.cyl((0, t + .012, 0), .145, .024, "marble_s", bev=.002, seg=8); many(.016, .024, .010, "lime_s", [(.135 * COS(a), t + .024, .135 * SIN(a), 90 - math.degrees(a)) for a in np.linspace(0, TAU, 21)[:-1]]); t += .024
        C(0, t, 0, .080, .17, "lime2", .074, 32); many(.012, .032, .008, "dark", [(.078 * COS(a), t + .07, .078 * SIN(a), 90 - math.degrees(a)) for a in np.linspace(0, TAU, 9)[:-1]], 0); C(0, t + .17, 0, .098, .020, "marble_s", seg=32); t += .19; c0 = column(0, -5, 0, .0085, .115, "marble_s", 8)
        for i in range(8): a = TAU * i / 8; copy(c0, .070 * COS(a), t, .070 * SIN(a))
        drop(c0); lathe([(0, 0), (.035, 0), (.045, .03), (0, .03)], "bronze", (0, t, 0), seg=20); c = Clay(); [c.cap((.016 * COS(a), t + .03, .016 * SIN(a)), (.004 * COS(a), t + .075 + .02 * (i % 2), .004 * SIN(a)), .014, .003, k=.01) for i, a in enumerate(np.linspace(0, TAU, 6)[:-1])]; c.mesh("fire", .005); C(0, t + .115, 0, .084, .016, "marble_s", seg=32); dome(0, t + .131, 0, .072, "bronze", h=.055); J = dict(pelvis=(0, .53, 0), chest=(0, .74, 0), head=(0, .90, .01), lshoulder=(-.13, .80, 0), rshoulder=(.13, .80, 0), lelbow=(-.18, .64, .04), lhand=(-.12, .54, .13), relbow=(.20, .92, .03), rhand=(.19, 1.12, .05), lknee=(-.06, .28, .03), rknee=(.06, .28, 0), lfoot=(-.07, .03, .0), rfoot=(.07, .03, -.02)); c = man(Clay(), J, 1, 1.15); c.ell((0, .94, .01), (.06, .07, .06), k=.02); c.cap((.19, .6, .05), (.19, 1.30, .05), .014); o = c.mesh("gold", .018); o.location = (0, t + .182, 0); o.scale = (.19,) * 3
        stair(.14, 0.02, y + .13, D / 2 + .30, D / 2 + .01, "lime2", 12); c = (-.72, .62)                                              # a merchant passes under it
        K.blob([((c[0] + i * .026, .018, c[1] + i * .005), (.030, .020 + .005 * abs(i) / 3, .026 * (1 - (abs(i) / 4.2) ** 2))) for i in range(-4, 5)], "wood", .008, 2, 0); tube([(c[0], .02, c[1]), (c[0], .22, c[1])], .005, "wood"); sheet(lambda u_, v: (c[0] + (u_ - .5) * .15, .10 + v * .10, c[1] + .012 + .024 * SIN(PI * u_) * SIN(PI * (v * .8 + .1))), "cloth", 10, 8, .003)
    def stonehenge():
        ground("grass", 1.28, 1.20, solid=.60); f0 = 0
        def stone(x, z, w, h, d, ry, y=0.0, k=1.0): o = B(x, y - .004, z, w, h + .004, d, "grey", .022 * k, ry); rough(o, .034 * k, .15, 4); return o
        P, st = ring(.90, .90, 30); up = [i not in (3, 8, 9, 10, 15, 16, 23, 24) for i in range(30)]; lie = [i for i in range(30) if up[i] and up[(i + 1) % 30] and i not in (1, 12, 19, 26)]
        for i, (x, z, h) in enumerate(P):
            if up[i]: stone(x, z, .120 * R.uniform(.92, 1.05), .38, .070, h + R.uniform(-3, 3))
        for i in lie: x2, z2, h2 = P[(i + 1) % 30]; x, z, h = P[i]; stone((x + x2) / 2, (z + z2) / 2, st + .005, .066, .080, (h + h2) / 2 if abs(h - h2) < 90 else h + 6, .372)
        for a, hh in ((-90, .66), (-150, .58), (-30, .58), (160, .52), (20, .52)):
            r = math.radians(a); x, z = .47 * COS(r), .43 * SIN(r); ry = 90 - a; dx, dz = COS(math.radians(-ry)), SIN(math.radians(-ry))
            for s in (-1, 1): stone(x + s * dx * .098, z + s * dz * .098, .145, hh, .092, ry + s * 2)
            stone(x, z, .39, .092, .112, ry, hh - .008)
        for i in range(22):                                                                                                            # the small blue stones from Wales
            a = TAU * i / 22 + .1
            if i % 5 != 2: stone(.68 * COS(a), .68 * SIN(a), .046, R.uniform(.10, .19), .036, R.uniform(0, 90), 0, .4)
        for i in range(9): a = math.radians(200 + i * 17.5); stone(.24 * COS(a), .02 + .24 * SIN(a), .046, .18, .034, 90 - math.degrees(a), 0, .4)
        for x, z, ry in ((.17, .52, 20), (-.5, .66, 70), (.66, .34, 120), (.10, .96, 8)): o = stone(x, z, .36, .066, .12, ry); o.rotation_euler[2] = .05
        stone(.02, .10, .34, .05, .10, 12); stone(.34, 1.16, .09, .22, .08, 20)
    def vines(pts, m="leaf", size=.016):
        """leaves that hang over an edge: [(x, y, z, length, dx, dz)]"""
        r = np.random.RandomState(9); vs, fs, tone = [], [], []
        for x, y, z, L, dx, dz in pts:
            for i in range(int(L * 330)):
                t = r.uniform(0, 1) ** .8; w = .030 * (1 - t * .6); p = np.array([x + r.normal() * w * .7 * (1 if dz else .35), y - L * t, z + r.normal() * w * .7 * (1 if dx else .35)]) + np.array([dx, 0, dz]) * r.uniform(0, .022); a = r.normal(size=3); a /= np.linalg.norm(a); b = np.cross(a, r.normal(size=3)); b /= np.linalg.norm(b); i0 = len(vs); s = size * r.uniform(.6, 1.2); vs += [tuple(p - a * s), tuple(p + b * s * .6), tuple(p + a * s), tuple(p - b * s * .6)]; fs.append((i0, i0 + 1, i0 + 2, i0 + 3)); tone += [r.uniform(.25, .80)] * 4
        me = bpy.data.meshes.new("vn"); me.from_pydata(vs, [], fs); at_ = me.attributes.new("tone", "FLOAT", "POINT"); at_.data.foreach_set("value", np.array(tone, "f")); me.materials.append(ink(m)); o = bpy.data.objects.new("vn", me); bpy.context.collection.objects.link(o); K.PARTS.append(o); return o
    def gardens():
        ground("pave", 1.30, 1.10, solid=.58); W = [(1.90, 1.44, .26), (1.56, 1.12, .25), (1.22, .82, .24), (.88, .54, .23), (.50, .30, .20)]; y = 0; V = []
        for i, (w, d, h) in enumerate(W):
            z = -(1.44 - d) / 2 * .72; n = max(3, round(w / .145)); m = max(2, round(d / .145)); q = w / n * .58; B(0, y, z, w - .10, h, d - .10, "shade", 0)
            for r_, L_, k, c in ((0, w, n, (0, y, z + d / 2 - .03)), (90, d, m, (w / 2 - .03, y, z)), (-90, d, m, (-w / 2 + .03, y, z)), (180, w, n, (0, y, z - d / 2 + .03))): front(L_, h, [at(arch(q, h * .68), -L_ / 2 + (e + .5) * L_ / k, 0) for e in range(k)] if r_ in (0, 90) else [], .06, "sand", c, r_)
            for e in range(n): x = -w / 2 + (e + .5) * w / n; hoop(q, h * .68, .010, .012, "lime_s", (x, y, z + d / 2 + .003))
            for e in range(m): hoop(q, h * .68, .010, .012, "lime_s", (w / 2 + .003, y, z - d / 2 + (e + .5) * d / m), 90)
            many(.018, h * .80, .016, "sand_s", [(-w / 2 + e * w / n, y, z + d / 2 + .004, 0) for e in range(n + 1)] + [(w / 2 + .004, y, z - d / 2 + e * d / m, 90) for e in range(m + 1)])
            B(0, y + h * .80, z, w + .012, h * .12, d + .012, "blue", .001); many(.018, .018, .006, "gold", [(-w / 2 + (e + .5) * w / (n * 2), y + h * .83, z + d / 2 + .008, 0) for e in range(n * 2)] + [(w / 2 + .008, y + h * .83, z - d / 2 + (e + .5) * d / (m * 2), 90) for e in range(m * 2)], .001); B(0, y + h * .92, z, w + .04, h * .09, d + .04, "lime_s")
            y += h; B(0, y, z, w - .03, .010, d - .03, "green"); N = int(w / .052); many(.030, .028, .016, "sand_s", [(-w / 2 + (e + .5) * w / N, y, z + d / 2 + .004, 0) for e in range(N)] + [(w / 2 + .004, y, z - d / 2 + (e + .5) * d / int(d / .052), 90) for e in range(int(d / .052))])
            nw, nd = W[i + 1][:2] if i < 4 else (0, 0); nz = -(1.44 - nd) / 2 * .72 if i < 4 else z; fz = (z + d / 2 + nz + nd / 2) / 2 if i < 4 else z; fx = (w + nw) / 4 if i < 4 else 0
            if i < 4:
                for e in range(int(w / .105)):
                    x = -w / 2 + .06 + e * (w - .12) / (int(w / .105) - 1)
                    if abs(x) > .13: tree(x, y, fz + R.uniform(-.02, .03), R.uniform(.040, .060) if e % 3 else .030, ("round", "bush", "cypress", "bush", "broad")[(e * 2 + i) % 5])
                for e in range(int(d / .11)): zz = z - d / 2 + .08 + e * (d - .12) / max(1, int(d / .11) - 1); [tree(s * fx, y, zz, R.uniform(.038, .056), ("round", "cypress", "bush")[(e + i) % 3]) for s in (-1, 1)]
            V += [(x, y + .03, z + d / 2 + .028, R.uniform(.05, h * .66), 0, 1) for x in [-w / 2 + .03 + e * .052 + R.uniform(-.02, .02) for e in range(int(w / .052))] if R.random() < .74 and abs(x) > .11]; V += [(w / 2 + .028, y + .03, z - d / 2 + .03 + e * .055, R.uniform(.05, h * .66), 1, 0) for e in range(int(d / .055)) if R.random() < .74]
            if i < 4: stair(.19, y - h, y, z + d / 2 + .17, z + d / 2 - .02, "lime2", 12)
        vines(V); [palm(x, y, z_, h_) for x, z_, h_ in ((-.13, -.42, .30), (.14, -.40, .27), (0, -.36, .36))]; [palm(s * .86, 0, .88, .36) for s in (-1, 1)]; [tree(x, 0, .90, .06, "cypress") for x in (-.5, -.3, .3, .5)]
    # ------------------------------------------------------------ pyramids and terraces
    def courses(x, z, w, h, n, m, top=.02, y=0):
        """a pyramid of squared stone as it stands today: no two courses quite alike"""
        for i in range(n): f = 1 - (1 - top) * i / n; j = R.uniform(-.5, .9) * w / n * .30; box((x + R.uniform(-1, 1) * .0015, y + (i + .5) * h / n, z + R.uniform(-1, 1) * .0015), (w * f + j, h / n * 1.02, w * f + j), m, .0012)
    def giza():
        ground("sand", 1.75, 1.45, (.0, .05), solid=.60); courses(-.10, .06, 1.24, .79, 52, "sand_r"); courses(.64, -.74, 1.16, .745, 50, "sand_r"); frus(.64, .745 * .735, -.74, 1.16 * .325, 1.16 * .325, .745 * .290, .006, .006, "lime_s"); courses(-1.00, .72, .54, .33, 26, "sand_r")
        for i in range(3): courses(.69, .20 + i * .215, .165, .105, 12, "sand_r")
        for i in range(3): courses(-1.22 + i * .0 + .22 * i, 1.10, .13, .078, 10, "sand_r")
        for i in range(5):                                                                                                             # the low tombs in their streets
            for j in range(3): B(.92 + j * .085, 0, .14 + i * .14, .050, .028, .10, "sand", .003)
        box((.20, .008, .92), (.05, .016, .62), "sand", .002, (0, 38, 0)); B(-.10, 0, .735, .22, .040, .13, "sand", .003)
        z = 1.10; x = .22; k = 1.0; c = Clay(); P = lambda a, b_, d: (x - a, b_, z + d)                                                        # the Sphinx, looking to the east
        c.box(P(-.14, .075, 0), (.20, .062, .078), .045, .04); c.ell(P(-.30, .085, 0), (.08, .080, .088), k=.05); c.ell(P(.05, .105, 0), (.085, .100, .080), k=.06); [c.ell(P(-.27, .055, s * .070), (.085, .058, .030), k=.03) for s in (-1, 1)]
        for s in (-1, 1): c.box(P(.20, .030, s * .052), (.17, .024, .024), .012, .02); c.ell(P(.370, .030, s * .052), (.025, .025, .027), k=.015)
        c.cap(P(.07, .17, 0), P(.075, .24, 0), .045, .040, k=.03); h = P(.085, .285, 0); c.ell(h, (.044, .056, .045), k=.02); c.ell(P(.110, .262, 0), (.026, .032, .032), k=.015); c.ell(P(.135, .278, 0), (.010, .013, .010), k=.008); c.ell(P(.126, .298, 0), (.010, .005, .030), k=.006); [c.ell(P(.132, .287, s * .016), (.008, .006, .010), k=.004, cut=True) for s in (-1, 1)]; c.ell(P(.130, .256, 0), (.008, .004, .013), k=.004)
        c.ell(P(.070, .318, 0), (.050, .030, .050), k=.015)                                                                             # the royal headcloth: a cap, then two wings that fall to the shoulders
        for s in (-1, 1): c.box(P(.055, .245, s * .062), (.030, .070, .014), .012, .015, (s * -14, 0, 0)); [c.cap(P(.084, .195 + i * .022, s * (.073 - i * .0035)), P(.030, .195 + i * .022, s * (.076 - i * .0035)), .005, .005, k=.004) for i in range(6)]
        c.path([P(-.33, .05, .08), P(-.20, .03, .115), P(-.08, .025, .105)], [.018, .015, .010]); c.mesh("sand_s", .0068); scrub(lambda a, b_: 0, 7, 1.5, 1.3, .030, lambda a, b_: b_ > .9 and abs(a) > .6); palm(1.12, 0, 1.02, .20); palm(1.22, 0, .90, .17); palm(-.52, 0, 1.22, .16)
    def chichen():
        ground("grass", 1.28, 1.28, solid=.58); n = 9; w0, w1, H = 1.66, .74, .80; h = H / n
        for i in range(n):
            a = w0 - (w0 - w1) * i / (n - .4); b = a - .040; y = i * h; frus(0, y, 0, a, a, h * .86, b, b, "lime2"); B(0, y + h * .86, 0, b + .016, h * .14, b + .016, "lime_s", .002)
            k = 5 if i < 4 else (4 if i < 7 else 3); w = (b / 2 - .20) / k                                                            # the sunk panels, three hundred and sixty-five with the steps
            for s in (-1, 1): P = [s * (.185 + (e + .5) * w) for e in range(k)]; many(w * .74, h * .46, .016, "lime2", [(x, y + h * .24, a / 2 - .012, 0) for x in P] + [(a / 2 - .012, y + h * .24, x, 90) for x in P] + [(x, y + h * .24, -a / 2 + .012, 0) for x in P], .002)
        for ry in (0, 90, 180, 270): stair(.27, 0, H, w0 / 2 + .070, w1 / 2 - .005, "lime2", 46, ry=ry)
        y = H; t = .205; B(0, y, 0, .56, .024, .56, "lime_s"); y += .024; front(.46, t, [at(arch(.060, t * .72), -.115, 0)[0:1] + [(-.085, t * .72), (-.145, t * .72)] + [(-.145, 0)], [(.030, 0), (.030, t * .72), (-.030, t * .72), (-.030, 0)], [(.145, 0), (.145, t * .72), (.085, t * .72), (.085, 0)]], .05, "lime2", (0, y, .205)); B(0, y, -.02, .46, t, .40, "lime2"); B(0, y, .182, .40, t * .74, .006, "dark"); [C(s * .057, y, .215, .016, t * .74, "lime_s", seg=14) for s in (-1, 1)]; B(.231, y, -.02, .006, t * .66, .07, "dark", 0)
        for hh, q in ((t * .76, .016), (t * .97, .022)): B(0, y + hh, .0, .46 + q * 2, .018, .44 + q * 2, "lime_s", .002)
        y += t + .008; frus(0, y, 0, .47, .44, .050, .44, .41, "lime2"); B(0, y + .05, 0, .455, .014, .425, "lime_s"); many(.026, .034, .020, "lime_s", [(-.20 + i * .057, y + .064, .195, 0) for i in range(8)] + [(.21, y + .064, .16 - i * .053, 90) for i in range(7)])
        for s in (-1, 1):                                                                                                              # the Feathered Serpent at the foot of the stair
            c = Clay(); c.box((0, .045, -.02), (.030, .034, .05), .012, .02); c.box((0, .030, .055), (.030, .012, .045), .008, .01); c.box((0, .070, .050), (.032, .016, .048), .010, .01, (-14, 0, 0)); c.ell((0, .085, .09), (.018, .014, .014), k=.01); [c.ell((q * .024, .088, .03), (.008, .010, .010), k=.006) for q in (-1, 1)]; c.cap((0, .045, .09), (0, .030, .13), .008, .004); o = c.mesh("lime_s", .0055); o.location = (s * .153, 0, w0 / 2 + .085)
        scrub(lambda x, z: 0, 26, 1.20, 1.20, .050, lambda x, z: max(abs(x), abs(z)) > .98, ("round", "broad", "bush")); 
    def teotihuacan():
        ground("dust", 1.72, 1.55, solid=.60); L = [(2.0, .165, 1.74), (1.66, .165, 1.42), (1.32, .165, 1.10), (1.02, .060, .96), (.88, .150, .66)]; y = 0
        for i, (w, h, t) in enumerate(L):
            o = frus(0, y, 0, w, w, h, t, t, "andes"); rough(o, .016, .05, 5); y += h; B(0, y - .004, 0, t + .012, .012, t + .012, "grey_a", .003)
            k = int(w / .085); P = []                                                                                                   # the stones that held the plaster
            for f in (.35, .72): q = (w + (t - w) * f) / 2; P += [(x, y - h + h * f, q, 0) for x in [(e - (k - 1) / 2) * 2 * q / k * .96 for e in range(k)] if abs(x) > .2] + [(q, y - h + h * f, x, 90) for x in [(e - (k - 1) / 2) * 2 * q / k * .96 for e in range(k)]]
            many(.010, .010, .020, "lime", P[::2], .002)
        y = 0
        for i, (w, h, t) in enumerate(L):
            if i == 0: [stair(.15, y, y + h, w / 2 + .03, t / 2 - .01, "lime2", 14, x=s * .115) for s in (-1, 1)]
            else: stair(.30 - i * .035, y, y + h, w / 2 + .012, t / 2 - .01, "lime2", 14 if h > .1 else 6)
            y += h
        o = frus(0, y, 0, .34, .34, .026, .30, .30, "andes"); f = frus(0, 0, 1.17, .84, .36, .10, .76, .28, "andes"); rough(f, .012, .05, 4); stair(.30, 0, .10, 1.41, 1.30, "lime2", 7); B(0, .10, 1.17, .30, .03, .18, "lime2")
        for s in (-1, 1):
            for k in range(5): z = -.62 + k * .46; rough(frus(s * 1.26, 0, z, .24, .32, .075, .19, .27, "andes"), .010, .05, 4); rough(frus(s * 1.26, .075, z, .15, .20, .055, .12, .17, "andes"), .008, .05, 4); q = stair(.10, 0, .075, .05, -.02, "lime2", 5, rail=False); group(q, (s * 1.12, 0, z), (0, -s * 90, 0))
        scrub(lambda x, z: 0, 24, 1.5, 1.5, .034, lambda x, z: max(abs(x), abs(z)) > 1.06 and abs(x) > .5 and not 1.05 < abs(x) < 1.42)
    def bell(x, y, z, r, m, lattice=False):
        """a stupa: a bell on its lotus, a square box, a spire"""
        key = ("bell", m, lattice)
        if key not in _F or _F[key].name not in bpy.data.objects:
            p = curve([(1.00, 0), (1.06, .22), (1.02, .52), (.86, .90), (.58, 1.16), (.30, 1.26)], 16); a = lathe([(0, 0), (1.20, 0), (1.26, .10), (1.10, .20), (1.0, .22)] + [(q, .22 + b) for q, b in p] + [(0, 1.48)], "lattice" if lattice else m, seg=24); b = many(.50, .22, .50, m, [(0, 1.46, 0)], .02); c = lathe([(0, 1.66), (.20, 1.66), (.17, 2.0), (.10, 2.4), (.05, 2.62), (0, 2.66)], m, seg=10); _F[key] = a; a["bell"] = [b.name, c.name]
            for o in (a, b, c): o.scale = (r,) * 3; o.location = (x, y, z)
            return
        a = _F[key]; [copy(o, x, y, z, 0, r) for o in [a] + [bpy.data.objects[q] for q in a["bell"]]]
    def borobudur():
        ground("grass", 1.40, 1.40, solid=.62); y = 0; W = [1.96, 1.74, 1.56, 1.38, 1.20, 1.04]; m = "basalt2"
        for i, w in enumerate(W):
            h = .062 if i == 0 else .088; A = [(w, w * .56), (w * .56, w), (w * .90, w * .78), (w * .78, w * .90)]                       # a square whose corners step back twice
            for a, b in A: B(0, y, 0, a, h * .22, b, m, .002); B(0, y + h * .2, 0, a - .022, h * .62, b - .022, "basalt", .002); B(0, y + h * .8, 0, a, h * .2, b, m, .002)
            edge = lambda x, w=w: w / 2 if abs(x) < w * .28 else (w * .45 if abs(x) < w * .39 else (w * .39 if abs(x) < w * .45 else None)); n = int(w / .020); P = []
            for e in range(n):                                                                                                         # pilasters between the carved stories
                x = -w / 2 + (e + .5) * w / n; q = edge(x)
                if q and abs(x) > .09: P += [(x, y + h * .22, q - .010, 0), (q - .010, y + h * .22, x, 90), (x, y + h * .22, -q + .010, 0)]
            many(.006, h * .58, .008, "andes", P, 0); y += h
            if i < 5:
                n = int(w / .098); N = []
                for e in range(n):
                    x = -w / 2 + (e + .5) * w / n; q = edge(x)
                    if q and abs(x) > .085:
                        for X, Z, ry in ((x, q - .022, 0), (q - .022, x, 90)): B(X, y, Z, .046, .046, .030, m, .002, ry); N.append((X + (.016 if ry else 0), y + .006, Z + (0 if ry else .016), ry)); bell(X, y + .046, Z, .0125, "andes")
                many(.020, .032, .004, "dark", N, 0)
        for ry in (0, 90, 180, 270):
            stair(.105, 0, y, W[0] / 2 + .035, W[-1] / 2 - .01, "andes", 40, ry=ry)
            for i in range(1, 6): r = math.radians(ry); d = W[i] / 2 + .004; yy = .062 + .088 * (i - 1); ps = [B(s * .072, yy, d - .012, .034, .105, .036, m, .002) for s in (-1, 1)] + [B(0, yy + .105, d - .012, .19, .022, .042, m, .002), ext([(-.085, 0), (.085, 0), (.05, .035), (.02, .050), (0, .075), (-.02, .050), (-.05, .035)], .034, m, (0, yy + .127, d - .012), .002)]; group(ps, (0, 0, 0), (0, ry, 0))
        for r, n in ((.455, 32), (.335, 24), (.215, 16)):
            C(0, y, 0, r + .058, .030, m, seg=96); C(0, y + .030, 0, r + .048, .012, "basalt", seg=96); y += .042
            for i in range(n): a = TAU * (i + .5) / n; bell(r * COS(a), y, r * SIN(a), .0300 if n > 16 else .034, "andes", True)
        C(0, y, 0, .165, .030, m, seg=64); bell(0, y + .03, 0, .118, "andes"); scrub(lambda x, z: 0, 46, 1.34, 1.34, .060, lambda x, z: max(abs(x), abs(z)) > 1.08, ("round", "broad", "bush")); [palm(x, 0, z, .22) for x, z in ((1.12, .6), (.5, 1.14), (-.62, 1.14))]
    def sanchi():
        ground("grass", 1.30, 1.30, solid=.60); C(0, 0, 0, .96, .030, "sand", seg=96); C(0, .03, 0, .80, .155, "sand", .79, 96); C(0, .185, 0, .815, .018, "lime_s", seg=96); d = curve([(.700, 0), (.716, .10), (.690, .24), (.610, .385), (.470, .505), (.300, .565), (.16, .575), (0, .575)], 34); lathe(d, "sand", (0, .20, 0), seg=96)
        def rail(r, y, h, n, skip):
            P = []; S_ = []
            for i in range(n):
                a = TAU * i / n
                if skip(a): continue
                P.append((r * COS(a), y, r * SIN(a), 90 - math.degrees(a))); b = a + TAU / n
                if not skip(b): S_ += [((r * COS(a), y + h * k, r * SIN(a)), (r * COS(b), y + h * k, r * SIN(b))) for k in (.22, .46, .70)]; S_.append(((r * COS(a), y + h * .97, r * SIN(a)), (r * COS(b), y + h * .97, r * SIN(b)), h * .11))
            many(h * .15, h * .9, h * .13, "sand_s", P, .001); rods(S_, h * .055, "sand_s", 6)
        gate = lambda a: any(abs(math.remainder(a - g, TAU)) < .135 for g in (0, PI / 2, PI, -PI / 2)); rail(.945, .03, .125, 96, gate); rail(.80, .20, .060, 110, lambda a: abs(math.remainder(a - PI / 2, TAU)) < .10)
        for s in (-1, 1): [B(s * (.10 + i * .034), .03, .83 + .02, .036, .155 * (1 - i / 9), .085, "sand", .001) for i in range(9)]                       # the double stair to the upper walk
        y = .77; B(0, y, 0, .23, .030, .23, "sand_s"); many(.014, .085, .014, "sand_s", [(a * .094, y + .03, b * .094) for a in (-1, -.5, 0, .5, 1) for b in (-1, 1)] + [(a * .094, y + .03, b * .094) for a in (-1, 1) for b in (-.5, 0, .5)]); [B(0, y + .03 + k, 0, .205, .010, .205, "sand_s", .002) for k in (.025, .055)]; B(0, y + .115, 0, .235, .020, .235, "sand_s"); C(0, y + .13, 0, .010, .25, "sand_s", .007, 10)
        for i, r in enumerate((.105, .082, .058)): lathe([(0, .014), (r * .6, .012), (r, 0), (r, .006), (r * .6, .020), (0, .026)], "sand_s", (0, y + .205 + i * .070, 0), seg=36)
        sph((0, y + .385, 0), .012, "sand_s")
        for ry in (0, 90, 180, 270):                                                                                                    # the gates: two posts, elephants for capitals, three beams that curl at their ends
            ps = []; z = 1.065; h = .27; x0 = .112
            for s in (-1, 1):
                ps += [B(s * x0, 0, z, .046, h, .046, "sand", .002)] + [B(s * x0, h * q, z, .050, .008, .050, "sand_s", .001) for q in (.25, .5, .75)]
                c = Clay(); [c.ell((e * .016, .030, f * .016), (.020, .024, .020), k=.01) for e in (-1, 1) for f in (-1, 1)]; [c.ell((e * .034, .040, f * .016), (.012, .015, .012), k=.008) for e in (-1, 1) for f in (-1, 1)]; [c.path([(e * .044, .040, f * .016), (e * .050, .020, f * .016), (e * .044, .004, f * .016)], [.006, .005, .003], k=.005) for e in (-1, 1) for f in (-1, 1)]; o = c.mesh("sand_s", .0048); o.location = (s * x0, h, z); ps.append(o); ps.append(B(s * x0, h + .058, z, .064, .010, .060, "sand_s"))
            for k in range(3):
                yy = h + .088 + k * .088; L_ = .255 - .012 * k; ps.append(sheet(lambda u_, v, yy=yy, L_=L_: ((u_ * 2 - 1) * L_, yy + .012 * (1 - (u_ * 2 - 1) ** 2) + (v - .5) * .036, z), "sand", 24, 2, .030)); ps += [K.cyl((s * L_, yy, z), .024, .034, "sand_s", "Z", .003, 20) for s in (-1, 1)]; ps += [K.cyl((s * L_, yy, z + .018), .010, .006, "sand", "Z", .001, 16) for s in (-1, 1)]; ps += [folk(-.20 + e * .0445, yy - .010 + .012 * (1 - ((-.20 + e * .0445) / L_) ** 2), z + .016, .027, "sand_s", 0, e % 3) for e in range(10)]
                if k < 2: ps += [B(s * x0, yy + .024, z, .034, .044, .034, "sand_s", .002) for s in (-1, 1)] + [folk(e * .037, yy + .026, z, .046, "sand_s", 0, (e + 1) % 3) for e in (-1, 0, 1)]
            yy = h + .30; ps += [folk(s * x0, yy, z, .075, "sand_s", 0, 2) for s in (-1, 1)] + [lathe([(0, 0), (.012, 0), (.018, .010), (.010, .020), (0, .022)], "sand_s", (0, yy - .006, z), seg=12), K.torus((0, yy + .042, z), .026, .006, "sand_s")] + [rods([((0, yy + .042, z), (.026 * COS(a), yy + .042 + .026 * SIN(a), z)) for a in np.linspace(0, TAU, 9)[:-1]], .003, "sand_s")]; group(ps, (0, 0, 0), (0, ry, 0))
        scrub(lambda x, z: 0, 20, 1.26, 1.26, .050, lambda x, z: math.hypot(x, z) > 1.05 and min(abs(x), abs(z)) > .25); [C(x, 0, z, .05, .02, "sand", seg=20) for x, z in ((.84, .84), (-.9, .80))]; [dome(x, .02, z, .045, "sand") for x, z in ((.84, .84), (-.9, .80))]
    # ------------------------------------------------------------ Rome
    def colosseum(ruin=False):
        ground("pave" if not ruin else "dust", 1.34, 1.14, solid=.60); rx, rz, n = 1.0, .83, 72; P, st = ring(rx, rz, n); w = st * 1.03; HS = (.132, .124, .122, .138); m = "lime2"
        high = [True] * n if not ruin else [not (-52 < math.degrees(math.atan2(z / rz, x / rx)) < 118) for x, z, h in P]; y = 0; gone = []
        for lv, H in enumerate(HS):
            ww, aw, ah = w, w * .58, H * .76; pr = []
            if lv < 3: o = front(ww, H - .012, [at(arch(aw, ah), 0, .006 if lv else 0)], .060, m, (0, -5, 0)); q = hoop(aw, ah, .006, .008, "lime_s", (0, -5 + (.006 if lv else 0), .031)); half = lathe([(0, 0), (.0100, 0), (.0100, .006), (.0070, .010), (.0062, H * .78), (.0095, H * .83), (.0095, H * .86), (0, H * .86)], "lime_s", (0, -5, 0), seg=10)
            else: o = front(ww, H - .012, [[(-.008, .035), (.008, .035), (.008, .060), (-.008, .060)]], .050, m, (0, -5, 0)); q = many(.012, .012, .016, "lime_s", [(0, H * .62, .030)]); half = many(.012, H * .88, .012, "lime_s", [(0, 0, 0)], .001)
            cor = many(ww * 1.06, .010, .082, "lime_s", [(0, 0, 0)], .002); fl = many(ww * 1.0, .008, .068, m, [(0, 0, 0)], .001); gone += [o, q, half, cor, fl]
            for i, (x, z, h) in enumerate(P):
                a = high[i]; k = 1.0 if a else .845
                if not a and lv > 1: continue
                if ruin and a and lv == 3 and (not high[i - 2] or not high[(i + 2) % n]): continue
                nx, nz = SIN(math.radians(h)), COS(math.radians(h)); X, Z = x * k, z * k; copy(o, X, y, Z, h).scale = (k * 1.01, 1, 1); copy(q, X, y + (0 if lv == 3 else .006 * (lv > 0)), Z, h); copy(half, X + nx * .032 - nz * w * k / 2, y, Z + nz * .032 + nx * w * k / 2, h); copy(cor, X + nx * .004, y + H - .010, Z + nz * .004, h).scale = (k, 1, 1); copy(fl, X, y + H - .018, Z, h).scale = (k, 1, 1)
                if lv in (1, 2) and not ruin: folk(X + nx * .010, y + .008, Z + nz * .010, .066, "marble_s", h, i % 3)
                if lv < 3: B(X - nx * .046, y, Z - nz * .046, aw * .9, ah * .98, .004, "dark", 0, h)
            y += H
        drop(*gone); top = y
        if ruin:
            for s_, a in ((1, -54), (-1, 119)):                                                                                       # the props of brick where the outer ring breaks off
                r = math.radians(a + s_ * -1.5); x, z = rx * COS(r), rz * SIN(r); h = math.degrees(math.atan2(COS(r) / rx, SIN(r) / rz)); o = ext([(0, 0), (.19, 0), (.10, .20), (.015, .365), (0, .365)], .055, "brick", (x, 0, z), .002, (0, h + (0 if s_ > 0 else 180), 0))
        r0 = .885 if not ruin else .775; N = 24 if not ruin else 17; hi = .44 if not ruin else .235                                          # the seats: two dozen rows going down to the sand
        for i in range(N):
            f = i / N; r = r0 - .52 * (r0 / .885) * f; yy = hi * (1 - f) ** (1.05) + .045; band(rx * r, rz * r, 0, yy, .028, "lime_s" if i % 8 in (0,) else m)
        K_ = []
        for i in range(24):
            a = TAU * (i + .5) / 24; h = math.degrees(math.atan2(COS(a) / rx, SIN(a) / rz))
            for j in range(N): f = (j + .5) / N; r = r0 - .52 * (r0 / .885) * f; K_.append((rx * r * COS(a), hi * (1 - j / N) ** 1.05 + .028, rz * r * SIN(a), h))
        many(.016, .016, .020, "lime_s", K_, 0)
        if not ruin:
            band(rx * .945, rz * .945, 0, .545, .06, m); c0 = lathe([(0, 0), (.0075, 0), (.0065, .075), (.010, .082), (0, .084)], "marble_s", (0, -5, 0), seg=8); Q, _s = ring(rx * .878, rz * .878, 56); [copy(c0, x, hi + .050, z) for x, z, h in Q]; drop(c0); band(rx * .945, rz * .945, hi + .132, .014, .085, "tile"); B(0, 0, 0, .001, .001, .001, "sand_s", 0)
        o = C(0, .006, 0, .40 if not ruin else .36, .022, "sand_s", seg=64); o.scale = (1.0, 1, .80)
        if ruin:
            o.data.materials.clear(); o.data.materials.append(ink("shade")); S_ = [(-.30 + k * .040, .02, 0) for k in range(16)]
            for x, yy, z in S_: L_ = .56 * math.sqrt(max(0, 1 - (x / .345) ** 2)); B(x, yy, 0, .012, .050, L_, "brick", .001)
            [B(0, .02, s * .05, .60, .050, .012, "brick", .001) for s in (-1, 1)]; rubble(30, (-.3, 1.1), (.72, .98), .034, "lime_s"); rubble(14, (.86, 1.15), (-.5, .5), .034, "lime_s"); scrub(lambda x, z: 0, 9, 1.24, 1.06, .045, lambda x, z: math.hypot(x / 1.1, z / .93) > 1)
        else:
            band(rx * .395, rz * .395, 0, .085, .012, "marble_s"); rods([((x * 1.0, top - .03, z * 1.0), (x * 1.0, top + .085, z * 1.0)) for x, z, h in P[::2]], .0035, "wood", 6)
            for i in range(0, 36):                                                                                                     # the awning, drawn out over the sunny side
                a0, a1 = math.radians(-164 + i * 6.3), math.radians(-164 + (i + 1) * 6.3); sheet(lambda u_, v, a0=a0, a1=a1: (rx * (.975 - .33 * v) * COS(a0 + (a1 - a0) * u_), top + .055 - .050 * v - .018 * SIN(PI * v) - .012 * SIN(PI * u_), rz * (.975 - .33 * v) * SIN(a0 + (a1 - a0) * u_)), "cloth", 6, 8, .002) if i < 21 else None
            [tree(x, 0, z, .07, "cypress") for x, z in ((-1.12, .48), (1.14, .42), (.72, .92))]; [folk(R.uniform(-.9, .9), 0, .90 + R.uniform(.05, .16), .036, ("marble_s", "red", "cloth")[i % 3], 0, i % 3) for i in range(14)]
    def colosseum_ruin(): colosseum(True)
    # ------------------------------------------------------------ churches, mosques
    def minaret(x, y, z, h, r, m, cap="lead_s", rings=(.62,), tip="gold", flutes=16):
        B(x, y, z, r * 2.9, h * .16, r * 2.9, m); frus(x, y + h * .16, z, r * 2.9, r * 2.9, h * .05, r * 1.9, r * 1.9, m); C(x, y + h * .20, z, r, h * .62, m, r * .92, flutes)
        for k in rings:
            yy = y + h * k; lathe([(r * .9, 0), (r * 1.05, h * .010), (r * 1.35, h * .022), (r * 1.70, h * .034), (r * 1.72, h * .040), (0, h * .040)], m, (x, yy, z), seg=24); many(r * .10, h * .026, r * .10, "lime_s", [(x + r * 1.62 * COS(a), yy + h * .040, z + r * 1.62 * SIN(a)) for a in np.linspace(0, TAU, 21)[:-1]], 0); lathe([(r * 1.55, h * .064), (r * 1.70, h * .064), (r * 1.70, h * .069), (r * 1.55, h * .069)], "lime_s", (x, yy, z), seg=24)
        lathe([(0, 0), (r * 1.12, 0), (r * 1.10, h * .008), (r * .98, h * .02), (r * .52, h * .10), (r * .12, h * .17), (0, h * .18)], cap, (x, y + h * .815, z), seg=24); lathe([(.0, 0), (r * .10, 0), (r * .16, .012), (r * .06, .022), (r * .12, .034), (r * .03, .046), (0, .07)], tip, (x, y + h * .985, z), seg=10)
    def sophia(mins=False):
        ground("pave", 1.28, 1.22, solid=.60); m = "ochre"; D = "dark"
        def win(x, y, z, w, h, ry, t=.010): r = math.radians(ry); hoop(w, h, .006, t, "lime_s", (x, y, z), ry); ext(arch(w, h), t * .6, "pane", (x, y, z), .0005, (0, ry, 0)); many(.003, h * .9, t * 1.1, "lime_s", [(x, y, z, ry)], 0); many(w, .003, t * 1.1, "lime_s", [(x, y + h * f, z, ry) for f in (.30, .58)], 0)
        B(0, 0, 0, 1.42, .30, 1.36, m); B(0, .30, 0, 1.45, .014, 1.39, "lime_s"); 
        for s in (-1, 1): box((s * .595, .335, 0), (.28, .012, 1.37), "lead", .002, (0, 0, -s * 13)); box((0, .33, s * .60), (1.10, .012, .20), "lead", .002, (s * 13, 0, 0)); B(s * .48, .28, 0, .10, .20, 1.20, m)
        B(0, .30, 0, .98, .18, 1.20, m); B(0, .475, 0, 1.01, .012, 1.23, "lead")
        for k in range(9): win(-.60 + k * .15, .195, .684, .046, .070, 0); win(.714, .195, -.60 + k * .15, .046, .070, 90)
        for k in range(5): x = -.48 + k * .24; hoop(.105, .155, .012, .016, "lime_s", (x, 0, .684)); ext(arch(.105, .155), .012, "bronze" if k == 2 else D, (x, 0, .684), .0005)
        for k in range(5): x = -.48 + k * .24; hoop(.100, .140, .012, .016, "lime_s", (.714, 0, x), 90); ext(arch(.100, .140), .012, D, (.714, 0, x), .0005, (0, 90, 0))
        for k in range(6): B(-.60 + k * .24, 0, .70, .055, .25, .05, m); frus(-.60 + k * .24, .25, .70, .055, .05, .035, .055, .006, "lead_s"); B(.73, 0, -.60 + k * .24, .05, .25, .055, m); frus(.73, .25, -.60 + k * .24, .05, .055, .035, .006, .055, "lead_s")
        y0 = .48; B(0, y0, 0, .80, .36, .80, m)
        for s in (-1, 1):
            for t in (-1, 1): B(s * .485, .30, t * .325, .27, .50, .135, m); frus(s * .485, .80, t * .325, .29, .155, .050, .25, .02, "lead_s"); [win(s * (.621), .48 + e * .15, t * .325, .036, .085, 90) for e in (0, 1)]; [win(s * .485 + e * .07, .55, t * .325 + .068, .030, .075, 0) for e in (-1, 1)]
            o = ext(at(arch(.48, .44), 0, 0), .014, "pinkish", (s * .400, y0 - .07, 0), .002, (0, 90, 0)); hoop(.48, .44, .028, .030, "lime_s", (s * .402, y0 - .07, 0), 90)                     # the great blind arches with their two rows of windows
            [win(s * .410, y0 + .045, -.165 + k * .055, .032, .080, 90) for k in range(7)]; [win(s * .410, y0 + .165, -.11 + k * .055, .032, .080, 90) for k in range(5)]
            dome(0, y0 + .175, s * .40, .375, "lead_s", h=.235); ribs(0, y0 + .175, s * .40, .376, "lead_s", 28, "half", .236, .010); lathe([(0, 0), (.388, 0), (.388, .175), (0, .175)], m, (0, y0, s * .40), seg=48); lathe([(.385, 0), (.405, .004), (.405, .016), (.385, .018)], "lime_s", (0, y0 + .165, s * .40), seg=48)
            for k in range(7): a = PI * (k + .5) / 7; win(.388 * COS(a), y0 + .065, s * (.40 + .388 * SIN(a)), .038, .080, 90 - math.degrees(a) if s > 0 else 90 + math.degrees(a))
            for t in (-1, 1): lathe([(0, 0), (.185, 0), (.185, .30), (0, .30)], m, (t * .285, .30, s * .565), seg=36); dome(t * .285, .60, s * .565, .183, "lead_s", h=.115); ribs(t * .285, .60, s * .565, .184, "lead_s", 18, "half", .116, .014); lathe([(.18, 0), (.197, .003), (.197, .014), (.18, .016)], "lime_s", (t * .285, .588, s * .565), seg=36); [win(t * .285 + .186 * COS(a), .50, s * (.565) + .186 * SIN(a), .030, .065, 90 - math.degrees(a)) for a in np.linspace(.15, PI - .15, 5) * s]
        y = y0 + .36; B(0, y, 0, .84, .020, .84, "lime_s"); C(0, y + .02, 0, .395, .095, m, seg=80); n = 40; yd = y + .115; dome(0, yd, 0, .402, "lead_s", h=.265); ribs(0, yd, 0, .403, "lead_s", 40, "half", .266, .009); lathe([(.395, 0), (.418, .004), (.418, .018), (.395, .020)], "lime_s", (0, yd - .012, 0), seg=80)
        for i in range(n): a = TAU * i / n; B(.412 * COS(a), y + .02, .412 * SIN(a), .026, .088, .030, m, .002, 90 - math.degrees(a)); b = a + PI / n; win(.397 * COS(b), y + .026, .397 * SIN(b), .026, .064, 90 - math.degrees(b), .006)
        t = yd + .262; lathe([(0, 0), (.022, 0), (.026, .012), (.010, .022), (.018, .038), (.006, .054), (.012, .066), (0, .078)], "gold", (0, t, 0), seg=16)
        if mins:
            a = np.linspace(-PI * .30, PI * 1.30, 20); O = [(.026 * COS(q), .026 * SIN(q)) for q in a]; I = [(.021 * COS(q), .006 + .021 * SIN(q)) for q in reversed(a)]; ext(O + I, .006, "gold", (0, t + .105, 0), .001)
            for x, z, mm in ((-.80, .78, "lime2"), (.80, .78, "brick"), (-.80, -.78, "lime2"), (.80, -.78, "lime2")): minaret(x, 0, z, 1.34, .040 if mm != "brick" else .036, mm)
        else: rods([((0, t + .07, 0), (0, t + .15, 0)), ((-.028, t + .118, 0), (.028, t + .118, 0))], .005, "gold", 8)
        [tree(x, 0, z, .055, k) for x, z, k in ((-.92, .92, "cypress"), (-.70, .96, "round"), (.98, .30, "round"), (.98, -.1, "cypress"), (.42, .98, "broad"), (.98, .55, "bush"))]
    def sophia_minarets(): sophia(True)
    # ------------------------------------------------------------ rock
    def fbm(P, scale, octaves=4, seed=1, ridged=False):
        """noise on an array of points"""
        r = np.random.RandomState(seed); G = r.rand(32, 32, 32).astype("f"); out = 0; amp = 1; tot = 0; S_ = 1 / scale
        for o in range(octaves):
            q = np.asarray(P, "f") * S_ + 7.3 * o; i = np.floor(q).astype(int); f = q - i; f = f * f * (3 - 2 * f); v = 0
            for a in (0, 1):
                for b in (0, 1):
                    for c in (0, 1): w = (f[..., 0] if a else 1 - f[..., 0]) * (f[..., 1] if b else 1 - f[..., 1]) * (f[..., 2] if c else 1 - f[..., 2]); v = v + w * G[(i[..., 0] + a) % 32, (i[..., 1] + b) % 32, (i[..., 2] + c) % 32]
            v = v * 2 - 1; v = 1 - 2 * np.abs(v) if ridged else v; out = out + v * amp; tot += amp; amp *= .5; S_ *= 2
        return out / tot
    def petra():
        ground("sand", 1.35, .80, (0, .35), solid=.55); zf = .10; W_2, top = .585, 1.47
        def rock(P):
            x, y, z = P[..., 0], P[..., 1], P[..., 2]; Q = P * np.array([1, .45, 1]); n = fbm(Q, .46, 5, 3) * .17 + fbm(P * np.array([1, .30, 1]), .20, 4, 5, True) * .060 + .006 * np.sin(y * 38 + 7 * fbm(P, .5, 2, 9)); hw = 1.10 - .20 * y; ty = 1.86 + .10 * np.sin(3.1 * x + .6) - .30 * np.maximum(0, np.abs(x + .05) - .55)
            zz = np.maximum(z - (.42 - .16 * y), -.55 - z); return np.maximum.reduce([np.abs(x) - hw, y - ty, zz]) + n
        c = Clay(); c.fn(rock, (-1.35, -.06, -.66), (1.35, 2.16, .62)); c.fn(lambda P: np.maximum.reduce([np.abs(P[..., 0]) - W_2 - .012 * np.sin(P[..., 1] * 30), P[..., 1] - top - .03 * np.cos(P[..., 0] * 5), zf - .005 - P[..., 2]]), (-.70, -.1, zf - .02), (.70, top + .06, .9), k=.012, cut=True); c.mesh("rose", .0135)
        m = "rose2"; M = "rose_s"; z = zf; B(0, 0, z + .07, 1.15, .035, .20, m, .003); h = .55; y = .035; c0 = column(0, -5, 0, .034, h, M, 14, "cor")
        for i, x in enumerate((-.475, -.285, -.105, .105, .285, .475)): copy(c0, x, y, z + (.055 if abs(x) > .2 else .115))
        drop(c0); B(0, y, z - .004, .150, .43, .012, "dark"); hoop(.15, .43, .02, .016, M, (0, y, z + .002)); B(0, y + .46, z + .004, .25, .022, .03, M); [B(s * .385, y, z + .004, .15, h, .018, M) for s in (-1, 1)]; [folk(s * .385, y + .09, z + .022, .34, M, 0, 0) for s in (-1, 1)]; [B(s * .385, y, z + .022, .11, .085, .05, M) for s in (-1, 1)]
        y += h
        def cornice(x, yy, zz, w, d, k=1.0): B(x, yy, zz, w, .030 * k, d, M, .002); B(x, yy + .030 * k, zz, w - .008, .040 * k, d - .008, m, .001); B(x, yy + .070 * k, zz, w + .020, .012 * k, d + .020, M, .001); B(x, yy + .082 * k, zz, w + .040, .012 * k, d + .040, M, .001); n = int(w / .020); many(.009, .009 * k, .010, M, [(x - w / 2 + (i + .5) * w / n, yy + .061 * k, zz + d / 2, 0) for i in range(n)], 0)
        cornice(0, y, z + .05, 1.06, .09); cornice(0, y, z + .11, .34 + .24, .10); K.PARTS[-1]; n = 13; [lathe([(0, 0), (.012, .004), (.016, .016), (.008, .024), (0, .026)], M, (-.50 + i * 1.0 / (n - 1), y + .036, z + (.098 if abs(-.50 + i * 1.0 / (n - 1)) > .28 else .162)), seg=8) for i in range(n)]
        y += .094; ext([(-.30, 0), (.30, 0), (0, .115)], .10, m, (0, y, z + .11), .002); [box((s * .152, y + .066, z + .115), (.33, .020, .125), M, .002, (0, 0, -s * 21)) for s in (-1, 1)]; B(0, y, z + .04, 1.06, .085, .09, m, .002); y += .070; H2 = .36; T = z + .075
        C(0, y, T, .108, H2, m, .108, 32); c0 = column(0, -5, 0, .021, H2, M, 12, "cor"); [copy(c0, .135 * COS(a), y, T + .135 * SIN(a)) for a in (.12, .12 + (PI - .24) / 3, PI - .12 - (PI - .24) / 3, PI - .12)]; folk(0, y + .07, T + .125, .24, M, 0, 2); B(0, y, T + .125, .07, .07, .05, M); [folk(s * .100, y + .07, T + .062, .21, M, s * 55, 0) for s in (-1, 1)]
        lathe([(0, 0), (.165, 0), (.165, .024), (.158, .026), (.158, .052), (.176, .056), (.182, .070), (0, .070)], M, (0, y + H2, T), seg=40); lathe(curve([(.172, 0), (.135, .055), (.085, .100), (.045, .135), (.035, .150)], 14) + [(0, .150)], m, (0, y + H2 + .070, T), seg=40); lathe([(0, 0), (.050, 0), (.052, .012), (.026, .020), (.024, .034), (.050, .055), (.058, .085), (.050, .112), (.026, .128), (.030, .136), (.012, .150), (0, .158)], M, (0, y + H2 + .215, T), seg=28)
        for s in (-1, 1):
            [copy(c0, s * x, y, z + .060, 0, 1) for x in (.265, .475)]; B(s * .37, y, z + .004, .30, H2, .035, m); B(s * .37, y, z + .035, .085, .06, .05, M); folk(s * .37, y + .06, z + .040, .25, M, 0, 1); cornice(s * .375, y + H2, z + .05, .27, .09, .85); q = [(-.155, 0), (.155, 0), (-s * .155, .115)]; ext(q if s < 0 else [(-.155, 0), (.155, 0), (-.155, .115)], .09, m, (s * .375, y + H2 + .078, z + .05), .002); box((s * .375, y + H2 + .140, z + .055), (.345, .018, .115), M, .002, (0, 0, -s * 20.5))
        drop(c0); rubble(26, (-1.1, 1.1), (.48, .80), .05, "rose"); scrub(lambda x, z: 0, 8, 1.15, .95, .035, lambda x, z: z > .55); [folk(x, 0, zz, .085, mm, 20, i % 3) for i, (x, zz, mm) in enumerate(((.10, .50, "cloth"), (.17, .53, "red"), (-.30, .60, "cloth"), (-.25, .64, "wood")))]
        for x, zz, q in ((-.47, .58, 70),):                                                                                         # a camel, to show how large it all is
            c = Clay(); c.ell((0, .60, 0), (.13, .15, .26)); c.ell((0, .78, -.02), (.08, .10, .10), k=.06); c.path([(0, .62, .24), (0, .60, .40), (0, .82, .50), (0, .94, .52)], [.07, .05, .04, .04], k=.03); c.cap((0, .95, .51), (0, .91, .64), .045, .03); [c.cap((s * .07, .5, e * .18), (s * .07, 0, e * .18), .035, .022) for s in (-1, 1) for e in (-1, 1)]; o = c.mesh("sand_s", .03); o.location = (x, 0, zz); o.scale = (.13,) * 3; o.rotation_euler = (0, math.radians(q), 0)
    def greatwall():
        X0, X1 = -1.10, 1.10; zc = lambda x: .26 * SIN(2.5 * x + .6) - .02; hc = lambda x: .40 + .17 * COS(2.1 * x + 1.9) + .07 * SIN(5.2 * x + .4) - .12 * x
        def f(x, z):
            d = z - zc(x); h = hc(x); s = .42 if d > 0 else .36; return h * (.62 * math.exp(-(d / s) ** 2) + .38 * math.exp(-abs(d) / .16)) + .060 * SIN(7.5 * x + 3.5 * d) * min(1, abs(d) * 4) + .035 * SIN(13 * x - 6 * d + 1) * min(1, abs(d) * 4)
        E_ = lambda x, z: f(x, z) * (1 - min(1, math.hypot(x / 1.22, z / .98)) ** 6); hill(f, "green", 1.22, .98, 200, .045, .13); ground("grass", 1.42, 1.14, y=-.012, solid=.72)
        N = 150; S_ = [X0 * .93 + i * (X1 - X0) * .93 / N for i in range(N + 1)]; C0 = [(x, E_(x, zc(x)), zc(x)) for x in S_]; ys = np.convolve(np.pad([c[1] for c in C0], 4, "edge"), np.ones(9) / 9, "valid"); W2, H = .046, .125; vs, fs = [], []; top, Mr = [], []
        for i, (x, _, z) in enumerate(C0):
            a, b = C0[max(0, i - 1)], C0[min(N, i + 1)]; t = np.array([b[0] - a[0], b[2] - a[2]]); t /= np.linalg.norm(t); n = (-t[1], t[0]); y = float(ys[i]); top.append((x, y, z, n, math.degrees(math.atan2(-t[1], t[0]))))
            for w, yy in ((W2 * 1.16, y - .16), (W2, y + H), (-W2, y + H), (-W2 * 1.16, y - .16)): vs.append((x + n[0] * w, yy, z + n[1] * w))
        for i in range(N): fs += [(i * 4 + k, (i + 1) * 4 + k, (i + 1) * 4 + k + 1, i * 4 + k + 1) for k in range(3)]
        fs += [(0, 1, 2, 3), tuple(N * 4 + k for k in (3, 2, 1, 0))]; me = bpy.data.meshes.new("wl"); me.from_pydata(vs, [], fs); o = K._add(me, "sand", smooth=False); bm_fix(o); P1, P2, St = [], [], []
        for i, (x, y, z, n, h) in enumerate(top[:-1]):
            for s in (-1, 1): P1.append((x + n[0] * s * W2 * .94, y + H - .012, z + n[1] * s * W2 * .94, h)); P2 += [(x + n[0] * s * W2 * .94, y + H + .014, z + n[1] * s * W2 * .94, h)] if i % 2 == 0 else []
            if i % 2 == 0: St.append((x, y + H - .006, z, h))
        many(.018, .030, .010, "sand", P1, 0); many(.0125, .020, .011, "lime", P2, 0); many(.010, .008, W2 * 1.75, "lime_s", St, 0)
        for i in (8, 46, 84, 120, 143):                                                                                                 # the towers
            x, y, z, n, h = top[i]; r = math.radians(h); ps = [frus(0, -.20, 0, .215, .190, .47, .192, .170, "sand"), B(0, .262, 0, .212, .010, .190, "lime_s", .001), B(0, .272, 0, .204, .020, .182, "sand", .001), B(0, .272, 0, .17, .012, .15, "shade", 0), B(-.02, .28, 0, .085, .075, .070, "sand", .002)]; ps += slopes(-.02, .355, 0, .100, .030, .105, "slate", 90, .007, .006); P = [(e * .0365, .292, s * .086, 0) for e in range(-2, 3) for s in (-1, 1)] + [(s * .097, .292, e * .036, 90) for e in range(-2, 3) for s in (-1, 1)]; ps.append(many(.021, .026, .010, "lime", P, .001))
            for s in (-1, 1):
                for e in (-1, 0, 1): ps += [hoop(.024, .048, .005, .008, "lime_s", (e * .052, .165, s * .0885)), ext(arch(.024, .048), .008, "dark", (e * .052, .165, s * .088), .0005)]
                for e in (-.5, .5): ps += [hoop(.024, .048, .005, .008, "lime_s", (s * .0995, .165, e * .070), 90), ext(arch(.024, .048), .008, "dark", (s * .099, .165, e * .070), .0005, (0, 90, 0))]
            group(ps, (x, y, z), (0, h, 0))
        ok = lambda x, z: abs(z - zc(x)) > .15 and math.hypot(x / 1.22, z / .98) < .84; scrub(lambda x, z: E_(x, z), 210, 1.16, .93, .040, ok, ("round", "bush", "pine", "bush", "broad", "round")); [(lambda x, z: rough(box((x, E_(x, z), z), (.09, .06, .07), "rock", .015, (R.uniform(0, 30), R.uniform(0, 90), 0)), .03, .05, 4))(x, z) for x, z in [(R.uniform(-.9, .9), R.uniform(-.1, .75)) for _ in range(22)] if ok(x, z)]
    def notredame():
        ground("pave", .95, 1.42, (0, .0), solid=.60); m, t = "lime2", "lime_s"; F = .86                                                 # F: the plane of the west front
        def lancet(x, y, z, w, h, ry=0, k=1, lead=True):
            """a pointed window in its mouldings, k: how deep they step"""
            r = math.radians(ry); nx, nz = SIN(r), COS(r)
            for i in range(k): hoop(w + .010 * i, h + .005 * i, .0055, .010 + .006 * i, t if i % 2 == 0 else m, (x + nx * .003 * i, y, z + nz * .003 * i), ry, True)
            ext(arch(w, h, True), .004, "pane" if lead else "dark", (x - nx * .002, y, z - nz * .002), .0005, (0, ry, 0))
            if lead and w > .026: many(.0035, h * .72, .007, t, [(x, y, z, ry)], 0)
        def rose(x, y, z, r, ry=0, n=16):
            q = math.radians(ry); ps = [ext(circ(r, n=48), .006, "blue", (0, 0, -.004), .0005), K.torus((0, 0, .004), r, .0065, t, n=48), K.torus((0, 0, .003), r * .60, .0035, t, n=32), K.torus((0, 0, .003), r * .24, .0035, t, n=24)]; ps.append(rods([((r * .24 * COS(a), r * .24 * SIN(a), .003), (r * COS(a), r * SIN(a), .003)) for a in np.linspace(0, TAU, n + 1)[:-1]], .0028, t)); ps += [K.torus((r * .80 * COS(a), r * .80 * SIN(a), .003), r * .13, .0025, t, n=12) for a in np.linspace(0, TAU, n + 1)[:-1] + PI / n]; group(ps, (x, y, z), (0, ry, 0))
        pin = lambda x, y, z, s=.020, h=.07: (B(x, y, z, s, h * .45, s, m, .001), frus(x, y + h * .45, z, s * 1.25, s * 1.25, h * .6, .002, .002, t))
        W_, tw = .74, .285; xt = (W_ - tw) / 2
        # the west front: portals, the row of kings, the rose between twin windows, the open gallery, the towers
        for x, w, hh in ((-xt, .125, .235), (0, .140, .265), (xt, .125, .235)):
            bw = tw - .03 if x else W_ - 2 * tw + .03; front(bw, .345, [at(arch(w + .05, hh + .035, True), 0, 0)], .10, m, (x, 0, F - .05))
            for i in range(5): hoop(w + .006 + .010 * i, hh + .006 * i, .0052, .014, t if i % 2 == 0 else "lime", (x, 0, F - .070 + .016 * i), 0, True)
            ext(arch(w, hh, True), .01, "lime", (x, 0, F - .085), .0005); [B(x + s * w * .245, 0, F - .078, w * .44, hh * .52, .006, "lacquer", .001) for s in (-1, 1)]; B(x, 0, F - .074, .010, hh * .55, .012, t, .001); [folk(x + (i - 2) * w * .16, hh * .58, F - .078, .045, t, 0, i % 3) for i in range(5)]; folk(x, hh * .76, F - .078, .050, t, 0, 1); [folk(x + s * (w * .5 + .010 + .012 * i), .055, F - .062 + .017 * i, .080, t, s * -40, i % 3) for s in (-1, 1) for i in range(3)]
        y = .345; B(0, y, F - .045, W_, .060, .085, m); n = 27; [folk(-W_ / 2 + .03 + i * (W_ - .06) / (n - 1), y + .005, F + .004, .050, t, 0, i % 3) for i in range(n)]; many(.004, .050, .008, t, [(-W_ / 2 + .03 + (i - .5) * (W_ - .06) / (n - 1), y + .004, F + .002, 0) for i in range(n + 1)], 0); B(0, y + .058, F - .035, W_ + .01, .012, .115, t); n = 46; many(.005, .022, .005, t, [(-W_ / 2 + .01 + i * (W_ - .02) / (n - 1), y + .070, F + .014, 0) for i in range(n)], 0); B(0, y + .092, F + .014, W_ + .004, .005, .009, t, .001)
        y = .415; h = .235
        for s in (-1, 1):
            x = s * xt; B(x, y, F - .07, tw, h, .10, m); hoop(.190, .205, .007, .014, t, (x, y + .012, F - .012), 0, True); [lancet(x + e * .046, y + .012, F - .012, .066, .150, 0, 2) for e in (-1, 1)]; K.torus((x, y + .175, F - .012), .014, .003, t)
        front(W_ - 2 * tw + .01, h, [circ(.083, 0, h / 2)], .05, m, (0, y, F - .035)); rose(0, y + h / 2, F - .020, .082); hoop(.19, h * .97, .006, .012, t, (0, y, F - .006)); [folk(e * .045, y - .0, F + .012, .075, t, 0, e % 3) for e in (-1, 0, 1)]
        y += h; B(0, y, F - .035, W_ + .01, .012, .115, t); y += .012; h = .115; n = 30                                                # the gallery: two rows of slender shafts, the sky behind
        many(.0055, h * .70, .0055, t, [(-W_ / 2 + .012 + i * (W_ - .024) / (n - 1), y, z, 0) for i in range(n) for z in (F - .002, F - .030)], 0); w = (W_ - .024) / (n - 1); [hoop(w * .74, w * .60, .0028, .006, t, (-W_ / 2 + .012 + (i + .5) * w, y + h * .68, F - .002), 0, True) for i in range(n - 1)]; [B(s * xt, y, F - .12, tw - .03, h, .14, m) for s in (-1, 1)]; B(0, y + h * .86, F - .020, W_, h * .14, .05, t); B(0, y + h, F - .035, W_ + .016, .010, .11, t); many(.005, .018, .005, t, [(-W_ / 2 + .01 + i * (W_ - .02) / 45, y + h + .010, F + .012, 0) for i in range(46)], 0); B(0, y + h + .028, F + .012, W_ + .006, .005, .008, t, .001)
        yt = y + h; H = .335; td = tw
        for s in (-1, 1):
            x = s * xt; z = F - td / 2 + .01; B(x, .0, z - .075, tw - .01, yt, td - .11, m); B(x, yt, z, tw - .075, H, td - .075, "shade"); 
            for e in (-1, 1):
                for g in (-1, 1): B(x + e * (tw / 2 - .030), yt, z + g * (td / 2 - .030), .058, H, .058, m, .002); [B(x + e * (tw / 2 - .030) + a * .020, yt + .02, z + g * (td / 2 - .002), .006, H - .04, .008, t, .001) for a in (-1, 0, 1)]; [B(x + e * (tw / 2 - .002), yt + .02, z + g * (td / 2 - .030) + a * .020, .008, H - .04, .006, t, .001) for a in (-1, 0, 1)]
            for ry, cx, cz, half in ((0, x, z + td / 2 - .022, tw), (90, x + tw / 2 - .022, z, td), (-90, x - tw / 2 + .022, z, td), (180, x, z - td / 2 + .022, tw)):
                front(half - .05, H, [at(arch(.070, H * .88, True), e * .051, .015) for e in (-1, 1)], .024, m, (cx, yt, cz), ry); r = math.radians(ry)
                if ry in (0, 90): [[hoop(.070 - .012 * k, H * .88 - .006 * k, .005, .010, t, (cx + COS(r) * e * .051 + SIN(r) * (.012 - .008 * k), yt + .015, cz - SIN(r) * e * .051 + COS(r) * (.012 - .008 * k)), ry, True) for k in range(3)] for e in (-1, 1)]; many(.064, .004, .010, "slate", [(cx + COS(r) * e * .051 - SIN(r) * .004, yt + .03 + k * .032, cz - SIN(r) * e * .051 - COS(r) * .004, ry) for e in (-1, 1) for k in range(7)], 0)
            B(x, yt + H, z, tw + .012, .016, td + .012, t); B(x, yt + H + .016, z, tw - .01, .012, td - .01, m); q = tw / 2 + .001; many(.006, .026, .006, t, [(x + e, yt + H + .016, z + g * q, 0) for e in np.linspace(-q, q, 15) for g in (-1, 1)] + [(x + g * q, yt + H + .016, z + e, 0) for e in np.linspace(-q, q, 15) for g in (-1, 1)], 0); [B(x, yt + H + .041, z + g * q, tw + .01, .006, .010, t, .001) for g in (-1, 1)]; [B(x + g * q, yt + H + .041, z, .010, .006, td + .01, t, .001) for g in (-1, 1)]; [pin(x + e * q, yt + H + .016, z + g * q, .024, .055) for e in (-1, 1) for g in (-1, 1)]
        for x in (-W_ / 2 + .012, -W_ / 2 + tw + .006, W_ / 2 - tw - .006, W_ / 2 - .012): B(x, 0, F + .010, .040, .345, .060, m); B(x, .345, F + .004, .036, .070, .045, m); B(x, .415, F + .002, .032, .247, .036, m); frus(x, .300, F + .030, .040, .030, .045, .036, .004, t); hoop(.020, .070, .003, .008, t, (x, .19, F + .041), 0, True); folk(x, .195, F + .042, .060, t, 0, 1)
        # the nave, its aisles, the crossing, the choir
        z0, z1 = F - .28, -.62; L = z0 - z1; zc = (z0 + z1) / 2; B(0, 0, zc, .27, .70, L, m); B(0, 0, zc, .70, .27, L, m); B(0, .27, zc, .50, .155, L, m)
        for s in (-1, 1): box((s * .300, .440, zc), (.108, .010, L), "lead", .001, (0, 0, -s * 14)); box((s * .195, .440, zc), (.13, .010, L), "lead", .001, (0, 0, -s * 8)); B(s * .352, .262, zc, .012, .018, L, t); B(s * .138, .690, zc, .016, .018, L, t); n = int(L / .018); many(.004, .016, .004, t, [(s * .144, .708, z1 + (i + .5) * L / n, 0) for i in range(n)], 0)
        slopes(0, .705, zc, .285, .235, L, "lead", 0, .010, .010); nb = 9; zs = [z0 - .05 - i * (L - .08) / (nb - 1) for i in range(nb)]; zx = -.02
        for i, z in enumerate(zs):
            if abs(z - zx) < .12: continue
            for s in (-1, 1):
                B(s * .385, 0, z, .085, .50, .026, m, .002); B(s * .395, .50, z, .05, .060, .024, m, .002); pin(s * .400, .56, z, .022, .085); frus(s * .425, .33, z, .012, .026, .05, .002, .024, t)
                for a, b in ((.52, .655), (.43, .535)): P = [(s * (.375 - .24 * u), a + (b - a) * (u ** .62)) for u in np.linspace(0, 1, 9)]; ext(P + [(x, y - .016 - .030 * (1 - u) * 0) for (x, y), u in reversed(list(zip(P, np.linspace(0, 1, 9))))], .012, t, (0, 0, z), .001)
        for i, z in enumerate(zs[:-1]):
            zz = z - (L - .08) / (nb - 1) / 2
            if abs(zz - zx) < .15: continue
            for s in (-1, 1): lancet(s * .1365, .48, zz, .050, .185, 90 * s, 2); lancet(s * .352, .065, zz, .058, .165, 90 * s, 2); K.torus((s * .252, .36, zz), .020, .003, t, (0, 90, 0))
        T = .80; B(0, 0, zx, T, .70, .215, m); slopes(0, .705, zx, .225, .235, T - .02, "lead", 90, .010, .008)                                # the transept with its rose and gable
        for s in (-1, 1):
            X = s * T / 2; gable(X - s * .012, .70, zx, .225, .245, .026, m, 90); ry = 90 * s; rose(X + s * .002, .535, zx, .078, ry, 20); [lancet(X + s * .002, .33, zx + (e - 3) * .026, .018, .095, ry, 1) for e in range(7)]; hoop(.075, .17, .010, .016, t, (X, 0, zx), ry, True); ext(arch(.075, .17, True), .008, "lacquer", (X, 0, zx), .0005, (0, ry, 0)); ext([(-.075, .15), (.075, .15), (0, .27)], .008, t, (X - s * .001, 0, zx), .001, (0, ry, 0)); K.torus((X + s * .004, .80, zx), .028, .004, t, (0, 90, 0)); ext(circ(.028), .006, "pane", (X + s * .002, .80, zx), .0005, (0, 90, 0))
            for e in (-1, 1): B(X, 0, zx + e * .108, .050, .76, .034, m); pin(X, .76, zx + e * .108, .030, .12)
            pin(X - s * .012, .945, zx, .016, .05); B(X, .44, zx, .012, .012, .21, t)
        r0, r1 = .135, .352; H2 = [(0, r1, .27, .36), (0, .25, .425, .13)]                                                                # the round end, with its buttresses like the spokes of a wheel
        C(0, 0, z1, r1, .27, m, seg=40); lathe([(r1 + .012, .262), (.25, .30)], "lead_s", (0, 0, z1), seg=40); C(0, .27, z1, .25, .155, m, seg=36); lathe([(.262, .42), (.135, .465)], "lead_s", (0, 0, z1), seg=36); C(0, 0, z1, r0, .70, m, seg=28); lathe([(r0 + .012, .700), (0, .94)], "lead_s", (0, 0, z1), seg=28); lathe([(r0 + .008, .690), (r0 + .018, .695), (r0 + .018, .708), (0, .708)], t, (0, 0, z1), seg=28)
        for i in range(8):
            a = -PI * (i + .5) / 8; c, s_ = COS(a), SIN(a); hd = 90 - math.degrees(a); B(c * .400, 0, z1 + s_ * .400, .026, .52, .085, m, .002, hd); pin(c * .400, .52, z1 + s_ * .400, .022, .09); P = [(.385 - .25 * u, .50 + .155 * (u ** .62)) for u in np.linspace(0, 1, 9)]; ext(P + [(x, y - .016) for x, y in reversed(P)], .012, t, (0, 0, z1), .001, (0, -math.degrees(a), 0)); b = a + PI / 16; lancet(COS(b) * (r1 + .001), .065, z1 + SIN(b) * (r1 + .001), .058, .165, 90 - math.degrees(b), 2); lancet(COS(b) * (r0 + .001), .48, z1 + SIN(b) * (r0 + .001), .036, .185, 90 - math.degrees(b), 1)
        C(0, .90, zx, .040, .10, "lead_s", .034, 8); [rods([((.034 * COS(a), 1.0, zx + .034 * SIN(a)), (.030 * COS(a), 1.10, zx + .030 * SIN(a)))], .004, "lead_s") for a in np.linspace(0, TAU, 9)[:-1]]; lathe([(.040, 0), (.034, .012), (.024, .03), (.014, .20), (.004, .42), (0, .44)], "lead_s", (0, 1.09, zx), seg=12); many(.008, .012, .008, "lead_s", [((.026 - .020 * k / 9) * COS(a), 1.13 + k * .038, zx + (.026 - .020 * k / 9) * SIN(a), 0) for k in range(9) for a in np.linspace(0, TAU, 5)[:-1]], 0); rods([((0, 1.53, zx), (0, 1.60, zx)), ((-.016, 1.57, zx), (.016, 1.57, zx))], .003, "gold")
        [folk(R.uniform(-.5, .5), 0, F + R.uniform(.14, .34), .045, ("red", "cloth", "wood", "blue")[i % 4], R.uniform(0, 360), i % 3) for i in range(12)]; [tree(x, 0, z, .07, "round") for x, z in ((.66, .55), (.68, .32), (.70, .08), (.70, -.16), (.68, -.40), (-.66, .6), (.52, -.92))]
    def djenne():
        ground("dust", 1.30, 1.10, solid=.60); m = "mud"; rough(frus(0, 0, 0, 2.02, 1.34, .13, 1.90, 1.24, m), .010, .10, 5); y = .125; rough(frus(0, y, -.04, 1.68, 1.04, .46, 1.62, .98, m), .010, .10, 5); zf = .48
        def spike(x, yy, z, r, h, egg=False):
            lathe(curve([(r, 0), (r * .94, h * .30), (r * .66, h * .62), (r * .30, h * .88), (0, h)], 12), m, (x, yy, z), seg=14)
            if egg: lathe([(0, 0), (.007, .004), (.010, .014), (.007, .026), (0, .032)], "white", (x, yy + h - .004, z), seg=12)
        def pier(x, z, ry, h=.50, w=.062, d=.075, egg=False):
            ps = [rough(frus(0, 0, 0, w, d, h, w * .66, d * .56, m), .006, .06, 3, False)]; i = len(K.PARTS); spike(0, h - .004, 0, w * .36, .13, egg); ps += K.PARTS[i:]; group(ps, (x, y, z), (0, ry, 0))
        n = 19
        for i in range(n):
            x = -.80 + i * 1.60 / (n - 1)
            if min(abs(x - c) for c in (-.50, 0, .50)) > .145: pier(x, zf, 0)
        for i in range(12): [pier(s * .845, .43 - i * .088, 90 * s) for s in (-1, 1)]
        T = []
        for x, k in ((-.50, .92), (0, 1.08), (.50, .92)):                                                                                # the three towers of the prayer wall
            w = .265; h = .66 * k; i0 = len(K.PARTS); rough(frus(0, 0, 0, w, .20, h, w * .84, .15, m), .008, .09, 4, False); rough(frus(0, h, 0, w * .80, .14, .09, w * .52, .10, m), .006, .09, 4, False); spike(0, h + .085, 0, .050, .17, True)
            for s in (-1, 1): rough(frus(s * w * .44, 0, .045, .052, .15, h * 1.03, .036, .085, m), .006, .06, 3, False); spike(s * w * .42, h * 1.03 - .005, .038, .020, .11); spike(s * w * .20, h + .04, .045, .016, .08)
            for e in (-1, 0, 1): B(e * .050, .20, .088 - 0 * .01, .022, h * .74, .016, m, .004); ext(arch(.018, h * .18, True), .008, "shade", (e * .050 + .025, h * .74, .078), .0005) if e < 1 else None
            for r_ in range(6):
                zz = .100 - .020 * (.18 + r_ * .135); [T.extend([((e * .050 + q * .006, .17 + r_ * .088 * k, zz - .02), (e * .050 + q * .006, .17 + r_ * .088 * k + q * .003, zz + .046))]) for e in (-1.55, -.5, .5, 1.55) for q in (-1, 0, 1)]
            segs = [((a[0] + x, a[1] + y, a[2] + zf + .015), (b[0] + x, b[1] + y, b[2] + zf + .015)) for a, b in T]; T = []; group(K.PARTS[i0:], (x, y, zf + .015)); rods(segs, .0042, "wood")
        seg = []
        for i in range(n - 1):
            x = -.80 + (i + .5) * 1.60 / (n - 1)
            if min(abs(x - c) for c in (-.50, 0, .50)) > .15: [seg.append(((x + q * .006, y + .16 + r_ * .125, zf - .02), (x + q * .006, y + .16 + r_ * .125, zf + .055))) for r_ in range(3) for q in (-1, 0, 1)]
        for i in range(11): z = .43 - (i + .5) * .088; [seg.append(((s * .80, y + .16 + r_ * .125, z + q * .006), (s * .885, y + .16 + r_ * .125, z + q * .006))) for s in (-1, 1) for r_ in range(3) for q in (-1, 0, 1)]
        rods(seg, .0042, "wood"); stair(.40, 0, .125, .90, .64, m, 7); [stair(.16, 0, .125, .78, .64, m, 5, x=s * .72) for s in (-1, 1)]; [ext(arch(.062, .15), .02, "dark", (s * .25, y, zf + .012), .001) for s in (-1, 1)]
        for i in range(9): [lathe([(.026, 0), (.024, .020), (.012, .034), (0, .036)], m, (-.64 + i * .16, y + .455, -.42 + j * .20), seg=14) for j in range(5)]
        for s in (-1, 1): B(0, y + .45, s * .48 - .04, 1.62, .040, .030, m, .008); B(s * .80, y + .45, -.04, .030, .040, .98, m, .008)
        for i in range(34):                                                                                                            # market day before the mosque
            x, z = R.uniform(-.95, .95), R.uniform(.82, 1.08)
            if abs(x) > .24: folk(x, 0, z, .070, ("red", "blue", "cloth", "yellow", "turq", "wood")[i % 6], R.uniform(0, 360), i % 3)
        for x, z, c in ((-.75, .90, "cloth"), (-.48, 1.0, "red"), (.52, .96, "cloth"), (.82, .88, "blue")): [rods([((x + a * .06, 0, z + b * .045), (x + a * .06, .085, z + b * .045)) for a in (-1, 1) for b in (-1, 1)], .003, "wood")]; box((x, .090, z), (.15, .006, .115), c, .002, (8, 0, 4))
        for x, z in ((-1.10, .20), (1.10, .42), (1.14, -.35)): palm(x, 0, z, .46)
        scrub(lambda x, z: 0, 5, 1.2, 1.0, .05, lambda x, z: abs(x) > 1.04)
    def zimbabwe():
        ground("grass", 1.38, 1.18, solid=.62); rx, rz = 1.0, .80; m = "stack"
        def wall(a0, a1, h0, h1, rx, rz, t, c=(0, 0), hf=None, n=150):
            """a wall of stones laid without mortar: thick at the foot, its crown uneven"""
            vs, fs = [], []; k = 10
            for i in range(n + 1):
                u = i / n; a = a0 + (a1 - a0) * u; h = (hf(a) if hf else h0 + (h1 - h0) * SIN(PI * u) ** .7) + R.uniform(-.006, .006); nx, nz = COS(a) / rx, SIN(a) / rz; q = math.hypot(nx, nz); nx, nz = nx / q, nz / q; cx, cz = c[0] + rx * COS(a), c[1] + rz * SIN(a)
                for j in range(k + 1): v = j / k; w = t * (1 - .34 * v); vs.append((cx + nx * w, h * v, cz + nz * w))
                for j in range(k + 1): v = 1 - j / k; w = t * (1 - .34 * v); vs.append((cx - nx * w, h * v, cz - nz * w))
            g = 2 * (k + 1); fs = [(i * g + j, (i + 1) * g + j, (i + 1) * g + j + 1, i * g + j + 1) for i in range(n) for j in range(g - 1)] + [tuple(range(g)), tuple(n * g + j for j in reversed(range(g)))]; me = bpy.data.meshes.new("w"); me.from_pydata(vs, [], fs); o = K._add(me, m, smooth=False); bm_fix(o); return o
        H = lambda a: .30 + .17 * (.5 + .5 * COS(a - .1)); G = [(-.10 + .0, .30), (2.05, 2.30), (3.55, 3.76)]
        cuts = [(.20, 2.28), (2.44, 3.86), (4.02, 6.28 + .05)]; [wall(a, b, 0, 0, rx, rz, .070, hf=H) for a, b in cuts]
        P = []; Q = []
        for k in range(150):                                                                                                           # two rows of chevrons along the crown
            a = -.55 + k * .0125
            if a < .02 or a > .22: x, z = (rx + .052) * COS(a), (rz + .052) * SIN(a); h = math.degrees(math.atan2(COS(a) / rx, SIN(a) / rz)); [box((x, H(a) * .93 - r_ * .016, z), (.0165, .0038, .008), "lime_s", .0005, (0, h, 42 if (k + r_) % 2 else -42)) for r_ in (0, 1)]
        wall(3.5, 5.95, .25, .31, .76, .57, .055); wall(.8, 2.5, .15, .22, .44, .30, .040, (.26, .12)); wall(3.3, 5.4, .13, .18, .24, .19, .034, (.46, -.10)); wall(2.9, 4.4, .12, .17, .26, .22, .034, (-.20, .30))
        lathe([(0, 0), (.150, 0), (.146, .10), (.134, .26), (.116, .42), (.096, .54), (.088, .60), (.080, .606), (0, .606)], m, (-.50, 0, -.10), seg=56); lathe([(0, 0), (.064, 0), (.058, .08), (.044, .19), (.036, .205), (0, .205)], m, (-.27, 0, -.20), seg=32)
        for x, z, r in ((.06, -.16, .088), (.47, .18, .095), (-.06, .30, .080), (.44, -.24, .070), (.18, .42, .07)): C(x, 0, z, r, .105, "mud", seg=28); ext(arch(.040, .085), .01, "dark", (x, 0, z + r), .0005); lathe([(r * 1.42, 0), (r * 1.36, .010), (r * .7, .075), (r * .12, .135), (0, .15)], "straw", (x, .088, z), seg=36)
        [tree(x, 0, z, s, k) for x, z, s, k in ((-.72, -.34, .15, "broad"), (.70, -.26, .12, "broad"), (-.60, .24, .10, "round"), (.22, -.52, .11, "broad"), (.80, .10, .06, "bush"), (1.18, .58, .15, "broad"), (-1.18, .55, .13, "broad"), (-.2, 1.02, .07, "bush"), (.5, .98, .07, "bush"))]; scrub(lambda x, z: 0, 22, 1.32, 1.12, .04, lambda x, z: math.hypot(x / 1.12, z / .93) > 1)
        [folk(R.uniform(-.4, .5), 0, R.uniform(-.05, .45), .070, ("red", "cloth", "yellow")[i % 3], R.uniform(0, 360), i % 3) for i in range(9)]
    def pisa():
        ground("grass", .98, .84, solid=.60); w, t = "marble_s", "marble"; i0 = len(K.PARTS); lv = [(.0, .335, .300)] + [(.335 + .188 * i, .188, .300) for i in range(6)] + [(1.463, .235, .215)]; rc = .245
        C(0, -.10, 0, .37, .10, t, seg=72); [C(0, -.10 + i * .02, 0, .41 - i * .018, .02, w, seg=72) for i in range(4)]
        C(0, 0, 0, .288, .335, t, seg=80); C(0, .315, 0, .312, .020, w, seg=80); n = 15
        for k in range(n):                                                                                                             # the blind arches of the ground floor
            a = TAU * k / n + PI / 2; x, z = .292 * COS(a), .292 * SIN(a); C(x, 0, z, .0125, .212, w, seg=14); B(x, .212, z, .034, .014, .034, w, .002, 90 - math.degrees(a)); b = a + PI / n; h = 90 - math.degrees(b); W = TAU * .300 / n; [hoop(W * .72 - e * .010, W * .36 - e * .005, .008, .012, w if e else "lime_s", (.291 * COS(b), .224, .291 * SIN(b)), h) for e in (0, 1)]; box((.292 * COS(b), .190, .292 * SIN(b)), (.030, .030, .008), "lime", .001, (0, h, 45)); box((.294 * COS(b), .190, .294 * SIN(b)), (.018, .018, .008), "shade", .001, (0, h, 45))
        ext(arch(.060, .150), .02, "lacquer", (0, 0, .292), .001); hoop(.06, .15, .012, .024, w, (0, 0, .292))
        N = 30; r = .292; W = TAU * r / N; c0 = lathe([(0, 0), (.0125, 0), (.0125, .005), (.0085, .010), (.0075, .098), (.0115, .106), (.0125, .114), (0, .114)], w, (0, -5, 0), seg=12); q0 = ext(arch(W * 1.0, W * .58) + list(reversed(arch(W * .70, W * .42))), .016, w, (0, -5, 0), .0006); drum = []
        for i in range(6):
            y = .335 + .188 * i; C(0, y, 0, rc, .188, t, seg=64); C(0, y - .002, 0, .312, .012, w, seg=80); C(0, y + .172, 0, .302, .014, w, seg=80); [copy(c0, r * COS(a), y + .010, r * SIN(a)) for a in [TAU * k / N + PI / 2 for k in range(N)]]
            for k in range(N): b = TAU * (k + .5) / N + PI / 2; copy(q0, r * COS(b), y + .124, r * SIN(b), 90 - math.degrees(b))
            a = .6 + i * 1.7; ext(arch(.040, .095), .01, "dark", (rc * COS(a), y + .012, rc * SIN(a)), .0005, (0, 90 - math.degrees(a), 0))
        drop(c0, q0); y = 1.463; C(0, y, 0, .312, .014, w, seg=80); rods([((.303 * COS(a), y + .014, .303 * SIN(a)), (.303 * COS(a), y + .046, .303 * SIN(a))) for a in np.linspace(0, TAU, 61)[:-1]], .0022, "iron"); K.torus((0, y + .046, 0), .303, .0028, "iron", (90, 0, 0), 64)
        C(0, y, 0, .212, .215, t, seg=64); C(0, y + .205, 0, .228, .020, w, seg=64); C(0, y + .225, 0, .205, .012, t, seg=64)                     # the bell chamber
        for k in range(12):
            a = TAU * k / 12 + PI / 2; h = 90 - math.degrees(a); 
            if k % 2 == 0: ext(arch(.062, .150), .012, "dark", (.213 * COS(a), y + .012, .213 * SIN(a)), .0005, (0, h, 0)); hoop(.062, .150, .010, .018, w, (.214 * COS(a), y + .012, .214 * SIN(a)), h); lathe([(.006, .040), (.018, .010), (.022, 0), (0, 0)], "bronze", (.218 * COS(a), y + .070, .218 * SIN(a)), seg=14)
            else: hoop(.040, .125, .006, .012, "lime_s", (.213 * COS(a), y + .012, .213 * SIN(a)), h)
            b = a + PI / 12; C(.214 * COS(b), y, .214 * SIN(b), .0085, .165, w, seg=10)
        rods([((.198 * COS(a), y + .237, .198 * SIN(a)), (.198 * COS(a), y + .262, .198 * SIN(a))) for a in np.linspace(0, TAU, 41)[:-1]], .002, "iron"); K.torus((0, y + .262, 0), .198, .0025, "iron", (90, 0, 0), 48)
        group(K.PARTS[i0:], (0, .055, 0), (0, 0, -4.6)); band(.52, .52, 0, .020, .030, "lime_s"); B(0, 0, .70, .14, .008, .36, "lime_s"); [folk(x, 0, z, .060, c, R.uniform(0, 360), i % 3) for i, (x, z, c) in enumerate(((.06, .74, "red"), (-.05, .66, "cloth"), (.30, .62, "blue"), (-.52, .45, "cloth"), (.58, .30, "red")))]; [tree(x, 0, z, .055, "cypress") for x, z in ((-.72, -.10), (-.66, -.32), (.72, -.22))]; scrub(lambda x, z: 0, 8, .9, .78, .03, lambda x, z: math.hypot(x, z) > .6 and abs(x) > .2)
    # ------------------------------------------------------------ Samarkand
    def iwan(w, h, d, c, ry=0, wall="girih2", hole=.60, door=True):
        """the tall portal of Turan: a wall sheathed in glazed tile, a deep pointed niche in it"""
        i0 = len(K.PARTS); a, q = w * hole, h * .80; front(w, h, [at(arch(a, q, True), 0, 0)], d, wall, (0, 0, -d / 2), 0); e = d * .55
        N = arch(a * 1.02, q * 1.01, True); n = len(N); vs = [(x, y, z) for z in (-.002, -d * .92) for x, y in (N if z > -.01 else [(x * .80, y * .93) for x, y in N])]; me = bpy.data.meshes.new("ni"); me.from_pydata(vs, [], [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]); K._add(me, "girih", smooth=False)                    # the sides of the niche, narrowing to the back
        ext(arch(a * .82, q * .94, True), .01, "glazed", (0, 0, -d * .92), .001)
        for k in range(6):                                                                                                            # the stalactites that fill the head of its vault, row over row
            f_ = .60 + .055 * k; y = q * f_; hw = a * .41 * (1 - max(0, (f_ - .58) / .40) ** 1.7); m_ = max(1, int(8 - k)); [ext(arch(hw * 2 / m_ * .86, q * .060, True), .012 + .006 * k, "sand_s" if (k + e_) % 2 else "girih", ((e_ - (m_ - 1) / 2) * hw * 2 / m_, y, -d * .90 + .010 + .006 * k), .001) for e_ in range(m_)]
        if door: hoop(a * .34, q * .44, .010, .012, "blue", (0, 0, -d * .90), 0, True); ext(arch(a * .34, q * .44, True), .012, "wood", (0, 0, -d * .91), .0005); [(hoop(a * .17, q * .26, .005, .010, "turq", (s * a * .30, .0, -d * .90), 0, True), ext(arch(a * .17, q * .26, True), .010, "dark", (s * a * .30, 0, -d * .91), .0005)) for s in (-1, 1)]
        hoop(a, q, .012, .012, "turq", (0, 0, .004), 0, True); hoop(a + .024, q + .012, .005, .010, "white", (0, 0, .003), 0, True); R_ = [(-w / 2 + .030, .0), (-w / 2 + .030, h - .030), (w / 2 - .030, h - .030), (w / 2 - .030, 0)]
        for off, t, m_ in ((.016, .014, "blue"), (.036, .006, "white"), (.050, .010, "turq")):
            for s in (-1, 1): B(s * (w / 2 - off), 0, .003, t, h - off, .010, m_, .001)
            B(0, h - off - t / 2, .003, w - 2 * off, t, .010, m_, .001)
        yb = q + .020; B(0, yb, .002, w - .15, h - yb - .065, .008, "blue", .001); n = int((w - .17) / .018); many(.004, (h - yb - .065) * .62, .010, "white", [(-(w - .17) / 2 + (i + .5) * .018, yb + (h - yb - .065) * .2, .004, 0) for i in range(n) if i % 3], 0); many(w - .18, .003, .010, "white", [(0, yb + (h - yb - .065) * .5, .004, 0)], 0)      # the great inscription
        B(0, h, -d / 2, w + .016, .014, d + .016, "sand_s", .002); o = group(K.PARTS[i0:], c, (0, ry, 0)); return K.PARTS[i0:]
    def tower_(x, z, h, r, top=True):
        """a corner tower wound in bands of tile"""
        C(x, 0, z, r * 1.16, .05, "sand_s", r * 1.1, 28); C(x, .05, z, r, h - .05, "spiral", r * .78, 32); k = 6
        for i in range(1, k): y = .05 + (h - .05) * i / k; rr = r * (1 - .22 * i / k); C(x, y - .010, z, rr + .0025, .020, "blue" if i % 2 else "turq", seg=32); [C(x, y - .010 + e, z, rr + .004, .003, "white", seg=32) for e in (-.003, .020)]
        rr = r * .78; lathe([(0, 0), (rr, 0), (rr * 1.10, .012), (rr * 1.18, .018), (rr * 1.40, .036), (rr * 1.48, .040), (rr * 1.72, .060), (rr * 1.78, .066), (rr * 1.78, .078), (0, .078)], "girih", (x, h - .002, z), seg=32); many(.007, .012, .007, "turq", [(x + rr * 1.66 * COS(a), h + .076, z + rr * 1.66 * SIN(a)) for a in np.linspace(0, TAU, 19)[:-1]], 0)
    def melon(x, y, z, r, n=26):
        C(x, y, z, r * .88, r * .95, "girih", seg=40); [C(x, y + r * e, z, r * .895, r * .09, "blue", seg=40) for e in (.02, .82)]; C(x, y + r * .30, z, r * .892, r * .34, "glazed", seg=40); many(r * .05, r * .26, .006, "white", [(x + r * .892 * COS(a), y + r * .34, z + r * .892 * SIN(a), 90 - math.degrees(a)) for a in np.linspace(0, TAU, 25)[:-1]], 0); lathe([(r * .88, 0), (r * 1.02, r * .10), (r * 1.04, r * .16), (0, r * .16)], "turq", (x, y + r * .93, z), seg=40); gores(x, y + r * 1.06, z, r, ["turq"], n, "bulb", r * 1.55, 0, .13, 8); lathe([(0, 0), (.006, 0), (.011, .012), (.004, .022), (.008, .034), (0, .060)], "gold", (x, y + r * 2.58, z), seg=12)
    def madrasa(w, h, d, c, ry, domes=(), minars=True, pw=.38, wing=.60, court=True):
        """one school: the portal, wings of two storeys with their cells, towers at the corners, the court behind"""
        i0 = len(K.PARTS); p = w * pw; iwan(p, h, .15, (0, 0, .045)); ww = (w - p) / 2; hw = h * wing; n = max(2, round(ww / .125))
        for s in (-1, 1):
            x0 = s * (p / 2 + ww / 2); B(x0, 0, -.105, ww, hw, .19, "girih2"); B(x0, hw - .030, -.008, ww, .022, .008, "blue", .001); B(x0, hw, -.105, ww + .008, .012, .206, "sand_s", .002); many(.010, .014, .008, "turq", [(x0 - ww / 2 + (i + .5) * ww / int(ww / .018), hw + .012, -.008, 0) for i in range(int(ww / .018))], 0)
            for i in range(n):
                x = x0 - ww / 2 + (i + .5) * ww / n; a = ww / n * .62
                for e in (0, 1): y = .016 + e * hw * .47; hh = hw * .37; box((x, y + hh * .5 + .004, -.006), (ww / n * .90, hh + .020, .008), "blue" if e else "turq", .001); box((x, y + hh * .5 + .004, -.004), (ww / n * .80, hh + .010, .008), "glazed", .001); hoop(a, hh * .90, .006, .010, "white", (x, y, .002), 0, True); ext(arch(a, hh * .90, True), .008, "shade", (x, y, .000), .0005); ext(arch(a * .44, hh * .52, True), .008, "dark", (x, y, .003), .0005)
            if minars: tower_(s * (w / 2 + .012), -.030, h * 1.03, .050)
            else: tower_(s * (w / 2 + .008), -.05, hw * 1.12, .036)
        for x, r, z in domes: melon(x, hw - .005, z, r)
        if court: q = d - .2; [B(s * (w / 2 - .05), 0, -.2 - q / 2, .10, hw * .84, q, "sand_s") for s in (-1, 1)]; B(0, 0, -.2 - q + .05, w, hw * .84, .10, "sand_s"); [B(s * (w / 2 - .05), hw * .84, -.2 - q / 2, .112, .010, q, "lime_s") for s in (-1, 1)]; B(0, hw * .84, -.2 - q + .05, w + .01, .010, .112, "lime_s"); B(0, hw * .84, -.2 - q + .05, w * .26, h * .25, .10, "girih2")
        group(K.PARTS[i0:], c, (0, ry, 0))
    def registan():
        ground("pave", 1.52, 1.08, (0, .08), solid=.62); ext([(-.86, .66), (-.62, -.34), (.62, -.34), (.86, .66)], .014, "marble", (0, .007, 0), .002, (90, 0, 0)); ext([(-.50, .46), (-.38, -.16), (.38, -.16), (.50, .46)], .006, "lime", (0, .016, 0), .001, (90, 0, 0))
        madrasa(1.16, .62, .44, (0, .010, -.52), 0, ((-.38, .125, -.14),), False, .30, .56); madrasa(.98, .74, .42, (-.90, .010, .10), 58, (), True, .42, .55); madrasa(.98, .74, .42, (.90, .010, .10), -58, ((-.29, .088, -.10), (.29, .088, -.10)), True, .42, .55)
        [folk(R.uniform(-.55, .55), .014, R.uniform(-.2, .6), .046, ("red", "blue", "cloth", "turq", "wood")[i % 5], R.uniform(0, 360), i % 3) for i in range(26)]; [tree(x, 0, z, .060, "round") for x, z in ((-.66, .80), (.66, .80), (-.96, .76), (.98, .74), (-.36, .84), (.36, .84))]
    def registan_first(): ground("pave", 1.25, .95, (0, .1), solid=.62); madrasa(1.72, 1.06, .74, (0, 0, .10), 0, ((-.56, .125, -.12), (.56, .125, -.12)), True, .42, .55); [folk(R.uniform(-.8, .8), 0, R.uniform(.30, .72), .066, ("red", "blue", "cloth", "turq", "wood")[i % 5], R.uniform(0, 360), i % 3) for i in range(18)]; [tree(x, 0, z, .085, "round") for x, z in ((-.98, .55), (.98, .55), (-.72, .74), (.74, .74))]
    def lalibela():
        # the church stands in the pit it was cut from, its roof level with the land round it
        H = .60; p = .56; c = Clay()
        def rock(P):
            x, y, z = P[..., 0], P[..., 1], P[..., 2]; r = np.sqrt((x / 1.16) ** 2 + (z / 1.10) ** 2); h = H * np.clip(1 - np.maximum(0, r - .74) / .36, 0, 1) ** .50; n = fbm(P, .36, 5, 4); return np.maximum((y - h + .05 * (r > 1.04) - .035 * n * (r > .5) - .012 * n) * .72 + fbm(P, .10, 3, 8, True) * .012, (r - 1.10) * .6)
        c.fn(rock, (-1.24, -.04, -1.18), (1.24, .70, 1.18)); c.box((0, .55, 0), (p, .53, p), .015, .012, cut=True); c.box((-.62, .44, .22), (.60, .42, .050), .012, .012, (0, 0, -9), cut=True); c.mesh("tuff", .0125); ground("earth", 1.50, 1.40, solid=.66); B(0, .005, 0, p * 2.02, .020, p * 2.02, "tuff2", .002)
        a, b = .335, .128; m, t = "tuff2", "tuff"
        def cross(y, h, a, b, m, bev=.003): return ext([(b, a), (-b, a), (-b, b), (-a, b), (-a, -b), (-b, -b), (-b, -a), (b, -a), (b, -b), (a, -b), (a, b), (b, b)], h, m, (0, y + h / 2, 0), bev, (-90, 0, 0))
        [cross(.02 + i * .026, .026, a + .075 - i * .022, b + .075 - i * .022, t) for i in range(3)]; cross(.098, .510, a, b, m)
        for y in (.235, .250, .400, .415): cross(y, .008, a + .010, b + .010, t, .001)
        cross(.598, .020, a + .018, b + .018, t); cross(.618, .010, a, b, m)
        ring_ = lambda A, B_, w, y, h, m_: ext([[(B_, A), (-B_, A), (-B_, B_), (-A, B_), (-A, -B_), (-B_, -B_), (-B_, -A), (B_, -A), (B_, -B_), (A, -B_), (A, B_), (B_, B_)], [(B_ - w, A - w), (-B_ + w, A - w), (-B_ + w, B_ - w), (-A + w, B_ - w), (-A + w, -B_ + w), (-B_ + w, -B_ + w), (-B_ + w, -A + w), (B_ - w, -A + w), (B_ - w, -B_ + w), (A - w, -B_ + w), (A - w, B_ - w), (B_ - w, B_ - w)]], h, m_, (0, y + h / 2, 0), .0015, (-90, 0, 0)); [ring_(a * f, b * f, .020 * f, .628, .012, t) for f in (.94, .68, .42)]
        def win(x, y, z, ry, w, h, og): hoop(w, h, .007, .012, t, (x, y, z), ry, og); ext(arch(w, h, og), .008, "dark", (x, y, z), .0005, (0, ry, 0)); many(w * 1.7, .006, .012, t, [(x, y - .008, z, ry)], 0)
        for ry in (0, 90, 180, 270):
            r = math.radians(ry); c_, s_ = COS(r), SIN(r)
            def w_(u, y, d, e, *q): win(s_ * d + c_ * u, y, c_ * d - s_ * u, e, *q)
            w_(0, .100, a, ry, .070, .135, False); w_(0, .445, a, ry, .050, .115, True); [w_(s * .070, .275, a, ry, .034, .080, False) for s in (-1, 1)]; [w_(s * .23, .445, b, ry, .042, .105, True) for s in (-1, 1)]; [w_(s * .23, .275, b, ry, .030, .075, False) for s in (-1, 1)]
        [folk(x, y, z, .070, m_, q, i % 3) for i, (x, y, z, m_, q) in enumerate(((.10, .022, .45, "cloth", 0), (-.02, .022, .47, "cloth", 160), (.66, .61, .30, "cloth", -90), (.70, .605, .22, "cloth", -80), (.40, .61, .66, "cloth", 180), (-.25, .61, .66, "red", 170), (.1, .61, .68, "cloth", 180)))]
        F = lambda x, z: H * max(0, min(1, 1 - max(0, math.hypot(x / 1.16, z / 1.10) - .74) / .36)) ** .50; scrub(F, 34, 1.2, 1.14, .050, lambda x, z: math.hypot(x, z) > .90 and not (x < -.5 and abs(z - .22) < .15), ("bush", "round", "broad")); [tree(x, F(x, z), z, .11, "broad") for x, z in ((.78, -.52), (-.72, -.60), (.84, .60))]
    # ------------------------------------------------------------ China, Japan, Tibet, Khmer
    def prasat(x, y, z, r, h, m="basalt2", k=9):                                                                                          # a tower like a lotus bud: storeys with many corners, flame-shaped leaves on each
        def plan(a): q = [1, .80, .62]; P = [(a, a * .50), (a * .86, a * .50), (a * .86, a * .70), (a * .70, a * .70), (a * .70, a * .86), (a * .50, a * .86), (a * .50, a)]; P = P + [(-u, v) for u, v in reversed(P)]; return P + [(-u, -v) for u, v in P]
        slab = lambda yy, hh, a, mm=m: ext(plan(a), hh, mm, (x, yy + hh / 2, z), .0015, (-90, 0, 0)); H0 = h * .24; slab(y, H0, r * .92); slab(y, H0 * .14, r * 1.02, "andes"); slab(y + H0 * .84, H0 * .16, r * 1.04, "andes")
        for ry in (0, 90, 180, 270): i0 = len(K.PARTS); B(0, 0, r * 1.0, r * .84, H0 * .80, r * .36, m, .002); ext(arch(r * .34, H0 * .52), .006, "dark", (0, 0, r * 1.18), .0005); ext([(-r * .50, 0), (r * .50, 0), (r * .40, H0 * .22), (r * .16, H0 * .34), (0, H0 * .56), (-r * .16, H0 * .34), (-r * .40, H0 * .22)], r * .36, "andes", (0, H0 * .78, r * 1.0), .002); group(K.PARTS[i0:], (x, y, z), (0, ry, 0))
        q = lambda t: max(.10, (1 - t ** 2.1) ** .80 * (1.0 + .10 * SIN(PI * min(1, t * 2.2)))); yy = y + H0; hh = h * .66; lf = []; w = [1.25 - .09 * i for i in range(k)]; tot = sum(w); t = 0
        for i in range(k):
            a = r * .98 * q(t); dh = hh * w[i] / tot; slab(yy, dh * .62, a * .88, "basalt"); slab(yy + dh * .58, dh * .44, a * 1.0, m); e = a * .80
            if i < k - 1: lf += [(x + sx * u * e * 1.05, yy + dh * 1.0, z + sz * v * e * 1.05, dh * .72, math.degrees(math.atan2(sx * u, sz * v))) for sx in (-1, 1) for sz in (-1, 1) for u, v in ((1.02, .46), (.80, .80), (.46, 1.02))] + [(x + u * e * 1.16, yy + dh * 1.0, z + v * e * 1.16, dh * .95, math.degrees(math.atan2(u, v))) for u, v in ((1, 0), (-1, 0), (0, 1), (0, -1))]
            yy += dh; t += w[i] / tot
        if lf:
            vs, fs = [], []
            for X, Y, Z, s, hd in lf: c_, s_ = COS(math.radians(hd)), SIN(math.radians(hd)); i = len(vs); vs += [(X + u * s * c_ + w_ * s * s_, Y + v * s, Z - u * s * s_ + w_ * s * c_) for u, v, w_ in ((-.34, 0, 0), (.34, 0, 0), (.26, .5, .02), (0, 1.15, -.06), (-.26, .5, .02), (0, .3, .20))]; fs += [(i, i + 1, i + 5), (i + 1, i + 2, i + 5), (i + 2, i + 3, i + 5), (i + 3, i + 4, i + 5), (i + 4, i, i + 5), (i, i + 4, i + 3, i + 2, i + 1)]
            me = bpy.data.meshes.new("lf"); me.from_pydata(vs, [], fs); bm_fix(K._add(me, "andes", smooth=False))
        lathe([(r * .24, 0), (r * .30, h * .018), (r * .14, h * .032), (r * .20, h * .048), (r * .06, h * .070), (0, h * .110)], "andes", (x, yy - h * .008, z), seg=16)
    def gallery(w, d, y, h, t, m="basalt2", gap=0.0):                                                                                     # a cloister round a court: pillars, a vaulted roof of stone
        arc = [(t * .62 * COS(a), h * .42 * SIN(a)) for a in np.linspace(0, PI, 11)]
        for ry, L, D in ((0, w, d / 2), (180, w, d / 2), (90, d, w / 2), (-90, d, w / 2)):
            i0 = len(K.PARTS); B(0, 0, 0, L + t, h * .16, t * 1.16, "andes", .002); B(0, h * .10, -t * .20, L, h * .84, t * .22, "shade", 0); B(0, h * .86, 0, L + t, h * .14, t * 1.10, m, .002); n = int(L / .034); many(.011, h * .72, .011, "andes", [(-L / 2 + (i + .5) * L / n, h * .16, t * .44, 0) for i in range(n)], 0); ext(arc, L + t * .6, "thatch_s", (0, h, 0), .001, (0, 90, 0)); rods([((-L / 2 - t * .3, h * 1.44, 0), (L / 2 + t * .3, h * 1.44, 0))], .005, "andes"); r = math.radians(ry); group(K.PARTS[i0:], (SIN(r) * D, y, COS(r) * D), (0, ry, 0))
    def angkor():
        ground("grass", 1.52, 1.40, (0, .10), solid=.66); m = "basalt2"; B(0, 0, 0, 2.02, .040, 1.66, "andes"); gallery(1.84, 1.48, .040, .105, .088); B(0, .04, 0, 1.32, .125, 1.04, "basalt"); B(0, .155, 0, 1.35, .014, 1.07, "andes"); gallery(1.20, .92, .168, .100, .076); y = .168
        for i, (w, h) in enumerate(((.86, .085), (.80, .085), (.74, .085))): B(0, y, 0, w, h, w * .90, m, .003); B(0, y + h - .014, 0, w + .018, .016, w * .90 + .018, "andes", .002); y += h
        gallery(.62, .54, y, .070, .052); [stair(.085, .168, y, .50, .335, "andes", 18, x=x) for x in (-.24, 0, .24)]; q = [stair(.085, .168, y, .535, .372, "andes", 18, x=x) for x in (-.2, 0, .2)]; [group(p_, (0, 0, 0), (0, 90, 0)) for p_ in q]
        for s in (-1, 1):
            for t in (-1, 1): prasat(s * .60, .168, t * .46, .078, .300, k=7); prasat(s * .31, y, t * .27, .088, .400); B(s * .92, .04, t * .74, .15, .125, .15, m); gable(s * .92, .165, t * .74, .15, .055, .15, "andes")
        prasat(0, y, 0, .118, .700, k=11)
        for x, k_ in ((-.30, .75), (0, 1.0), (.30, .75)): prasat(x, .040, .77, .070 * k_, .30 * k_, k=6)
        for x in (.0,): prasat(.95, .04, 0, .055, .22, k=5)
        B(0, 0, 1.10, .17, .030, .58, "lime"); [B(s * .082, .030, 1.10, .010, .018, .56, "andes") for s in (-1, 1)]                          # the causeway with its stone serpents between two pools
        for s in (-1, 1): [C(s * .082, .03, .84 + i * .052, .004, .012, "andes", seg=6) for i in range(11)]; [ext([(-.020, 0), (.020, 0), (.034, .040), (.024, .062), (0, .072), (-.024, .062), (-.034, .040)], .008, "andes", (s * .082, .030, 1.385), .002)]
        for s in (-1, 1): B(s * .50, -.002, 1.12, .52, .012, .34, "andes", .002); B(s * .50, .006, 1.12, .48, .006, .30, "water", 0); [C(s * .50 + R.uniform(-.2, .2), .012, 1.12 + R.uniform(-.12, .12), .012, .002, "leaf2", seg=12) for _ in range(9)]
        [palm(x, 0, z, h) for x, z, h in ((-.22, 1.30, .34), (.24, 1.30, .31), (-.84, 1.18, .38), (.86, 1.20, .35), (-.90, 1.02, .30), (1.12, .60, .34), (1.16, .30, .30))]; scrub(lambda x, z: 0, 60, 1.46, 1.36, .070, lambda x, z: (abs(x) > 1.10 or abs(z) > .95) and (abs(x) > .85 or z < 0), ("round", "broad", "bush")); [folk(R.uniform(-.06, .06), .03, R.uniform(.92, 1.34), .045, "yellow", 0, i % 3) for i in range(6)]
    def basil():
        ground("pave", 1.32, 1.28, solid=.60); w = "white"; b = "brick"; fh = lambda a: 90 - math.degrees(a)
        oct_ = lambda x, y, z, r, h, m, r2=None: C(x, y, z, r, h, m, r2, 8)
        def poly(r, y, h, m, k=8, off=PI / 8): return ext([(r * COS(off + TAU * i / k), r * SIN(off + TAU * i / k)) for i in range(k)], h, m, (0, y + h / 2, 0), .002, (-90, 0, 0))
        # the gallery round its foot: an arcade on eight sides under a strip of green roof
        R_ = .90; poly(R_ * .965, 0, .235, b); poly(R_ * 1.0, .222, .016, w); poly(R_ * .99, 0, .020, w); ap = R_ * .965 * COS(PI / 8); side = 2 * R_ * .965 * SIN(PI / 8)
        for i in range(8):
            a = TAU * i / 8; h = fh(a); c_, s_ = COS(a), SIN(a)
            for k in range(5):
                u = (k - 2) * side / 5.3; x, z = ap * c_ - u * s_, ap * s_ + u * c_; hoop(.088, .140, .009, .012, w, (x, .034, z), h); ext(arch(.088, .140), .010, "shade", (x, .034, z), .0005, (0, h, 0)); hoop(.050, .100, .005, .012, b, (x, .034, z), h)
            many(.014, .17, .018, w, [(ap * c_ - u * s_, .034, ap * s_ + u * c_, h) for u in [(k - 2.5) * side / 5.3 for k in range(6)]], .001); many(.016, .026, .010, w, [(ap * c_ - u * s_, .192, ap * s_ + u * c_, h) for u in [(k - 6) * side / 13 for k in range(13)]], .001)
        vs = [(rr * COS(PI / 8 + TAU * i / 8), yy, rr * SIN(PI / 8 + TAU * i / 8)) for rr, yy in ((R_ * 1.01, .238), (R_ * .84, .290)) for i in range(8)]; me = bpy.data.meshes.new("rf"); me.from_pydata(vs, [], [(i, 8 + i, 8 + (i + 1) % 8, (i + 1) % 8) for i in range(8)]); bm_fix(K._add(me, "grn2", smooth=False)); poly(R_ * .85, 0, .283, b); poly(R_ * .86, .283, .030, "pinkish")
        def kok(x, y, z, r, n, s, off=0, m=b):                                                                                          # a ring of kokoshniks, little gables like a woman's headdress
            for i in range(n): a = TAU * (i + off) / n; h = fh(a); X, Z = x + r * COS(a), z + r * SIN(a); O = [(-s / 2, 0), (s / 2, 0), (s * .47, s * .26), (s * .30, s * .48), (s * .10, s * .60), (0, s * .74), (-s * .10, s * .60), (-s * .30, s * .48), (-s * .47, s * .26)]; ext(O, .016, w, (X, y, Z), .001, (0, h, 0)); ext([(p * .72, q * .74) for p, q in O], .020, m, (X, y, Z), .001, (0, h, 0))
        def tower(x, z, r, h, ms, n, tw, studs=None, k=1.0):
            y = .31; oct_(x, y, z, r, h, b)
            for q, t in ((.02, .016), (.30, .010), (.33, .010), (.66, .010), (.69, .010), (.95, .022)): oct_(x, y + h * q, z, r * 1.065, t, w)
            A = [TAU * (i + .5) / 8 for i in range(8)]; d = r * COS(PI / 8)
            for i, a in enumerate(A):
                X, Z, hd = x + d * COS(a), z + d * SIN(a), fh(a); hoop(r * .24, h * .22, .006, .012, w, (X, y + h * .38, Z), hd); ext(arch(r * .24, h * .22), .010, "dark", (X, y + h * .38, Z), .0005, (0, hd, 0)); many(r * .40, h * .13, .008, w, [(X, y + h * .10, Z, hd)]); many(r * .28, h * .085, .012, b, [(X, y + h * .122, Z, hd)]); many(r * .09, h * .13, .010, w, [(X - e * r * .22 * SIN(a), y + h * .76, Z + e * r * .22 * COS(a), hd) for e in (-1, 0, 1)])
            many(.008, h * .96, .012, w, [(x + r * COS(a), y, z + r * SIN(a), fh(a)) for a in [TAU * i / 8 for i in range(8)]], .001); y += h; kok(x, y, z, r * .90, 8, r * .70, .5); oct_(x, y, z, r * .78, r * .32, b); kok(x, y + r * .30, z, r * .70, 8, r * .52, 0); dr = r * .60; C(x, y + r * .32, z, dr, r * .66, b, seg=28); yy = y + r * .32
            for i in range(8): a = TAU * i / 8 + .2; hoop(r * .12, r * .34, .004, .008, w, (x + dr * COS(a), yy + r * .20, z + dr * SIN(a)), fh(a)); ext(arch(r * .12, r * .34), .008, "dark", (x + dr * COS(a), yy + r * .20, z + dr * SIN(a)), .0005, (0, fh(a), 0))
            C(x, yy + r * .60, z, dr * 1.10, r * .07, w, seg=28); D = r * .98 * k; yd = yy + r * .66; H = D * 2.05
            if studs:                                                                                                                  # the dome set with pyramids
                dome(x, yd, z, D * .95, ms[0], "onion", H); q = profile("onion"); vs, fs, N = [], [], 16; T = [(float(np.interp(b_, [j[1] for j in q], [j[0] for j in q])), b_) for b_ in np.linspace(.01, .80, 13)]
                for c, mm in enumerate(ms):
                    vs, fs = [], []
                    for j in range(12):
                        for i in range(N):
                            if (i + j) % len(ms) != c: continue
                            P = lambda u, v, e=.97: (D * (T[j][0] + (T[j + 1][0] - T[j][0]) * v) * e * COS(TAU * (i + u + .5 * (j % 2)) / N), H * (T[j][1] + (T[j + 1][1] - T[j][1]) * v), D * (T[j][0] + (T[j + 1][0] - T[j][0]) * v) * e * SIN(TAU * (i + u + .5 * (j % 2)) / N)); i0 = len(vs); vs += [P(0, 0), P(1, 0), P(1, 1), P(0, 1), P(.5, .5, 1.13)]; fs += [(i0 + e, i0 + (e + 1) % 4, i0 + 4) for e in range(4)]
                    me = bpy.data.meshes.new("st"); me.from_pydata(vs, [], fs); o = K._add(me, mm, smooth=False); bm_fix(o); put(o, (x, yd, z))
            else: gores(x, yd, z, D, ms, n, "onion", H, tw, .13 if not tw else .16, 8)
            cross(x, yd + H * .96, z, D * .62)
        def cross(x, y, z, s): lathe([(0, 0), (s * .10, 0), (s * .13, s * .10), (s * .05, s * .20), (0, s * .22)], "gold", (x, y, z), seg=12); rods([((x, y + s * .18, z), (x, y + s * .95, z)), ((x - s * .18, y + s * .66, z), (x + s * .18, y + s * .66, z)), ((x - s * .09, y + s * .80, z), (x + s * .09, y + s * .80, z)), ((x - s * .11, y + s * .44, z), (x + s * .11, y + s * .36, z))], s * .030 + .0012, "gold", 6)
        L = [(("yellow", "grn2"), 16, 0, True), (("red", "cloth"), 20, 1.0, None), (("grn2", "red"), 18, 0, None), (("yellow", "grn2"), 20, -1.3, None), (("blue", "white"), 20, 1.25, None), (("grn2", "white"), 20, .9, None), (("grn2", "maroon"), 16, 0, True), (("turq", "white"), 18, 0, None)]
        for i in range(8): a = TAU * i / 8 + PI / 2; big = i % 2 == 0; tower(.60 * COS(a), .60 * SIN(a), .165 if big else .118, .46 if big else .24, *L[i], k=1.0 if big else 1.06)
        y = .31; r = .235; oct_(0, y, 0, r, .74, b); [oct_(0, y + q, 0, r * 1.05, .016, w) for q in (.36, .52, .70)]; y += .74; kok(0, y, 0, r * .90, 8, .165, .5); kok(0, y + .075, 0, r * .74, 8, .140, 0); y += .06; oct_(0, y, 0, r * .74, .15, b); y += .13
        [(hoop(.046, .17, .006, .010, w, (r * .97 * COS(a), .87, r * .97 * SIN(a)), fh(a)), ext(arch(.046, .17), .012, "dark", (r * .97 * COS(a), .87, r * .97 * SIN(a)), .0005, (0, fh(a), 0))) for a in [TAU * (i + .5) / 8 for i in range(8)]]
        T0, T1, HT = r * .84, .050, .62; oct_(0, y - .012, 0, T0 * 1.08, .016, w); oct_(0, y, 0, T0, HT, b, T1); A = [TAU * i / 8 for i in range(8)]; rods([((T0 * COS(a), y, T0 * SIN(a)), (T1 * COS(a), y + HT, T1 * SIN(a))) for a in A], .0085, w, 8)   # the great tent, edged in white
        for i in range(8):
            a = TAU * (i + .5) / 8
            for k in range(6): t = (k + .6) / 7; rr = (T0 + (T1 - T0) * t) * COS(PI / 8) + .001; s = .062 * (1 - t * .72); o = ext([(-s / 2, 0), (s / 2, 0), (0, s * .9)], .010, w, (rr * COS(a), y + HT * t, rr * SIN(a)), .0008, (0, fh(a), 0)); o = ext([(-s * .24, s * .10), (s * .24, s * .10), (0, s * .55)], .013, "turq", (rr * COS(a), y + HT * t, rr * SIN(a)), .0005, (0, fh(a), 0))
        y += HT; C(0, y, 0, .052, .055, w, seg=20); C(0, y + .05, 0, .060, .010, w, seg=20); gores(0, y + .058, 0, .086, ["gold"], 14, "onion", .180, 0, .08, 6); cross(0, y + .232, 0, .15)
        for s in (-1, 1):                                                                                                              # the covered stairs
            o = [B(0, 0, 0, .19, .17, .19, b), B(0, .165, 0, .205, .012, .205, w), *slopes(0, .175, 0, .215, .120, .215, "grn2", 0, .010, .012), gable(0, .175, .100, .18, .100, .010, w), gable(0, .178, .106, .12, .066, .010, b), hoop(.085, .130, .009, .012, w, (0, 0, .096)), ext(arch(.085, .130), .010, "shade", (0, 0, .096), .0005)]; group(o, (s * .50, 0, .93), (0, 0, 0))
        [folk(R.uniform(-.9, .9), 0, R.uniform(1.10, 1.24), .060, ("red", "blue", "cloth", "wood", "grn2")[i % 5], R.uniform(0, 360), i % 3) for i in range(14)]
    def taj():
        ground("grass", 1.38, 1.42, (0, .12), solid=.66); m, g = "marble_s", "marble"
        B(0, 0, 0, 2.02, .030, 2.02, "sand_r"); B(0, .030, 0, 1.92, .105, 1.92, g); B(0, .135, 0, 1.95, .012, 1.95, m); many(.008, .022, .008, m, [(s * .965, .147, -.965 + i * .0483) for i in range(41) for s in (-1, 1)] + [(-.965 + i * .0483, .147, s * .965) for i in range(41) for s in (-1, 1)], 0); [B(0, .167, s * .965, 1.94, .006, .010, m, .001) for s in (-1, 1)]; [B(s * .965, .167, 0, .010, .006, 1.94, m, .001) for s in (-1, 1)]
        for ry in (0, 90, 180, 270): P = [(-.91 + i * 1.82 / 19) for i in range(20)]; r = math.radians(ry); [(hoop(.060, .080, .004, .006, m, (SIN(r) * .960 + COS(r) * x, .038, COS(r) * .960 - SIN(r) * x), ry, True), ext(arch(.060, .080, True), .004, "concrete", (SIN(r) * .960 + COS(r) * x, .038, COS(r) * .960 - SIN(r) * x), .0005, (0, ry, 0))) for x in P]
        y = .147; h = .46; a, c = .54, .385; A_, C_ = a - .056, c - .023; ext([(A_, C_), (C_, A_), (-C_, A_), (-A_, C_), (-A_, -C_), (-C_, -A_), (C_, -A_), (A_, -C_)], h, g, (0, y + h / 2, 0), .002, (-90, 0, 0))
        def niche(w, hh, d, x, yy, z, ry, door=False):
            """a pointed recess, its back a screen of pierced marble"""
            i0 = len(K.PARTS); N = arch(w, hh, True); n = len(N); vs = [(q[0] * s, q[1] * (1 if s == 1 else .97), zz) for s, zz in ((1, .002), (.72, -d)) for q in N]; me = bpy.data.meshes.new("ni"); me.from_pydata(vs, [], [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]); K._add(me, m, smooth=False); ext([(p * .74, q * .97) for p, q in N], .006, "concrete", (0, 0, -d), .0005); hoop(w, hh, w * .045 + .002, .008, m, (0, 0, .003), 0, True)
            if door: q = [(w * .26, hh * .40, 0), (w * .20, hh * .30, hh * .50)]; [(hoop(a_, b_, .005, .008, m, (0, c_, -d + .004), 0, True), ext(arch(a_, b_, True), .006, "shade", (0, c_, -d + .004), .0005)) for a_, b_, c_ in q]
            else: hoop(w * .40, hh * .52, .004, .006, m, (0, hh * .06, -d + .004), 0, True); ext(arch(w * .40, hh * .52, True), .005, "shade", (0, hh * .06, -d + .003), .0005); many(w * .42, .003, .008, m, [(0, hh * f, -d + .004, 0) for f in (.20, .34, .48)], 0)
            group(K.PARTS[i0:], (x, yy, z), (0, ry, 0))
        for ry in (0, 90, 180, 270):
            r = math.radians(ry); nx, nz, tx, tz = SIN(r), COS(r), COS(r), -SIN(r); W = .36; H = h + .085; D = .050; i0 = len(K.PARTS)
            front(W, H, [at(arch(.225, H * .80, True), 0, 0)], .10, m, (0, 0, 0)); niche(.225, H * .80, .10, 0, 0, .050, 0, True)
            for off, t, mm in ((.012, .0045, "wood"), (.040, .0030, "wood")): [B(s * (W / 2 - off), .010, .0495, t, H - off - .008, .0045, mm, .0005) for s in (-1, 1)]; B(0, H - off - t, .0495, W - 2 * off + t, t, .0045, mm, .0005)                     # verses inlaid in black
            many(.0030, .010, .0045, "wood", [(s * (W / 2 - .026), .020 + k * .0185, .0495, 0) for k in range(int((H - .05) / .0185)) for s in (-1, 1)] + [(-W / 2 + .045 + k * .0185, H - .031, .0495, 0) for k in range(int((W - .08) / .0185))], 0); [ext(circ(.014, n=6), .0045, "red", (s * .088, H * .775, .0495), .0005) for s in (-1, 1)]; [ext(circ(.009, n=6), .0050, "jade", (s * .088 + e * .018, H * .775 - .006, .0495), .0005) for s in (-1, 1) for e in (-1, 1)]
            B(0, H, 0, W + .016, .012, .112, m, .002); many(.010, .014, .008, m, [(-W / 2 + (k + .5) * W / 20, H + .012, .046, 0) for k in range(20)], .001)
            for s in (-1, 1): C(s * (W / 2 + .010), 0, .046, .0105, H + .055, m, seg=10); [C(s * (W / 2 + .010), H * f, .046, .0135, .006, m, seg=10) for f in (.25, .5, .75, 1)]; lathe([(0, 0), (.014, 0), (.018, .010), (.012, .022), (.004, .034), (0, .050)], m, (s * (W / 2 + .010), H + .055, .046), seg=12)
            group(K.PARTS[i0:], (nx * (a - .002), y, nz * (a - .002)), (0, ry, 0))
            for s in (-1, 1):
                x = s * .283; e = a + .001; [B(nx * e + tx * (x + q * .083), y, nz * e + tz * (x + q * .083), .006, h, .006, m, .001, ry) for q in (-1, 1)]; [niche(.100, .165, .050, nx * e + tx * x, y + .022 + k * .215, nz * e + tz * x, ry) for k in (0, 1)]; [B(nx * e + tx * x, y + f, nz * e + tz * x, .165, .005, .006, m, .001, ry) for f in (.208, .220, .430)]
            for s in (-1, 1): x = s * .2825; front(.205, h, [at(arch(.100, .165, True), 0, .022 + k * .215) for k in (0, 1)], .050, g, (nx * (a - .025) + tx * x, y, nz * (a - .025) + tz * x), ry)
            r2 = r + PI / 4; e = (a + c) / math.sqrt(2) + .001; q = (a + c) / math.sqrt(2) - .025; front((a - c) * math.sqrt(2) + .002, h, [at(arch(.110, .165, True), 0, .022 + k * .215) for k in (0, 1)], .050, g, (q * SIN(r2), y, q * COS(r2)), ry + 45)
            [niche(.110, .165, .050, e * SIN(r2), y + .022 + k * .215, e * COS(r2), ry + 45) for k in (0, 1)]
        ya = y + h; o = ext([(a + .010, c + .004), (c + .004, a + .010), (-c - .004, a + .010), (-a - .010, c + .004), (-a - .010, -c - .004), (-c - .004, -a - .010), (c + .004, -a - .010), (a + .010, -c - .004)], .012, m, (0, ya + .006, 0), .002, (-90, 0, 0))
        C(0, ya, 0, .280, .205, g, seg=72); [C(0, ya + q, 0, .288, .010, m, seg=72) for q in (.03, .165)]; many(.026, .016, .006, m, [(.283 * COS(b), ya + .180, .283 * SIN(b), 90 - math.degrees(b)) for b in np.linspace(0, TAU, 41)[:-1]], .001)
        P = curve([(.272, 0), (.300, .035), (.326, .100), (.334, .165), (.320, .235), (.272, .318), (.190, .392), (.095, .448), (.030, .490), (0, .505)], 54); lathe(P, m, (0, ya + .200, 0), seg=96); yt = ya + .660; lathe([(.088, -.030), (.100, -.018), (.072, .006), (.050, .016), (.030, .030), (0, .034)], m, (0, yt, 0), seg=40); [box((.092 * COS(b), yt - .022, .092 * SIN(b)), (.016, .004, .030), m, .002, (-24, 90 - math.degrees(b), 0)) for b in np.linspace(0, TAU, 21)[:-1]]
        lathe([(0, 0), (.007, 0), (.022, .022), (.007, .044), (.018, .062), (.005, .080), (.010, .094), (.004, .108), (0, .17)], "gold", (0, yt + .030, 0), seg=18)
        def chattri(x, yy, z, r, hh, n=8):
            C(x, yy, z, r * 1.15, hh * .10, m, seg=8); many(r * .13, hh * .46, r * .13, m, [(x + r * .92 * COS(q), yy + hh * .10, z + r * .92 * SIN(q), 90 - math.degrees(q)) for q in np.linspace(0, TAU, n + 1)[:-1]], .001); [hoop(r * .50, hh * .20, r * .07, r * .10, m, (x + r * .88 * COS(q), yy + hh * .38, z + r * .88 * SIN(q)), 90 - math.degrees(q), True) for q in np.linspace(0, TAU, n + 1)[:-1] + PI / n]
            lathe([(0, 0), (r * .96, 0), (r * 1.34, -hh * .03), (r * 1.34, hh * .01), (r * 1.02, hh * .08), (0, hh * .08)], m, (x, yy + hh * .58, z), seg=32); lathe([(p * r * .98 / .334, q * r * .98 / .334) for p, q in P], m, (x, yy + hh * .66, z), seg=36); lathe([(0, 0), (.004, 0), (.008, .010), (.003, .020), (0, .040)], "gold", (x, yy + hh * .66 + r * 1.46, z), seg=8)
        for s in (-1, 1):
            for t in (-1, 1):
                chattri(s * .315, ya + .012, t * .315, .088, .175); x, z = s * .865, t * .865; yy = y; C(x, yy, z, .074, .050, g, seg=8); hs = .80; C(x, yy + .05, z, .050, hs, "marble", .036, 32)
                for f in (.33, .66, 1.0): q = .050 - .014 * f; lathe([(q, -.022), (q + .018, -.004), (q + .026, 0), (q + .026, .008), (0, .008)], m, (x, yy + .05 + hs * f, z), seg=28); many(.005, .020, .005, m, [(x + (q + .022) * COS(b), yy + .058 + hs * f, z + (q + .022) * SIN(b)) for b in np.linspace(0, TAU, 17)[:-1]], 0); lathe([(q + .018, .020), (q + .026, .020), (q + .026, .024), (q + .018, .024)], m, (x, yy + .058 + hs * f, z), seg=28)
                chattri(x, yy + .058 + hs, z, .034, .090, 8)
        B(0, .002, 1.20, .20, .012, .44, g, .002); B(0, .009, 1.20, .155, .006, .41, "water", 0); [tree(s * .17, 0, z, .030, "cypress") for s in (-1, 1) for z in (1.04, 1.14, 1.24, 1.34)]; [B(s * .245, 0, 1.20, .055, .006, .44, "sand_s", .001) for s in (-1, 1)]; stair(.16, .0, .147, 1.045, .955, g, 8, rail=False)
        scrub(lambda x, z: 0, 26, 1.34, 1.36, .050, lambda x, z: (abs(x) > 1.08 or z < -1.04 or (z > 1.08 and abs(x) > .36)), ("round", "cypress", "broad")); [folk(R.uniform(-.8, .8), .0, R.uniform(1.06, 1.16), .036, ("red", "cloth", "blue", "yellow")[i % 4], 0, i % 3) for i in range(7)]
    # ------------------------------------------------------------ roofs of the East
    def eaves(x, y, z, w, d, h, tw, td, m, up=.05, thick=.016, nu=24, nv=10, rot=0):                                                     # a roof with a sag and lifted corners: a square ring of four slopes
        def f(u, v):
            s = u * 4; k = int(min(s, 3.9999)); t = (s - k) * 2 - 1; q = v; aw = w + (tw - w) * q; ad = d + (td - d) * q; c = [(t * aw / 2, ad / 2), (aw / 2, -t * ad / 2), (-t * aw / 2, -ad / 2), (-aw / 2, t * ad / 2)][k]
            return (c[0], h * (q ** 1.45) + up * (abs(t) ** 5) * (1 - q) ** 2, c[1])
        o = sheet(f, m, nu * 4, nv, thick); o.location = (x, y, z); o.rotation_euler = (0, math.radians(rot), 0); return o
    def tiles(x, y, z, w, d, h, tw, td, m, up, step=.032, r=.0052, cap=None):
        """the rounded rows of its tiles, and the round end of each along the eave"""
        S_, E = [], []
        for k in range(4):
            L = w if k % 2 == 0 else d; T = tw if k % 2 == 0 else td; n = int(L / step)
            for i in range(n):
                t = (i + .5) / n * 2 - 1
                def pt(q):
                    aw = w + (tw - w) * q; ad = d + (td - d) * q; e = t * L / (L + (T - L) * q); c = [(t * L / 2, ad / 2), (aw / 2, -t * L / 2), (-t * L / 2, -ad / 2), (-aw / 2, t * L / 2)][k]; return (x + c[0], y + .011 + h * q ** 1.45 + up * min(1, abs(e)) ** 5 * (1 - q) ** 2, z + c[1]), abs(t * L / 2) <= (L + (T - L) * q) / 2 + 1e-6
                P = [pt(q)[0] for q in np.linspace(0, 1, 9) if pt(q)[1]]; S_ += list(zip(P, P[1:]))
                if P: E.append((*P[0], [0, 90, 180, -90][k]))
        rods(S_, r, m, 6); many(r * 2.6, r * 3.0, r * 1.6, cap or m, [(a, b - r * 2.0, c, e) for a, b, c, e in E], .0008)
    def hips(x, y, z, w, d, h, tw, td, m, up, r=.010):                                                                                   # the four ridges down its corners, with their little beasts
        for sx in (-1, 1):
            for sz in (-1, 1): f = lambda q: (x + sx * (w + (tw - w) * q) / 2, y + .016 + h * q ** 1.45 + up * (1 - q) ** 2, z + sz * (d + (td - d) * q) / 2); tube([f(q) for q in np.linspace(1, .0, 7)], r, m); [sph((f(q)[0], f(q)[1] + r * 1.2, f(q)[2]), r * .75, m, (.8, 1.5, .8)) for q in (.02, .07, .12, .17, .22)]
    def forbidden():
        # the Hall of Supreme Harmony on its three terraces
        ground("pave", 1.46, 1.24, (0, .06), solid=.64); m, t = "marble", "marble_s"; H = .078; D3 = []
        for i in range(3):
            w, d = 2.10 - i * .17, 1.42 - i * .15; yy = i * H; B(0, yy, 0, w - .012, H * .84, d - .012, m); B(0, yy, 0, w, .012, d, t, .003); B(0, yy + H * .82, 0, w + .008, H * .18, d + .008, t, .003); gap = lambda x: abs(x) < .225; n = int(w / .046); k = int(d / .046); X = [-w / 2 + .012 + j * (w - .024) / (n - 1) for j in range(n)]; Z = [-d / 2 + .012 + j * (d - .024) / (k - 1) for j in range(k)]
            P = [(x, yy + H, s * (d / 2 - .012), 0) for x in X for s in (-1, 1) if not gap(x)] + [(s * (w / 2 - .012), yy + H, z, 0) for z in Z for s in (-1, 1)]; many(.011, .046, .011, t, P, .001); D3 += [(a, b + .046, c) for a, b, c, _ in P]
            for s in (-1, 1): [B(e * (w / 4 + .112), yy + H + .006, s * (d / 2 - .012), w / 2 - .235, .026, .006, t, .001) for e in (-1, 1)]; B(s * (w / 2 - .012), yy + H + .006, 0, .006, .026, d - .03, t, .001)
            many(.010, .012, .030, t, [(x, yy + H * .66, d / 2 + .008, 0) for x in X[::2] if not gap(x)] + [(w / 2 + .008, yy + H * .66, z, 90) for z in Z[::2]], .002)                                                   # dragon heads that spout the rain
        many(.015, .010, .015, t, D3, .002); y = 3 * H
        for s, w in ((-1, .125), (1, .125), (0, .105)):
            if s: stair(w, 0, y, .92, .555, m, 24, x=s * .135, rail=False)
            else: a = math.degrees(math.atan2(y, .365)); L = math.hypot(y, .365); box((0, y / 2 + .006, .7375), (.118, .020, L), t, .003, (a, 0, 0)); [box((0, y * (1 - f) + .018, .555 + .365 * f), (.084, .008, .040), m, .004, (a, 0, 0)) for f in np.linspace(.08, .92, 8)]
        [box((s * .212, y / 2 + .034, .7375), (.016, .052, L), t, .003, (a, 0, 0)) for s in (-1, 1)]
        w, d, h = 1.40, .70, .285; B(0, y, 0, w + .10, .016, d + .10, t); y += .016; B(0, y, 0, w * .94, h, d * .76, "maroon"); nx = 12; X = [-w / 2 + .02 + i * (w - .04) / (nx - 1) for i in range(nx)]; Z = [-d / 2 + .02 + i * (d - .04) / 5 for i in range(6)]
        for x, z in [(x, s * (d / 2 - .02)) for x in X for s in (-1, 1)] + [(s * (w / 2 - .02), z) for z in Z[1:-1] for s in (-1, 1)]: C(x, y, z, .0165, h, "lacquer", seg=16); C(x, y, z, .023, .010, t, seg=16)
        zf = d * .38 + .004
        for i in range(nx - 1):                                                                                                        # lattice doors, gilded
            x = (X[i] + X[i + 1]) / 2; q = (X[1] - X[0]) * .72; [B(x + e * q * .25, y + .012, zf, q * .46, h * .70, .010, "lacquer", .001) for e in (-1, 1)]; [B(x + e * q * .25, y + h * .30, zf + .004, q * .36, h * .40, .008, "glazed", .001) for e in (-1, 1)]; many(.0028, h * .40, .016, "lacquer", [(x + e * q * .25 + u * q * .09, y + h * .30, zf + .002, 0) for e in (-1, 1) for u in (-1, 0, 1)], 0); many(q * .36, .0028, .016, "lacquer", [(x + e * q * .25, y + h * (.30 + .10 * v), zf + .002, 0) for e in (-1, 1) for v in range(1, 4)], 0); [B(x + e * q * .25, y + .03, zf + .004, q * .34, h * .16, .008, "gold", .001) for e in (-1, 1)]
        def belt(w, d, yy, hh):                                                                                                         # painted beams and the clusters of brackets under an eave
            B(0, yy, 0, w, hh * .42, d, "blue"); B(0, yy + hh * .10, 0, w + .004, hh * .16, d + .004, "jade"); N = int(w / .040); M = int(d / .040); many(.010, hh * .12, .004, "gold", [(-w / 2 + (i + .5) * w / N, yy + hh * .12, s * (d / 2 + .003), 0) for i in range(N) for s in (-1, 1)] + [(s * (w / 2 + .003), yy + hh * .12, -d / 2 + (i + .5) * d / M, 90) for i in range(M) for s in (-1, 1)], 0)
            for j, (q, mm) in enumerate(((.018, "jade"), (.034, "blue"), (.050, "jade"))): many(.014 + .007 * j, hh * .17, .020, mm, [(-w / 2 + (i + .5) * w / N, yy + hh * (.44 + .18 * j), s * (d / 2 + q - .010), 0) for i in range(N) for s in (-1, 1)] + [(s * (w / 2 + q - .010), yy + hh * (.44 + .18 * j), -d / 2 + (i + .5) * d / M, 90) for i in range(M) for s in (-1, 1)], .001)
        r1 = y + h; belt(w, d, r1 - .040, .070); A = (0, r1 + .026, 0, w + .27, d + .27, .115, w * .86, d * .72); eaves(*A, "yellow", .050, .012); tiles(*A, "yellow", .050); hips(*A, "yellow", .050)
        y2 = r1 + .135; B(0, y2, 0, w * .86, .060, d * .72, "maroon"); belt(w * .86, d * .72, y2 + .035, .070); A = (0, y2 + .100, 0, w * .86 + .29, d * .72 + .29, .330, w * .62, .020); eaves(*A, "yellow", .062, .012); tiles(*A, "yellow", .062); hips(*A, "yellow", .062, .012)
        yr = y2 + .430; B(0, yr - .010, 0, w * .62 + .02, .036, .030, "yellow", .006); B(0, yr + .020, 0, w * .62 + .03, .012, .040, "yellow", .004)
        for s in (-1, 1): ext([(0, 0), (.060, 0), (.066, .040), (.050, .085), (.020, .100), (-.004, .086), (.016, .070), (.022, .050), (0, .040)], .024, "yellow", (s * w * .315, yr - .004, 0), .005, (0, 0 if s > 0 else 180, 0))
        for x, z, yy in ((-.62, .585, 2 * H), (.62, .585, 2 * H), (-.86, .645, H), (.86, .645, H), (-.34, .60, 2 * H), (.34, .60, 2 * H)): lathe([(0, 0), (.020, 0), (.012, .012), (.014, .020), (.032, .034), (.034, .052), (.026, .060), (.028, .066), (0, .066)], "bronze", (x, yy, z), seg=18); lathe([(0, 0), (.022, 0), (.010, .020), (0, .030)], "bronze", (x, yy + .066, z), seg=14)
        [folk(R.uniform(-.8, .8), 0, R.uniform(.96, 1.18), .052, ("red", "blue", "jade", "maroon")[i % 4], 180, i % 3) for i in range(16)]
    def himeji():
        ground("grass", 1.30, 1.18, solid=.62); wl, rf = "white", "slate"
        def base(x, y, z, w, d, h, tw, td, m="granite"):                                                                                 # a stone foot that curves like a fan
            n = 9; vs = []; fs = []
            for j in range(n + 1): t = j / n; q = (1 - t) ** 1.9; a, b = tw + (w - tw) * q, td + (d - td) * q; vs += [(-a / 2, h * t, -b / 2), (a / 2, h * t, -b / 2), (a / 2, h * t, b / 2), (-a / 2, h * t, b / 2)]
            fs = [(j * 4 + k, j * 4 + (k + 1) % 4, j * 4 + 4 + (k + 1) % 4, j * 4 + 4 + k) for j in range(n) for k in range(4)] + [(0, 1, 2, 3), (n * 4 + 3, n * 4 + 2, n * 4 + 1, n * 4)]; me = bpy.data.meshes.new("bs"); me.from_pydata(vs, [], fs); o = K._add(me, m, smooth=False); bm_fix(o); return put(o, (x, y, z))
        def roof(x, y, z, w, d, h, tw, td, up): A = (x, y, z, w, d, h, tw, td); e = eaves(x, y - .010, z, w - .012, d - .012, h, tw, td, wl, up, .014); eaves(*A, rf, up, .010); tiles(*A, rf, up, .026, .0042, "concrete"); hips(*A, "slate", up, .0065)
        def dorm(x, y, z, s, ry, k=.50, deep=.16):                                                                                       # a gable that breaks a roof: white face, dark barge boards, tiles
            i0 = len(K.PARTS); slopes(0, 0, -deep / 2 + .012, s, s * k, deep, rf, 0, .010, .012); gable(0, .002, -.002, s * .84, s * k * .84, .012, wl); [tube([(e * s * .52, -.004, .014), (0, s * k + .008, .014)], .0055, "concrete", straight=True) for e in (-1, 1)]; ext([(-.010, 0), (.010, 0), (0, -.022)], .006, "wood", (0, s * k * .80, .010), .001); rods([((e * s * (.5 - f * .5) * 1.0, s * k * f + .016, .012), (e * s * (.5 - f * .5), s * k * f + .016, -deep + .03)) for e in (-1, 1) for f in (.15, .4, .65)], .0035, "concrete"); group(K.PARTS[i0:], (x, y, z), (0, ry, 0))
        def storey(x, y, z, w, d, h, bars=True):
            B(x, y, z, w, h, d, wl); q = max(2, int(w / .125)); e = max(2, int(d / .125))
            for P, wd in (([(x - w / 2 + (i + .5) * w / q, y + h * .34, z + s * d / 2, 0) for i in range(q) for s in (-1, 1)] + [(x + s * w / 2, y + h * .34, z - d / 2 + (i + .5) * d / e, 90) for i in range(e) for s in (-1, 1)], .042),): many(wd + .010, h * .42 + .010, .006, "concrete", [(a, b - .005, c, r) for a, b, c, r in P], .001); many(wd, h * .42, .009, "dark", P, 0); many(.0045, h * .42, .013, wl, [(a + COS(math.radians(r)) * u * .0125, b, c - SIN(math.radians(r)) * u * .0125, r) for a, b, c, r in P for u in (-1, 0, 1)], 0)
        hill(lambda x, z: .10, "green", 1.16, 1.04, 110, .03, .2); base(0, .05, 0, 1.44, 1.24, .34, 1.06, .88); y = .39; L = [(1.02, .84, .175), (.94, .76, .155), (.74, .58, .150), (.60, .46, .130), (.46, .35, .150)]
        for i, (w, d, h) in enumerate(L):
            storey(0, y, 0, w, d, h); y += h; nw, nd = (L[i + 1][0], L[i + 1][1]) if i < 4 else (.28, .016); rh = (.055, .085, .075, .070, .165)[i]; roof(0, y - .016, 0, w + .17, d + .17, rh, nw - .01, nd - .01, .030)
            if i == 1: [dorm(e * .24, y + .002, d / 2 + .068, .30, 0) for e in (-1, 1)]; dorm(w / 2 + .070, y + .002, 0, .44, 90, .46, .20)
            if i == 2: dorm(0, y + .002, d / 2 + .066, .34, 0, .48); dorm(w / 2 + .066, y + .002, 0, .24, 90)
            if i == 0: dorm(0, y - .004, d / 2 + .074, .36, 0, .32)
            if i == 3: P = [(u * .13, .040 * (COS(u * PI) + 1) / 2) for u in np.linspace(-1, 1, 15)]; ext(P + [(a, b - .014) for a, b in reversed(P)], .11, rf, (0, y + .014, d / 2 + .020), .002); ext([(a * .9, b - .012) for a, b in P], .010, wl, (0, y + .014, d / 2 + .066), .001)
            y += rh - .026
        B(0, y + .006, 0, .30, .022, .024, rf, .005); [ext([(0, 0), (.022, 0), (.026, .020), (.016, .050), (.030, .070), (.006, .060), (.002, .030)], .012, "gold", (s * .135, y + .020, 0), .003, (0, 0 if s > 0 else 180, 0)) for s in (-1, 1)]
        def small(x, z, w, d, k, hh):
            base(x, .05, z, w + .26, d + .26, hh, w + .03, d + .03); yy = .05 + hh
            for i in range(k): q = 1 - .18 * i; storey(x, yy, z, w * q, d * q, .125); yy += .125; last = i == k - 1; rh = .11 if last else .045; roof(x, yy - .012, z, w * q + .12, d * q + .12, rh, w * q * .55 if last else w * (q - .18), .012 if last else d * (q - .18), .018); yy += rh - .020
            B(x, yy + .006, z, w * .5, .014, .016, rf, .003)
        small(-.74, .22, .30, .28, 3, .26); small(.76, -.26, .28, .28, 2, .28); small(-.66, -.46, .26, .26, 2, .30)
        for x0, z0, x1, z1 in ((-.95, .78, .40, .86), (.62, .80, .98, .36), (-1.04, .66, -1.06, -.10)):                                      # the outer wall with its loopholes
            L_ = math.hypot(x1 - x0, z1 - z0); ry = -math.degrees(math.atan2(z1 - z0, x1 - x0)); ps = [frus(0, -.02, 0, L_, .13, .15, L_ - .02, .070, "granite"), B(0, .13, 0, L_ - .02, .085, .034, wl)] + slopes(0, .212, 0, .085, .030, L_, rf, 90, .007, .004); n = int(L_ / .10); ps.append(many(.014, .022, .040, "dark", [(-L_ / 2 + (i + .5) * L_ / n, .165, 0, 0) for i in range(n)], 0)); group(ps, ((x0 + x1) / 2, 0, (z0 + z1) / 2), (0, ry, 0))
        for x, z, s in ((-.30, .99, .085), (.16, 1.0, .090), (.80, .74, .080), (1.04, .10, .085), (-1.14, .36, .080), (-.90, .96, .070), (1.02, -.55, .08), (.50, .98, .07)): tree(x, .02, z, s, "cherry")
        scrub(lambda x, z: .07, 18, 1.10, .98, .050, lambda x, z: math.hypot(x / 1.1, z) > .80 and z < .5, ("pine", "round", "pine"))
    def potala():
        W_, M_ = "plaster", "maroon"
        def f(x, z): q = max(0, 1 - (abs(x + .02) / 1.22) ** 2.6); s = max(0, 1 - max(0, z + .10) / .98) ** 1.05; return .60 * q * s * (1 if z > -.48 else max(0, 1 + (z + .48) * 1.9))
        ground("dust", 1.40, 1.12, solid=.62); E_ = lambda x, z: f(x, z) * (1 - min(1, math.hypot(x / 1.22, z / .98)) ** 6); hill(lambda x, z: f(x, z) + .04 * SIN(9 * x + 2) * SIN(7 * z) * (z > .05), "rock", 1.22, .98, 170, .075, .16)
        def wing(x, y, z, w, h, d, m, rows, t=.86, cols=None, big=False):
            """a battered wall with rows of windows, a dark band of brushwood along its top"""
            tw = w * (.95 if w > .3 else .90); frus(x, y, z, w, d, h, tw, d * t, m); n = cols or max(2, round(w / .062)); P = []; Q = []
            for r in range(rows):
                v = .20 + .74 * (r + .5) / rows; zz = z + d / 2 * (1 - (1 - t) * v); ww = w + (tw - w) * v; P += [(x + (-.5 + (k + .5) / n) * ww * .94, y + h * v, zz, 0) for k in range(n)]; q = max(2, round(d / .075)); P += [(x + ww / 2, y + h * v, z + (-.5 + (k + .5) / q) * d * .78, 90) for k in range(q)]
            hh = min(.050, h * .74 / rows * .58); many(.030, hh + .010, .010, "shade", [(a, b - .004, c, r) for a, b, c, r in P], .001); many(.019, hh, .016, "pane", P, 0); many(.040, .009, .026, W_ if m != W_ else "cloth", [(a, b + hh + .006, c, r) for a, b, c, r in P], .001); many(.034, .006, .020, M_, [(a, b + hh + .001, c, r) for a, b, c, r in P], 0)
            yy = y + h; B(x, yy - .004, z, tw + .010, .012, d * t + .012, W_, .002); B(x, yy + .008, z, tw + .004, .034, d * t + .006, M_, .002); B(x, yy + .042, z, tw + .016, .010, d * t + .018, W_, .002); return yy + .052
        wing(-.99, .06, .10, .22, .36, .26, W_, 3); wing(.99, .04, .08, .22, .34, .26, W_, 3); wing(-.66, .16, .03, .56, .50, .42, W_, 5); wing(.66, .16, .03, .58, .47, .42, W_, 5); wing(-.34, .20, .05, .20, .60, .46, W_, 6); wing(.33, .20, .05, .20, .57, .46, W_, 6)
        frus(0, .05, .30, .78, .30, .30, .72, .20, W_); wing(0, .12, .18, .56, .34, .40, W_, 3); y = wing(0, .40, .05, .48, .52, .46, M_, 6, .90)
        many(.050, .38, .010, "ivory", [(0, .46, .272, 0)], .001); [B(0, .50 + k * .064, .270, .11, .036, .014, "shade", .001) for k in range(5)]; [B(0, .537 + k * .064, .274, .13, .009, .022, "gold", .001) for k in range(5)]                     # the balconies down its middle
        def gold(x, yy, z, w, d, h): B(x, yy, z, w * .76, h, d * .72, M_); B(x, yy + h * .7, z, w * .80, h * .3, d * .76, "gold", .002); A = (x, yy + h, z, w * 1.16, d * 1.20, h * 1.10, w * .66, .012); eaves(*A, "gold", .016, .008); tiles(*A, "gold", .016, .026, .0035); B(x, yy + h * 2.06, z, w * .68, .012, .014, "gold", .003); [lathe([(0, 0), (.008, 0), (.011, .010), (.005, .022), (.007, .030), (0, .046)], "gold", (x + e * w * .30, yy + h * 2.12, z), seg=10) for e in (-1, 0, 1)]
        gold(0, y, .00, .22, .16, .060); gold(-.155, y, .10, .11, .10, .042); gold(.155, y, .10, .11, .10, .042); gold(-.155, y, -.10, .11, .10, .042); gold(.155, y, -.10, .11, .10, .042); gold(-.66, .71, .0, .15, .12, .040); [C(x, y, .24, .012, .045, "gold", seg=12) for x in (-.21, .21, -.07, .07)]
        for s in (-1, 1):                                                                                                              # the stairs that fold across the hill
            P = [(s * .10, .02, .86), (s * .66, .13, .66), (s * .16, .255, .47), (s * .40, .33, .36)]
            for (x0, y0, z0), (x1, y1, z1) in zip(P, P[1:]):
                n = 20; h_ = -math.degrees(math.atan2(z1 - z0, x1 - x0)); D = math.hypot(x1 - x0, z1 - z0); many(D / n + .004, .16, .075, "concrete", [(x0 + (x1 - x0) * (i + .5) / n, y0 + (y1 - y0) * (i + 1) / n - .15, z0 + (z1 - z0) * (i + .5) / n, h_) for i in range(n)], .001); nx, nz = -(z1 - z0) / D, (x1 - x0) / D; nx, nz = (nx, nz) if nz > 0 else (-nx, -nz); many(D / n + .004, .215, .018, W_, [(x0 + (x1 - x0) * (i + .5) / n + nx * .042, y0 + (y1 - y0) * (i + 1) / n - .165, z0 + (z1 - z0) * (i + .5) / n + nz * .042, h_) for i in range(n)], .001); many(D / n + .004, .010, .024, M_, [(x0 + (x1 - x0) * (i + .5) / n + nx * .042, y0 + (y1 - y0) * (i + 1) / n + .050, z0 + (z1 - z0) * (i + .5) / n + nz * .042, h_) for i in range(n)], .001)
        for x, z, w, h in ((-.52, .92, .14, .09), (-.34, .97, .12, .08), (.36, .96, .14, .08), (.55, .90, .12, .09), (-.72, .84, .12, .07), (.74, .82, .13, .08), (0, .99, .12, .12)): wing(x, 0, z, w, h, .10, W_ if x else M_, 1, .92, 3)
        B(0, 0, 1.05, 1.5, .050, .026, W_); B(0, .05, 1.05, 1.5, .010, .034, M_); scrub(lambda x, z: E_(x, z), 46, 1.18, .96, .046, lambda x, z: z > .42 and abs(z - .75) > .10 and not (abs(x) < .7 and z < .82), ("round", "bush", "broad")); [tree(x, .0, z, .055, "round") for x, z in ((-.95, .80), (.95, .78), (-1.08, .55), (1.10, .50), (-.2, .96), (.2, .97))]
    def machu():
        # Huayna Picchu over the ridge, the terraces cut along it, the roofless town on top
        n = 330; X = np.linspace(-1.20, 1.20, n); Zs = np.linspace(-1.10, 1.06, n); x, z = np.meshgrid(X, Zs, indexing="ij"); P0 = np.stack([x, np.zeros_like(x), z], -1); big = fbm(P0, .52, 5, 11); fine = fbm(P0, .13, 4, 12); rid = fbm(P0, .30, 5, 13, True); G = np.exp
        wx, wz = x + .10 * big + .055 * rid, z + .10 * fbm(P0, .40, 4, 14) + .04 * fine; horn = lambda cx, cz, H_, ax, az, p_: H_ * np.clip(1 - np.sqrt(((wx - cx) / ax) ** 2 + ((wz - cz) / az) ** 2), 0, 1) ** p_
        peak = np.maximum.reduce([horn(.22, -.56, 1.36, .44, .50, .62), horn(-.24, -.62, .92, .36, .42, .62), horn(.64, -.52, .74, .42, .48, .66), horn(-.64, -.52, .62, .42, .46, .66), horn(.0, -.54, .66, .60, .36, .60)]); peak = peak * (1 + .15 * rid) + .060 * fine * np.clip(peak * 4, 0, 1)
        r = np.sqrt((x / (1.04 + .16 * big)) ** 2 + ((z - .02) / (.94 + .14 * big)) ** 2); side = np.clip((1.05 - r) / .46, 0, 1); d_ = np.hypot(np.maximum(np.abs(x + .02) - .48, 0) * 1.15, np.maximum(z - .11, 0)) + .05 * big; slope = .60 - .56 * np.clip(d_ / .80, 0, 1) ** .86; base = slope * side ** .42
        st = .046; q = base / st; ter = (np.floor(q) + np.clip((q % 1 - .80) / .20, 0, 1)) * st; on = np.clip((.50 + .22 * rid - np.abs(x + .04)) * 9 + 1.5, 0, 1) * np.clip((.97 - r) * 9, 0, 1) * np.clip((z + .30) * 8, 0, 1) * np.clip((.60 - d_) * 12, 0, 1); land_ = ter * on + (base + .085 * rid * side + .030 * fine * side) * (1 - on)
        plaza = (np.abs(x + .02) < .55) & (np.abs(z + .06) < .155); land_ = np.where(plaza, .585 + .015 * np.round(1.6 * np.sin(5 * x)), land_); h = np.maximum(land_, peak * np.clip((-.14 - z) * 7, 0, 1)); rim = np.clip((1.13 - r) * 7, 0, 1); h = h * rim - .05 * (1 - rim)
        idx = lambda i, j: i * n + j; vs = np.stack([x, h, z], -1).reshape(-1, 3); ok_ = (r < 1.12); I, J = np.nonzero(ok_[:-1, :-1] & ok_[1:, :-1] & ok_[:-1, 1:] & ok_[1:, 1:]); fs = np.stack([I * n + J, I * n + J + 1, (I + 1) * n + J + 1, (I + 1) * n + J], -1); me = bpy.data.meshes.new("mp"); me.from_pydata([tuple(v) for v in vs.tolist()], [], fs.tolist()); o = K._add(me, "green", smooth=False)
        for md in list(o.modifiers): o.modifiers.remove(md)
        gx, gz = np.gradient(h, X, Zs); sl = np.hypot(gx, gz)[I, J]; on_ = on[I, J] > .5; pk = (peak > land_)[I, J]; me.materials.append(ink("dry")); me.materials.append(ink("rock")); mi = np.where(on_ & ~pk, np.where(sl > .62, 1, 0), np.where(sl > 2.1 + 3.2 * fine[I, J], 2, 0)); me.polygons.foreach_set("material_index", mi.astype("i").tolist()); me.polygons.foreach_set("use_smooth", (~on_ | pk).tolist()); me.update(); ground("grass", 1.28, 1.20, y=.002, solid=.70)
        F = lambda a, b: float(h[min(n - 1, max(0, int(round((a + 1.20) / 2.40 * (n - 1))))), min(n - 1, max(0, int(round((b + 1.10) / 2.16 * (n - 1)))))])
        def house(a, b, w, d, hh, ry=0, roof=False, y=None):
            y = F(a, b) if y is None else y; t = .012; g = d * .42; ps = [B(s * (w / 2 - t / 2), 0, 0, t, hh, d, "dry", .002) for s in (-1, 1)] + [gable(s * (w / 2 - t / 2), hh - .001, 0, d, g, t, "dry", 90) for s in (-1, 1)] + [B(0, 0, -d / 2 + t / 2, w, hh, t, "dry", .002), front(w, hh, [at([(-.008, .0), (.008, .0), (.0065, hh * .68), (-.0065, hh * .68)], e * w * .25, .001) for e in ((-1, 1) if w > .10 else (0,))], t, "dry", (0, 0, d / 2 - t / 2)), B(0, .0, 0, w - .01, .007, d - .01, "green", 0)]
            if roof: ps += slopes(0, hh, 0, d + .030, g + .010, w + .026, "straw", 90, .012, .006)
            group(ps, (a, y - .004, b), (0, ry, 0))
        for i in range(8): house(-.50 + i * .140, -.165, .118, .070, .052, 0, i in (1, 4, 6))
        for i in range(7): house(-.46 + i * .155, .055, .120, .066, .048, 0, i in (0, 3))
        for a, b, w in ((-.50, -.055, .10), (.50, -.05, .11), (-.38, -.055, .08), (.62, .10, .10), (-.62, .10, .09), (.60, -.10, .09), (-.64, -.06, .09)): house(a, b, w, .062, .046, 90 if abs(a) > .49 else 0, a > .6)
        for i, (a, k) in enumerate(((-.52, .20), (-.34, .24), (.18, .22), (.40, .26), (.56, .22), (-.12, .26), (-.62, .30), (.02, .33), (.34, .36))): house(a, k, .095, .052, .040, 0, i % 3 == 0)
        y = F(-.16, -.05); [band(.060, .060, y + k * .020, .021, .014, "dry", 40) for k in range(4)]; rough(B(-.16, y, -.05, .07, .05, .06, "rock", .012, 20), .02, .05, 3); stair(.040, .24, .575, .66, .155, "dry", 44, x=-.235, rail=False); B(.28, F(.28, -.05) - .004, -.05, .060, .030, .045, "rock", .006, 15); B(.275, F(.28, -.05) + .02, -.052, .016, .040, .016, "rock", .004, 15)     # the round temple, the long stair, the stone that ties the sun
        scrub(F, 150, 1.06, 1.0, .036, lambda a, b: (abs(a) > .74 or b > .80 or b < -.34) and F(a, b) > .01 and F(a, b) < .95, ("bush", "round", "bush", "broad")); [(lambda a, b: copy_llama(a, F(a, b), b))(a, b) for a, b in ((.10, -.05), (.16, -.03), (-.02, -.07))]
    def copy_llama(x, y, z):
        c = Clay(); c.ell((0, .55, 0), (.34, .20, .17), k=.05); c.cap((.28, .60, 0), (.42, 1.05, 0), .10, .07, k=.05); c.ell((.50, 1.08, 0), (.12, .06, .06), k=.04); [c.cap((a, .45, b), (a, 0, b), .05, .035, k=.04) for a in (-.22, .22) for b in (-.09, .09)]; o = c.mesh("white", .045); o.location = (x, y, z); o.scale = (.040,) * 3; o.rotation_euler = (0, R.uniform(0, 6), 0)
    # ------------------------------------------------------------ the last two centuries
    def pleat(y0, y1, prof, n=26, k=.10, twist=.5, seed=2, flat=.84):
        """a robe as a distance: prof = [(height, half width)], k: how deep its folds are, n: how many; flat: depth against width"""
        ys, rs = zip(*prof)
        def f(P):
            x, y, z = P[..., 0], P[..., 1], P[..., 2] / flat; a = np.arctan2(z, x); q = np.interp(y, ys, rs); g = np.clip((y1 - y) / (y1 - y0), 0, 1); w = np.sin(n * a + twist * 6 * y / (y1 - y0) + 1.7 * np.sin(2 * a + seed)) + .5 * np.sin(n * 1.7 * a + seed * 3 + 5 * y / (y1 - y0)); fold = np.sign(w) * np.abs(w) ** .8 * k * (.25 + .75 * g)
            return np.maximum(np.maximum((np.hypot(x, z) - q * (1 + fold)) * .62, y0 - y), y - y1)
        m = max(rs) * 1.25; return f, (-m, y0, -m), (m, y1, m)
    def liberty():
        ground("sea", 1.24, 1.16, solid=.62); star = lambda r, k, n=11: [(r * (1 if i % 2 == 0 else k) * COS(TAU * i / (2 * n) + .14), r * (1 if i % 2 == 0 else k) * SIN(TAU * i / (2 * n) + .14)) for i in range(2 * n)]
        K.cyl((0, .012, 0), 1.02, .05, "rock", seg=64); ext(circ(.96, n=64), .020, "green", (0, .040, 0), .004, (-90, 0, 0)); ext(star(.76, .74), .125, "granite", (0, .112, 0), .004, (-90, 0, 0)); ext(star(.775, .74), .014, "concrete", (0, .180, 0), .002, (-90, 0, 0)); ext(star(.70, .74), .010, "green", (0, .186, 0), .001, (-90, 0, 0)); L_, S_ = "lime2", "concrete"
        steps(0, .185, 0, .66, .66, .050, 4, .86, S_, .002); frus(0, .235, 0, .46, .46, .14, .41, .41, "grey_a"); B(0, .375, 0, .43, .016, .43, S_); frus(0, .391, 0, .375, .375, .055, .345, .345, L_)
        frus(0, .446, 0, .315, .315, .245, .285, .285, L_); [B(a * .135, .446, b * .135, .052, .250, .052, L_, .002) for a in (-1, 1) for b in (-1, 1)]
        for ry in (0, 90, 180, 270): r = math.radians(ry); n_ = lambda u, d: (SIN(r) * d + COS(r) * u, COS(r) * d - SIN(r) * u); a_ = n_(0, .1455); B(a_[0], .505, a_[1], .165, .135, .012, "shade", .001, ry); [C(n_(u, .150)[0], .505, n_(u, .150)[1], .0095, .135, L_, seg=12) for u in (-.075, -.025, .025, .075)]; B(a_[0], .640, a_[1], .185, .018, .030, L_, .002, ry); B(a_[0], .492, a_[1], .185, .013, .030, L_, .002, ry); [ext(circ(.016), .010, S_, (*[n_(u, .172)[0]], .418, n_(u, .172)[1]), .002, (0, ry, 0)) for u in (-.12, -.072, -.024, .024, .072, .12)]
        B(0, .690, 0, .335, .018, .335, L_); B(0, .708, 0, .360, .012, .360, L_, .002); B(0, .720, 0, .250, .030, .250, S_)
        m = "patina"; i0 = len(K.PARTS); c = Clay()                                                                                    # the figure: heel to crown is one
        f, lo, hi = pleat(0, .60, [(0, .205), (.08, .190), (.30, .165), (.46, .140), (.60, .125)], 15, .085, .25); c.fn(f, lo, hi, k=.02); c.ell((.045, .33, .060), (.060, .17, .070), k=.05); c.ell((-.060, .10, .135), (.040, .030, .075), k=.03)
        c.ell((0, .665, 0), (.118, .135, .092), k=.06); c.ell((0, .760, -.005), (.135, .050, .070), k=.05); [c.ell((s * .052, .700, .066), (.046, .044, .034), k=.035) for s in (-1, 1)]; c.cap((0, .79, 0), (.0, .87, .008), .040, .036, k=.03)
        def palla(P):                                                                                                                  # the cloak thrown over the left shoulder, falling in slanting folds to the right hip
            x, y, z = P[..., 0], P[..., 1], P[..., 2]; t = y - (.50 + 1.05 * (x + .02)); rr = np.interp(y, [.10, .35, .55, .72, .82], [.214, .190, .164, .148, .105]); w = np.sin(58 * (y - .95 * x) + 3 * np.sin(9 * x)) ; d = (np.hypot(x, z / .84) - rr * (1 + .035 * w)) * .6; low = (.26 + .55 * (x + .17)) - y; return np.maximum.reduce([d, t - .16, low, y - .82])
        c.fn(palla, (-.24, .08, -.22), (.24, .84, .22), k=.006)
        c.cap((-.110, .765, 0), (-.165, .900, .012), .050, .042, k=.04); c.cap((-.165, .900, .012), (-.172, 1.110, .030), .036, .024, k=.02); c.ell((-.172, 1.135, .032), (.026, .030, .024), k=.012); c.path([(-.115, .80, .03), (-.160, .835, .045), (-.205, .875, .02)], [.020, .024, .012], k=.02); c.path([(-.110, .77, -.02), (-.175, .80, -.02), (-.212, .85, .0)], [.022, .024, .012], k=.02)
        c.cap((.125, .755, 0), (.172, .610, .020), .052, .044, k=.04); c.cap((.172, .610, .020), (.140, .545, .125), .040, .026, k=.02); c.ell((.128, .538, .146), (.026, .020, .026), k=.012); [c.path([(.185, .62 - .02 * j, .0 + .02 * j), (.205, .46 - .03 * j, .0 + .03 * j), (.196, .28 - .01 * j, -.01 + .03 * j)], [.016, .022, .012], k=.014) for j in range(4)]
        face(c, (0, .925, .018), 1.02); c.ell((0, .945, -.012), (.056, .056, .060), k=.02); [c.path([(s * .010, .975, .050), (s * .040, .955, .040), (s * .052, .920, .010), (s * .034, .885, -.030)], [.012, .015, .015, .016], k=.008) for s in (-1, 1)]; c.ell((0, .900, -.062), (.026, .026, .024), k=.02); c.mesh(m, .0078)
        K.torus((0, .972, -.002), .057, .0085, m, (74, 0, 0)); ext([(p * 1.0, q) for p, q in arch(.100, .030)], .014, m, (0, .972, .034), .003, (-16, 0, 0))
        for i in range(7): a = PI * (i - 3) / 7.2; rods([((.050 * SIN(a), .988 + .040 * COS(a) * .6, .004), (.165 * SIN(a), .985 + .150 * COS(a), -.010), .0065)], .005, m, 4)
        o = box((.150, .605, .135), (.100, .185, .024), m, .005, (-14, 26, -12)); lathe([(0, 0), (.013, 0), (.010, .020), (.016, .070), (.024, .084), (.044, .098), (.046, .108), (.040, .112), (.040, .128), (.046, .130), (0, .130)], m, (-.172, 1.090, .032), seg=24); many(.004, .018, .004, m, [(-.172 + .043 * COS(a), 1.200, .032 + .043 * SIN(a)) for a in np.linspace(0, TAU, 15)[:-1]], 0); lathe([(0, 0), (.020, 0), (.034, .018), (.036, .040), (.024, .066), (.012, .084), (0, .104)], "gold", (-.172, 1.216, .032), seg=12)
        group(K.PARTS[i0:], (0, .748, 0), (0, 8, 0), .86)
        scrub(lambda x, z: .04, 40, .93, .90, .045, lambda x, z: math.hypot(x, z) > .78, ("round", "broad", "round")); [folk(.52 * COS(a), .190, .52 * SIN(a), .026, ("red", "cloth", "blue", "wood")[i % 4], 0, i % 3) for i, a in enumerate(np.linspace(.2, 2.9, 12)) if abs(a - 1.5) > .2]; ship(.92, .98, -24)
    def ship(x, z, ry, k=.13, m="red"): group([ext([(-1, 0), (.8, 0), (1.15, .32), (-1.05, .30)], .36, m, (0, 0, 0), .04), ext([(-1.0, .28), (1.1, .30), (1.15, .36), (-1.05, .34)], .37, "white", (0, 0, 0), .01), B(-.30, .30, 0, .95, .24, .28, "white", .02), B(-.25, .54, 0, .55, .14, .22, "white", .02), C(-.35, .66, 0, .08, .30, "orange", seg=14)], (x, .004, z), (0, ry, 0), k)
    def eiffel():
        ground("pave", .96, .92, solid=.55); m = "iron"; H = 1.93; YY = [0, .10, .20, .30, .36, .46, .56, .66, .72, .84, 1.0, 1.2, 1.4, 1.6, 1.82]; WW = [.430, .376, .326, .278, .252, .212, .176, .145, .129, .102, .078, .057, .043, .033, .025]; w = lambda y: float(np.interp(y, YY, WW)); tk = lambda y: float(np.interp(y, [0, .30, .36, .70, .80], [.155, .125, .112, .070, .070]))      # half the width of the tower, and how thick a leg is
        main, lace, fine = [], [], []
        def col(C4, lv, k0=.0105, k1=.007):
            """a lattice shaft: four posts between levels, every face crossed and crossed again"""
            for a, b in zip(lv, lv[1:]):
                p, q = C4(a), C4(b)
                for i in range(4):
                    j = (i + 1) % 4; main.append((p[i], q[i], k0 + (k1 - k0) * a / H)); lace.append((q[i], q[j])); mid = lambda u, v, t: tuple(u[e] + (v[e] - u[e]) * t for e in range(3)); P = lambda s, t: mid(mid(p[i], p[j], s), mid(q[i], q[j], s), t)
                    lace.extend([(p[i], q[j]), (p[j], q[i])]); fine.extend([(P(.5, 0), P(1, .5)), (P(1, .5), P(.5, 1)), (P(.5, 1), P(0, .5)), (P(0, .5), P(.5, 0))])
        for sx in (-1, 1):
            for sz in (-1, 1):
                C4 = lambda y: [(sx * (w(y) - a * tk(y)), y, sz * (w(y) - b * tk(y))) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]; col(C4, [.035, .085, .135, .185, .235, .285, .330]); col(C4, [.395, .435, .475, .515, .555, .595, .635, .675, .705]); c_ = sx * (w(0) - tk(0) / 2), sz * (w(0) - tk(0) / 2)
                frus(c_[0], -.005, c_[1], .235, .235, .035, .205, .205, "lime2"); [frus(c_[0] + a * .075, .0, c_[1] + b * .075, .075, .075, .050, .050, .050, "lime_s") for a in (-1, 1) for b in (-1, 1)]
        col(lambda y: [(a * w(y), y, b * w(y)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [.760, .815, .870, .925, .975, 1.025, 1.075, 1.12, 1.165, 1.21, 1.255, 1.30, 1.34, 1.38, 1.42, 1.46, 1.50, 1.54, 1.58, 1.62, 1.66, 1.70, 1.74, 1.775], .0100, .0060)
        rods(main, .01, m, 4); rods(lace, .0042, m, 4); rods(fine, .0026, m, 4)
        def deck(y, h, e, n):                                                                                                          # a floor: a frieze of little arches, a gallery, its rail
            k = w(y) + e; [B(0, y + q, s * (k - .008), k * 2, t, .016, m, .001) for s in (-1, 1) for q, t in ((0, .009), (h, .010))]; [B(s * (k - .008), y + q, 0, .016, t, k * 2, m, .001) for s in (-1, 1) for q, t in ((0, .009), (h, .010))]; B(0, y + h * .9, 0, k * 2 - .02, .006, k * 2 - .02, m, 0); W = 2 * k / n
            P = [(-k + i * W, y, s * (k - .008), 0) for i in range(n + 1) for s in (-1, 1)] + [(s * (k - .008), y, -k + i * W, 90) for i in range(n + 1) for s in (-1, 1)]; many(.0045, h, .012, m, P, 0); q = [(W * .5 * COS(t), W * .5 * SIN(t)) for t in np.linspace(0, PI, 6)]; S_ = []
            for i in range(n):
                u = -k + (i + .5) * W
                for s in (-1, 1): a = [(u + p, y + h - W * .5 + v, s * (k - .008)) for p, v in q]; b = [(s * (k - .008), y + h - W * .5 + v, u + p) for p, v in q]; S_ += list(zip(a, a[1:])) + list(zip(b, b[1:]))
            rods(S_, .0026, m, 4); many(.0028, .024, .0028, m, [(a, y + h + .008, c, r) for a, _, c, r in P], 0); [B(0, y + h + .030, s * (k - .008), k * 2, .004, .005, m, 0) for s in (-1, 1)]; [B(s * (k - .008), y + h + .030, 0, .005, .004, k * 2, m, 0) for s in (-1, 1)]; B(0, y + h + .002, 0, k * 1.42, .030, k * 1.42, "iron", .002); many(.012, .018, .004, "pane", [(-k * .68 + i * k * 1.36 / 15, y + h + .008, s * k * .712, 0) for i in range(16) for s in (-1, 1)] + [(s * k * .712, y + h + .008, -k * .68 + i * k * 1.36 / 15, 90) for i in range(16) for s in (-1, 1)], 0)
        deck(.333, .050, .020, 22); deck(.708, .036, .016, 12)
        for s in (-1, 1):                                                                                                              # the great arches under the first floor
            r0 = w(.06) - tk(.06) + .012; r1 = r0 - .034; zf = lambda y: w(y) - .004; yc = .322 - r0; A = np.linspace(0, PI, 27); f = lambda r, a: (r * COS(a), max(.04, yc + r * SIN(a)))
            for fl in (0, 1): g = lambda r, a: (lambda u, v: (u, v, s * zf(v)) if not fl else (s * zf(v), v, u))(*f(r, a)); rods([(g(r0, a), g(r0, b)) for a, b in zip(A, A[1:])], .0062, m, 5); rods([(g(r1, a), g(r1, b)) for a, b in zip(A, A[1:])], .0050, m, 5); rods([(g(r0, a), g(r1, b)) for a, b in zip(A, A[1:])] + [(g(r1, a), g(r0, b)) for a, b in zip(A, A[1:])] + [(g(r0, a), g(r1, a)) for a in A], .0026, m, 4)
        y = 1.775; B(0, y, 0, .088, .010, .088, m, .002); B(0, y + .010, 0, .070, .034, .070, m, .002); many(.007, .016, .002, "pane", [(-.026 + i * .0104, y + .020, s * .0355, 0) for i in range(6) for s in (-1, 1)] + [(s * .0355, y + .020, -.026 + i * .0104, 90) for i in range(6) for s in (-1, 1)], 0); B(0, y + .044, 0, .080, .006, .080, m, .001); C(0, y + .05, 0, .022, .030, m, seg=16); dome(0, y + .08, 0, .022, m); C(0, y + .098, 0, .0075, .030, m, seg=10); rods([((0, y + .12, 0), (0, y + .26, 0))], .0035, m)
        for s in (-1, 1):
            for t in (-1, 1): ext([(.10, .10), (.10, .62), (.34, .62), (.62, .34), (.62, .10)], .010, "green", (s * .0, .005, 0), .001, (90, 0, 0)).scale = (s, t, 1); [tree(s * x, .0, t * z, .052, k) for x, z, k in ((.64, .20, "round"), (.60, .38, "broad"), (.20, .64, "round"), (.38, .60, "round"), (.52, .54, "broad"), (.72, .30, "round"), (.30, .74, "round"))]
        [folk(R.uniform(-.6, .6), 0, R.uniform(.50, .84), .024, ("red", "cloth", "blue", "wood")[i % 4], 0, i % 3) for i in range(22)]
    def redeemer():
        # the summit of Corcovado: bare rock falling away to forest, the terrace, the figure
        ty = 1.04; n = 240; X = np.linspace(-.92, .92, n); Zs = np.linspace(-.84, .84, n); x, z = np.meshgrid(X, Zs, indexing="ij"); P0 = np.stack([x, np.zeros_like(x), z], -1); big, fine, rid = fbm(P0, .42, 5, 21), fbm(P0, .11, 4, 22), fbm(P0, .26, 5, 23, True); r = np.sqrt((x / (.84 + .10 * big)) ** 2 + (z / (.76 + .10 * big)) ** 2); q = np.clip((r - .17) / .83, 0, 1); h = ty * (1 - q ** .62) ** 1.02 * (1 + .16 * rid * (q > 0) * (1 - q)) + .035 * fine * (q > 0) * np.clip((1 - q) * 3, 0, 1); h = np.minimum(h, ty); rim = np.clip((1.0 - r) * 9, 0, 1); h = h * rim - .04 * (1 - rim); ok_ = r < 1.02; I, J = np.nonzero(ok_[:-1, :-1] & ok_[1:, :-1] & ok_[:-1, 1:] & ok_[1:, 1:])
        me = bpy.data.meshes.new("cv"); me.from_pydata(np.stack([x, h, z], -1).reshape(-1, 3).tolist(), [], np.stack([I * n + J, I * n + J + 1, (I + 1) * n + J + 1, (I + 1) * n + J], -1).tolist()); o = K._add(me, "green")
        for md in list(o.modifiers): o.modifiers.remove(md)
        gx, gz = np.gradient(h, X, Zs); sl = np.hypot(gx, gz)[I, J]; me.materials.append(ink("rock")); me.polygons.foreach_set("material_index", (sl > 1.55 + .8 * fine[I, J]).astype("i").tolist()); me.update(); ground("grass", 1.05, .96, y=.002, solid=.72)
        F = lambda a, b: float(h[min(n - 1, max(0, int(round((a + .92) / 1.84 * (n - 1))))), min(n - 1, max(0, int(round((b + .84) / 1.68 * (n - 1)))))]); scrub(F, 330, .84, .76, .050, lambda a, b: math.hypot(a, b) > .30, ("round", "bush", "broad", "round", "bush"))
        C(0, ty - .06, 0, .200, .075, "granite", seg=48); C(0, ty + .015, 0, .208, .010, "concrete", seg=48); many(.005, .024, .005, "white", [(.200 * COS(a), ty + .025, .200 * SIN(a)) for a in np.linspace(0, TAU, 37)[:-1]], 0); K.torus((0, ty + .050, 0), .200, .004, "white", (90, 0, 0), 48); [folk(.165 * COS(a), ty + .025, .165 * SIN(a), .040, ("red", "cloth", "blue", "yellow")[i % 4], 0, i % 3) for i, a in enumerate((.5, .9, 1.3, 1.9, 2.3, 2.7))]
        y = ty + .025; B(0, y, 0, .150, .014, .150, "granite", .002); frus(0, y + .014, 0, .125, .125, .120, .112, .112, "granite"); B(0, y + .134, 0, .122, .010, .122, "concrete", .002); ext(arch(.040, .075, True), .008, "dark", (0, y + .014, .060), .001)
        m = "soap"; i0 = len(K.PARTS); c = Clay(); f, lo, hi = pleat(0, .66, [(0, .118), (.05, .112), (.30, .098), (.52, .098), (.66, .112)], 11, .085, .12, 4, .80); c.fn(f, lo, hi, k=.02); [c.ell((s * .038, -.002, .088), (.022, .016, .040), k=.01) for s in (-1, 1)]                                  # the figure: one is its height
        c.ell((0, .70, 0), (.120, .110, .076), k=.06); c.ell((0, .795, -.005), (.125, .036, .060), k=.05); c.cap((0, .82, 0), (0, .875, .010), .034, .031, k=.03)
        def sleeve(s):                                                                                                                 # a wide sleeve hanging from the arm, its folds gathered towards the body
            def g(P): x, y, z = s * P[..., 0], P[..., 1], P[..., 2]; t = np.clip((x - .08) / .36, 0, 1); low = .600 + .115 * t ** .8 + .012 * np.cos(38 * x); half = .034 + .018 * (1 - t) + .008 * np.sin(44 * x + 30 * (y - .7)); return np.maximum.reduce([(np.abs(z - .004) - half) * .8, .06 - x, x - .435, low - y, y - .790])
            return g
        for s in (-1, 1): c.cap((s * .09, .782, 0), (s * .47, .770, .008), .050, .030, k=.03); c.fn(sleeve(s), (min(s * .05, s * .45), .58, -.08), (max(s * .05, s * .45), .80, .09), k=.022); c.cap((s * .44, .768, .010), (s * .505, .766, .014), .024, .022, k=.01); c.ell((s * .535, .768, .016), (.034, .024, .012), k=.01); [c.cap((s * .548, .776 - j * .0115, .018), (s * .592, .778 - j * .0125, .020), .0072, .0058, k=.004) for j in range(4)]; c.cap((s * .525, .782, .022), (s * .548, .806, .026), .0075, .0055, k=.006)
        [c.path([(-.070 + j * .018, .775 - j * .012, .062), (-.010 + j * .014, .62 - j * .020, .096), (.070, .47 - j * .030, .080)], [.008, .011, .007], k=.012) for j in range(5)]; c.ell((.004, .715, .088), (.013, .015, .008), k=.004)
        face(c, (0, .925, .020), 1.02, True); c.ell((0, .945, -.014), (.056, .060, .058), k=.02); [c.path([(s * .008, .990, .030), (s * .046, .962, .018), (s * .058, .905, -.004), (s * .052, .845, .002)], [.014, .018, .020, .014], k=.010) for s in (-1, 1)]; c.ell((0, .880, -.042), (.046, .060, .026), k=.03); c.ell((0, .872, .010), (.046, .040, .036), k=.02); [c.ell((s * .030, .893, .026), (.020, .030, .022), k=.014) for s in (-1, 1)]; c.mesh(m, .0060); group(K.PARTS[i0:], (0, y + .146, 0), (0, 0, 0), .86)
    def goldengate():
        ground("sea", 1.44, .86, solid=.66); m = "orange"; D = .47; T = (-.66, .66); z = .088; top = 1.24; X0 = 1.28
        for x in T:
            B(x, -.02, 0, .30, .060, .42, "concrete", .012); B(x, .04, 0, .25, .030, .36, "concrete", .006)
            for s in (-1, 1):                                                                                                          # the legs: cells stepped back four times, ribbed
                for y0, h, k in ((.07, .44, .066), (.51, .265, .058), (.775, .245, .050), (1.02, .220, .043)):
                    B(x, y0, s * z, k, h, k * .84, m, .002); B(x, y0 + h - .012, s * z, k + .007, .012, k * .84 + .007, m, .002); [B(x + a * k * .5, y0 + .006, s * z + u * k * .23, .004, h - .022, .009, m, .0005) for a in (-1, 1) for u in (-1, 0, 1)]; [B(x + u * k * .27, y0 + .006, s * z + a * k * .42, .010, h - .022, .004, m, .0005) for a in (-1, 1) for u in (-1, 0, 1)]
                B(x, 1.24, s * z, .050, .022, .050, m, .004); lathe([(0, 0), (.012, 0), (.014, .014), (.006, .022), (0, .030)], "red", (x, 1.262, s * z), seg=12)
            for y, h in ((.70, .070), (.935, .062), (1.145, .056)): B(x, y, 0, .034, h, z * 2 - .03, m, .002); [B(x, y - .012, s * (z - .040), .030, .016, .020, m, .003) for s in (-1, 1)]; [B(x + a * .018, y + .008, u * .018, .003, h - .016, .007, m, .0005) for a in (-1, 1) for u in range(-3, 4)]
            S_ = [((x + a * .022, y0, -s * (z - .02)), (x + a * .022, y1, s * (z - .02))) for y0, y1 in ((.085, .255), (.265, .430)) for s in (-1, 1) for a in (-1, 1)]; rods(S_, .0085, m, 4); [B(x, y, 0, .050, .014, z * 2 - .04, m, .001) for y in (.252, .428)]
        B(0, D, 0, X0 * 2, .012, .205, "asphalt", .001); many(.030, .002, .0035, "white", [(-X0 + .03 + i * .060, D + .012, q, 0) for i in range(43) for q in (-.032, 0, .032)], 0); S1, S2, S3 = [], [], []; n = 84; dx = 2 * X0 / n; E = .050
        for s in (-1, 1):
            zz = s * .098; [B(0, D - q, zz, X0 * 2, .008, .009, m, .0005) for q in (.006, E)]
            for i in range(n): x0 = -X0 + i * dx; S1 += [((x0, D - E + .004 if i % 2 else D, zz), (x0 + dx, D if i % 2 else D - E + .004, zz)), ((x0, D - E, zz), (x0, D, zz))]
            S2 += [((-X0 + i * .030, D + .012, s * .101), (-X0 + i * .030, D + .032, s * .101)) for i in range(int(2 * X0 / .030) + 1)]; B(0, D + .030, s * .101, X0 * 2, .004, .004, m, 0); yc = lambda x: D + .045 + (top + .012 - D - .045) * (x / .66) ** 2 if abs(x) <= .66 else top + .012 - (top - D - .02) * ((abs(x) - .66) / (X0 - .66)) ** .90
            q = np.linspace(-X0, X0, 121); tube([(a, yc(a), s * z) for a in np.unique(np.concatenate([q, T]))], .0090, m, straight=True); S3 += [((a, D, s * z), (a, yc(a), s * z)) for a in np.linspace(-X0 + .05, X0 - .05, 89) if min(abs(a - t) for t in T) > .035 and yc(a) > D + .02]; many(.012, .012, .024, m, [(a, yc(a) - .006, s * z, 0) for a in np.linspace(-X0 + .05, X0 - .05, 89)[::2]], .001)
            [rods([((a, D + .01, s * .104), (a, D + .085, s * .104)), ((a, D + .085, s * .104), (a, D + .088, s * .080))], .0022, m, 4) for a in np.linspace(-1.2, 1.2, 15) if min(abs(a - t) for t in T) > .05]
        rods(S1, .0034, m, 4); rods(S2, .0018, m, 4); rods(S3, .0021, m, 4); many(.008, .005, .19, m, [(-X0 + (i + .5) * dx * 2, D - E, 0, 0) for i in range(n // 2)], 0)
        for s in (-1, 1): B(s * 1.20, 0, 0, .13, D - .05, .24, "concrete", .006); [B(s * 1.20, .05 + k * .13, .122, .10, .09, .006, "shade", .002) for k in range(3)]
        for cx, hx, w_, sd in ((-1.16, .40, .34, 1), (1.20, .30, .30, 2)):                                                                # the two headlands
            i = len(K.PARTS); hill(lambda a, b, hx=hx, sd=sd: hx * math.exp(-((a / .22) ** 2 + ((b + .10) / .26) ** 2)) + .05 * SIN(11 * a + sd) * SIN(9 * b), "green", w_, .50, 90, .08, .14); [o_.__setattr__("location", (cx, -.01, -.16)) for o_ in K.PARTS[i:]]; [tree(cx + a, max(.0, hx * math.exp(-((a / .22) ** 2 + ((b + .10) / .26) ** 2)) - .03), b - .16, .036, ("round", "bush", "pine")[e % 3]) for e, (a, b) in enumerate([(R.uniform(-.2, .2), R.uniform(-.3, .34)) for _ in range(26)])]
        cars = [(R.uniform(-1.15, 1.15), D + .012, q) for q in (-.050, -.016, .016, .050) for _ in range(6)]; [(B(a, b + .003, c, .030, .009, .014, mm, .003), B(a - .002, b + .011, c, .016, .007, .012, "pane", .002)) for (a, b, c), mm in zip(cars, ["white", "red", "blue", "cloth", "slate", "yellow"] * 4)]; ship(.10, .42, 12, .15); [ext([(0, 0), (.040, .0), (0, .085)], .002, "cloth", (a, .016, b), .0005, (0, h_, 0)) for a, b, h_ in ((-.42, .46, 20), (.62, .34, -30), (-.16, -.44, 10))]; [B(a + .01, .004, b, .055, .012, .018, "white", .005, h_) for a, b, h_ in ((-.42, .46, 20), (.62, .34, -30), (-.16, -.44, 10))]
    def opera():
        ground("sea", 1.50, 1.14, solid=.68); g, s_ = "pinkish", "ivory"
        pl = lambda a, b, r: [(a - r + r * COS(t), b * sg - sg * r + sg * r * SIN(t)) for sg in (1,) for t in np.linspace(0, PI / 2, 9)] + [(-a, b), (-a, -b)] + [(a - r + r * SIN(t), -b + r - r * COS(t)) for t in np.linspace(0, PI / 2, 9)]
        ext(pl(1.20, .70, .44), .075, "concrete", (.02, .030, 0), .006, (-90, 0, 0)); ext(pl(1.06, .57, .34), .075, g, (-.02, .105, 0), .004, (-90, 0, 0)); many(.056, .038, .006, "pane", [(-1.0 + i * .074, .082, .5715, 0) for i in range(24)], 0); many(.008, .060, .014, "concrete", [(-1.037 + i * .074, .068, .572, 0) for i in range(25)], .001)
        ext(pl(1.00, .52, .32), .055, g, (-.02, .168, 0), .003, (-90, 0, 0)); [B(-1.16 + i * .0155, 0, 0, .0165, .070 + .125 * i / 15, .94, g, .001) for i in range(16)]                                             # the broad steps on the land side
        def shell(x, zc, h, L, w, face, m="sail", y=.195, gl=True):
            """two triangles cut from one ball, meeting at the ridge; face 1: open towards +x"""
            pk = np.array([L * .46, h, 0]); rear = np.array([-L * .58, h * .20, 0]); foot = np.array([L * .02, 0, w]); a, b = rear - foot, pk - foot; nn = np.cross(a, b); cc = foot + (np.dot(a, a) * np.cross(b, nn) * -1 + np.dot(b, b) * np.cross(a, nn)) * -1 / (2 * np.dot(nn, nn)); rc = np.linalg.norm(cc - foot); nn = nn / np.linalg.norm(nn); nn = nn if nn[2] > 0 else -nn; RR = max(rc * 1.03, h * 1.02); cen = cc - nn * math.sqrt(max(0, RR * RR - rc * rc))
            c2 = np.array([cen[0], cen[1]]); r2 = math.sqrt(max(1e-9, RR * RR - cen[2] ** 2)); a0 = math.atan2(rear[1] - c2[1], rear[0] - c2[0]); a1 = math.atan2(pk[1] - c2[1], pk[0] - c2[0]); a0 = a0 + TAU if a0 < a1 else a0
            def pt(u, v):
                t = a0 + (a1 - a0) * u; q = np.array([c2[0] + r2 * COS(t), c2[1] + r2 * SIN(t), 0]); e0, e1 = (foot - cen) / RR, (q - cen) / RR; om = math.acos(float(np.clip(np.dot(e0, e1), -1, 1))); v = .012 + .988 * v; return cen + RR * (SIN((1 - v) * om) * e0 + SIN(v * om) * e1) / SIN(om)
            for s in (-1, 1): f = lambda u, v, s=s: (lambda p: (face * p[0], p[1], s * p[2]))(pt(u, v)); o = sheet(f, m, 26, 26, .012); o.location = (x, y, zc); rods([((x + face * p[0], y + p[1], zc + s * p[2]), (x + face * q[0], y + q[1], zc + s * q[2])) for p, q in [(pt(1, i / 16), pt(1, (i + 1) / 16)) for i in range(16)]], .0068, "ivory", 6)
            rods([((x + face * p[0], y + p[1], zc), (x + face * q[0], y + q[1], zc)) for p, q in [(pt(i / 16, 1), pt((i + 1) / 16, 1)) for i in range(16)]], .0060, "ivory", 6)
            if gl:                                                                                                                     # the glass hung in its mouth, falling forward in fins
                e = lambda v: pt(1, v); GL = lambda u, v: (lambda p: (face * (p[0] - L * .07 + L * .13 * (1 - v) ** 2 * (1 - (2 * u - 1) ** 2) - L * .02), p[1] * .97, (2 * u - 1) * p[2] * .96))(e(v)); o = sheet(GL, "glass", 14, 14, .004); o.location = (x, y, zc); Q = lambda u, v: tuple(np.array(GL(u, v)) + np.array([x + face * .004, y, zc])); rods([(Q(u, i / 8), Q(u, (i + 1) / 8)) for u in np.linspace(0, 1, 13) for i in range(8)] + [(Q(i / 10, v), Q((i + 1) / 10, v)) for v in (.25, .5, .72) for i in range(10)], .0022, "bronze", 4)
        for zc, k in ((-.25, 1.0), (.25, .86)):
            shell(-.53, zc, .40 * k, .36 * k, .165 * k, -1); shell(-.24, zc, .80 * k, .62 * k, .225 * k, 1); shell(.16, zc, .60 * k, .50 * k, .205 * k, 1); shell(.50, zc, .40 * k, .40 * k, .175 * k, 1)
            for x, L, w in ((-.40, .24, .13), (-.02, .30, .15), (.34, .22, .13)): B(x, .19, zc, L * k, .075 * k, w * 2 * k, "pinkish", .006); many(.014, .055 * k, .006, "pane", [(x - L * k / 2 + .012 + i * .022, .20, zc + s * w * k, 0) for i in range(int(L * k / .022)) for s in (-1, 1)], 0)
        shell(-.80, .44, .20, .20, .085, -1, y=.190); shell(-.64, .44, .24, .22, .095, 1, y=.190)                                          # the small pair: the restaurant
        [folk(R.uniform(-.9, .9), .068, R.choice((.615, .645, .66)), .032, ("red", "cloth", "blue", "yellow", "wood")[i % 5], 0, i % 3) for i in range(20)]; [tree(x, .02, z, .060, k) for x, z, k in ((-1.24, .52, "broad"), (-1.28, .30, "round"), (-1.26, -.44, "broad"))]; ext([(-1.36, -.62), (-1.36, .62), (-1.14, .62), (-1.14, -.62)], .050, "concrete", (0, .025, 0), .004, (90, 0, 0)); ship(.52, 1.02, 8, .13, "jade"); [(ext([(0, 0), (.055, .0), (0, .115)], .002, "cloth", (a, .016, b), .0005, (0, h_, 0)), B(a + .01, .004, b, .075, .014, .022, "white", .006, h_)) for a, b, h_ in ((-.36, 1.0, 20), (1.30, .44, -30))]
    def burj():
        ground("pave", .92, .88, solid=.60); m = "glass"; H = 1.66; A = [TAU * k / 3 + PI / 2 for k in range(3)]; lv = lambda q: H * (q ** .86); dh = 90
        slab = lambda L, w: [(0, -w)] + [(L - w + w * COS(t), w * SIN(t)) for t in np.linspace(-PI / 2, PI / 2, 13)] + [(0, w)]
        for k, a in enumerate(A):                                                                                                      # three wings, each stepping back in turn so that the steps climb in a spiral
            for j in range(9):
                q = (3 * j + k + 1) / 27.5; h = lv(q); L = .405 - .0385 * j; w = .0480 - .0022 * j; o = ext(slab(L, w), h, m, (0, h / 2, 0), .0015, (-90, 0, 0)); o.rotation_euler = (math.radians(-90), 0, 0); group([o], (0, 0, 0), (0, math.degrees(-a), 0)); t_ = ext(slab(L + .002, w + .002), .008, "steel", (0, h, 0), .001, (-90, 0, 0)); group([t_], (0, 0, 0), (0, math.degrees(-a), 0)); h0 = lv((3 * (j - 1) + k + 1) / 27.5) if j else 0
                F_ = []; n = 5
                for i in range(n): b = -PI / 2 + PI * (i + .5) / n * 1.0; F_.append((L - w + (w + .0015) * COS(b), (w + .0015) * SIN(b)))
                for i in range(int((L - .09) / .020)): F_ += [(.085 + i * .020, s * (w + .0015)) for s in (-1, 1)]
                many(.0030, h - h0 + .004, .0030, "steel", [(x * COS(a) - z * SIN(a), h0, x * SIN(a) + z * COS(a), 0) for x, z in F_ if x > .05], 0)
        C(0, 0, 0, .088, H * .90, m, .070, 6); C(0, H * .90, 0, .056, H * .07, m, .046, 18); C(0, H * .97, 0, .040, .075, "steel", .032, 18); C(0, H * .97 + .075, 0, .027, .11, "steel", .020, 16); C(0, H * .97 + .185, 0, .015, .13, "steel", .009, 14); C(0, H * .97 + .315, 0, .006, .20, "steel", .0015, 10)
        for q in (.17, .33, .50, .66, .82):                                                                                            # the dark floors of the machines
            y = H * q
            for k, a in enumerate(A):
                js = [j for j in range(9) if lv((3 * j + k + 1) / 27.5) > y + .02]
                if js: j = js[0]; o = ext(slab(.405 - .0385 * j + .0012, .0480 - .0022 * j + .0012), .016, "slate", (0, y, 0), .0005, (-90, 0, 0)); group([o], (0, 0, 0), (0, math.degrees(-a), 0))
        for k, a in enumerate(A): o = ext(slab(.52, .105), .030, "concrete", (0, .015, 0), .004, (-90, 0, 0)); group([o], (0, 0, 0), (0, math.degrees(-a), 0)); o = ext(slab(.44, .066), .070, "glass", (0, .060, 0), .004, (-90, 0, 0)); group([o], (0, 0, 0), (0, math.degrees(-a), 0)); o = ext(slab(.455, .075), .008, "steel", (0, .098, 0), .002, (-90, 0, 0)); group([o], (0, 0, 0), (0, math.degrees(-a), 0))
        K.cyl((0, .006, 0), .74, .012, "sand_s", seg=72); P = [(.66 * COS(t) * (1 + .10 * SIN(3 * t)), .66 * SIN(t) * (.9 + .1 * COS(5 * t))) for t in np.linspace(.35, PI - .35, 30)]; I = [(.50 * COS(t), .50 * SIN(t) + .10 * (abs(COS(t)) < .25)) for t in np.linspace(PI - .45, .45, 30)]; ext(P + I, .010, "water", (0, .014, 0), .001, (90, 0, 0)); rods([((.58 * COS(t), .016, .58 * SIN(t) + .03), (.58 * COS(t), .016 + .10 + .05 * SIN(5 * t), .58 * SIN(t) + .03)) for t in np.linspace(.8, 2.35, 19)], .0026, "white", 5)
        [palm(x, .01, z, .11) for x, z in ((-.66, .16), (.68, .14), (-.54, -.30), (.56, -.28), (-.70, -.10), (.72, -.08), (-.30, .28), (.30, .28), (.0, -.62), (.24, -.60))]; scrub(lambda x, z: .01, 26, .70, .68, .030, lambda x, z: z < .25 and math.hypot(x, z) > .42, ("round", "bush")); [(B(x, 0, z, w, h, w, mm, .003), many(w * 1.01, .003, w * 1.01, "slate", [(x, .03 + i * .022, z, 0) for i in range(int(h / .022) - 1)], 0)) for x, z, w, h, mm in ((-.74, -.40, .085, .30, "glass"), (.78, -.38, .080, .24, "concrete"), (-.58, -.56, .075, .20, "concrete"), (.52, -.60, .085, .34, "glass"))]

    VIEW = {"lalibela": (40, -26, 0), "stonehenge": (27, -24, 0), "zimbabwe": (33, -14, 0), "registan": (24, 0, 0), "registan_first": (14, -20, 0), "borobudur": (30, -32, 0), "petra": (9, -20, 0), "zeus": (11, -22, 0), "liberty": (10, -22, 0), "redeemer": (8, -16, 0), "eiffel": (11, -32, 0), "burj": (10, -24, 0),
            "pisa": (11, -14, 0), "goldengate": (15, -34, 0), "opera": (17, 26, 0), "potala": (15, -16, 0), "machu": (27, -16, 0), "greatwall": (26, -14, 0), "colosseum": (29, -20, 0), "colosseum_ruin": (29, -20, 0), "colossus": (30, -16, 0), "pharos": (13, -28, 0), "gardens": (20, -28, 0), "mausoleum": (15, -32, 0), "parthenon": (17, -36, 0), "parthenon_ruin": (19, -36, 0), "artemis": (16, -36, 0), "notredame": (16, -34, 0), "basil": (13, -24, 0), "angkor": (24, -24, 0), "djenne": (20, -24, 0), "giza": (19, -30, 0), "sanchi": (22, -24, 0), "teotihuacan": (20, -28, 0), "sophia": (21, -30, 0), "sophia_minarets": (21, -30, 0), "chichen": (18, -30, 0), "taj": (15, -20, 0), "forbidden": (21, -24, 0), "himeji": (17, -32, 0)}
    def render(out, names):
        import time
        for n in names:
            t0 = time.time(); R.seed(5); W_._TREE.clear(); s = K.reset(SHOT, SHOT, int(os.environ.get("SAMPLES", 48))); s.render.resolution_percentage = int(os.environ.get("SCALE", 100)); light(); globals()[n]()
            v = VIEW.get(n, (20, -30, 0)); group(list(K.PARTS), rot=(0, v[1], 0)); group(list(K.PARTS), rot=(v[0], 0, 0)); bpy.context.view_layer.update(); lo, hi = bounds(); w, h = hi[0] - lo[0], hi[1] - lo[1]; S = max(w / .93, h / .89)
            me = bpy.data.meshes.new("g"); me.from_pydata([(-9, 0, -9), (9, 0, -9), (9, 0, 9), (-9, 0, 9)], [], [(0, 1, 2, 3)]); g = bpy.data.objects.new("g", me); bpy.context.collection.objects.link(g); g.is_shadow_catcher = True; g.rotation_euler = (math.radians(v[0]), 0, 0); g.location = (0, -.004, 0)
            K.shoot(os.path.join(out, n + ".png"), (0, 0, 0), frame=((lo[0] + hi[0]) / 2, lo[1] + S / 2 - S * (1 - FOOT - .0), S)); print("ok", n, len(K.PARTS), "%.0fs" % (time.time() - t0), flush=True)

def sheet_(out):
    from PIL import Image, ImageFilter, ImageEnhance
    S = Image.new("RGBA", (CELL * COLS, CELL * math.ceil(len(ORDER) / COLS)))
    for i, n in enumerate(ORDER):
        p = os.path.join(out, n + ".png")
        if not os.path.exists(p): print("missing", n); continue
        a = np.array(Image.open(p).convert("RGBA"), float); al = a[..., 3]; h, w = al.shape; y, x = np.arange(h)[:, None], np.arange(w)[None]; e = np.minimum(np.minimum(y, h - 1 - y), np.minimum(x, w - 1 - x)) / h; a[..., 3] = al * np.clip(e / .034, 0, 1) * np.where(al > 235, 1, np.clip(e / .060, 0, 1))      # a shadow never ends at the edge of its cell
        im = Image.fromarray(a.astype("uint8"), "RGBA"); S.paste(im.resize((CELL, CELL), Image.LANCZOS), (i % COLS * CELL, i // COLS * CELL)); os.makedirs(BIG, exist_ok=True); im.resize((512, 512), Image.LANCZOS).save(os.path.join(BIG, n + ".pic"), format="WEBP", quality=88, alpha_quality=90, method=6)
    p = os.environ.get("SHEET", os.path.join(ROOT, "godot/data/wonders.pic")); S.save(p, format="WEBP", quality=90, alpha_quality=92, method=6); print("sheet", S.size, os.path.getsize(p) // 1024, "KB")

if __name__ == "__main__":
    if sys.argv[1] == "render": os.makedirs(sys.argv[2], exist_ok=True); render(os.path.abspath(sys.argv[2]), sys.argv[3:] or ORDER)
    else: sheet_(sys.argv[2])
