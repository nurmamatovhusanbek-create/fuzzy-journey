"""Renders the metalwork of the interface to godot/assets/objects/ui/*.png, two pixels to an interface unit. 1 Blender unit = 100 interface units.
  <python with bpy> tools/forge3d/chrome.py [part ...]"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageFilter
import bpy, kit3d as K
from kit3d import *
OUT = os.environ.get("OUT", os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "godot", "assets", "objects", "ui"))); PPU = 2
PART = {}
def part(w, h, shade=0, soft=3, dy=2):
    def d(f): PART[f.__name__.rstrip("_")] = (f, w, h, shade, soft, dy); return f
    return d
def U(v): return v / 100.0
def scoop(w, h, k, inset=0.0, n=8):
    """the outline of a plate `w` x `h` whose corners are hollowed round the corner itself, by k"""
    out = []; r = k + inset
    for q, (cx, cy, a0) in enumerate(((-w / 2, h / 2, 270), (w / 2, h / 2, 180), (w / 2, -h / 2, 90), (-w / 2, -h / 2, 0))):
        d = math.degrees(math.asin(min(.9, inset / r))) if r > 0 else 0
        for i in range(n + 1): a = math.radians((a0 + d) + (90 - 2 * d) * i / n); out.append((U(cx + r * math.cos(a)), U(cy + r * math.sin(a))))
    return out if k > 0 else [(U(x), U(y)) for x, y in ((-w / 2 + inset, h / 2 - inset), (w / 2 - inset, h / 2 - inset), (w / 2 - inset, -h / 2 + inset), (-w / 2 + inset, -h / 2 + inset))]
def ring(w, h, k, a, b, depth, m, z=0, bev=1.0): return ext([scoop(w, h, k, a), scoop(w, h, k, b)[::-1]], U(depth), m, (0, 0, U(z)), U(bev), res=3)
def slab(w, h, k, a, depth, m, z=0, bev=1.0): return ext(scoop(w, h, k, a), U(depth), m, (0, 0, U(z)), U(bev), res=4)
def disc(R, prof, m, c=(0, 0), z=0): return lathe([(U(r), U(y)) for r, y in prof], m, (U(c[0]), U(c[1]), U(z)), (90, 0, 0), 128)
def leaf(l, w, m, c, a, z=0, lift=.10, curl=0.0):
    L, W = U(l), U(w)
    return sheet(lambda u, v: (u * L, (v - .5) * W * math.sin(math.pi * min(1, u * .93 + .07) ** .75) + curl * L * u * u, L * lift * math.sin(math.pi * u) - abs(v - .5) ** 1.5 * W * .55), m, 20, 10, U(1.0), (U(c[0]), U(c[1]), U(z)), (0, 0, a))
def rosette(R, m, c, z=0, n=8):
    g = []
    for i in range(n): g.append(leaf(R, R * .72, m, c, 360 * i / n, z, .22))
    g.append(sph((U(c[0]), U(c[1]), U(z + R * .18)), U(R * .30), m, (1, 1, .7))); return g

# ---------------------------------------------------------------- frames
@part(260, 260, .55, 6, 4)
def frame():
    """a window: a cast bronze rail, a gold bead inside it, a leaf and a boss on every corner"""
    w = h = 232; k = 15
    ring(w, h, k, 0, 13, 7, "bronze", 0, 2.6); ring(w, h, k, 2.6, 5.0, 3, "dark", 3.6, .6); ring(w, h, k, 10.2, 13.6, 5, "gold", 2.4, 1.5)
    for sx in (-1, 1):
        for sy in (-1, 1):
            leaf(30, 9.5, "gold", (sx * (w / 2 - 23), sy * (h / 2 - 6.4)), 180 if sx > 0 else 0, 5.5, .05); leaf(30, 9.5, "gold", (sx * (w / 2 - 6.4), sy * (h / 2 - 23)), -90 if sy > 0 else 90, 5.5, .05)
            rosette(10, "gold", (sx * (w / 2 - 15.5), sy * (h / 2 - 15.5)), 5.5)
@part(140, 140, .40, 4, 3)
def frame_s():
    """a card, a note, a tooltip: the rail alone"""
    ring(124, 124, 8, 0, 5.6, 5, "bronze", 0, 1.7); ring(124, 124, 8, 5.2, 7.2, 4, "gold", .6, .9)
@part(120, 120)
def tray():
    """a field let into a window: a thin worn edge round a hollow"""
    ring(118, 118, 6, 0, 3.0, 4, "bronze", 0, 1.1)
@part(120, 120)
def tray_on():
    ring(118, 118, 6, 0, 3.4, 5, "gold", 0, 1.3)

# ---------------------------------------------------------------- plates to press
def _btn(face, rim, inner="gold"):
    slab(116, 44, 6, 2.0, 6, face, 0, 2.2); ring(116, 44, 6, 0, 4.0, 8, rim, .6, 1.5)
@part(120, 48, .55, 2.4, 2)
def btn_pri(): _btn("btngold", "gold")
@part(120, 48, .55, 2.4, 2)
def btn_sec(): _btn("btndark", "bronze")
@part(120, 48, .55, 2.4, 2)
def btn_hot(): _btn("btnwarm", "gold")
@part(120, 48, .55, 2.4, 2)
def btn_dng(): _btn("btnred", "gold")

@part(120, 40, .5, 1.6, 1.5)
def ingot():
    """what fills a bar: pale metal, coloured by what it measures"""
    o = cyl((0, 0, 0), U(18), U(116), "polish", axis="X", bev=U(3.0), seg=128); o.scale = (1, 1, .5)
@part(120, 40)
def groove():
    """the hollow a bar lies in"""
    ring(118, 38, 0, 0, 3.0, 4, "bronze", 0, 1.1); ext(rect(U(-57), U(-17), U(57), U(17)), U(1), "dark", (0, 0, U(-3)), 0, res=1)

def _mint(m, m2):
    """a coin standing on its edge in a row of coins, turned so that its milled edge and its face both show"""
    n = 56; R = 15.0; g = []
    g.append(ext([(U((R - (i % 2) * .55) * math.cos(math.pi * i / n)), U((R - (i % 2) * .55) * math.sin(math.pi * i / n))) for i in range(2 * n)], U(5.0), m, (0, 0, 0), U(.35), res=1))
    g.append(ext([circ(U(14.2), 72), circ(U(11.9), 72)[::-1]], U(1.6), m, (0, 0, U(2.5)), U(.6), res=3)); g.append(ext(star(8, U(8.8), U(4.4)), U(1.6), m2, (0, 0, U(2.4)), U(.6), res=2)); g.append(sph((0, 0, U(2.8)), U(2.4), m2, (1, 1, .6)))
    group(g, rot=(0, 58, 0))
@part(40, 40, .55, 1.6, 1)
def mint(): _mint("gold", "gold")
@part(40, 40, .55, 1.6, 1)
def mint_red(): _mint("copper", "copper")
@part(20, 40, .6, 1.6, 1)
def collar():
    """the turned end of what fills a bar"""
    lathe([(0, U(-4)), (U(13), U(-4)), (U(15.5), U(-2.6)), (U(15.5), U(-1.2)), (U(13.4), U(-.4)), (U(13.4), U(.4)), (U(15.5), U(1.2)), (U(15.5), U(2.6)), (U(13), U(4)), (0, U(4))], "gold", rot=(0, 0, 90))
@part(130, 130, .6, 4, 3)
def dial():
    """the seat of a figure: a bronze ring, a gold bead, a hollow dark face with its scale"""
    disc(56, [(0, .6), (20, .7), (38, 1.6), (43.5, 3.2), (43.5, 0), (0, 0)], "face"); disc(56, [(43, 0), (43, 4), (45, 6.4), (47.4, 5.4), (48.6, 3.4), (51, 4), (54, 7), (57, 5.6), (58, 2), (58, 0), (43, 0)], "bronze"); disc(44, [(41.6, 1), (42, 4.2), (43.4, 5), (44.6, 3.6), (44.6, 1)], "gold")
    for i in range(28):
        a = math.radians(225 - 270 * i / 27); big = i % 9 == 0; r0 = 29.5 if big else 32.0
        box((U((r0 + 35) / 2 * math.cos(a)), U((r0 + 35) / 2 * math.sin(a)), U(1.9)), (U(35 - r0), U(1.5 if big else .8), U(1.0)), "bone", .002, (0, 0, math.degrees(a)))

# ---------------------------------------------------------------- the frame of the screen
@part(120, 18, .7, 5, 4)
def rail():
    """the moulding along the edge of the bar; only its middle is used, stretched"""
    b = lambda y0, y1, d, m, z, bev: ext(rect(U(-90), U(y0), U(90), U(y1)), U(d), m, (0, 0, U(z)), U(bev), res=3)
    b(-5.5, 5.5, 7, "bronze", 0, 2.4); b(-6.4, -3.0, 6, "gold", 2.2, 1.5); b(2.2, 3.8, 3, "dark", 3.4, .5)
@part(150, 150, .65, 6, 4)
def crest():
    """the ring of the nation's flag: gold, a crown over it, laurel under it"""
    disc(56, [(41, 0), (41, 5), (43, 7), (46, 6), (47, 3), (50, 3.4), (53, 7), (57, 6.5), (58.5, 2), (58.5, 0), (41, 0)], "gold"); disc(50, [(46.4, 2), (46.4, 4.4), (50.6, 4.4), (50.6, 2)], "enamel_n")
    for s in (-1, 1):
        for i in range(8):
            a = -80 + 15.5 * i; x, y = 59 * math.cos(math.radians(a)), 59 * math.sin(math.radians(a))
            for t in (-1, 1): leaf(19 - i * .5, 9, "gold", (s * x, y), (a + 90 + t * 26) if s > 0 else 180 - (a + 90 + t * 26), 4 + t, .16)
    disc(6, [(0, 7), (4, 6), (7, 3), (7.4, 0), (0, 0)], "gold", (0, -58), 5); disc(3, [(0, 4), (2.4, 3.4), (4, 0)], "ruby", (0, -58), 10.5)
@part(76, 48, .6, 4, 3)
def crownlet():
    ext([(U(x), U(y)) for x, y in ((-25, -14), (25, -14), (31, 12), (16, 2), (10, 15), (4.5, 3), (0, 18), (-4.5, 3), (-10, 15), (-16, 2), (-31, 12))], U(6), "gold", (0, 0, 0), U(1.8), res=3); ext(rect(U(-26), U(-19), U(26), U(-12)), U(8), "gold", (0, 0, U(1)), U(2), res=3)
    for x, y, r in ((-31, 13, 3), (31, 13, 3), (-10, 16.5, 2.8), (10, 16.5, 2.8), (0, 19.5, 3.4)): sph((U(x), U(y), U(2)), U(r), "gold")
    for x, m in ((-16, "sapphire"), (0, "ruby"), (16, "sapphire")): sph((U(x), U(-15.4), U(5)), U(3.2), m, (1.2, 1, .8))
@part(190, 190, .7, 6, 4)
def bezel():
    """round the globe"""
    disc(90, [(73.5, 0), (73.5, 3), (75, 5), (77, 4), (78, 2), (81, 2.6), (84, 6), (88, 6), (90, 3), (90, 0), (73.5, 0)], "bronze"); disc(80, [(72.6, 1), (73, 4), (75, 4.6), (76.4, 3), (76.4, 1)], "gold")
    for a in (0, 90, 180, 270):
        c = (84 * math.cos(math.radians(a)), 84 * math.sin(math.radians(a))); rosette(9, "gold", c, 5); [leaf(22, 8, "gold", (c[0] + 5 * t * math.cos(math.radians(a + 90)), c[1] + 5 * t * math.sin(math.radians(a + 90))), a + 90 * t, 5, .05, .06 ) for t in (-1, 1)]
@part(56, 56, .6, 3, 2)
def key():
    """a round key: close, back, plus, minus"""
    disc(24, [(0, 2.2), (17, 2.2), (19, 3), (20, 4.8), (22, 5.6), (24, 4.6), (25, 2), (25, 0), (0, 0)], "bronze"); disc(18, [(0, 3.2), (15, 3.2), (17.4, 2.6), (18.4, 1), (0, 1)], "btndark"); disc(20, [(19.0, 3), (19.6, 5.4), (20.8, 5.4), (21.2, 3)], "gold")
@part(56, 56, .6, 3, 2)
def key_hot():
    disc(24, [(0, 2.2), (17, 2.2), (19, 3), (20, 4.8), (22, 5.6), (24, 4.6), (25, 2), (25, 0), (0, 0)], "gold"); disc(18, [(0, 3.2), (15, 3.2), (17.4, 2.6), (18.4, 1), (0, 1)], "btnwarm")
@part(36, 36, .7, 2.4, 2)
def knob():
    disc(14, [(0, 7.5), (4, 7.2), (6, 5.4), (8, 5), (10, 6.2), (12.6, 5.4), (14, 3), (14, 0), (0, 0)], "gold"); disc(4, [(0, 9), (2.6, 8.2), (4, 6)], "ruby")
@part(260, 34, .5, 2, 2)
def flourish():
    """under a title: a jewel between two sprays"""
    ext([(U(x), U(y)) for x, y in ((-9, 0), (0, 9), (9, 0), (0, -9))], U(6), "gold", (0, 0, 0), U(2), res=3); ext([(U(x), U(y)) for x, y in ((-4.6, 0), (0, 4.6), (4.6, 0), (0, -4.6))], U(6), "ruby", (0, 0, U(2.4)), U(1.6), res=3)
    for s in (-1, 1):
        for i, (x, y, l, w, a) in enumerate(((11, 0, 30, 9, 0), (14, 2, 19, 7, 26), (14, -2, 19, 7, -26), (34, 0, 26, 6, 0))): leaf(l, w, "gold", (s * x, y), a if s > 0 else 180 - a, 1 + i * .3, .07)
        tube([(U(s * 30), 0, 0), (U(s * 124), 0, 0)], U(1.1), "gold", [1, .25], straight=True); sph((U(s * 63), 0, U(.6)), U(2.4), "gold"); sph((U(s * 72), 0, U(.6)), U(1.5), "gold")

K.SPEC.update({"copper": ("7C3322", "CC8A6E", "260A06", 1, .34, .08, 9), "face": ("0E0C0A", "1E1A15", "060504", .1, .62, .05, 6), "polish": ("A6A29A", "E8E4DC", "5A564F", 1, .30, .02, 4), "pale": ("CFCAC0", "FFFFFF", "6E6A62", .35, .36, .05, 6), "btngold": ("B07C2C", "F0CC80", "6A4312", .6, .40, .05, 5), "btndark": ("241F1A", "3C342A", "100D0A", .2, .55, .10, 7), "btnwarm": ("43331E", "6E5836", "1C140A", .3, .5, .08, 7), "btnred": ("641711", "9A3020", "2A0605", .2, .42, .08, 6), "enamel_n": ("16283E", "36567C", "070E18", .1, .2, .03, 6)})
K.SPEC["gold"] = ("C58A36", "FBE0A4", "4A2A0C", 1, .30, .08, 9); K.SPEC["bronze"] = ("7A5832", "CFA873", "2A1C0E", 1, .38, .10, 14); K.SPEC["dark"] = ("1A1612", "3A3026", "0A0806", .6, .5, .1, 8)

# ---------------------------------------------------------------- medals (TBMedal): the middle is left free for the sign of what was done. Each rank has its own outline, so it can be told without its colour
K.SPEC["enamel_m"] = ("10161F", "3A4A60", "04060A", 0, .42, .02, 4)
def _face(R, m): disc(R, [(0, 1.2), (R - 5, 1.2), (R - 3, 2.4), (R - 2, 2.4), (R, 1.0), (R, 0)], "enamel_m", z=3); disc(R + 6, [(R - 2, 1), (R - 1.2, 6), (R + .8, 7.6), (R + 2.6, 5.4), (R + 3.4, 5.4), (R + 5, 6.6), (R + 6.4, 4), (R + 6.4, 0), (R - 2, 0)], m, z=2)
def _beads(R, n, r, m, z=6): [sph((U(R * math.cos(2 * math.pi * i / n)), U(R * math.sin(2 * math.pi * i / n)), U(z)), U(r), m, (1, 1, .8)) for i in range(n)]
def _rays(R0, R1, n, w, m, z=0, off=0.0, lift=5.0):
    for i in range(n):
        a = math.radians(off + 360 * i / n); c, s = math.cos(a), math.sin(a); t = (-s, c)
        pts = [(U(R0 * c + w * t[0]), U(R0 * s + w * t[1]), U(z)), (U(R1 * c), U(R1 * s), U(z + .6)), (U(R0 * c - w * t[0]), U(R0 * s - w * t[1]), U(z)), (U(R0 * c), U(R0 * s), U(z + lift))]
        me = bpy.data.meshes.new("ray"); me.from_pydata(pts, [], [(0, 1, 3), (1, 2, 3)]); K._add(me, m, smooth=False)
def _wreath(R, m, n, l, z=6, a0=-78, step=15.0):
    for s in (-1, 1):
        for i in range(n):
            a = a0 + step * i; x, y = R * math.cos(math.radians(a)), R * math.sin(math.radians(a))
            for t in (-1, 1): leaf(l - i * .35, l * .46, m, (s * x, y), (a + 90 + t * 24) if s > 0 else 180 - (a + 90 + t * 24), z + t, .16)
@part(160, 160, .6, 4, 3)
def medal_0():
    """a place that is still empty"""
    disc(56, [(46, 0), (48, 3), (50, 4.6), (53, 4.6), (55.4, 2.6), (56, 0), (46, 0)], "iron"); disc(48, [(0, 1), (47, 1), (48, 0)], "enamel_m")
@part(160, 160, .6, 4, 3)
def medal_1():
    """bronze: a round medal with a beaded edge, hung from a ring"""
    disc(62, [(46, 0), (46, 4), (50, 5), (58, 4.4), (60, 6.4), (62.4, 5.6), (64, 2), (64, 0), (46, 0)], "bronze"); _face(43, "bronze"); _beads(54.4, 40, 1.9, "bronze", 5.4)
    disc(9, [(4.6, 0), (4.6, 3), (6.4, 4.6), (8.6, 3), (8.6, 0), (4.6, 0)], "bronze", (0, 68.5), 1)
@part(160, 160, .6, 4, 3)
def medal_2():
    """silver: an eight pointed star with a laurel"""
    _rays(40, 75, 8, 17, "steel", 0, 0, 9); _rays(40, 66, 8, 13, "steel", -1, 22.5, 7); _face(40, "steel"); _wreath(52.5, "steel", 7, 15, 7, -76, 15.5)
    disc(6, [(0, 6), (3.6, 5), (6, 2.4), (6.4, 0), (0, 0)], "steel", (0, -53), 6)
@part(160, 160, .65, 4, 3)
def medal_3():
    """gold: a full glory of rays, laurel, and a crown over it"""
    _rays(42, 77, 12, 11.5, "gold", 0, 0, 9); _rays(42, 69, 12, 9, "gold", -1, 15, 7); _rays(40, 60, 24, 5, "gold", -2, 7.5, 6); _face(39, "gold"); _wreath(51, "gold", 7, 16.5, 8, -76, 15.5)
    ext([(U(-17), U(55)), (U(-21), U(70)), (U(-10), U(63.5)), (U(0), U(75)), (U(10), U(63.5)), (U(21), U(70)), (U(17), U(55))], U(6), "gold", (0, 0, U(10)), U(1.6), res=3)
    for x, y in ((-21, 71), (0, 75.5), (21, 71)): sph((U(x), U(y), U(11)), U(3.0), "gold")
    sph((0, U(61), U(13)), U(3.6), "ruby", (1, 1, .7)); disc(6, [(0, 7), (4, 6), (7, 3), (7.4, 0), (0, 0)], "gold", (0, -52), 7); sph((0, U(-52), U(14)), U(3.2), "ruby", (1, 1, .7))

def studio_flat():
    """light that is the same all over the piece, so that its sides can be stretched: a sun, and a room of light that depends on the direction only"""
    def sun(rot, power, col, ang):
        l = bpy.data.lights.new("s", "SUN"); l.energy = power; l.color = col; l.angle = math.radians(ang); o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in rot]; bpy.context.collection.objects.link(o)
    sun((-46, -34, 0), 1.7, (1, .93, .84), 16)
    w = bpy.data.worlds.new("w"); bpy.context.scene.world = w; w.use_nodes = True; n = w.node_tree.nodes; L = w.node_tree.links; bg = next(x for x in n if x.type == "BACKGROUND")
    g = n.new("ShaderNodeTexCoord"); add = None
    for d, a, b, col in (((-.42, .66, .62), .62, .98, (3.5, 3.1, 2.5)), ((.7, -.5, .4), .80, 1.0, (.9, 1.1, 1.5)), ((0, 1, .1), -.4, 1.0, (.75, .70, .62)), ((0, 0, 1), .5, 1.0, (.20, .175, .15))):
        v = n.new("ShaderNodeVectorMath"); v.operation = "DOT_PRODUCT"; l = math.sqrt(sum(q * q for q in d)); v.inputs[1].default_value = [q / l for q in d]; L.new(g.outputs["Generated"], v.inputs[0])
        m = n.new("ShaderNodeMapRange"); m.interpolation_type = "SMOOTHSTEP"; m.inputs["From Min"].default_value = a; m.inputs["From Max"].default_value = b; L.new(v.outputs["Value"], m.inputs["Value"])
        c = n.new("ShaderNodeVectorMath"); c.operation = "SCALE"; c.inputs[0].default_value = col; L.new(m.outputs["Result"], c.inputs["Scale"])
        if add is None: add = c.outputs[0]
        else: p = n.new("ShaderNodeVectorMath"); p.operation = "ADD"; L.new(add, p.inputs[0]); L.new(c.outputs[0], p.inputs[1]); add = p.outputs[0]
    L.new(add, bg.inputs["Color"]); bg.inputs["Strength"].default_value = 1.0
def go(name):
    f, w, h, shade, soft, dy = PART[name]; K.reset(w * PPU * 2, h * PPU * 2, 24); studio_flat(); f(); tmp = os.path.join(os.environ.get("TMPDIR", "/tmp"), "chrome_%d.png" % os.getpid())
    K.shoot(tmp, frame=(0, 0, U(max(w, h)))); im = Image.open(tmp).convert("RGBA").resize((w * PPU, h * PPU), Image.LANCZOS); os.remove(tmp)
    if shade:
        a = im.getchannel("A").filter(ImageFilter.GaussianBlur(soft * PPU / 1.5)); sh = Image.new("RGBA", im.size); sh.putalpha(a.point(lambda v: int(v * shade))); b = Image.new("RGBA", im.size); b.paste(sh, (0, round(dy * PPU))); b.alpha_composite(im); im = b
    os.makedirs(OUT, exist_ok=True); im.save(os.path.join(OUT, name + ".png"), optimize=True); print("ok", name)
if __name__ == "__main__":
    for n in sys.argv[1:] or PART: go(n)
