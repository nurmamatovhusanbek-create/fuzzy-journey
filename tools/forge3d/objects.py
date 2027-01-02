"""The things the icons of the game are pictures of. One function per emblem id; each returns the angle it is seen from."""
import math, random
from kit3d import *

OBJ = {}
def thing(f): OBJ[f.__name__.rstrip("_")] = f; return f
def pol(R, a, z=0): return (R * math.cos(math.radians(a)), R * math.sin(math.radians(a)), z)

def _coin(c=(0, 0, 0), rot=(0, 0, 0), r=.8, m="gold"): return _struck(c, rot, r, m)

def _stack(x, z, n, r=.36, m="gold", y0=0.0):
    random.seed(int(x * 100 + z * 10 + n))
    for i in range(n): lathe([(0, .0), (r * .9, 0), (r, .025), (r, .105), (r * .92, .13), (r * .78, .13), (r * .74, .11), (0, .11)], m, (x + random.uniform(-.02, .02), y0 + i * .135, z + random.uniform(-.02, .02)))
@thing
def treasury(): _stack(-.42, -.18, 9); _stack(.40, -.26, 6); _stack(-.02, .46, 4); _coin((.62, .27, .42), (-28, 24, 10), .30); return (26, -14, 0)
@thing
def invest(): _stack(-.72, .1, 3); _stack(0, 0, 6); _stack(.72, -.1, 10); return (24, -16, 0)

def _man_(x, z, m, k=1.0, hair="dark"):
    y = -.95
    o = blob([((0, .30, 0), (.42, .17, .24)), ((-.36, .22, .02), (.16, .17, .19)), ((.36, .22, .02), (.16, .17, .19)), ((0, -.10, .02), (.42, .46, .28)), ((-.40, -.16, .04), (.12, .42, .17)), ((.40, -.16, .04), (.12, .42, .17)), ((0, .46, 0), (.17, .12, .15))], m, .035, 5, .03)
    cut_(o, box((0, -1.02, 0), (3, 1.0, 3), m, 0))
    g = PARTS[-1:]; g += [blob([((0, .92, .02), (.205, .25, .22)), ((0, .80, .10), (.13, .15, .14)), ((0, .60, 0), (.10, .18, .10)), ((0, .90, .235), (.035, .07, .05))], "skin", .025, 4), blob([((0, 1.03, -.04), (.235, .20, .24)), ((0, .92, -.10), (.225, .25, .19)), ((-.17, .90, .0), (.06, .14, .12)), ((.17, .90, .0), (.06, .14, .12))], hair, .03, 3, .05)]
    g += [tube([(-.30, .42, .16), (-.12, .26, .32), (.12, .26, .32), (.30, .42, .16)], .045, "gold"), sph((0, .23, .35), .075, "gold")]
    group(g, (x, (k - 1) * .5, z), k=k)

def _pole(h=2.0, x=0, m="wood", tip="gold"): cyl((x, 0, 0), .05, h, m, bev=.01); lathe([(0, .34), (.02, .30), (.12, .08), (.05, 0), (.08, -.06), (0, -.08)], tip, (x, h / 2 + .02, 0), scale=(1, 1, .5))
@thing
def host():
    _pole(1.86); cyl((0, .66, .02), .055, 1.62, "gold", "X", .02); sph((-.82, .66, .02), .10, "gold"); sph((.82, .66, .02), .10, "gold")
    sheet(lambda u, v: ((u - .5) * 1.44, .62 - 1.30 * v - .24 * (1 - abs(u - .5) * 2) * v ** 6, .12 + .05 * math.sin(u * 9) * (0.3 + v)), "red", thick=.04)
    ext(star(5, .46, .20), .08, "gold", (0, .04, .21), .025); box((0, .57, .11), (1.46, .13, .08), "gold", .02); return (0, -18, 0)

@thing
def decrees():
    sheet(lambda u, v: (-.62 + 1.24 * u, .72 - 1.42 * v, .10 * math.sin(v * 3.1)), "paper", thick=.035)
    for y in (.78, -.78): cyl((0, y, .04), .15, 1.30, "paper", "X", .02); cyl((0, y, .04), .09, 1.56, "wood", "X", .02); sph((-.82, y, .04), .10, "gold"); sph((.82, y, .04), .10, "gold")
    for i, w in enumerate((.8, .92, .86, .6)): box((-.46 + w / 2, .46 - i * .19, .135), (w, .045, .02), "leather", .005)
    lathe([(0, .10), (.16, .10), (.19, .13), (.24, .10), (.25, 0), (0, 0)], "wax", (.34, -.44, .12), (90, 0, 0)); sheet(lambda u, v: (.27 + .14 * u, -.5 - .42 * v, .12), "red", 4, 4, .03); return (-10, 18, -8)

@thing
def nations():
    import numpy as np
    s = sph((0, 0, 0), .74, "sea"); random.seed(4)
    # lands: raised patches of gold where a slow noise is high
    from mathutils import noise as N
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=6, radius=.755)
    kill = [f for f in bm.faces if N.noise(f.calc_center_median() * 2.1 + Vector((3.1, .4, 7.7))) + .35 * N.noise(f.calc_center_median() * 5.5) < .06]
    bmesh.ops.delete(bm, geom=kill, context="FACES"); me = bpy.data.meshes.new("land"); bm.to_mesh(me); bm.free(); o = _addm(me, "gold"); md = o.modifiers.new("t", "SOLIDIFY"); md.thickness = .035; md.offset = 1
    torus((0, 0, 0), .90, .055, "brass", (0, 62, 0)); torus((0, 0, 0), .92, .035, "brass", (90, 0, 0)); cyl((0, 0, 0), .04, 2.0, "brass"); sph((0, 1.0, 0), .08, "gold"); lathe([(0, -1.22), (.52, -1.22), (.52, -1.14), (.40, -1.08), (.12, -1.02), (.08, -.86), (0, -.86)], "brass"); return (10, 0, -16)
def _addm(me, m):
    import kit3d; return kit3d._add(me, m)

@thing
def library():
    y = -.62
    for w, h, m, r in ((1.7, .32, "leather", 4), (1.55, .28, "blue", -8), (1.62, .30, "green", 7), (1.4, .26, "red", -4)):
        g = [box((0, 0, 0), (w * .94, h * .74, 1.0), "paper", .01), box((0, h * .43, .0), (w, h * .16, 1.12), m, .02), box((0, -h * .43, 0), (w, h * .16, 1.12), m, .02), box((-w * .47, 0, 0), (.10, h, 1.12), m, .03)]; g += [box((-w * .48 , 0, z), (.13, h * 1.03, .06), "gold", .01) for z in (-.3, .3)]
        group(g, (0, y, 0), (0, r - 50, 0)); y += h + .005
    return (24, 0, 0)
@thing
def path():
    tube([(0, -1.0, 0), (.05, -.5, 0), (-.04, 0, 0), (.02, .45, 0)], .16, "wood", [1.35, .9, .8, .4]); random.seed(11)
    for a, b, c in (((0, -.35), (-.42, -.05), (-.70, .10)), ((0, -.20), (.42, .05), (.72, .16)), ((0, .10), (-.24, .40), (-.34, .60)), ((0, .15), (.2, .45), (.32, .66))): tube([(a[0], a[1], 0), (b[0], b[1], .03), (c[0], c[1], .06)], .085, "wood", [1, .8, .5])
    for cx, cy, r in ((-.74, .22, .30), (.76, .28, .30), (-.40, .72, .34), (.42, .78, .34), (0, .98, .30), (0, .46, .30)):
        blob([((cx + random.uniform(-.7, .7) * r, cy + random.uniform(-.5, .5) * r, random.uniform(-.5, .7) * r), r * random.uniform(.42, .60)) for _ in range(9)], "green", .035, 1, .10)
    for x, y, z in ((-.72, .16, .34), (.80, .20, .32), (-.42, .62, .38), (.36, .70, .38), (.02, 1.02, .34), (.02, .36, .36), (-.12, .74, .34), (.58, .96, .28)): sph((x, y, z), .075, "gold")
    for s in (-1, 1): tube([(0, -.86, 0), (s * .22, -.99, .08), (s * .48, -1.05, .1)], .085, "wood", [1, .8, .3])
    return (4, -8, 0)

# ---------------------------------------------------------------- arms
def _shieldpts(k=1.0): return [(x * k, y * k) for x, y in ((-.80, .84), (0, .96), (.80, .84), (.82, .15), (.60, -.42), (0, -1.0), (-.60, -.42), (-.82, .15))]
def _shield(a="red", b="gold", m="steel"):
    p = [(-.80, .84), (-.4, .88), (0, .98), (.4, .88), (.80, .84), (.82, .3), (.72, -.2), (.42, -.68), (0, -1.02), (-.42, -.68), (-.72, -.2), (-.82, .3)]
    ext(p, .16, m, (0, 0, 0), .05); q = [(x * .84, y * .84) for x, y in p]; ext(q, .10, a, (0, 0, .09), .03)
@thing
def armory():
    _shield("blue"); ext([(-.10, .80), (.10, .80), (.10, -.80), (-.10, -.80)], .06, "gold", (0, 0, .15), .02); ext([(-.66, .32), (.66, .32), (.66, .12), (-.66, .12)], .06, "gold", (0, 0, .15), .02); lathe([(0, .16), (.12, .13), (.20, .04), (.22, 0), (0, 0)], "gold", (0, .22, .17), (90, 0, 0))
    for x, y in ((-.72, .77), (.72, .77), (0, -.92), (-.75, .2), (.75, .2), (-.48, -.52), (.48, -.52)): sph((x, y, .09), .045, "gold")
    return (4, -20, 0)
@thing
def recruit():
    # an old helmet with a crest
    lathe([(0, .62), (.22, .59), (.42, .46), (.54, .24), (.58, 0), (.58, -.22), (.62, -.26), (.62, -.32), (.55, -.32), (.52, -.2), (.50, 0), (0, .3)], "steel", scale=(1, 1, 1.12)); torus((0, -.24, 0), .60, .05, "gold", (90, 0, 0)).scale = (1, 1.12, 1)
    for s in (-1, 1): ext([(0, 0), (.42, .02), (.36, -.42), (.18, -.64), (.02, -.40)], .07, "steel", (s * .52, -.24, .36), .02, (0, 62 * s, 0), (s, 1, 1))
    box((0, -.14, .66), (.10, .50, .07), "gold", .02); sheet(lambda u, v: ((v - .5) * .16, (.62 + .30 * math.sin(v * math.pi) * 0 + .34) * math.sin(math.radians(20 + 175 * u)) - .02, (.66 + .34) * math.cos(math.radians(20 + 175 * u)) * 1.0), "red", 40, 6, .06)
    for i in range(26):
        a = math.radians(14 + 172 * i / 25); box((0, .80 * math.sin(a) - .02, .84 * math.cos(a)), (.15, .30, .09), "red", .02, (90 - math.degrees(a) , 0, 0))
    return (6, -38, 0)
@thing
def general():
    sheet(lambda u, v: (-.34 + .68 * u, 1.05 - .72 * v, .03 * math.sin(u * 8)), "blue", thick=.05); sheet(lambda u, v: (-.10 + .20 * u, 1.05 - .72 * v, .04 + .03 * math.sin(u * 2 + 3)), "cloth", 6, 12, .04); torus((0, .30, .02), .10, .035, "gold")
    ext(star(8, .74, .50, 90), .10, "gold", (0, -.40, 0), .035); ext(star(5, .56, .25), .14, "steel", (0, -.40, .08), .045); sph((0, -.40, .16), .13, "ruby"); return (0, -14, 0)
@thing
def star_(): ext(star(5, 1.0, .46), .26, "gold", bev=.12); return (4, -16, 0)
# what goes wrong: a war, a defeat, a sickness, the fallen, a broken word, a rising
def _arrow(tip, d, L=1.0, k=1.0, col="red"):
    """an arrow that stands in something at `tip` and points back along `d`"""
    d = Vector(d).normalized(); e = Vector(tip) + d * L; tube([tip, tuple(e)], .034 * k, "straw", straight=True); q = d.to_track_quat("Y", "Z")
    for i in range(3):
        o = sheet(lambda u, v: ((.03 + .19 * u * min(1, v * 3.2)) * k, (L - .46 * k) + .42 * k * v + .07 * k * u, 0), col if i else "cloth", 5, 8, .022); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = q @ Euler((0, math.radians(90 + 120 * i), 0)).to_quaternion(); o.location = tip
    o = lathe([(0, L + .02), (.045 * k, L), (.045 * k, L - .07), (0, L - .07)], "bone", seg=20); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = q; o.location = tip
@thing
def front():
    # a round shield that has held: planks under red paint, a hewn rim, three arrows in it
    dome = lambda r: .20 * (1 - (r / .9) ** 2)
    def face(k0, k1, a0, a1, m, lift=0.0, R=.90): sheet(lambda u, v: ((k0 + (k1 - k0) * u) * math.cos(math.radians(a0 + (a1 - a0) * v)), (k0 + (k1 - k0) * u) * math.sin(math.radians(a0 + (a1 - a0) * v)), dome(k0 + (k1 - k0) * u) + lift), m, 14, 24, .05)
    for i in range(4): face(.10, .86, 45 + 90 * i, 135 + 90 * i, "red" if i % 2 == 0 else "cloth")
    for i in range(1, 8):                                                                                                                  # the joints of the planks
        x = -.86 + i * .215; h = math.sqrt(max(.84 ** 2 - x * x, 0)); tube([(x, -h + 2 * h * t, dome(math.hypot(x, -h + 2 * h * t)) + .024) for t in (0, .25, .5, .75, 1)], .010, "black")
    rim = torus((0, 0, 0), .88, .085, "steel"); 
    for i in range(12): a = math.radians(15 + 30 * i); sph((.88 * math.cos(a), .88 * math.sin(a), .075), .042, "gold")
    lathe([(0, .30), (.13, .27), (.22, .17), (.25, .05), (.34, .03), (.35, 0), (0, 0)], "steel", (0, 0, .17), (90, 0, 0))
    for i in range(6): a = math.radians(60 * i); sph((.30 * math.cos(a), .30 * math.sin(a), .215), .030, "gold")
    _arrow((.36, .40, .12), (.55, .62, .62), 1.02, 1.15); _arrow((-.42, .30, .12), (-.10, .80, .62), .98, 1.15); _arrow((.40, -.34, .12), (.86, .16, .62), .96, 1.15)
    return (4, -12, 0)
@thing
def broken():
    # a sword snapped in two
    zig = [(-.125, 0), (.125, 0), (.120, .78), (.055, .66), (.015, .84), (-.045, .70), (-.118, .92)]; tip = [(-.118, .06), (-.045, -.15), (.012, .02), (.055, -.16), (.118, -.02), (.110, .46), (0, .80), (-.110, .46)]
    g = [ext(zig, .11, "steel", bev=.03), box((0, .32, .05), (.045, .56, .03), "iron", .008), tube([(-.42, .05, 0), (-.20, -.02, 0), (0, 0, 0), (.20, -.02, 0), (.42, .05, 0)], .080, "gold", [1.25, .9, 1.15, .9, 1.25]), cyl((0, -.26, 0), .078, .42, "leather", bev=.01), sph((0, -.54, 0), .140, "gold", (1, 1, .8))] + [torus((0, -.13 - .12 * i, 0), .078, .018, "gold", (90, 0, 0)) for i in range(3)]
    group(g, (-.40, -.42, 0), (0, 0, -32), 1.16)
    group([ext(tip, .11, "steel", bev=.03), box((0, .16, .05), (.045, .32, .03), "iron", .008)], (.46, .48, .10), (0, 0, -52), 1.24)
    return (0, -10, 0)
@thing
def plague():
    # the beaked mask of a plague doctor under a wide black hat
    from sculpt import Clay
    c = Clay(True); c.ell((0, .02, .04), (.47, .58, .46)); c.ell((0, -.16, .30), (.38, .36, .26), k=.16)
    c.path([(0, -.10, .40), (0, -.17, .90), (0, -.33, 1.42), (0, -.60, 1.92)], [.34, .25, .145, .022], k=.16); c.mesh("hide", .016)
    h = Clay(True); h.ell((0, .02, -.10), (.53, .64, .42)); h.ell((0, -.60, -.08), (.42, .36, .38), k=.16); h.ell((0, -1.0, -.06), (.74, .36, .50), k=.12); h.box((0, -1.42, 0), (2, .44, 2), 0, 0, cut=True); h.mesh("felt", .03)                      # the hood and the shoulders of the coat
    for s in (-1, 1):                                                                                                                      # round eyes of dark glass in brass
        group([torus((0, 0, 0), .185, .058, "gold"), sph((0, 0, -.06), .185, "glassy", (1, 1, .55)), sph((-.06, .07, .055), .034, "snow", (1, 1, .4))], (s * .305, .155, .60), (-4, s * 40, 0))
    for s in (-1, 1): tube([(s * .30, -.02, .66), (s * .23, -.12, .90), (s * .135, -.28, 1.40), (s * .04, -.55, 1.82)], .016, "leather")                                        # a seam along the beak
    torus((0, -.155, .80), .262, .030, "leather", (-10, 0, 0)); torus((0, -.29, 1.32), .178, .026, "gold", (-16, 0, 0))
    lathe([(0, .56), (.38, .54), (.44, .48), (.49, .10), (.54, .02), (.90, -.06), (1.00, -.03), (1.01, .0), (.90, -.01), (.56, .10), (0, .06)], "felt", (0, .53, -.08), (5, 0, 0)); lathe([(.505, .05), (.535, .05), (.515, .20), (.49, .20)], "red", (0, .53, -.08), (5, 0, 0))
    return (6, -42, 0)
@thing
def grave():
    # where a soldier fell: the sword in the earth, the helmet on it
    blob([((0, -1.02, 0), (.78, .20, .46)), ((.30, -.98, .10), (.40, .20, .34)), ((-.34, -1.0, .06), (.36, .17, .32))], "earth", .035, 5, .09)
    random.seed(5)
    for i in range(9): a = random.uniform(0, TAU_); r = random.uniform(.45, .78); sph((r * math.cos(a), -.96 + random.uniform(0, .04), abs(.5 * r * math.sin(a)) + .1), random.uniform(.04, .08), "rock", (1.2, .8, 1))
    for x, z, h, l in ((-.58, .22, .26, -.10), (-.50, .28, .34, .03), (-.42, .24, .24, .12), (.60, .20, .30, .10), (.52, .28, .22, -.04)): tube([(x, -1.0, z), (x + l * .4, -1.0 + h * .6, z), (x + l, -1.0 + h, z)], .030, "green", [1, .8, .15])
    ext([(-.135, 0), (.135, 0), (.115, -1.1), (-.115, -1.1)], .10, "steel", (0, .06, 0), .035); box((0, -.46, .045), (.04, 1.0, .03), "iron", .008)
    tube([(-.66, .00, 0), (-.30, .07, 0), (0, .06, 0), (.30, .07, 0), (.66, .00, 0)], .090, "gold", [1.3, .9, 1.15, .9, 1.3]); cyl((0, .34, 0), .08, .50, "leather", bev=.01)
    g = [lathe([(0, .62), (.10, .60), (.30, .48), (.44, .26), (.50, 0), (.52, -.14), (.47, -.14), (.42, .0), (.34, .22), (0, .48)], "steel", scale=(1, 1, 1.1)), torus((0, -.10, 0), .515, .050, "gold", (90, 0, 0)), sph((0, .64, 0), .065, "gold")]; g[1].scale = (1, 1.1, 1)
    g += [tube([(.50 * math.cos(t) * math.cos(a), .60 * math.sin(t) + .01, .55 * math.cos(t) * math.sin(a)) for t in [math.pi / 2 * k / 6 for k in range(7)]], .026, "gold") for a in [math.pi / 4 + math.pi / 2 * i for i in range(4)]]
    g += [ext([(-.055, .0), (.055, 0), (.075, -.40), (0, -.46), (-.075, -.40)], .05, "steel", (0, -.08, .56), .015)]
    group(g, (.06, .56, 0), (-4, 0, -17), .86); return (8, -20, 0)
TAU_ = 2 * math.pi
@thing
def infamy():
    # a treaty run through with a dagger
    def leaf(u, v): x = -.74 + 1.48 * u; y = .60 - 1.16 * v; return (x, y, .07 * math.sin(x * 3.0 + 1.2) + .10 * (abs(y) ** 2) - .05 * max(0, .4 - math.hypot(x, y)) * 2)
    o = sheet(leaf, "paper", 40, 40, .03); rip = ext([(-.10, 1.1), (.13, 1.1), (.05, .62), (.12, .50), (-.01, .36), (.05, .20), (-.05, .36), (-.06, .52), (-.14, .64)], 1.2, "paper", bev=.001); cut(o, _solid(rip), True)
    for i, (x0, x1) in enumerate(((-.58, -.16), (.18, .60), (-.58, -.12), (.14, .52), (-.58, -.20), (-.58, -.10))):
        y = (.36, .36, .18, .18, .00, -.18)[i]; sheet(lambda u, v: (x0 + (x1 - x0) * u, y + .045 * v, leaf((x0 + (x1 - x0) * u + .74) / 1.48, (.60 - y) / 1.16)[2] + .026), "leather", 12, 1, .010)
    lathe([(0, .10), (.17, .10), (.20, .13), (.26, .10), (.27, 0), (0, 0)], "wax", (-.46, -.40, .08), (90, 0, 0)); ext(star(5, .11, .05), .03, "wax", (-.46, -.40, .20), .008)
    g = [ext([(-.14, 0), (.14, 0), (.115, -1.10), (0, -1.55), (-.115, -1.10)], .10, "steel", (0, 0, 0), .045), box((0, -.50, .045), (.035, .90, .03), "iron", .008), tube([(-.36, -.07, 0), (-.18, .02, 0), (0, .03, 0), (.18, .02, 0), (.36, -.07, 0)], .075, "gold", [1.3, .9, 1.15, .9, 1.3]), cyl((0, .28, 0), .080, .44, "black", bev=.02), sph((0, .58, 0), .135, "gold"), sph((0, .58, .11), .060, "ruby")] + [torus((0, .14 + .13 * i, 0), .080, .018, "gold", (90, 0, 0)) for i in range(3)]
    group(g, (-.02, .44, .36), (30, 0, 28), 1.22); return (2, -14, 4)
def _solid(o):
    """a curve turned into a mesh, so that it can cut"""
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); n = _addm(me, "paper"); n.location, n.rotation_euler, n.scale = o.location, o.rotation_euler, o.scale; PARTS.remove(o); bpy.data.objects.remove(o); return n
@thing
def torch():
    from sculpt import Clay
    g = [lathe([(0, -.86), (.11, -.86), (.13, -.80), (.10, -.62), (.14, .0), (.12, .06), (0, .06)], "wood"), lathe([(.13, -.06), (.17, -.04), (.25, .16), (.27, .18), (.27, .24), (.23, .24), (.12, .0)], "iron"), torus((0, .20, 0), .262, .036, "gold", (90, 0, 0)), torus((0, -.10, 0), .135, .036, "gold", (90, 0, 0)), lathe([(0, .34), (.14, .32), (.22, .20), (.18, .06), (0, .04)], "earth")]
    g += [torus((0, -.24 - .085 * i, 0), .130 - .006 * i, .024, "leather", (90, 0, 0)) for i in range(5)]
    def fire(m, pts, vox):
        c = Clay()
        for P, R, k in pts: c.path(P, R, k=k)
        c.mesh(m, vox)
    fire("flame", [([(0, .30, 0), (-.03, .62, 0), (.06, 1.0, 0), (-.05, 1.36, 0), (.05, 1.62, 0)], [.25, .36, .27, .13, .012], .1), ([(-.16, .40, .05), (-.34, .72, .04), (-.30, .98, 0), (-.40, 1.20, 0)], [.18, .15, .09, .01], .08), ([(.16, .40, .02), (.34, .66, .02), (.34, .94, 0), (.44, 1.14, 0)], [.18, .16, .09, .01], .08)], .018)
    fire("flame2", [([(0, .32, .17), (-.03, .58, .20), (.05, .86, .16), (-.02, 1.12, .10), (.02, 1.26, .07)], [.17, .22, .16, .08, .01], .08), ([(-.10, .42, .18), (-.20, .66, .17), (-.20, .86, .10)], [.11, .09, .01], .06), ([(.12, .42, .18), (.22, .60, .17), (.24, .80, .10)], [.11, .09, .01], .06)], .016)
    fire("flame3", [([(0, .34, .30), (0, .52, .34), (.03, .70, .29), (0, .88, .22)], [.10, .125, .08, .01], .05)], .014)
    group(list(PARTS), rot=(0, 0, 14)); return (0, 0, 0)
def cut_(o, t): return cut(o, t, True)
@thing
def warning():
    ext([(-1, -.8), (1, -.8), (0, .95)], .20, "gold", bev=.09); ext([(-.72, -.64), (.72, -.64), (0, .62)], .10, "red", (0, 0, .10), .03); ext([(-.10, .34), (.10, .34), (.05, -.16), (-.05, -.16)], .12, "bone", (0, 0, .15), .03); sph((0, -.38, .16), .10, "bone"); return (0, -14, 0)

# ---------------------------------------------------------------- states and laws
@thing
def crown():
    n = 8; lathe([(.72, -.52), (.78, -.50), (.78, -.40), (.74, -.38), (.74, -.18), (.78, -.16), (.78, -.08), (.72, -.06)], "gold"); lathe([(0, .52), (.34, .46), (.58, .26), (.68, 0), (.70, -.4), (0, -.4)], "red")
    for i in range(n):
        a = 360 * i / n + 22.5; x, z = .75 * math.cos(math.radians(a)), .75 * math.sin(math.radians(a))
        g = ext([(-.17, 0), (.17, 0), (.12, .20), (.20, .34), (0, .58), (-.20, .34), (-.12, .20)], .07, "gold", (0, 0, 0), .025); put(g, (x, -.10, z), (0, 90 - a, 0)); sph((x * 1.02, .50, z * 1.02), .075, "gold"); sph((x * 1.05, -.28, z * 1.05), .085, ("ruby", "sapphire")[i % 2])
    for i in range(4): a = 45 * i + 22.5; tube([(.74 * math.cos(math.radians(a)) * math.cos(t), .06 + .62 * math.sin(t), .74 * math.sin(math.radians(a)) * math.cos(t)) for t in [math.pi * k / 8 for k in range(9)]], .045, "gold")
    sph((0, .78, 0), .13, "gold"); box((0, 1.0, 0), (.07, .26, .07), "gold", .02); box((0, 1.02, 0), (.22, .07, .07), "gold", .02); return (14, 0, 0)
@thing
def pact(): torus((-.36, 0, 0), .56, .14, "gold", (0, 24, 0)); torus((.36, 0, 0), .56, .14, "steel", (0, -30, 0)); return (-12, 0, 18)

# ---------------------------------------------------------------- works
@thing
def build():
    g = [cyl((0, -.30, 0), .085, 1.7, "wood", bev=.03), box((0, .56, 0), (.86, .40, .40), "steel", .07), cyl((-.47, .56, 0), .235, .16, "steel", "X", .04), box((0, .56, 0), (.26, .46, .46), "iron", .03), torus((0, -1.02, 0), .085, .035, "gold", (90, 0, 0))]; group(g, rot=(0, -24, -34)); return (4, 0, 0)
@thing
def settings():
    o = []
    for i in range(20):
        a = 360 / 10 * (i // 2) + (0, 0)[i % 2]
    pts = []
    for i in range(10):
        for d, r in ((-13, .74), (-9, .98), (9, .98), (13, .74)): a = math.radians(36 * i + d); pts.append((r * math.cos(a), r * math.sin(a)))
    ext([pts, circ(.34)], .30, "steel", bev=.05); lathe([(.34, .20), (.52, .20), (.55, .16), (.55, 0), (.34, 0)], "gold", rot=(90, 0, 0)); return (8, -22, 0)
@thing
def farm():
    random.seed(2)
    for i in range(9):
        a = -32 + 8 * i; x = math.sin(math.radians(a)); z = -.05 + .1 * (i % 2); top = Vector((x * 1.05, .22 + .30 * math.cos(math.radians(a * 1.6)), z))
        tube([(-x * .42, -1.0, z), (0, -.35, z), tuple(top)], .028, "straw"); d = Vector((x * .9, 1, 0)).normalized()
        for k in range(5):
            for s in (-1, 1): p = top + d * (.10 * k) + Vector((s * .065, 0, 0)); sph(tuple(p), .062, "straw", (.75, 1.5, .8), (0, 0, -a * .8 - s * 24))
    torus((0, -.36, 0), .16, .055, "red", (90, 0, 0)); return (0, -8, 0)
@thing
def market():
    box((0, -.80, .0), (1.7, .16, .9), "wood", .02); box((0, -.48, .28), (1.56, .44, .30), "wood", .03)
    for x in (-.76, .76): cyl((x, -.05, .40), .05, 1.5, "wood", bev=.01); cyl((x, .05, -.40), .05, 1.7, "wood", bev=.01)
    n = 7
    for i in range(n):
        x0 = -1.0 + 2.0 * i / n; m = "red" if i % 2 == 0 else "cloth"; w = 2.0 / n
        sheet(lambda u, v: (x0 + w * u, .92 - .42 * v - .03 * math.sin(math.pi * u), -.5 + 1.15 * v), m, 6, 8, .04); sheet(lambda u, v: (x0 + w * u, .51 - .24 * v * math.sin(math.pi * min(max(u, .12), .88)) ** .5, .66), m, 10, 6, .035)
    for x, m in ((-.5, "gold"), (-.24, "red"), (.02, "green"), (.3, "straw"), (.54, "gold")): sph((x, -.18, .28), .125, m)
    return (14, -18, 0)
@thing
def supply():
    _barrel(-.40, 0); box((.46, -.42, .1), (.84, .80, .8), "wood", .03)
    for y in (-.78, -.06): box((.46, y, .52), (.90, .10, .07), "iron", .01)
    group([box((0, 0, 0), (1.02, .09, .05), "wood", .01)], (.46, -.42, .53), (0, 0, 40)); return (16, -16, 0)
def _barrel(x, z, m="wood"):
    lathe([(0, -.84), (.36, -.84), (.44, -.55), (.48, -.1), (.44, .35), (.36, .64), (.33, .64), (.33, .58), (0, .58)], m, (x, 0, z))
    for y, r in ((-.70, .405), (-.34, .472), (.14, .472), (.50, .405)): lathe([(r, -.05), (r + .025, -.045), (r + .025, .045), (r, .05)], "iron", (x, y, z))
@thing
def trade():
    # a merchant's chest, open, with gold
    box((0, -.46, 0), (1.6, .74, .98), "wood", .03); [box((x, -.46, .0), (.13, .78, 1.03), "gold", .02) for x in (-.66, .66)]; box((0, -.14, .0), (1.66, .10, 1.04), "gold", .02); box((0, -.30, .53), (.26, .34, .08), "gold", .03)
    g = [ext([pol(.54, a)[:2] for a in range(0, 181, 12)], 1.6, "wood", (0, 0, 0), .02, (0, 90, 0))]; g += [ext([pol(.575, a)[:2] for a in range(0, 181, 12)], .13, "gold", (x, 0, 0), .02, (0, 90, 0)) for x in (-.66, .66)]; group(g, (0, .22, -.56), (-62, 0, 0)); random.seed(5)
    for i in range(34): x, z = random.uniform(-.62, .62), random.uniform(-.36, .36); lathe([(0, 0), (.15, 0), (.165, .02), (.15, .045), (0, .045)], "gold", (x, -.10 + .24 * (1 - (x / .7) ** 2) * (1 - (z / .5) ** 2) + random.uniform(-.02, .03), z), (random.uniform(-35, 35), 0, random.uniform(-35, 35)))
    return (24, -24, 0)
@thing
def routes():
    lathe([(.80, -.10), (.98, -.10), (.98, .10), (.80, .10), (.80, -.10)], "wood", rot=(90, 0, 0)); lathe([(.97, -.11), (1.02, -.10), (1.02, .10), (.97, .11)], "iron", rot=(90, 0, 0))
    for i in range(8): group([cyl((0, .50, 0), .055, .66, "wood", bev=.01, r2=.075)], rot=(0, 0, 45 * i))
    lathe([(0, .20), (.10, .20), (.14, .16), (.24, .13), (.26, .05), (.26, -.12), (0, -.12)], "iron", rot=(90, 0, 0)); sph((0, 0, .20), .09, "gold"); return (6, -26, 0)

# ---------------------------------------------------------------- knowledge, time, the rest
@thing
def spy():
    for x, r, l, m in ((-.60, .30, .74, "leather"), (.06, .235, .66, "brass"), (.62, .18, .56, "brass")):
        cyl((x, 0, 0), r, l, m, "X", .02); [lathe([(r - .02, -.05), (r + .045, -.045), (r + .045, .045), (r - .02, .05)], "gold", (x + s * (l / 2 - .03), 0, 0), (0, 0, 90)) for s in (-1, 1)]
    cyl((-.96, 0, 0), .25, .06, "glass", "X", .02); return (0, 30, 28)
@thing
def terrain():
    def peak(x, z, r, h, m="rock", s=1):
        from mathutils import noise as N
        def f(a, t): k = 1 + .20 * N.noise(Vector((math.cos(a) * 2 + s, math.sin(a) * 2, t * 3 + s))); return (x + r * (1 - t) ** .9 * k * math.cos(a), -.8 + h * t, z + r * (1 - t) ** .9 * k * math.sin(a))
        sheet(lambda u, v: f(u * 2 * math.pi, v), m, 40, 24, .02); sheet(lambda u, v: (lambda t: tuple(Vector(f(u * 2 * math.pi, t)) + Vector((0, .02, 0)) + Vector((f(u * 2 * math.pi, t)[0] - x, 0, f(u * 2 * math.pi, t)[2] - z)) * .05))(.52 + .10 * math.sin(u * 2 * math.pi * 5 + s) + v * (.48 - .10 * math.sin(u * 2 * math.pi * 5 + s))), "snow", 40, 12, .03)
    peak(-.12, -.2, .92, 1.75, s=1.3); peak(.62, .1, .58, 1.05, s=4.1); peak(-.74, .2, .50, .86, s=7.7); lathe([(0, -.80), (1.2, -.80), (1.24, -.86), (1.1, -.96), (0, -.96)], "green", scale=(1, 1, .75)); return (14, 0, 0)
@thing
def happy():
    # a laurel wreath: the content of the people
    random.seed(6)
    for s in (-1, 1):
        tube([(s * .10, -.86, 0), (s * .60, -.58, 0), (s * .80, 0, 0), (s * .62, .56, 0), (s * .30, .84, 0)], .035, "gold")
        for i in range(9):
            a = -78 + 17.5 * i; R = .80; x, y = R * math.cos(math.radians(a)), R * math.sin(math.radians(a))
            for t in (-1, 1): put(sheet(lambda u, v: (u * .42, (v - .5) * .24 * math.sin(math.pi * u ** .8), .06 * math.sin(math.pi * u) - 1.2 * ((v - .5) * .24) ** 2 * 6), "gold", 14, 6, .03), (s * x, y, .03 * t), (0, 0, (a + 90 + t * 34) if s > 0 else 180 - (a + 90 + t * 34)))
    sheet(lambda u, v: (-.26 + .52 * u, -.80 - .13 * v, .13 + .04 * math.sin(3.1 * u)), "red", 10, 4, .05); return (0, 0, 0)

# ---------------------------------------------------------------- remade in round 17: one clear silhouette each, no two alike, nothing thinner than a 24 px picture can show
def _round(p, n=6):
    """a turned outline through the points p, rounded (Catmull-Rom)"""
    q = [p[0]] + list(p) + [p[-1]]; out = []
    for i in range(1, len(q) - 2):
        for j in range(n): t = j / n; out.append(tuple(.5 * (2 * q[i][a] + (q[i + 1][a] - q[i - 1][a]) * t + (2 * q[i - 1][a] - 5 * q[i][a] + 4 * q[i + 1][a] - q[i + 2][a]) * t * t + (3 * q[i][a] - q[i - 1][a] - 3 * q[i + 1][a] + q[i + 2][a]) * t ** 3) for a in (0, 1)))
    return [(max(0, x), y) for x, y in out] + [p[-1]]
def _profile(k, m, c, d=.10):
    """a laurelled head looking left, as a coin shows it"""
    p = [(-.10, .58), (-.26, .46), (-.33, .28), (-.34, .16), (-.46, -.06), (-.36, -.10), (-.38, -.20), (-.33, -.25), (-.34, -.36), (-.24, -.42), (-.08, -.40), (-.06, -.62), (.30, -.62), (.24, -.34), (.34, -.10), (.38, .16), (.32, .40), (.14, .56)]
    g = [ext([(x * k, y * k) for x, y in p], d, m, c, .025)]
    for i in range(6):
        a = math.radians(160 - 30 * i); g.append(sph((c[0] + (.36 * math.cos(a) + .02) * k, c[1] + (.30 * math.sin(a) + .24) * k, c[2] + d * .5), .085 * k, m, (1.5, .7, .5), (0, 0, math.degrees(a) + 60)))
    return g
def _struck(c=(0, 0, 0), rot=(0, 0, 0), r=.8, m="gold", head=True):
    p = [lathe([(0, .05), (r * .80, .05), (r * .83, .11), (r * .96, .11), (r, .06), (r, -.06), (r * .96, -.10), (0, -.10)], m, rot=(90, 0, 0))]
    if head: p += _profile(r * 1.02, m, (.02 * r, -.03, .07))
    return group(p, c, rot)
@thing
def coin(): _struck((.36, .24, -.34), (0, -20, 0), .76, "brass"); _struck((-.14, -.10, .12), (-6, 16, 0), .94); return (0, 0, 0)

def _purse(x=0, k=1.0, m="leather"):
    o = [blob([((0, -.34, 0), (.74, .48, .58)), ((0, .0, 0), (.56, .42, .44)), ((0, .30, 0), (.30, .30, .26))], m, .035, 8, .02), lathe([(.18, .46), (.20, .56), (.34, .74), (.44, .84), (.36, .86), (.16, .72), (0, .70)], m, scale=(1, 1, .8))]
    for i in range(9): a = math.radians(40 * i); o.append(tube([(.20 * math.cos(a), .54, .17 * math.sin(a)), (.30 * math.cos(a), .68, .24 * math.sin(a)), (.43 * math.cos(a), .86, .34 * math.sin(a))], .035, m, [.6, 1, .8]))
    o += [torus((0, .50, 0), .25, .05, "gold", (90, 0, 0)), torus((0, .42, 0), .27, .04, "gold", (90, 0, 0))]
    return group(o, (x, 0, 0), k=k)
@thing
def tax(): _purse(); _struck((.58, -.50, .58), (-10, 14, 0), .42); _stack(-.50, .52, 3, .30, y0=-.90); _stack(.02, .78, 2, .30, y0=-.90); return (8, -10, 0)
@thing
def hire():
    # a sword that money buys
    e = _sword(-40, -.5); e.location = (-.62, -.42, -.5); e.scale = (1.12, 1.12, 1.12); g = _purse(-.02, .74); g.location = (.02, -.26, 0); _struck((.60, -.62, .50), (-10, 10, 0), .36); return (4, -4, 0)
@thing
def muster():
    # the horn that calls the army
    pts = [(.98, .62, 0), (.66, .06, 0), (.10, -.36, 0), (-.46, -.30, 0), (-.80, .12, 0), (-.86, .46, 0)]
    tube(pts, .34, "bone", [1.18, .90, .68, .50, .34, .24])
    lathe([(.30, .10), (.41, .10), (.46, .0), (.43, -.12), (.33, -.10), (.28, .0), (.30, .10)], "gold", (1.0, .66, 0), (0, 0, -28)); sph((.985, .63, 0), .33, "black", (1, .25, 1), (0, 0, -28))
    for x, y, r, a in ((.40, -.17, .275, -52), (-.19, -.37, .205, -88), (-.74, .00, .135, 64)): lathe([(r - .02, -.07), (r + .035, -.06), (r + .045, 0), (r + .035, .06), (r - .02, .07)], "gold", (x, y, 0), (0, 0, a))
    lathe([(.05, -.04), (.11, -.04), (.12, .06), (.07, .12), (0, .12)], "gold", (-.86, .50, 0)); tube([(.40, -.02, .22), (.20, .44, .2), (-.26, .46, .18), (-.68, .08, .12)], .035, "red"); return (6, -10, 0)
@thing
def flag():
    _pole(1.95, -.84, tip="gold"); cyl((-.84, -1.0, 0), .085, .12, "gold", bev=.03)
    wave = lambda u: .20 * math.sin(u * 7.2 + .3) * (.25 + .9 * u)
    def cloth(u0, u1, v0, v1, d): return lambda u, v: (lambda U, V: (-.80 + U * 1.78 - .30 * (1 - abs(V - .5) * 2) * max(0, (U - .62) / .38) ** 1.0, .86 - 1.16 * V - .16 * U - .05 * math.sin(U * 7.2), wave(U) + d))(u0 + (u1 - u0) * u, v0 + (v1 - v0) * v)
    sheet(cloth(0, 1, 0, 1, 0), "bone", 60, 30, .04); sheet(cloth(.10, .99, .36, .64, .012), "blue", 60, 10, .045); sheet(cloth(.0, .99, 0, .10, .006), "gold", 60, 4, .055); sheet(cloth(.0, .99, .90, 1, .006), "gold", 60, 4, .055); sheet(cloth(0, .10, 0, 1, .006), "gold", 6, 20, .055)
    lathe([(.16, .03), (.20, .05), (.25, .05), (.28, .02), (.28, 0), (.14, 0)], "gold", (-.28, .16, .22), (90, 0, 0)); sph((-.28, .16, .22), .10, "gold", (1, 1, .5)); return (0, -8, 0)
@thing
def spread():
    # three standards planted over a stretch of land
    for x, h, m, z in ((-.62, 1.42, "bone", .10), (.02, 1.80, "red", -.14), (.62, 1.30, "gold", .22)):
        cyl((x, -.86 + h / 2, z), .052, h, "wood", bev=.01); lathe([(0, .28), (.03, .24), (.10, .08), (.04, 0), (0, -.02)], "gold", (x, -.86 + h, z), scale=(1, 1, .5))
        sheet(lambda u, v: (x + .03 + .56 * u, -.92 + h - .10 * u - .46 * v * (1 - .80 * u), z + .06 * math.sin(u * 6)), m, 20, 10, .045)
    lathe([(0, .0), (.80, -.02), (1.02, -.08), (1.06, -.16), (.94, -.24), (0, -.24)], "green", (.04, -.78, 0), scale=(1, 1, .62)); return (14, -6, 0)
def _crownsign(k, m, c, d=.06): return ext([(x * k, y * k) for x, y in ((-.9, -.6), (.9, -.6), (1.0, .55), (.48, .02), (0, .8), (-.48, .02), (-1.0, .55))], d, m, c, .015)
@thing
def envoys():
    box((0, 0, 0), (1.9, 1.28, .14), "paper", .03); ext([(-.93, -.62), (.93, -.62), (.10, .06), (-.10, .06)], .04, "paper", (0, 0, .08), .015); ext([(-.94, .62), (.94, .62), (.12, -.16), (-.12, -.16)], .07, "paper", (0, 0, .11), .025)
    lathe([(0, .13), (.24, .13), (.27, .18), (.34, .17), (.39, .08), (.37, 0), (0, 0)], "wax", (0, -.10, .12), (90, 0, 0)); _crownsign(.17, "wax", (0, -.10, .28)); return (-16, 18, -6)
@thing
def council():
    for i, w in enumerate((2.0, 1.84)): box((0, -.88 + i * .13, 0), (w, .13, 1.1 - i * .12), "marble", .02)
    for i in range(4):
        x = -.69 + .46 * i; lathe([(0, 0), (.15, 0), (.15, .05), (.13, .08), (.115, .5), (.10, .92), (0, .92)], "marble", (x, -.66, .34)); box((x, -.67, .34), (.33, .07, .33), "marble", .015); box((x, .30, .34), (.33, .08, .33), "gold", .015)
    box((0, -.2, -.1), (1.5, 1.0, .5), "dark", .01); box((0, .41, 0), (1.88, .16, 1.0), "marble", .02); ext([(-1.04, 0), (1.04, 0), (0, .58)], 1.06, "gold", (0, .49, 0), .03); ext([(-.68, .08), (.68, .08), (0, .45)], .06, "red", (0, .50, .53), .01); lathe([(0, .04), (.08, .04), (.11, 0), (0, 0)], "gold", (0, .70, .56), (90, 0, 0)); return (12, -20, 0)
@thing
def annals():
    top = lambda t: .30 * math.sin(min(t * 2.2, 1) * math.pi * .5) * (1 - .45 * t) + .10                                       # the swell of an open page
    for s in (-1, 1):
        box((s * .54, 0, -.07), (1.10, 1.50, .07), "leather", .025)
        for k in range(5): sheet(lambda u, v: (s * (.02 + u * (.98 - .012 * k)), -.67 + 1.34 * v, top(u) * (1 - .17 * k) - .01 * k), "paper", 28, 6, .035)
        for i in range(6):
            a, w = (.20, .66) if not (s < 0 and i < 2) else (.52, .34); w = .36 if i == 5 else w
            sheet(lambda u, v: (s * (a + u * w) if s > 0 else -(.86 - (a - .20) - u * w), .46 - i * .18 + .05 * v, top(a + u * w if s > 0 else .86 - (a - .20) - u * w) + .026), "dark", 14, 1, .008)
        for x, y in ((1.02, .70), (1.02, -.70)): box((s * x, y, -.05), (.16, .16, .10), "gold", .02)
    sheet(lambda u, v: (-.84 + .25 * u, .30 + .24 * v, top(.84 - .25 * u) + .03), "red", 8, 4, .01)
    sheet(lambda u, v: (-.06 + .12 * v, .72 - 1.72 * u, .13 + .22 * math.sin(min(u * 1.2, 1) * math.pi) * .2 - (.18 if u > .9 else 0)), "red", 24, 2, .03); return (-38, 0, 0)
@thing
def goals():
    lathe([(0, -1.0), (.54, -1.0), (.54, -.80), (.44, -.76), (.36, -.70), (.13, -.60), (.10, -.42), (.18, -.35), (.10, -.28), (.14, -.20), (.44, -.02), (.62, .30), (.66, .80), (.72, .87), (.64, .90), (.58, .80), (.54, .34), (.3, .06), (0, 0)], "gold")
    for s in (-1, 1): tube([(s * .60, .66, 0), (s * .98, .72, 0), (s * 1.02, .32, 0), (s * .74, .04, 0), (s * .48, .04, 0)], .075, "gold")
    for s in (-1, 1):
        for i in range(5): a = math.radians(-70 + 32 * i); x, y = .25 * math.cos(a), .25 * math.sin(a); sph((s * x, .40 + y, .615 - .10 * x - .02 * i), .085, "gold", (1.3, .55, .45), (0, 0, s * (math.degrees(a) + 62)))
    lathe([(.545, -.96), (.565, -.94), (.565, -.85), (.545, -.83)], "red"); lathe([(.668, .66), (.69, .67), (.70, .76), (.68, .77)], "red"); return (10, 0, 0)

def _sword(rot, z=0, m="gold"):
    g = [ext([(-.125, 0), (.125, 0), (.11, 1.34), (0, 1.66), (-.11, 1.34)], .11, "steel", (0, 0, 0), .05), box((0, .58, .05), (.045, 1.0, .03), "iron", .008)]
    g += [tube([(-.42, .05, 0), (-.20, -.02, 0), (0, 0, 0), (.20, -.02, 0), (.42, .05, 0)], .078, m, [1.25, .9, 1.15, .9, 1.25]), cyl((0, -.26, 0), .075, .42, "leather", bev=.01), sph((0, -.54, 0), .135, m, (1, 1, .8))]
    g += [torus((0, -.13 - .12 * i, 0), .075, .018, m, (90, 0, 0)) for i in range(3)]
    return group(g, (0, 0, z), (0, 0, rot))
@thing
def wars(): e = _sword(42, .09); e.location = (.56, -.60, .09); f = _sword(-42, -.09); f.location = (-.56, -.60, -.09); return (0, 0, 0)
@thing
def attack(): e = _sword(-42); e.location = (-.5, -.5, 0); return (0, 10, 0)

@thing
def terms():
    lathe([(0, -1.0), (.50, -1.0), (.50, -.88), (.34, -.80), (.14, -.72), (.09, -.5), (.13, -.1), (.08, .3), (.08, .66), (.14, .74), (.10, .86), (0, .98)], "gold"); tube([(-.86, .50, 0), (-.4, .68, 0), (0, .62, 0), (.4, .68, 0), (.86, .50, 0)], .075, "gold", [.8, 1, 1.4, 1, .8]); sph((0, .64, .04), .15, "gold"); sph((0, .64, .17), .07, "ruby")
    for s in (-1, 1):
        x = s * .86; sph((x, .50, 0), .10, "gold")
        for a in (30, 150, 270): tube([(x, .48, 0), (x + .38 * math.cos(math.radians(a)), -.22, .38 * math.sin(math.radians(a)))], .026, "brass", straight=True)
        lathe([(0, -.50), (.20, -.46), (.36, -.33), (.43, -.22), (.46, -.19), (.40, -.20), (.30, -.30), (0, -.38)], "gold", (x, 0, 0))
    return (14, -10, 0)
@thing
def peace():
    # an olive branch: broad leaves in pairs, three fruits
    spine = [(-.78, -.84), (-.46, -.50), (-.14, -.12), (.18, .24), (.50, .58)]; tube([(x, y, 0) for x, y in spine] + [(.70, .78, 0)], .06, "wood", [1.3, 1.1, .9, .8, .6, .4])
    def leaf(x, y, a, l, w, z): put(sheet(lambda u, v: (u * l, (v - .5) * w * math.sin(math.pi * min(u * .96 + .02, 1) ** .75), .12 * math.sin(math.pi * u) + .5 * abs(v - .5) * w), "green", 20, 10, .03), (x, y, z), (0, -12, a)); put(tube([(.03, 0, 0), (l * .5, 0, .125), (l * .94, 0, .02)], .014, "straw"), (x, y, z + .012), (0, -12, a))
    for i, (x, y) in enumerate(spine[1:]):
        for s in (-1, 1): leaf(x, y, 47 + s * (50 - 4 * i), .78 - .07 * i, .36 - .03 * i, .05 + .03 * s)
    leaf(-.70, -.74, 100, .56, .28, .02); leaf(.66, .74, 47, .46, .26, .05)
    for x, y in ((-.28, -.50), (.06, -.16), (-.06, .22)): sph((x, y, .22), .135, "dark", (.85, 1.15, .85), (0, 0, 40)); sph((x - .03, y + .05, .32), .03, "bone")
    return (0, 0, 0)
@thing
def release():
    # a chain that has been struck apart
    def link(x, y, a, z, open_=False):
        pts = [(-.40, 0), (-.34, .17), (-.14, .24), (.14, .24), (.34, .17), (.40, 0), (.34, -.17), (.14, -.24), (-.14, -.24), (-.34, -.17)]
        return put(tube([(p[0], p[1], 0) for p in pts], .095, "steel", cyclic=True), (x, y, z), (0, 0, 0)) if not open_ else None
    def half(s): return tube([(s * .16, .30, .0), (s * .30, .27, 0), (s * .52, .18, 0), (s * .58, 0, 0), (s * .52, -.18, 0), (s * .30, -.27, 0), (s * .12, -.24, 0)], .105, "steel", [.7, 1, 1, 1, 1, 1, .6])
    for s in (-1, 1):
        g = [half(s)]; l = link(0, 0, 0, 0); l.location = (s * .86, 0, 0); l.rotation_euler = (math.radians(74), 0, 0); m = link(0, 0, 0, 0); m.location = (s * 1.34, 0, 0); g += [l, m]; group(g, (s * .16, s * .12, 0), (0, 0, s * 10 + 0))
    for a, r in ((90, .46), (55, .34), (125, .34), (270, .42), (235, .30), (305, .30)): put(ext([(-.045, 0), (.045, 0), (0, r * .7)], .05, "gold", bev=.012), (.20 * math.cos(math.radians(a)), .30 * math.sin(math.radians(a)) + .02, .1), (0, 0, a - 90))
    return (0, 0, 28)

@thing
def workshop():
    lathe([(0, -.1), (.56, -.1), (.60, -.14), (.62, -.52), (.56, -.56), (0, -.56)], "wood", (0, -.50, 0)); lathe([(.61, -.05), (.645, -.04), (.645, .04), (.61, .05)], "iron", (0, -.84, 0))
    ext([(-1.05, .30), (-.60, .06), (-.30, -.04), (-.24, -.30), (-.44, -.44), (-.44, -.58), (.44, -.58), (.44, -.44), (.24, -.30), (.30, -.02), (.72, .02), (.72, .34), (-1.05, .34)], .50, "steel", (0, 0, 0), .05)
    group([cyl((.50, 0, 0), .07, 1.16, "wood", "X", .02), box((-.10, 0, 0), (.34, .62, .36), "iron", .05), box((-.10, -.30, 0), (.38, .08, .40), "steel", .02), sph((1.08, 0, 0), .09, "gold")], (-.10, .68, .06), (0, -14, 24)); return (12, -18, 0)
def _courses(r0, r1, y0, y1, n):
    """the side of a round wall, course upon course"""
    p = []
    for i in range(n): a = i / n; b = (i + 1) / n; ra = r0 + (r1 - r0) * a; rb = r0 + (r1 - r0) * b; p += [(ra - .022, y0 + (y1 - y0) * a), (ra, y0 + (y1 - y0) * a + .022), (rb, y0 + (y1 - y0) * b - .012)]
    return p
def _tower(x=0, z=0, r=.42, h=1.5, m="stone", y0=-.95, roof=None, n=6):
    random.seed(int(x * 10) + 3); lathe([(0, 0), (r * 1.20, 0), (r * 1.18, .12)] + _courses(r * 1.05, r * .96, .14, h - .22, n) + [(r * 1.20, h - .06), (r * 1.22, h + .1), (0, h + .1)], m, (x, y0, z))
    for i in range(n * 3): a = math.radians(random.uniform(20, 160)); k = random.randrange(n); y = .14 + (h - .36) * (k + .5) / n; rr = r * (1.05 - .09 * (k + .5) / n); box((x + rr * math.cos(a), y0 + y, z + rr * math.sin(a)), (r * .30, (h - .36) / n * .74, .05), m, .012, (0, 90 - math.degrees(a), 0))
    if roof: lathe([(0, 1.0), (.03, .95), (r * 1.50, .02), (r * 1.50, -.05), (0, -.05)], roof, (x, y0 + h + .1, z)); sph((x, y0 + h + 1.12, z), .07, "gold")
    else:
        for i in range(8): a = math.radians(45 * i + 22.5); box((x + r * 1.06 * math.cos(a), y0 + h + .19, z + r * 1.06 * math.sin(a)), (r * .30, .24, r * .46), m, .02, (0, -math.degrees(a), 0))
    box((x, y0 + h * .62, z + r * .96), (.10, .30, .12), "black", .02)
@thing
def fortify(): _tower(0, 0, .60, 1.45); ext([(-.19, 0), (.19, 0), (.19, .36), (0, .54), (-.19, .36)], .10, "wood", (0, -.94, .70), .02); return (16, -14, 0)
@thing
def fortress():
    box((0, -.50, 0), (1.3, .90, .5), "stone", .03)
    for j in range(4):
        for i in range(5): box((-.54 + .27 * i + (.13 if j % 2 else 0), -.80 + .21 * j, .245), (.245, .18, .05), "stone", .012)
    for i in range(4): box((-.42 + .28 * i, .03, .16), (.17, .20, .18), "stone", .015)
    _tower(-.72, .1, .34, 1.30, n=5); _tower(.72, .1, .34, 1.30, n=5); ext([(-.24, 0), (.24, 0), (.24, .32), (0, .54), (-.24, .32)], .1, "wood", (0, -.95, .30), .02); cyl((0, .36, -.1), .035, 1.0, "wood", bev=.005); sph((0, .88, -.1), .055, "gold"); sheet(lambda u, v: (.02 + .56 * u, .82 - .34 * v * (1 - .3 * u) - .05 * u, -.1 + .05 * math.sin(6 * u)), "red", 14, 6, .03); return (14, -14, 0)
@thing
def watchtower():
    # a beacon: stone below, a timber gallery, a fire under the roof
    lathe([(0, 0), (.50, 0), (.48, .10)] + _courses(.42, .34, .12, 1.00, 5) + [(0, 1.0)], "stone", (0, -1.05, 0)); cyl((0, .02, 0), .54, .12, "wood", bev=.02)
    for i in range(8):
        a = math.radians(45 * i + 22.5); x, z = .47 * math.cos(a), .47 * math.sin(a); cyl((x, .20, z), .035, .30, "wood", bev=.005)
        if i % 2 == 0: cyl((x * .92, .40, z * .92), .045, .72, "wood", bev=.005)
    torus((0, .33, 0), .48, .035, "wood", (90, 0, 0)); lathe([(0, .0), (.20, .0), (.28, .12), (.24, .14), (0, .10)], "iron", (0, .10, 0)); blob([((0, .34, 0), (.16, .14, .16)), ((.03, .50, 0), (.10, .16, .10)), ((-.05, .42, .04), (.09, .12, .09))], "fire", .03, 3)
    lathe([(0, .62), (.03, .58), (.64, .02), (.64, -.05), (0, -.05)], "red", (0, .78, 0)); sph((0, 1.42, 0), .075, "gold"); box((0, -.50, .40), (.10, .30, .10), "black", .02); return (6, -8, 0)
@thing
def granary():
    for x, z, k, op in ((-.42, -.15, 1.0, 0), (.46, -.10, .92, 0), (.02, .48, .86, 1)):
        b = [((0, -.42, 0), (.50, .32, .44)), ((0, -.12, 0), (.48, .38, .42)), ((0, .14, 0), (.34, .22, .30))]; o = [blob([((x + p[0] * k, p[1] * k - .18 * (1 - k), z + p[2] * k), tuple(q * k for q in r)) for p, r in b], "cloth", .035, 7, .02)]
        y = .28 * k - .18 * (1 - k)
        if op: lathe([(.20, 0), (.36, .04), (.40, .12), (.35, .16), (.28, .10), (0, .10)], "cloth", (x, y - .04, z)); blob([((x, y + .08, z), (.30, .13, .28)), ((x + .05, y + .14, z), (.18, .10, .16))], "straw", .03, 2, .06)
        else: lathe([(.12, 0), (.15, .06), (.26, .20), (.28, .28), (.20, .24), (0, .18)], "cloth", (x, y, z)); torus((x, y + .05, z), .17, .045, "leather", (90, 0, 0))
    return (16, -8, 0)
@thing
def port():
    lathe([(0, 0), (.10, 0), (.115, 1.5), (0, 1.5)], "steel", (0, -.80, 0)); torus((0, .88, 0), .19, .07, "gold"); cyl((0, .50, 0), .075, 1.06, "wood", "X", .02); sph((-.55, .50, 0), .11, "gold"); sph((.55, .50, 0), .11, "gold")
    tube([(-.88, -.18, 0), (-.70, -.62, 0), (0, -.92, 0), (.70, -.62, 0), (.88, -.18, 0)], .125, "steel", [.6, 1, 1.35, 1, .6])
    for s in (-1, 1): ext([(0, .40), (.30, -.10), (.04, -.04), (-.26, -.16)], .12, "steel", (s * .90, -.14, 0), .035, (0, 0, s * -22), (s, 1, 1))
    R = lambda t: (.165 * math.cos(t), .26 - .062 * t, .165 * math.sin(t))                                                         # a rope laid three times round the shank
    tube([(.10, .88, .09), (.24, .62, .14), (.20, .36, .10)] + [R(.3 + .6 * i) for i in range(1, 22)] + [(-.28, -.60, .24), (-.42, -.96, .22)], .048, "straw"); return (0, -14, 6)
@thing
def supplycamp():
    # a ridge tent, its flaps tied back
    for s in (-1, 1): sheet(lambda u, v: (s * (.02 + .98 * v ** 1.08), .66 - 1.42 * v + .05 * math.sin(math.pi * u), .62 - 1.5 * u), "cloth", 16, 16, .05)
    for s in (-1, 1): sheet(lambda u, v: (s * ((.03 + .97 * v) * (1 - u) + (.05 + .55 * v) * u), .66 - 1.42 * v, .64 + .10 * math.sin(u * math.pi * 2.2) * v), "red", 14, 16, .04)
    ext([(-.70, -.78), (.70, -.78), (0, .40)], .05, "black", (0, 0, .30), .01)
    for s in (-1, 1): sheet(lambda u, v: (s * ((.03 + .97 * v) + .05), .68 - 1.42 * v, .66 - .10 * u), "gold", 2, 16, .03)
    for z in (.66, -.86): cyl((0, .0, z), .045, 1.66, "wood", bev=.01); sph((0, .86, z), .08, "gold")
    return (12, -24, 0)
def _house(x, z, w, h, d, wall="cloth", roof="red", y0=-.9, door=True, rh=.5):
    g = [box((0, h / 2, 0), (w, h, d), wall, .02), ext([(-w * .5, 0), (w * .5, 0), (0, rh)], d * .98, wall, (0, h - .01, 0), .01)]
    for s in (-1, 1):
        L = math.hypot(w * .5 + .10, rh * (w * .5 + .10) / (w * .5)); g.append(box((s * (w * .25 + .03), h + rh * .5 + .0, 0), (L, .07, d + .16), roof, .02, (0, 0, -s * math.degrees(math.atan2(rh, w * .5)))))
    if door: g += [box((0, h * .30, d / 2), (w * .24, h * .60, .05), "wood", .015)] + [box((s * w * .32, h * .56, d / 2), (w * .17, h * .26, .05), "gold", .012) for s in (-1, 1)]
    return group(g, (x, y0, z))
@thing
def settle():
    # the first homestead: a log cabin and its fence
    for i in range(5):
        cyl((0, -.80 + .17 * i, .40), .092, 1.42, "wood", "X", .02); cyl((.58, -.80 + .17 * i + .05, 0), .092, 1.0, "wood", "Z", .02); cyl((-.58, -.80 + .17 * i + .05, 0), .092, 1.0, "wood", "Z", .02)
    ext([(-.60, 0), (.60, 0), (0, .52)], .80, "wood", (0, .0, 0), .02)
    for s in (-1, 1): box((s * .36, .27, 0), (.98, .09, 1.20), "straw", .03, (0, 0, -s * 40))
    box((0, -.58, .49), (.30, .56, .07), "dark", .02); box((.42, -.40, .49), (.20, .20, .06), "gold", .015); box((.40, .48, -.22), (.22, .56, .22), "stone", .02)
    for i in range(4): x = -1.12 + .22 * i; box((x - .0, -.74, .78 - .06 * i), (.09, .44, .07), "bone", .02)
    box((-.79, -.68, .69), (.86, .07, .05), "bone", .01, (0, 15, 0)); return (16, -26, 0)
@thing
def develop():
    # a town that has grown
    _house(.46, .30, .84, .62, .70, "cloth", "red", rh=.46); _house(-.52, .42, .74, .50, .66, "bone", "blue", rh=.42)
    _house(-.02, -.42, .70, 1.10, .70, "stone", "red", door=False, rh=.10); lathe([(0, .86), (.03, .80), (.44, .02), (.44, -.05), (0, -.05)], "red", (-.02, .26, -.42)); sph((-.02, 1.16, -.42), .075, "gold"); lathe([(0, .05), (.15, .05), (.18, .02), (.18, 0), (0, 0)], "bone", (-.02, .0, -.06), (90, 0, 0))
    lathe([(0, 0), (1.14, 0), (1.18, -.06), (1.06, -.16), (0, -.16)], "green", (0, -.90, 0), scale=(1, 1, .8)); return (16, -20, 0)
@thing
def colonize():
    # a ship under full sail
    def hull(u, v):
        x = -1.0 + 2.0 * u; top = -.34 + .38 * abs(u - .46) ** 2 * 3.0 + (.12 if u < .16 else 0); keel = -.98 + .52 * max(0, (abs(u - .48) * 2 - .55) / .45) ** 1.8; w = .36 * max(.02, 1 - (abs(u - .46) * 1.85) ** 2.6); y = top + (keel - top) * v; return (x * (1 - .14 * v), y, w * math.cos(v * math.pi * .5) ** .6)
    sheet(hull, "wood", 44, 16, .03); sheet(lambda u, v: (lambda p: (p[0], p[1], -p[2]))(hull(u, v)), "wood", 44, 16, .03)
    for v0, m in ((.0, "gold"), (.34, "gold")): sheet(lambda u, v: (lambda p: (p[0], p[1], p[2] + .03))(hull(.02 + .96 * u, v0 + .09 * v)), m, 44, 3, .03)
    for i in range(5): x = -.52 + .25 * i; sph((x, -.62, .33), .05, "black", (1, 1, .6))
    def sail(x, y, w, h, b=.24): sheet(lambda u, v: (x + (u - .5) * w * (.80 + .20 * v) + .05 * math.sin(math.pi * v), y - h * v + .07 * math.sin(math.pi * u) * v * v, .08 + b * math.sin(math.pi * min(1, .12 + .88 * v)) * math.sin(math.pi * (.12 + .76 * u))), "bone", 20, 16, .035); cyl((x, y + .02, .07), .035, w * .92, "wood", "X", .01)
    for x, h in ((-.62, 1.12), (0, 1.55), (.58, 1.20)): cyl((x, -.35 + h / 2, 0), .042, h, "wood", bev=.01); sph((x, -.33 + h, 0), .05, "gold")
    sail(0, 1.02, .62, .52); sail(0, .46, .84, .66); sail(.58, .68, .48, .40); sail(.58, .24, .58, .46); sail(-.62, .60, .46, .36); sail(-.62, .20, .54, .42)
    cyl((1.02, -.10, 0), .035, .62, "wood", "X", .01).rotation_euler = (0, 0, math.radians(118)); sheet(lambda u, v: (.02 - .44 * u, 1.24 - .20 * v * (1 - .7 * u), .05 * math.sin(7 * u)), "red", 14, 4, .03); return (6, -16, 0)

@thing
def clock():
    for s in (-1, 1): lathe([(0, 0), (.60, 0), (.68, .05), (.68, .13), (.60, .18), (.44, .20), (0, .20)], "gold", (0, .78 * s + (0 if s > 0 else 0), 0), (0 if s > 0 else 180, 0, 0))
    lathe(_round([(.42, -.79), (.48, -.60), (.40, -.32), (.085, 0), (.40, .32), (.48, .60), (.42, .79)]), "pane"); lathe([(0, -.77), (.41, -.76), (.44, -.60), (.28, -.44), (.10, -.28), (0, -.24)], "sand"); lathe([(0, .03)] + _round([(.07, .06), (.36, .32), (.42, .48)]) + [(.20, .44), (0, .40)], "sand"); cyl((0, -.16, 0), .022, .40, "sand", bev=0.005)
    for a in (90, 210, 330): lathe([(.05, -.79), (.07, -.60), (.045, -.3), (.085, 0), (.045, .3), (.07, .60), (.05, .79)], "gold", (.56 * math.cos(math.radians(a + 30)), 0, .56 * math.sin(math.radians(a + 30))))
    return (10, 0, -10)
@thing
def research():
    # a flask on the boil: what is being found out
    lathe(_round([(0, -.84), (.36, -.76), (.64, -.48), (.70, -.16), (.58, .14), (.32, .34), (.19, .48), (.17, .70), (.17, .90)]), "pane"); lathe(_round([(0, -.80), (.35, -.72), (.60, -.46), (.66, -.16), (.645, -.02)]) + [(.60, 0), (0, 0)], "azure")
    for x, y, r in ((-.22, -.30, .07), (.16, -.14, .10), (.30, -.42, .06), (-.06, .06, .06), (.03, .26, .05), (-.34, -.10, .05)): sph((x, y, .42 if y < 0 else .1), r, "snow", (1, 1, .6))
    lathe([(.17, .36), (.24, .38), (.25, .46), (.18, .50)], "gold"); lathe([(.16, .84), (.27, .88), (.29, .95), (.17, .99)], "gold"); lathe([(0, 0), (.13, 0), (.16, .24), (0, .26)], "leather", (0, .92, 0))
    torus((0, -.56, 0), .58, .055, "gold", (90, 0, 0))
    for a in (30, 150, 270): x, z = math.cos(math.radians(a)), math.sin(math.radians(a)); tube([(.58 * x, -.56, .58 * z), (.66 * x, -.80, .66 * z), (.80 * x, -1.06, .80 * z)], .055, "gold")
    return (6, 0, 6)
@thing
def lamp():
    # a goose quill standing in its ink
    lathe([(0, -1.0), (.46, -1.0), (.56, -.88), (.58, -.66), (.48, -.46), (.28, -.38), (.26, -.28), (.34, -.24), (.33, -.18), (.22, -.18), (.18, -.26), (0, -.28)], "blue", (-.30, 0, 0)); lathe([(.57, -.82), (.60, -.81), (.60, -.70), (.57, -.69)], "gold", (-.30, 0, 0)); torus((-.30, -.21, 0), .28, .045, "gold", (90, 0, 0))
    S = lambda t: (-.34 + .36 * t + .74 * t * t, -.40 + 1.62 * t - .12 * t * t, .10 * t); T = lambda t: Vector(S(t + .01)) - Vector(S(t - .01))
    def vane(s, w0):
        def f(u, v):
            t = .26 + .74 * u; p = Vector(S(t)); d = T(t).normalized(); n = Vector((-d.y, d.x, 0)) * s; w = w0 * math.sin(math.pi * min(1, .06 + .90 * u) ** .8) ** .7 * (1 - .10 * (int(u * 46) % 9 == 0)); q = p + n * (w * v) + d * (.16 * v) + Vector((0, 0, .05 * math.sin(v * 2.2) + .012 * math.sin(u * 120))); return tuple(q)
        return f
    sheet(vane(1, .30), "bone", 92, 8, .02); sheet(vane(-1, .24), "bone", 92, 8, .02); tube([S(t / 10) for t in range(11)], .032, "straw", [1.2, 1.2, 1.1, 1, .9, .8, .7, .6, .5, .4, .2]); return (0, 0, 0)
@thing
def heart():
    # enamel in a gold rim
    raw = [(16 * math.sin(t) ** 3 / 17, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 17 + .1) for t in [2 * math.pi * i / 600 for i in range(600)]]
    L = [0.0]
    for a, b in zip(raw, raw[1:] + raw[:1]): L.append(L[-1] + math.dist(a, b))
    even = [raw[min(range(600), key=lambda i: abs(L[i] - L[-1] * (k + .5) / 64))] for k in range(64)]                  # steps of one length: the cusps do not fold when the edge is rounded
    for _ in range(3): even = [tuple((even[i - 1][a] + 2 * even[i][a] + even[(i + 1) % 64][a]) / 4 for a in (0, 1)) for i in range(64)]
    P = lambda k: [(x * k, y * k) for x, y in even]
    ext(P(1.10), .26, "gold", bev=.06); ext(P(.90), .30, "enamel", (0, .01, .08), .10, res=8); return (4, -16, 0)
@thing
def bell():
    lathe([(0, .62), (.20, .60), (.33, .48), (.41, .10), (.50, -.34), (.74, -.60), (.77, -.68), (.72, -.73), (.62, -.70), (.40, -.40), (0, .3)], "gold"); torus((0, .76, 0), .15, .06, "gold"); sph((.04, -.78, .06), .20, "iron"); cyl((.02, -.5, .03), .05, .5, "iron", bev=.01)
    for y, r in ((-.47, .625), (.34, .385), (.24, .395)): torus((0, y, 0), r * .95, .028, "gold", (90, 0, 0))
    return (-4, 0, 14)
@thing
def lock(): box((0, -.32, 0), (1.24, 1.0, .46), "gold", .09); box((0, -.32, .20), (1.02, .78, .10), "brass", .04); tube([(-.40, .1, 0), (-.40, .52, 0), (0, .94, 0), (.40, .52, 0), (.40, .1, 0)], .125, "steel"); cyl((0, -.22, .25), .15, .06, "dark", "Z", .02); ext([(-.055, 0), (.055, 0), (.10, -.36), (-.10, -.36)], .06, "dark", (0, -.24, .26), .01); [sph((x, y, .25), .045, "gold") for x in (-.42, .42) for y in (-.62, -.02)]; return (4, -20, 0)
def _bust(x, z, m, k, hair, hat):
    o = blob([((0, .30, 0), (.40, .17, .24)), ((-.34, .22, .02), (.18, .18, .20)), ((.34, .22, .02), (.18, .18, .20)), ((0, -.10, .02), (.42, .46, .28)), ((-.40, -.16, .04), (.13, .42, .18)), ((.40, -.16, .04), (.13, .42, .18))], m, .035, 5, .02); cut_(o, box((0, -1.02, 0), (3, 1.0, 3), m, 0)); g = PARTS[-1:]
    g += [blob([((0, .92, .02), (.23, .28, .24)), ((0, .78, .11), (.15, .16, .15)), ((0, .56, 0), (.12, .20, .12)), ((0, .88, .262), (.040, .085, .06)), ((-.10, 1.0, .20), (.07, .025, .05)), ((.10, 1.0, .20), (.07, .025, .05))], "skin", .02, 3)] + [sph((s * .092, .935, .225), .030, "black") for s in (-1, 1)]
    if hat == "hair": g.append(blob([((0, 1.08, -.05), (.26, .19, .26)), ((0, .92, -.12), (.25, .28, .20)), ((-.19, .93, .0), (.06, .16, .13)), ((.19, .93, .0), (.06, .16, .13))], hair, .03, 3, .05)); g += [tube([(-.24, 1.12, .12), (0, 1.17, .24), (.24, 1.12, .12)], .032, "gold")]
    if hat == "veil": g.append(blob([((0, 1.06, -.05), (.30, .24, .28)), ((-.23, .82, -.03), (.10, .30, .19)), ((.23, .82, -.03), (.10, .30, .19)), ((0, .80, -.14), (.28, .36, .18)), ((0, .48, .06), (.30, .11, .22))], hair, .03, 4))
    if hat == "cap": g += [lathe([(0, .34), (.20, .32), (.27, .22), (.29, .02), (.24, .0), (0, 0)], hair, (0, 1.02, -.01)), torus((0, 1.06, -.01), .28, .05, "gold", (90, 0, 0))]
    g += [tube([(-.30, .42, .17), (-.12, .25, .33), (.12, .25, .33), (.30, .42, .17)], .045, "gold")]; group(g, (x, (k - 1) * .5, z), k=k)
@thing
def people(): _bust(-.64, -.42, "blue", .86, "cloth", "cap"); _bust(.64, -.42, "green", .86, "bone", "veil"); _bust(0, .15, "red", 1.0, "dark", "hair"); return (6, -4, 0)
