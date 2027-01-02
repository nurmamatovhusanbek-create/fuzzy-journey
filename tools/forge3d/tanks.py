"""The tanks that stand behind the men of their age, modelled on real ones. 1 unit = 3.3 m (a metre is .30), +Z is the front, the left side of the tank is at +X.
Their paint is their own; the country's colour is on the pennant and on the stripe round the turret."""
import math
import numpy as np
import bpy
from kit3d import *
import kit3d as K
from sculpt import Clay

# ------------------------------------------------------------------ paint: one to three colours in patches, worn at the edges, dusty
PAINT = {"ft_g": (["5E6238", "7A5A36", "A08A52"], 2.6, (.46, .56)), "t34_g": (["5E7040"], 3, ()), "od": (["68663E"], 3, ()), "dunkel": (["B39A62", "5F6B3C", "74503A"], 2.4, (.52, .61)), "sand_": (["BFA479"], 3, ()),
         "t90_g": (["59683E", "A58F62", "2E302A"], 2.0, (.50, .62)), "nato": (["4A5B3A", "66503C", "26282A"], 2.1, (.47, .60))}
K.SPEC.update({k: ("DADADA", "FFFFFF", "3A342C", 0, .62, .10, 7) for k in PAINT})
K.SPEC.update({"trackm": ("4A443C", "B0A898", "14110E", .6, .5, .2, 14), "tyre": ("2B2A28", "5E5A54", "0C0B0A", 0, .8, .2, 12), "gunm": ("3A3C3C", "9A9C9A", "101112", .7, .42, .06, 9), "canvas": ("8A7E58", "BEB288", "342E1C", 0, .9, .3, 12), "lampg": ("FFF4D0", "FFFFFF", "B0A070", 0, .1, 0, 5)})
_mat = K.mat
def mat(name):
    fresh = name not in K.MATS; m = _mat(name)
    if name in PAINT and fresh:
        cols, scale, cuts = PAINT[name]; nt = m.node_tree; n = nt.nodes; L = nt.links; b = next(x for x in n if x.type == "BSDF_PRINCIPLED"); src = b.inputs["Base Color"].links[0].from_socket
        geo = n.new("ShaderNodeNewGeometry"); ns = n.new("ShaderNodeTexNoise"); ns.inputs["Scale"].default_value = scale; ns.inputs["Detail"].default_value = 1.2; L.new(geo.outputs["Position"], ns.inputs["Vector"])
        r = n.new("ShaderNodeValToRGB"); r.color_ramp.interpolation = "CONSTANT"; e = r.color_ramp.elements; e[0].color = lin(cols[0]); e[0].position = 0; e[1].color = lin(cols[1 if len(cols) > 1 else 0]); e[1].position = cuts[0] if cuts else .99
        if len(cols) > 2: x = e.new(cuts[1]); x.color = lin(cols[2])
        L.new(ns.outputs["Fac"], r.inputs["Fac"]); mx = n.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs["Factor"].default_value = 1; L.new(src, mx.inputs[6]); L.new(r.outputs["Color"], mx.inputs[7])
        d = n.new("ShaderNodeTexNoise"); d.inputs["Scale"].default_value = 5; d.inputs["Detail"].default_value = 6; L.new(geo.outputs["Position"], d.inputs["Vector"]); sep = n.new("ShaderNodeSeparateXYZ"); L.new(geo.outputs["Position"], sep.inputs[0])                          # dust: thick by the tracks, thin on the turret
        h = n.new("ShaderNodeMapRange"); h.inputs["From Min"].default_value = .05; h.inputs["From Max"].default_value = .75; h.inputs["To Min"].default_value = .85; h.inputs["To Max"].default_value = .08; L.new(sep.outputs["Y"], h.inputs["Value"])
        mu = n.new("ShaderNodeMath"); mu.operation = "MULTIPLY"; L.new(h.outputs["Result"], mu.inputs[0]); L.new(d.outputs["Fac"], mu.inputs[1]); du = n.new("ShaderNodeMix"); du.data_type = "RGBA"; L.new(mu.outputs[0], du.inputs["Factor"]); L.new(mx.outputs[2], du.inputs[6]); du.inputs[7].default_value = lin("9A8258"); L.new(du.outputs[2], b.inputs["Base Color"])
    return m
K.mat = mat

# ------------------------------------------------------------------ plates and wheels
def smax(a, b, k): h = np.clip(.5 + .5 * (a - b) / k, 0, 1); return b * (1 - h) + a * h + k * h * (1 - h)
def hull(rows, m, k=.006, vox=.0115, clay=None):
    """a body of flat plates: rows of (height, half width, front, back) from the bottom up"""
    y, w, f, b = (np.array(v, float) for v in zip(*rows)); c = clay or Clay()
    def fn(P):
        Y = P[..., 1]; d = smax(np.abs(P[..., 0]) - np.interp(Y, y, w), np.maximum(P[..., 2] - np.interp(Y, y, f), np.interp(Y, y, b) - P[..., 2]), k); return smax(d * .8, np.maximum(y[0] - Y, Y - y[-1]), k)
    c.fn(fn, (-w.max(), y[0], b.min()), (w.max(), y[-1], f.max()), 0); return c if clay else c.mesh(m, vox)
def turret(plan, y0, y1, slope, m, k=.02, vox=.0105, nose=0.0, clay=None):
    """plan: (z, half width) from the back to the front; slope: how much the walls lean in on the way up"""
    z, w = (np.array(v, float) for v in zip(*plan)); c = clay or Clay()
    def fn(P):
        t = (P[..., 1] - y0); Z = P[..., 2]; d = smax((np.abs(P[..., 0]) - np.interp(Z, z, w) + slope * t) * .75, smax(Z - z[-1] + nose * t, z[0] - Z + slope * .5 * t, k), k); return smax(d, np.maximum(y0 - P[..., 1], P[..., 1] - y1), k)
    c.fn(fn, (-w.max(), y0, z[0]), (w.max(), y1, z[-1]), 0); return c if clay else c.mesh(m, vox)
def track(x, w, front, back, low, pitch=.050, sag=.02, m="trackm"):
    """front, back: (z, y, radius) of the wheels it runs round; low: (height, z from, z to) of the part on the ground"""
    p = [(low[1], low[0]), (low[2], low[0])]; g = math.atan2(front[1] - low[0], front[0] - low[2])
    p += [(front[0] + front[2] * math.cos(a), front[1] + front[2] * math.sin(a)) for a in np.linspace(g - math.pi / 2, math.pi / 2, 9)]; n = 8
    p += [(front[0] + (back[0] - front[0]) * t, front[1] + front[2] + (back[1] + back[2] - front[1] - front[2]) * t - sag * abs(math.sin(math.pi * 3 * t))) for t in [i / n for i in range(1, n)]]; h = math.atan2(low[0] - back[1], low[1] - back[0])
    p += [(back[0] + back[2] * math.cos(a), back[1] + back[2] * math.sin(a)) for a in np.linspace(math.pi / 2, h + 2 * math.pi - math.pi / 2 if h < 0 else h + math.pi / 2, 9)]; p.append(p[0])
    L = [0.0]
    for a, b in zip(p, p[1:]): L.append(L[-1] + math.dist(a, b))
    N = round(L[-1] / pitch); zz = np.interp(np.arange(N) * L[-1] / N, L, [q[0] for q in p]); yy = np.interp(np.arange(N) * L[-1] / N, L, [q[1] for q in p])
    for s in (-1, 1):
        for i in range(N): j = (i + 1) % N; a = math.degrees(math.atan2(yy[j] - yy[i], zz[j] - zz[i])); cz, cy = (zz[i] + zz[j]) / 2, (yy[i] + yy[j]) / 2; box((s * x, cy, cz), (w, .020, L[-1] / N * .86), m, .005, (-a, 0, 0)); box((s * x, cy - .012 * math.cos(math.radians(a)), cz + .012 * math.sin(math.radians(a))), (w * .9, .020, .012), m, 0, (-a, 0, 0))
def wheel(x, y, z, r, w, m, tyre=.20, holes=0, dish=.02, spokes=0):
    for s in (-1, 1):
        X = s * (x + w / 2); cyl((s * x, y, z), r, w, "tyre", "X", .012, 40); cyl((X - s * .004, y, z), r * (1 - tyre), .016, m, "X", .005, 40); cyl((X, y, z), r * .36, dish * 2, m, "X", .008, 24); cyl((X + s * dish, y, z), r * .17, .02, "gunm", "X", .004, 16)
        for i in range(holes): a = 2 * math.pi * i / holes; q = r * .58; cyl((X + s * .003, y + q * math.sin(a), z + q * math.cos(a)), r * .105, .010, "black", "X", .002, 14)
        for i in range(spokes): a = 360 * i / spokes; box((X + s * .004, y + r * .55 * math.sin(math.radians(a)), z + r * .55 * math.cos(math.radians(a))), (.016, r * .12, r * .55), m, .004, (-a, 0, 0))
def sprocket(x, y, z, r, w, m, n=12):
    for s in (-1, 1):
        cyl((s * x, y, z), r * .86, w, m, "X", .008, 32); cyl((s * (x + w / 2), y, z), r * .42, .03, m, "X", .008, 24)
        for i in range(n): a = 360 * i / n; box((s * (x + w * .32), y + r * .9 * math.sin(math.radians(a)), z + r * .9 * math.cos(math.radians(a))), (.018, r * .16, r * .22), "trackm", .003, (-a, 0, 0))
def barrel(a, L, r, m, brake=None, evac=None, sleeve=None, el=2.0, r2=None):
    """from a forward; brake: a muzzle brake of this radius; evac: (where, length, radius) of the fume extractor; sleeve: rings of a thermal sleeve"""
    o = [cyl((0, 0, L / 2), r, L, m, "Z", .004, 32, r2), cyl((0, 0, L + .0005), (r2 or r) * .62, .004, "black", "Z", 0, 20)]
    if evac: o.append(cyl((0, 0, L * evac[0]), evac[2], evac[1], m, "Z", .012, 32))
    for i in range(sleeve or 0): o.append(cyl((0, 0, L * (.18 + .76 * i / (sleeve - 1))), r * 1.14, .012, m, "Z", .003, 28))
    if brake: o += [cyl((0, 0, L - brake * .6), brake, brake * 1.1, m, "Z", .006, 28), cyl((0, 0, L - brake * 2.3), brake, brake * 1.1, m, "Z", .006, 28), cyl((0, 0, L - brake * 1.45), brake * .8, brake * 1.2, "black", "Z", .002, 28), cyl((0, 0, L + .001), brake * .5, .004, "black", "Z", 0, 20)]
    return group(o, a, (-el, 0, 0))
def pennant(x, z, y0, y1, w=.30, h=.17):
    tube([(x, y0, z), (x, y1, z)], .006, "gunm", straight=True); c = Clay(); c.fn(lambda P: np.maximum(np.maximum(np.abs(P[..., 2] - z - .022 * np.sin((P[..., 0] - x) * 22) * np.clip((P[..., 0] - x) * 8, 0, 1)) - .007, np.abs(P[..., 1] - y1 + h / 2 + .01) - h / 2 * (1 - .0 * (P[..., 0] - x))), np.abs(P[..., 0] - x - w / 2) - w / 2) * .8, (x, y1 - h - .02, z - .05), (x + w, y1, z + .05)); c.mesh("coat", .009)
def lamp(x, y, z, r=.026, m="gunm"): cyl((x, y, z), r, .035, m, "Z", .008, 24); cyl((x, y, z + .018), r * .82, .006, "lampg", "Z", .002, 24)
def hatch(x, y, z, r, m, h=.016, rot=(0, 0, 0)): put(cyl((0, 0, 0), r, h, m, "Y", .005, 32), (x, y, z), rot); box((x, y + h * .8, z + r * .5), (r * .5, .010, .012), "gunm", .003)
def cable(pts, r=.008): tube(pts, r, "gunm")
def roofgun(x, y, z, L=.34, m="gunm", yaw=0): group([box((0, 0, 0), (.035, .045, .15), m, .006), cyl((0, .006, .07 + L / 2), .0085, L, m, "Z", .002, 14), cyl((0, .006, .13), .014, .10, m, "Z", .002, 14), box((.045, -.005, .0), (.05, .06, .07), "canvas", .006), box((0, -.045, -.01), (.016, .07, .016), m, .002)], (x, y, z), (-4, yaw, 0))
def smoke(x, y, z, s, m, n=4, two=True):
    for j in range(2 if two else 1):
        for i in range(n): put(cyl((0, 0, 0), .0135, .055, m, "Z", .003, 14), (x + s * .012 * i, y + .034 * j, z - .034 * i), (-24, s * (18 + 12 * i), 0))
def rod(a, b, r=.008, m="gunm"): return tube([a, b], r, m, straight=True)
def grille(x, y, z, w, d, n=6):
    box((x, y, z), (w, .010, d), "black", .002)
    for i in range(n): box((x, y + .008, z - d / 2 + d * (i + .5) / n), (w * .96, .012, d / n * .45), "gunm", .002)

# ------------------------------------------------------------------ the tanks
def renault_ft():
    m = "ft_g"; track(.235, .095, (.50, .285, .165), (-.58, .16, .095), (.045, -.50, .36), .046, .010); wheel(.235, .285, .50, .135, .05, "wood", .12, spokes=7); wheel(.235, .16, -.58, .070, .05, m, .1)
    for i in range(9): wheel(.235, .085, -.42 + .092 * i, .036, .05, m, .15)
    for s in (-1, 1): box((s * .295, .165, -.06), (.016, .085, .84), m, .006, (-3, 0, 0)); box((s * .295, .115, -.06), (.014, .03, .74), "gunm", .004); rod((s * .27, .44, -.45), (s * .27, .42, .30), .010, m)
    hull([(.09, .155, .34, -.62), (.16, .165, .56, -.72), (.30, .165, .46, -.72), (.42, .165, .30, -.66), (.47, .155, .26, -.56)], m); hull([(.44, .150, .30, -.18), (.56, .135, .20, -.16)], m); box((0, .385, .385), (.22, .012, .15), m, .004, (48, 0, 0)); box((0, .50, .262), (.20, .09, .012), m, .004, (28, 0, 0)); box((0, .505, .272), (.14, .010, .014), "black", .002, (28, 0, 0))
    c = Clay(); c.fn(lambda P: smax((np.hypot(P[..., 0], P[..., 2] - .02) * np.cos(np.pi / 8) - .165 + .22 * (P[..., 1] - .56)) * .9, np.maximum(.56 - P[..., 1], P[..., 1] - .76), .012), (-.19, .56, -.17), (.19, .76, .21)); c.mesh(m, .0095); K.lathe([(0, .065), (.03, .06), (.065, .03), (.075, 0), (.0, 0)], m, (0, .76, .02)); K.lathe([(.158, 0), (.172, 0), (.172, .022), (.158, .022)], "coat", (0, .575, .02), seg=40)
    box((0, .665, .185), (.13, .11, .05), m, .014); barrel((0, .665, .20), .20, .026, "gunm", el=3); 
    for a in range(0, 360, 30): sph((.158 * math.sin(math.radians(a)), .735, .02 + .158 * math.cos(math.radians(a)) * .9), .007, m)
    for s in (-1, 1): box((s * .17, .36, -.45), (.012, .13, .22), m, .006); cyl((s * .20, .30, -.50), .030, .28, "gunm", "Z", .008, 20) if s < 0 else None
    box((0, .17, -.86), (.13, .020, .34), m, .006, (-18, 0, 0))                                                                             # the tail that helps it over trenches
    for s in (-1, 1): box((s * .07, .20, -.82), (.014, .06, .30), m, .004, (-18, 0, 0))
    pennant(-.07, -.06, .80, 1.25); return 1
def t34():
    m = "t34_g"; track(.385, .150, (.80, .265, .085), (-.80, .255, .100), (.035, -.62, .58), .050, .045); sprocket(.385, .255, -.80, .095, .09, m); wheel(.385, .265, .80, .075, .09, m, .1)
    for i in range(5): wheel(.385, .160, (-.58, -.305, -.02, .28, .555)[i], .124, .105, m, .17, 8)
    hull([(.16, .285, .66, -.74), (.30, .285, .82, -.84), (.42, .290, .90, -.90)], m); hull([(.385, .435, .90, -.92), (.42, .450, .905, -.90), (.62, .335, .555, -.72)], m)
    for s in (-1, 1): hull([(.378, .47, .84, -.86), (.392, .47, .84, -.86)], m); box((s * .41, .372, .88), (.12, .012, .14), m, .005, (28, 0, 0)); break
    box((.41, .372, .88), (.12, .012, .14), m, .005, (28, 0, 0))
    g = math.degrees(math.atan2(.20, .35)); box((.115, .525, .735), (.155, .016, .175), m, .010, (90 - 60 - 0, 0, 0)); box((.115, .560, .690), (.09, .018, .03), "gunm", .006, (30, 0, 0)); sph((-.14, .515, .745), .052, m, (1, .9, .9)); rod((-.14, .52, .77), (-.14, .525, .86), .010); lamp(.31, .535, .72)
    c = Clay(); turret([(-.30, .165), (-.20, .225), (.10, .245), (.32, .175), (.42, .120)], .615, .835, .28, m, .05, nose=.25, clay=c); c.ell((0, .715, .41), (.125, .085, .085), k=.04); c.mesh(m, .0105)
    barrel((0, .720, .44), .80, .0245, m, el=3, r2=.020); cyl((0, .724, .50), .044, .10, m, "Z", .014, 28); K.lathe([(.072, 0), (.080, .005), (.080, .050), (.070, .062), (0, .064)], m, (.095, .825, -.09)); hatch(.095, .892, -.09, .058, m); hatch(-.10, .836, -.03, .062, m); K.lathe([(.040, 0), (.045, .012), (.020, .034), (0, .036)], m, (-.04, .828, -.20)); K.lathe([(.040, 0), (.045, .012), (.020, .034), (0, .036)], m, (.05, .828, -.21))
    for a in range(0, 360, 60): box((.095 + .080 * math.sin(math.radians(a)), .852, -.09 + .080 * math.cos(math.radians(a))), (.030, .012, .006), "black", .001, (0, a, 0))
    for s in (-1, 1): box((s * .232, .705, -.03), (.006, .046, .36), "coat", .002, (0, s * 4, s * 16)); rod((s * .215, .765, -.16), (s * .220, .765, .12), .007, "gunm")
    for s in (-1, 1):
        for z in (-.56, -.26): cyl((s * .440, .525, z), .058, .25, m, "Z", .012, 28); [cyl((s * .440, .525, z + q), .061, .012, "gunm", "Z", .003, 28) for q in (-.07, .07)]
    box((.425, .475, .22), (.05, .06, .28), m, .010); rod((.40, .53, .02), (.37, .53, .44), .010, "wood"); cable([(-.40, .50, .60), (-.42, .485, .30), (-.41, .48, .02)], .010); sph((-.40, .50, .60), .018, "gunm")
    for i in range(4): box((-.03 + .0, .470 + .038 * i * .5, .835 - .066 * i * .5), (.0, .0, .0), "trackm", 0) if 0 else None
    for s in (-1, 1): cyl((s * .15, .44, -.90), .032, .08, "gunm", "Z", .006, 20)
    grille(0, .625, -.50, .36, .16, 5); pennant(-.20, -.20, .80, 1.42); return 1
def sherman():
    m = "od"; track(.365, .125, (.72, .305, .090), (-.74, .265, .085), (.040, -.60, .50), .048, .022); sprocket(.365, .305, .72, .098, .10, m, 13); wheel(.365, .265, -.74, .078, .08, m, .12, 6)
    for b in (-.50, -.06, .38):                                                                                         # three bogies of two wheels with their springs
        for d in (-.085, .085): wheel(.365, .118, b + d, .077, .085, m, .20, 0, .012, 5)
        for s in (-1, 1): box((s * .395, .225, b), (.07, .13, .12), m, .016); box((s * .41, .165, b), (.05, .045, .24), m, .012); cyl((s * .375, .335, b - .05), .028, .08, m, "X", .006, 20); cyl((s * .435, .225, b), .030, .03, m, "X", .006, 20)
    hull([(.14, .27, .58, -.74), (.28, .275, .76, -.78), (.42, .275, .72, -.80)], m); c = Clay(); c.cap((-.26, .29, .69), (.26, .29, .69), .115, k=.02); c.mesh(m, .0105)
    for x in (-.14, .14): box((x, .30, .775), (.014, .22, .04), m, .004)
    hull([(.40, .415, .745, -.80), (.43, .420, .745, -.82), (.66, .400, .50, -.78), (.675, .385, .48, -.74)], m); 
    for s in (-1, 1): hull_ = box((s * .385, .395, 0), (.15, .012, 1.52), m, .004); box((s * .385, .375, .80), (.15, .012, .12), m, .004, (30, 0, 0)); c = Clay(); c.ell((s * .18, .645, .485), (.085, .055, .08)); c.mesh(m, .0095); hatch(s * .18, .700, .44, .058, m); lamp(s * .30, .505, .71, .022)
    sph((-.20, .53, .655), .045, m); rod((-.20, .535, .68), (-.20, .54, .78), .010)
    c = Clay(); c.ell((0, .765, .02), (.262, .145, .290)); c.ell((0, .775, -.27), (.19, .085, .14), k=.05); c.box((0, .55, 0), (1, .125, 1), cut=True, k=.01); c.box((0, .775, .28), (.155, .088, .055), .03, k=.03); c.mesh(m, .0105); box((0, .775, .345), (.26, .13, .03), m, .018); barrel((0, .775, .35), .62, .0225, m, brake=.032, el=3); cyl((0, .777, .41), .036, .12, m, "Z", .010, 28)
    K.lathe([(.078, 0), (.084, .006), (.080, .046), (.066, .060), (0, .062)], m, (-.11, .885, -.05)); hatch(-.11, .950, -.05, .055, m); hatch(.11, .893, -.04, .060, m); roofgun(-.02, .985, -.12, .34)
    for s in (-1, 1): ext(star(5, .068, .027), .006, "linen" if 0 else "bone", (s * .240, .765, .05), .002, (0, s * 78, 0)); 
    ext(star(5, .085, .034), .006, "bone", (.02, .555, .628), .002, (-44, 0, 0)); K.lathe([(.196, 0), (.262, 0), (.262, .020), (.196, .020)], "coat", (0, .678, .01), seg=48, scale=(1, 1, 1.10))
    group([box((0, 0, 0), (.20, .10, .09), "canvas", .03), box((.0, .0, .0), (.02, .105, .095), "leather", .004)], (.18, .72, -.68)); cyl((-.16, .71, -.66), .045, .26, "canvas", "X", .02, 24); cable([(.41, .60, .30), (.425, .55, 0), (.415, .60, -.32)], .010); rod((-.42, .58, -.35), (-.42, .58, .10), .010, "wood"); box((-.42, .58, .14), (.012, .07, .10), "gunm", .004)
    pennant(.16, -.26, .84, 1.45); return 1
def tiger():
    m = "dunkel"; track(.420, .195, (.80, .290, .100), (-.84, .265, .085), (.040, -.66, .58), .052, .020); sprocket(.420, .290, .80, .110, .15, m, 14); wheel(.420, .265, -.84, .080, .13, m, .1)
    for i in range(8): z = -.655 + .178 * i; wheel(.45 if i % 2 else .40, .155, z, .120, .09 if i % 2 else .11, m, .10, 0, .022); [cyl((s * ((.45 if i % 2 else .40) + .05), .155 + .065 * math.sin(a), z + .065 * math.cos(a)), .006, .012, "gunm", "X", .001, 8) for s in (-1, 1) for a in np.linspace(0, 5.5, 8)]
    hull([(.14, .300, .74, -.86), (.24, .300, .88, -.90), (.37, .300, .90, -.92), (.42, .300, .70, -.92)], m); hull([(.385, .520, .66, -.92), (.56, .520, .625, -.90)], m, .004); box((0, .415, .74), (1.03, .014, .30), m, .005, (-7, 0, 0))
    for s in (-1, 1): box((s * .435, .395, .90), (.18, .012, .10), m, .004, (24, 0, 0)); box((s * .525, .395, -.12), (.035, .010, 1.45), m, .004); hatch(s * .30, .568, .50, .062, m)
    box((.19, .485, .652), (.16, .045, .03), m, .010); box((.19, .485, .670), (.11, .012, .006), "black", .001); sph((-.24, .480, .650), .050, m); rod((-.24, .48, .68), (-.24, .485, .79), .010); lamp(.0, .595, .58, .026)
    c = Clay(); turret([(-.36, .205), (-.24, .285), (-.05, .310), (.30, .270)], .560, .760, .0, m, .03, clay=c); c.mesh(m, .0105); box((0, .660, .335), (.50, .165, .060), m, .020); box((0, .660, .378), (.20, .12, .05), m, .022); cyl((0, .660, .43), .056, .09, m, "Z", .010, 28); barrel((0, .660, .45), .90, .0300, m, brake=.042, el=3, r2=.0225)
    K.lathe([(.080, 0), (.086, .006), (.086, .070), (.076, .080), (0, .082)], m, (.15, .755, -.12)); hatch(.15, .840, -.12, .062, m); [box((.15 + .086 * math.sin(math.radians(a)), .800, -.12 + .086 * math.cos(math.radians(a))), (.034, .014, .006), "black", .001, (0, a, 0)) for a in range(0, 360, 60)]; hatch(-.15, .765, .02, .065, m); cyl((0, .770, .05), .038, .025, m, "Y", .008, 24)
    c = Clay(); turret([(-.50, .17), (-.36, .235), (-.33, .235)], .585, .725, .0, m, .02, clay=c); c.mesh(m, .0105)
    for s in (-1, 1): box((s * .306, .665, -.04), (.008, .050, .34), "coat", .002, (0, s * 3.5, 0)); smoke(s * .29, .715, .20, s, "gunm", 3, False); cyl((s * .22, .55, -.95), .050, .20, "gunm", "Y", .012, 24)
    for i in range(3):
        for s in (-1, 1): box((s * .318, .655 + 0 * i, -.24 - .0), (.0, .0, .0), m, 0) if 0 else None
    cable([(.49, .580, .45), (.50, .578, .0), (.47, .578, -.45)], .010); rod((-.46, .580, .40), (-.46, .580, -.10), .011, "wood"); box((-.47, .580, -.20), (.06, .022, .12), "gunm", .005); grille(.27, .568, -.66, .28, .30, 7); grille(-.27, .568, -.66, .28, .30, 7)
    for i in range(4): box((-.18 + .085 * i, .315, .905 - .0), (.075, .10, .022), "trackm", .005, (4, 0, 0))
    pennant(-.22, -.28, .76, 1.42); return 1
def _skirt(m, x, y0, y1, z0, z1, n, t=.022, gap=.008):
    for s in (-1, 1):
        for i in range(n): L = (z1 - z0) / n; box((s * x, (y0 + y1) / 2, z0 + L * (i + .5)), (t, y1 - y0, L - gap), m, .006); box((s * (x + t / 2 + .003), y1 - .03, z0 + L * (i + .5)), (.008, .014, .030), "gunm", .002)
def abrams():
    m = "sand_"; track(.425, .165, (.93, .275, .080), (-.92, .265, .095), (.040, -.74, .72), .050, .012); sprocket(.425, .265, -.92, .100, .12, m, 11); wheel(.425, .275, .93, .075, .12, m, .2)
    for i in range(7): wheel(.425, .138, -.72 + .242 * i, .100, .12, m, .20, 0, .020, 0)
    hull([(.15, .32, .78, -.96), (.26, .33, 1.02, -1.0), (.36, .33, 1.02, -1.02)], m); hull([(.335, .520, 1.03, -1.02), (.375, .525, 1.02, -1.02), (.430, .525, .62, -1.02), (.445, .515, .55, -1.0)], m, .004); _skirt(m, .535, .165, .405, -.80, .90, 7)
    hull([(.44, .50, -.42, -1.0), (.485, .49, -.46, -.98)], m); grille(0, .375, -1.022, .01, .01, 1); box((0, .35, -1.02), (.80, .15, .012), "black", .002); [box((0, .29 + .025 * i, -1.03), (.80, .010, .012), m, .002) for i in range(6)]; hatch(0, .440, .70, .075, m); [lamp(s * .40, .405, .93, .022) for s in (-1, 1)]
    c = Clay(); turret([(-.84, .36), (-.46, .43), (.10, .465), (.16, .455), (.56, .165)], .455, .675, .16, m, .008, nose=.55, clay=c); c.mesh(m, .0105); box((0, .560, .50), (.22, .15, .16), m, .020); cyl((0, .560, .60), .050, .10, m, "Z", .012, 28); barrel((0, .562, .62), 1.06, .0235, m, evac=(.46, .20, .036), sleeve=4, el=2.5); cyl((0, .612, 1.66), .012, .03, m, "Z", .003, 14) if 0 else None
    for s in (-1, 1): box((s * .452, .560, -.16), (.008, .046, .40), "coat", .002, (0, s * 3.5, s * 9)); smoke(s * .395, .58, .235, s, "gunm", 3)
    K.lathe([(.095, 0), (.100, .006), (.100, .045), (.085, .058), (0, .060)], m, (-.17, .670, -.10)); hatch(-.17, .733, -.10, .062, m); roofgun(-.17, .795, -.02, .40); K.lathe([(.075, 0), (.080, .006), (.078, .022), (0, .026)], m, (.17, .670, -.14)); roofgun(.19, .745, -.06, .28); cyl((.17, .735, .14), .046, .12, m, "Y", .010, 28); box((.17, .755, .186), (.055, .05, .010), "black", .003); box((-.19, .705, .20), (.14, .075, .15), m, .012); box((-.19, .712, .277), (.10, .045, .006), "black", .002)
    for s in (-1, 1):                                                                                                # the rack behind, full of kit
        for y in (.52, .58, .64): rod((s * .43, y, -.60), (s * .36, y, -.98), .006)
    for y in (.52, .58, .64): rod((-.36, y, -.98), (.36, y, -.98), .006)
    for i, (x, w_, q) in enumerate(((-.24, .20, "canvas"), (.0, .22, "od"), (.24, .20, "canvas"))): box((x, .575, -.915), (w_, .13, .11), q, .035)
    rod((.33, .66, -.70), (.35, 1.34, -.78), .005); pennant(-.33, -.70, .66, 1.38); return 1
def t90():
    m = "t90_g"; track(.400, .165, (.84, .275, .080), (-.84, .265, .095), (.040, -.66, .62), .050, .018); sprocket(.400, .265, -.84, .098, .12, m, 12); wheel(.400, .275, .84, .075, .12, m, .2)
    for i in range(6): wheel(.400, .148, -.62 + .252 * i, .110, .12, m, .22, 6, .020)
    hull([(.15, .30, .70, -.86), (.26, .30, .92, -.90), (.34, .30, .95, -.92)], m); hull([(.335, .495, .95, -.92), (.36, .500, .94, -.92), (.445, .480, .58, -.92), (.455, .47, .52, -.90)], m, .004)
    for s in (-1, 1): box((s * .512, .300, -.28), (.012, .17, 1.20), "tyre", .004); [box((s * .535, .300, .30 + .215 * i), (.030, .175, .200), m, .010) for i in range(3)]; [box((s * .552, .300 + d, .30 + .215 * i), (.006, .006, .19), "black", 0) for i in range(3) for d in (-.03, .03)]
    for r_ in range(3):                                                                                              # bricks of armour on the bow
        for i in range(6): box((-.325 + .130 * i, .395 + .028 * r_, .850 - .125 * r_), (.120, .030, .112), m, .008, (13.5, 0, 0))
    c = Clay(); c.ell((0, .490, .02), (.395, .195, .415)); c.box((0, .30, 0), (1, .155, 1), cut=True, k=.01); c.box((0, .80, 0), (1, .155, 1), cut=True, k=.03); c.mesh(m, .0105)
    for s in (-1, 1):                                                                                                # the wedge of Kontakt bricks on its cheeks
        for i in range(4):
            a = math.radians(20 + 21 * i); x, z = s * .385 * math.sin(a), .02 + .43 * math.cos(a); box((x, .565, z), (.170, .050, .135), m, .010, (24, s * math.degrees(a) * .95, 0)); box((x, .505, z), (.165, .050, .125), m, .010, (-22, s * math.degrees(a) * .95, 0))
        box((s * .135, .575, .475), (.075, .070, .060), "gunm", .010); cyl((s * .135, .575, .508), .027, .012, "ruby", "Z", .003, 24)                                     # its two red eyes
        smoke(s * .385, .52, -.02, s, "gunm", 4, True); box((s * .385, .545, -.19), (.008, .045, .22), "coat", .002, (0, -s * 24, s * 22))
    cyl((0, .545, .46), .052, .13, m, "Z", .014, 28); barrel((0, .545, .50), 1.02, .0225, m, evac=(.52, .17, .034), sleeve=4, el=2.5); K.lathe([(.088, 0), (.094, .006), (.090, .046), (.070, .058), (0, .060)], m, (-.15, .640, -.06)); roofgun(-.15, .745, -.02, .36); hatch(.15, .650, -.08, .072, m); box((.15, .675, .14), (.095, .065, .11), m, .012); box((.15, .680, .197), (.065, .04, .006), "ruby", .002)
    cyl((-.02, .580, -.44), .038, .58, m, "X", .010, 24); [box((s * .22, .535, -.43), (.19, .11, .10), "canvas", .022) for s in (-1, 1)]; [cyl((s * .24, .42, -1.0), .075, .34, m, "X", .012, 28) for s in (-1, 1)]; cyl((0, .33, -.95), .035, .66, "wood", "X", .010, 20); grille(0, .462, -.66, .62, .22, 7); lamp(.33, .435, .80, .022); lamp(-.33, .435, .80, .022)
    box((0, .725, -.30), (.02, .14, .02), "gunm", .003); cyl((0, .80, -.30), .020, .05, "gunm", "Y", .004, 16); pennant(-.28, -.34, .60, 1.34); return 1
def leopard():
    m = "nato"; track(.430, .175, (.90, .275, .080), (-.90, .265, .095), (.040, -.72, .68), .050, .012); sprocket(.430, .265, -.90, .100, .12, m, 12); wheel(.430, .275, .90, .075, .12, m, .2)
    for i in range(7): wheel(.430, .145, -.70 + .232 * i, .105, .12, m, .20, 0, .020)
    hull([(.15, .32, .76, -.94), (.26, .33, .98, -.98), (.35, .33, 1.0, -1.0)], m); hull([(.34, .520, 1.0, -1.0), (.37, .525, .99, -1.0), (.455, .520, .56, -1.0), (.47, .51, .48, -.98)], m, .004)
    for s in (-1, 1): [box((s * .545, .305, .50 + .225 * i), (.045, .200, .215), m, .012) for i in range(2)]; [box((s * .532, .325, -.80 + .215 * i), (.016, .165, .207), m, .005) for i in range(6)]; lamp(s * .38, .425, .88, .022)
    c = Clay(); turret([(-.66, .36), (-.50, .40), (.20, .42), (.30, .36)], .475, .690, .03, m, .008, clay=c); c.mesh(m, .0105)
    for s in (-1, 1):                                                                                                # the arrow-shaped cheeks
        c = Clay(); c.fn(lambda P, s=s: np.maximum(np.maximum(np.maximum(.075 - s * P[..., 0], s * P[..., 0] - .435), .18 - P[..., 2]), np.maximum(np.abs(P[..., 1] - .580) * .80 + (P[..., 2] + .62 * (s * P[..., 0] - .075) - .66) * .36, np.abs(P[..., 1] - .582) - .112)) * .85, (min(.07 * s, .44 * s), .465, .18), (max(.07 * s, .44 * s), .70, .70)); c.mesh(m, .0095)
        box((s * .424, .585, -.16), (.008, .050, .38), "coat", .002, (0, 0, s * 2)); smoke(s * .425, .60, -.40, s, "gunm", 4); [box((s * .438, .55, -.38 - .0), (.0, .0, .0), m, 0) if 0 else None]
    box((0, .585, .36), (.15, .17, .20), m, .014); cyl((0, .585, .48), .046, .10, m, "Z", .010, 28); barrel((0, .585, .52), 1.20, .0225, m, evac=(.38, .18, .035), sleeve=5, el=2.5); K.lathe([(.085, 0), (.090, .006), (.088, .030), (0, .036)], m, (-.16, .688, -.10)); K.lathe([(.085, 0), (.090, .006), (.088, .024), (0, .030)], m, (.16, .688, -.10)); roofgun(.19, .765, -.02, .30); cyl((-.14, .755, .10), .046, .14, m, "Y", .010, 28); box((-.14, .780, .146), (.06, .05, .008), "black", .003); box((-.20, .715, .24), (.12, .06, .14), m, .010); box((-.20, .72, .312), (.085, .035, .006), "black", .002)
    box((0, .585, -.72), (.72, .15, .11), m, .012); [grille(s * .22, .472, -.72, .26, .26, 7) for s in (-1, 1)] if 0 else None; rod((.30, .69, -.58), (.32, 1.32, -.66), .005); cable([(.49, .478, .30), (.50, .476, -.1), (.48, .476, -.5)], .010); pennant(-.30, -.58, .68, 1.38); return 1
