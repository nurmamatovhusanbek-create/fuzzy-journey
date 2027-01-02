"""The men who stand on the army counters: modelled, lit and painted like cast figures. Writes godot/data/soldiers.pic.
  <python with bpy, pillow, scikit-image> tools/forge3d/soldiers.py render DIR [name ...]     one picture and one coat mask per figure
  <same> tools/forge3d/soldiers.py sheet DIR                                                  puts them on the sheet
Sheet: 8 columns; for every row of figures two rows of cells: the whole figure, then only its coat in grey, which the game tints with the country's colour.
The order of the figures is the game's (TBScenes.man_of). 1 unit = about a metre: a man is 1.86 high, +Z is to the eye, his left hand is at +X."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from kit3d import *
import kit3d as K
from sculpt import Clay
import tanks

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CW, CH, SS, COLS = 192, 256, 3, 8
TALL = 2.18                                                     # how many units a cell is high
K.SPEC.update({
    "coat": ("C4C4C4", "FFFFFF", "343434", 0, .72, .22, 9), "plate": ("C4C4C4", "FFFFFF", "303030", 0, .42, .05, 6), "silver": ("C6CED6", "FFFFFF", "3E464E", 1, .28, .05, 9), "mail": ("8E969E", "E2E8EE", "24282C", 1, .42, .10, 9),
    "face": ("DDA27A", "FFD9B4", "7A3E24", 0, .55, .05, 8), "face2": ("B67B52", "E8B488", "582C16", 0, .55, .05, 8), "face3": ("6E4630", "A87856", "2C160C", 0, .5, .05, 8),
    "linen": ("DCD0B4", "FFF8E6", "6E5C40", 0, .8, .2, 9), "buff": ("B49468", "DEC294", "4E3820", 0, .8, .2, 9), "navy": ("2C3648", "5E6C86", "0C1018", 0, .8, .2, 9), "khaki": ("7A7350", "AAA27C", "2E2A1A", 0, .8, .2, 9), "olive": ("4E5638", "828C62", "1C2012", 0, .7, .2, 9),
    "fur": ("5A3C24", "9A7048", "1E1008", 0, .95, .9, 22), "furw": ("D8CDB8", "FFFFFF", "6E604C", 0, .95, .9, 22), "hair": ("3A2416", "6E4A2E", "120A06", 0, .7, .6, 20), "blond": ("B07A38", "E0B070", "4A2E10", 0, .7, .6, 20), "grey": ("8E8A82", "C8C4BC", "36342F", 0, .7, .6, 20),
    "scarlet": ("B4281E", "EE6E50", "480A06", 0, .6, .2, 9), "hide": ("A8784C", "DCB084", "4A2C14", 0, .75, .5, 7), "spot": ("C8923E", "F0C478", "5A3810", 0, .75, .3, 9), "rubber": ("2E2C29", "6E6A62", "0C0B0A", 0, .8, .3, 9), "web": ("6E6A50", "A09C7C", "26241A", 0, .85, .3, 12),
    "jadeg": ("3E8A5E", "8CD0A4", "0E3420", 0, .5, .2, 8), "lacq": ("2A211C", "7A6450", "0C0806", 0, .25, .08, 8)})
V = .0125
# ------------------------------------------------------------------ a body
def face(m="face", beard=None, mous=None, hair=None, long=False):
    c = Clay(True); c.ell((0, 1.72, 0), (.120, .135, .135)); c.ell((0, 1.632, .034), (.086, .084, .095), k=.06); c.cap((0, 1.72, .125), (0, 1.668, .158), .015, .025, k=.02); c.ell((.025, 1.664, .140), (.015, .012, .015), k=.01)
    c.cap((.018, 1.736, .128), (.088, 1.745, .098), .018, k=.02); c.ell((.062, 1.668, .100), (.034, .028, .03), k=.03); c.ell((.124, 1.69, -.005), (.014, .036, .024), k=.015)
    c.ell((.046, 1.714, .140), (.025, .013, .022), k=.012, cut=True); c.cap((0, 1.617, .134), (.030, 1.619, .126), .009, k=.01); c.cap((0, 1.603, .130), (.024, 1.604, .124), .010, k=.01)
    c.cap((0, 1.42, -.02), (0, 1.60, 0), .075, .066, k=.05); c.mesh(m, .0075)
    for s in (-1, 1): sph((s * .046, 1.714, .116), .0125, "black")
    if beard:
        b = Clay(True); b.ell((0, 1.585, .060), (.082, .075, .088)); b.cap((.085, 1.60, .05), (.112, 1.69, .01), .030, .018, k=.03); b.cap((0, 1.56, .09), (0, 1.50, .10), .05, .02, k=.05); b.ell((0, 1.618, .145), (.030, .012, .03), k=.01, cut=True); b.mesh(beard, .0085)
    if mous or beard: b = Clay(True); b.path([(.004, 1.640, .150), (.040, 1.634, .136), (.070, 1.612, .110)], [.016, .017, .009], k=.02); b.mesh(mous or beard, .0075)
    if hair: b = Clay(True); b.ell((0, 1.735, -.022), (.131, .140, .135)); b.box((0, 1.60, .20), (.3, .16, .14), cut=True, k=.01); b.ell((.10, 1.60, -.06), (.045, .09, .06), k=.04) if long else b.box((0, 1.50, 0), (.3, .125, .3), cut=True, k=.02); b.mesh(hair, .0085)

def lames(P, d, row=.055, n=26, amp=.007):
    """rows of small plates, each row under the edge of the one above"""
    y = P[..., 1] / row; f = y - np.floor(y); a = np.arctan2(P[..., 2], P[..., 0]) * n / (2 * math.pi) + .5 * (np.floor(y) % 2); g = np.abs(a - np.floor(a) - .5)
    return d + amp * (f - .5) * 1.6 + np.where(g > .43, amp * .7, 0)
def rings(P, d, amp=.0035): return d + amp * np.sin(P[..., 1] * 210) * np.sin((P[..., 0] + P[..., 2]) * 190)
def bands(row=.07, amp=.010): return lambda P, d: d + amp * (1 - 2 * np.abs(P[..., 1] / row - np.floor(P[..., 1] / row) - .5)) * -1
def folds(P, d, amp=.006): return d + amp * np.sin(P[..., 0] * 34 + P[..., 1] * 26) * np.sin(P[..., 1] * 15 + P[..., 2] * 24)

def torso(m, k=1.0, warp=folds, y0=.90):
    c = Clay(True); c.ell((0, 1.27, .005), (.235 * k, .235, .158 * k)); c.ell((0, 1.06, .005), (.190 * k, .19, .142 * k), k=.08); c.ell((0, .93, 0), (.205 * k, .12, .150 * k), k=.06); c.cap((0, 1.405, -.01), (.225, 1.405, -.01), .088 * k, .080 * k, k=.08)
    c.ell((.10, 1.32, .09), (.11 * k, .09, .075 * k), k=.05)
    if y0 > .90: c.box((0, y0 - .5, 0), (1, .5, 1), cut=True, k=.01)
    return c.mesh(m, V, warp)
def skirt(m, y1=.60, y0=1.08, r0=.195, r1=.30, n=9, amp=.022, split=0.0, z=.78, warp=None, back=0.0, ph=0.0):
    """cloth that hangs from the belt: folds deepen as it falls; split: an opening in front, in units at the hem"""
    def f(P):
        y = P[..., 1]; t = np.clip((y0 - y) / (y0 - y1), 0, 1); x, zz = P[..., 0], P[..., 2] / z - back * t; a = np.arctan2(zz, x); r = np.hypot(x, zz); R = r0 + (r1 - r0) * t ** .8 + amp * t * np.sin(a * n + ph + 1.2 * np.sin(a * 2))
        d = np.maximum(r - R, .0 - (r - R + .05)) if split else r - R
        if split: d = np.maximum(d, np.where(P[..., 2] > 0, split * t - np.abs(x), -9))
        return np.maximum(d * .8, np.maximum(y1 - y, y - y0))
    c = Clay(); c.fn(f, (-r1 - .05, y1, -r1 - .05), (r1 + .05, y0, r1 + .05 + back)); return c.mesh(m, V, warp)

LEG = {1: ((.105, .95, 0), (.140, .53, .055), (.165, .12, -.005)), -1: ((-.105, .95, 0), (-.150, .53, .02), (-.190, .12, -.055))}
def legs(m, boot="leather", top=.34, r=(.105, .078, .056), warp=folds, toe=None, bare=None):
    for s in (1, -1):
        h, kn, an = LEG[s]; c = Clay(); c.path([h, kn, (an[0], an[1] + .02, an[2])], list(r), k=.05); c.mesh(m, V, warp)
        t = (top - an[1]) / (kn[1] - an[1]); p = tuple(an[i] + (kn[i] - an[i]) * t for i in range(3)); ca = r[2] + (r[1] - r[2]) * t + .016
        b = Clay(); b.cap((an[0], .10, an[2]), p, .066, ca, k=.03); b.cap((an[0], .055, an[2] - .03), (an[0] + s * .035, .048, an[2] + .150), .056, .050, k=.05); b.box((an[0], -.05, an[2]), (.4, .05, .4), cut=True, k=.005)
        b.cap((p[0], p[1] - .0, p[2]), (p[0], p[1] + .008, p[2]), ca + .010, k=.01); b.box((p[0], p[1] + .085, p[2]), (.2, .07, .2), cut=True, k=.005); b.mesh(boot, .011)
def arm(s, elbow, hand, m, skin="face", r=(.082, .066, .047), cuff=None, bare=False, warp=folds, sh=(.255, 1.40, -.005)):
    a = (s * sh[0], sh[1], sh[2]); c = Clay(); e = np.array(elbow); h = np.array(hand); w = h + (e - h) * .17; c.path([a, tuple(e), tuple(w)], list(r), k=.05); c.mesh(skin if bare else m, V, None if bare else warp)
    if cuff: q = h + (e - h) * .34; c = Clay(); c.cap(tuple(w), tuple(q), .056, .064); c.mesh(cuff, .011)
    fist(hand, skin); return hand
def fist(h, m="face"):
    c = Clay(); c.ell(h, (.046, .050, .046)); 
    for i in range(4): c.cap((h[0] - .030, h[1] + .030 - .020 * i, h[2] + .036), (h[0] + .026, h[1] + .030 - .020 * i, h[2] + .042), .0125, k=.008)
    c.mesh(m, .0085)
def belt(m="leather", y=1.045, r=.208, buckle="brass", w=.030, z=.79):
    lathe([(r - .03, -w), (r, -w), (r + .008, -w * .6), (r + .008, w * .6), (r, w), (r - .03, w)], m, (0, y, .005), scale=(1, 1, z))
    if buckle: box((0, y, r * z + .016), (.068, .060, .016), buckle, .012)
def strap(a, b, m="leather", w=.022, bulge=.17):
    """a strap over the chest, from shoulder to hip"""
    a, b = Vector(a), Vector(b); pts = []
    for i in range(9):
        t = i / 8; p = a.lerp(b, t); k = math.sin(math.pi * t); pts.append((p.x, p.y, p.z + bulge * k ** .6 * .55))
    c = Clay(); c.path(pts, w, k=.01, flat=("z", .5)); return c.mesh(m, .010)
def buttons(x, y0, y1, n, z=.165, m="brass", r=.013):
    for i in range(n): y = y0 + (y1 - y0) * i / max(1, n - 1); sph((x, y, z - .05 * (1.27 - y) ** 2), r, m, (1, 1, .6))
def cloak(m, y1=.35, w=.34, pin="brass"):
    def f(P):
        y = P[..., 1]; t = np.clip((1.47 - y) / (1.47 - y1), 0, 1); zc = -.13 - .10 * t - .03 * np.sin(P[..., 0] * 26 + 2) * t + .55 * P[..., 0] ** 2 * (1 - .4 * t); W = .25 + (w - .25) * t
        return np.maximum(np.maximum(np.abs(P[..., 2] - zc) - .018, np.abs(P[..., 0]) - W) * .8, np.maximum(y1 - y, y - 1.49))
    c = Clay(); c.fn(f, (-w - .03, y1, -.34), (w + .03, 1.49, .1)); c.cap((-.20, 1.455, .04), (.20, 1.455, .04), .050, k=.04); c.mesh(m, V)
    if pin: sph((-.13, 1.45, .098), .028, pin, (1, 1, .5))

# ------------------------------------------------------------------ arms
def pole(a, b, r=.0135, m="wood"): return tube([a, b], r, m, straight=True)
def point(tip, d, L=.17, w=.036, m="silver"):
    """a leaf of steel; tip: where it ends, d: the way it points"""
    d = Vector(d).normalized(); o = ext([(0, 0), (w * .55, -L * .28), (w, -L * .62), (.012, -L), (-.012, -L), (-w, -L * .62), (-w * .55, -L * .28)], .020, m, bev=.008); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = Vector((0, 1, 0)).rotation_difference(d); o.location = tip; return o
def spear(h, top=2.16, foot=.03, lean=0.0, L=.18, w=.036, m="silver"):
    x, y, z = h; u = (x + lean * (top - y), top, z); pole((x - lean * (y - foot), foot, z), (x + lean * (top - y - L * .8), top - L * .8, z)); point(u, (lean, 1, 0), L, w, m); lathe([(0, -.03), (.022, -.03), (.019, .03), (0, .03)], "brass", (x + lean * (top - y - L), top - L, z)); return u
def sword(h, d, L=.62, m="silver", grip="leather", guard="brass", curve=0.0, w=.026, up=(0, 0, 1)):
    """from the fist h along d"""
    d = Vector(d).normalized(); n = d.cross(Vector(up)).normalized(); h = Vector(h); c = Clay(); pts = []
    for i in range(9): t = i / 8; pts.append(tuple(h + d * (.05 + L * t) + n * curve * (t ** 2)))
    c.path(pts, [w, w, w, w, w, w * .95, w * .9, w * .75, .006], k=0, flat=("z", .42)); c.mesh(m, .0055); pole(tuple(h - d * .09), tuple(h + d * .05), .016, grip); sph(tuple(h - d * .10), .026, guard); pole(tuple(h + d * .05 - n * .075), tuple(h + d * .05 + n * .075), .013, guard)
def gun(butt, muzzle, bayonet=.24, old=False, m="wood", clip=False):
    a, b = Vector(butt), Vector(muzzle); d = (b - a).normalized(); L = (b - a).length; dn = Vector((0, -1, 0)); dn = (dn - d * dn.dot(d)).normalized(); s = Clay(); P = lambda t, o=0.0: tuple(a + d * L * t + dn * o)
    s.cap(P(0, .050), P(.05, .045), .030, .034); s.cap(P(.02, .030), P(.22, .012), .046, .026, k=.03); s.cap(P(.20, .012), P(.82 if old else .66, .010), .025, .019, k=.03); s.mesh(m, .0095); pole(P(.28, -.012), P(1, -.006), .0135, "iron")
    sph(P(.27, -.010), .024, "steel", (1, 1.1, 1)); 
    for t in (.48, .64) + ((.78,) if old else ()): lathe([(.0, -.010), (.026, -.010), (.026, .010), (0, .010)], "brass" if old else "iron", P(t, .004)).rotation_euler = Vector((0, 1, 0)).rotation_difference(d).to_euler()
    if clip: q = Clay(); q.cap(P(.36, .03), P(.35, .11), .022); q.mesh("iron", .009)
    if bayonet: point(tuple(b + d * bayonet), d, bayonet + .03, .013)
def bow(h, H=.95, m="wood", tilt=12, depth=.17):
    p = [(depth * (1 - (2 * t - 1) ** 2) + .05 * math.cos(math.pi * 4 * (t - .5)) * (abs(2 * t - 1) ** 3), (t - .5) * H, 0) for t in [i / 14 for i in range(15)]]; o = tube(p, .017, m, radii=[.55 + .6 * math.sin(math.pi * i / 14) for i in range(15)]); e = tube([(p[0][0], p[0][1], 0), (p[-1][0], p[-1][1], 0)], .0035, "linen", straight=True)
    q = group([o, e], rot=(0, 20, tilt)); q.location = Vector(h) - Matrix.Rotation(math.radians(tilt), 4, "Z") @ Vector((depth, 0, 0)); return q
def quiver(c=(-.20, 1.02, -.10), m="leather", tilt=18, n=6):
    o = [cyl((0, 0, 0), .060, .40, m, bev=.01, r2=.072), cyl((0, .17, 0), .078, .04, "brass", bev=.01)]
    for i in range(n): a = 6.28 * i / n; x, z = .038 * math.cos(a), .038 * math.sin(a); o += [pole((x, .1, z), (x * 1.2, .33, z * 1.2), .006), box((x * 1.2, .31, z * 1.2), (.030, .075, .006), "linen", .003, (0, i * 50, 0))]
    group(o, c, (0, 0, tilt))

def shield(shape, c, rot, size, m="coat", rim="brass", t=.016, bow_=.5, boss=None, pattern=None, rw=.026, k=1.0):
    """shape(x, y) -> signed distance of its outline; bow_: how much it bends round the arm; pattern: [(distance function, material)] painted on it"""
    w, h = size; cur = lambda P: -bow_ * (P[..., 0] ** 2 + (k - 1) * P[..., 1] ** 2); obj = []
    def part(ff, lo, hi, mm, v=.0095): q = Clay(); q.fn(lambda P: np.maximum(ff(P[..., 0], P[..., 1]), np.maximum(cur(P) + lo - P[..., 2], P[..., 2] - cur(P) - hi)) * .85, (-w - .02, -h - .02, -bow_ * max(w, h) ** 2 - .05), (w + .02, h + .02, .07)); o = q.mesh(mm, v); obj.append(o)
    part(shape, -t, t, m)
    if rim: part(lambda x, y: np.maximum(shape(x, y), -(shape(x, y) + rw)), -t - .006, t + .012, rim)
    for ff, mm in pattern or []: part(lambda x, y: np.maximum(shape(x, y) + rw * .7, ff(x, y)), -.002, t + .007, mm)
    if boss: obj.append(sph((0, 0, t), boss[0], boss[1], (1, 1, .62))); obj.append(lathe([(0, 0), (boss[0] * 1.45, 0), (boss[0] * 1.45, .010), (0, .018)], boss[1], (0, 0, t), (90, 0, 0)))
    return group(obj, c, rot)
def R_(w, h, r=.05): return lambda x, y: np.hypot(np.maximum(np.abs(x) - w + r, 0), np.maximum(np.abs(y) - h + r, 0)) + np.minimum(np.maximum(np.abs(x) - w + r, np.abs(y) - h + r), 0) - r
def O_(w, h=None): h = h or w; return lambda x, y: (np.hypot(x / w, y / h) - 1) * min(w, h)
def heater(w, h):
    def f(x, y):
        t = np.clip((h * .35 - y) / (h * 1.35), 0, 1); W = w * np.sqrt(np.clip(1 - t ** 1.9, 0, 1)); return np.maximum(np.abs(x) - W, np.maximum(y - h, -h - y)) * .8
    return f
def kite(w, h):
    def f(x, y):
        up = h - w; r = np.hypot(x, y - up) - w; t = np.clip((up - y) / (h + up), 0, 1); low = np.maximum(np.abs(x) - w * (1 - t ** 1.5), -h - y) * .9; return np.where(y > up, r, low)
    return f

# ------------------------------------------------------------------ what they wear on their heads; y 1.72 is the middle of the head
def dome(prof, m, z=1.1, y=1.75, c=(0, 0, -.004)): return lathe([(r, h) for r, h in prof], m, (c[0], y + c[1], c[2]), scale=(1, 1, z))
def aventail(m="mail", y1=1.50, r=.20, open_=.090):
    c = Clay()
    def f(P):
        y = P[..., 1]; t = np.clip((1.78 - y) / (1.78 - y1), 0, 1); R = .142 + (r - .142) * t ** 1.3; rr = np.hypot(P[..., 0], P[..., 2] / 1.08); return np.maximum(np.maximum(np.maximum(rr - R, R - .03 - rr), np.maximum(y1 - y, y - 1.80)), np.where(P[..., 2] > 0, open_ - np.abs(P[..., 0]), -9))
    c.fn(f, (-.24, y1, -.26), (.24, 1.80, .26)); return c.mesh(m, .0085, rings)
def turban(m="linen", k=1.0, y=1.845, jewel=None):
    c = Clay(); c.ell((0, y, -.012), (.176 * k, .100 * k, .182 * k)); c.ell((0, y + .050 * k, -.02), (.130 * k, .090 * k, .135 * k), k=.05)
    c.mesh(m, .0085, lambda P, d: d + .011 * np.abs(np.sin((P[..., 1] - y) * 46 + np.where(P[..., 2] > -.02, 1, -1) * P[..., 0] * 17)) - .004)
    if jewel: sph((0, y + .01, .178 * k), .024, jewel); c = Clay(); c.path([(0, y + .03, .172 * k), (.01, y + .14, .165 * k), (.045, y + .22, .14 * k)], [.012, .024, .008], k=.02); c.mesh("linen", .0085)

def heroic(leg=.84, head=1.16):
    """the build of a cast figure: shorter legs, a larger head; everything becomes plain meshes on the way"""
    dg = bpy.context.evaluated_depsgraph_get(); bpy.context.view_layer.update(); old = list(K.PARTS); K.PARTS.clear(); low = 1.0 * (1 - leg)
    for o in old:
        ev = o.evaluated_get(dg); me = bpy.data.meshes.new_from_object(ev, depsgraph=dg); M = np.array(ev.matrix_world); v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", v); v = v.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
        if np.linalg.det(M[:3, :3]) < 0: me.flip_normals()
        t = np.clip((v[:, 1] - 1.46) / .10, 0, 1) * np.clip((.36 - np.abs(v[:, 0])) / .04, 0, 1) * np.clip((.36 - np.abs(v[:, 2])) / .04, 0, 1); q = 1 + (head - 1) * t
        v[:, 0] *= q; v[:, 2] *= q; v[:, 1] = np.where(v[:, 1] < 1.0, v[:, 1] * leg, 1.50 + (v[:, 1] - 1.50) * q - low)
        me.vertices.foreach_set("co", v.ravel()); me.update(); n = bpy.data.objects.new("h", me); bpy.context.collection.objects.link(n); K.PARTS.append(n); o.hide_render = True
FIG = {}
def fig(f): FIG[f.__name__.rstrip("_")] = f; return f
@fig
def legionary():
    legs("face", "leather", .24, warp=None); skirt("coat", .60, 1.06, .19, .285, 12, .024); torso("coat"); face(hair="hair")
    c = Clay(True); c.ell((0, 1.25, .010), (.268, .265, .200)); c.ell((0, 1.07, .005), (.222, .15, .170), k=.06); c.ell((0, 1.34, .10), (.18, .10, .10), k=.06); c.box((0, 1.72, 0), (1, .28, 1), cut=True, k=.01); c.box((0, .80, 0), (1, .18, 1), cut=True, k=.01); c.mesh("silver", .0105, bands(.072, .013))
    for s in (-1, 1):
        c = Clay()
        for i in range(4): c.cap((s * (.205 + .030 * i), 1.478 - .034 * i, -.10), (s * (.205 + .030 * i), 1.478 - .034 * i, .10), .040, k=.006)
        c.mesh("silver", .0095)
    for i in range(5): box((-.10 + .05 * i, .93, .190 - .02 * abs(i - 2)), (.032, .20, .012), "leather", .008); sph((-.10 + .05 * i, .86, .200 - .02 * abs(i - 2)), .012, "brass"); sph((-.10 + .05 * i, .92, .200 - .02 * abs(i - 2)), .012, "brass")
    belt(); arm(-1, (-.40, 1.17, .02), (-.44, 1.22, .24), "coat", r=(.088, .060, .045)); spear((-.44, 1.22, .24), 2.14, L=.24, w=.022)
    dome([(.150, -.02), (.152, .03), (.142, .09), (.110, .145), (.055, .175), (0, .182)], "silver"); c = Clay(True); c.cap((.118, 1.72, .045), (.100, 1.60, .085), .038, .030, k=.01, flat=("x", .5)); c.path([(0, 1.705, -.16), (.10, 1.69, -.13), (.165, 1.69, -.03)], .020, k=.01, flat=("y", .5)); c.cap((0, 1.800, .165), (.11, 1.792, .115), .016, k=.01); c.mesh("silver", .0085)
    c = Clay()
    for i in range(15): a = math.radians(38 + 12 * i); c.cap((0, 1.77 + .165 * math.sin(a), -.01 + .165 * math.cos(a)), (0, 1.775 + .265 * math.sin(a), -.01 + .255 * math.cos(a)), .020, .024, k=.012)
    c.mesh("scarlet", .0095); arm(1, (.40, 1.16, .05), (.34, 1.06, .26), "coat")
    w = lambda x, y: np.minimum(np.maximum(np.abs(x) - .012, np.abs(y) - .33), np.maximum(np.abs(np.abs(y) - .14 - 1.1 * np.abs(x)) - .018, np.abs(x) - .14))
    shield(R_(.215, .40, .05), (.34, .92, .36), (4, 14, 0), (.22, .41), bow_=1.9, boss=(.060, "brass"), pattern=[(w, "gold")])
@fig
def celt():
    legs("buff", "leather", .22); skirt("coat", .66, 1.06, .195, .265, 9, .016); torso("coat"); belt("leather", r=.212); face("face", beard=None, mous="blond", hair="blond", long=True); cloak("green", .42)
    torus((0, 1.505, .02), .098, .020, "gold", (78, 0, 0)); dome([(.150, .0), (.152, .035), (.138, .10), (.085, .155), (.030, .18), (.024, .22), (0, .235)], "bronze"); lathe([(.14, -.012), (.165, -.008), (.165, .012), (.14, .018)], "gold", (0, 1.768, -.004), scale=(1, 1, 1.1))
    c = Clay(True); c.cap((.126, 1.74, .035), (.108, 1.62, .07), .040, .030, k=.01, flat=("x", .45)); c.mesh("bronze", .0085); c = Clay(); c.path([(0, 1.99, 0), (-.01, 2.07, -.05), (-.02, 2.03, -.17), (-.01, 1.88, -.25)], [.016, .036, .040, .010], k=.03); c.mesh("scarlet", .0095)
    arm(-1, (-.40, 1.15, .02), (-.44, 1.20, .24), "coat", bare=True, r=(.080, .062, .045)); spear((-.44, 1.20, .24), 2.14, L=.30, w=.045, m="steel"); torus((-.415, 1.27, .12), .062, .012, "gold", (60, 0, 0)); arm(1, (.40, 1.16, .05), (.34, 1.05, .26), "coat", bare=True)
    spin = lambda x, y: np.minimum.reduce([np.abs(np.hypot(x - .085 * math.cos(a), (y / 1.45) - .085 * math.sin(a)) - .062) - .012 for a in (1.57, 3.67, 5.76)])
    shield(O_(.225, .40), (.34, .92, .36), (4, 14, 0), (.23, .41), rim="bronze", bow_=.6, boss=(.055, "iron"), pattern=[(spin, "linen")])
@fig
def parthian():
    legs("buff", "leather", .40); skirt("coat", .50, 1.06, .20, .30, 9, .024, split=.05); torso("coat"); torso("bronze", 1.14, lames, y0=1.02); belt("leather", r=.236, buckle="gold"); face("face2", beard="hair", hair="hair")
    dome([(.150, .0), (.152, .03), (.140, .10), (.100, .175), (.045, .25), (.010, .31), (0, .32)], "bronze"); lathe([(.14, -.015), (.160, -.012), (.160, .016), (.14, .02)], "gold", (0, 1.768, -.004), scale=(1, 1, 1.1)); aventail("bronze", 1.52, .19, .095)
    for s in (-1, 1): c = Clay(); c.ell((s * .275, 1.40, 0), (.095, .11, .115)); c.mesh("bronze", .010, lames)
    arm(-1, (-.41, 1.18, .02), (-.33, 1.10, .24), "coat", "face2", cuff="leather"); arm(1, (.42, 1.20, .06), (.44, 1.24, .30), "coat", "face2", cuff="leather"); bow((.44, 1.24, .30), 1.15); quiver((-.24, 1.0, .02), "scarlet"); sword((-.33, 1.10, .24), (-.25, -1, .05), .55, curve=0)
@fig
def han():
    legs("navy", "lacq", .30); skirt("coat", .46, 1.06, .20, .30, 9, .022); torso("coat"); torso("lacq", 1.15, lambda P, d: lames(P, d, .062, 22, .009), y0=.98); belt("scarlet", r=.238, buckle="jadeg"); face("face", mous="hair", beard="hair")
    c = Clay()
    for s in (-1, 1): c.ell((s * .275, 1.385, 0), (.098, .13, .12), k=.0)
    c.mesh("lacq", .010, lambda P, d: lames(P, d, .05, 14, .008)); strap((-.10, 1.47, .10), (-.10, 1.0, .17), "scarlet", .012, .03); strap((.10, 1.47, .10), (.10, 1.0, .17), "scarlet", .012, .03)
    dome([(.150, -.03), (.152, .03), (.142, .09), (.108, .15), (.050, .18), (.030, .20), (.030, .24), (0, .25)], "lacq"); c = Clay(True); c.cap((.126, 1.72, .03), (.118, 1.60, .05), .040, .034, k=.01, flat=("x", .45)); c.mesh("lacq", .0085, lambda P, d: lames(P, d, .04, 20, .005)); lathe([(.145, -.02), (.162, -.02), (.160, .008), (.145, .012)], "iron", (0, 1.768, -.004), scale=(1, 1, 1.1))
    c = Clay(); c.path([(0, 1.95, 0), (-.01, 2.02, -.02), (-.03, 2.06, -.09), (-.03, 2.02, -.17)], [.022, .034, .038, .010], k=.03); c.mesh("scarlet", .0095)
    arm(-1, (-.40, 1.16, .02), (-.44, 1.20, .24), "coat", cuff="scarlet"); u = spear((-.44, 1.20, .24), 2.16, L=.20, w=.026); c = Clay(); c.path([(-.44, 1.93, .24), (-.55, 1.925, .24), (-.66, 1.88, .24)], [.026, .024, .004], k=.01, flat=("z", .35)); c.path([(-.44, 1.90, .24), (-.43, 1.80, .24)], [.02, .012], k=.01, flat=("z", .35)); c.mesh("silver", .0085); sph((-.44, 1.78, .24), .032, "scarlet", (1, 1.5, 1))
    arm(1, (.40, 1.15, .05), (.33, 1.05, .24), "coat", cuff="scarlet"); shield(R_(.17, .30, .10), (.34, 1.00, .34), (4, 14, 0), (.18, .31), rim="gold", bow_=1.2, pattern=[(lambda x, y: np.abs(np.hypot(x, y) - .085) - .012, "gold"), (lambda x, y: np.maximum(np.abs(x) - .010, np.abs(np.abs(y) - .19) - .06), "gold")], boss=(.035, "gold"))
@fig
def african():
    legs("face3", "face3", .16, warp=None); torso("face3", warp=None); skirt("coat", .62, 1.02, .20, .285, 10, .024); belt("leather", 1.01, .212, "gold"); face("face3", hair="lacq")
    c = Clay(); c.fn(lambda P: np.maximum(np.abs(np.hypot(P[..., 0] * 1.0, P[..., 2] * 1.25) - .10 - .55 * (1.50 - P[..., 1])) - .012, np.maximum(1.33 - P[..., 1], P[..., 1] - 1.49)), (-.24, 1.33, -.2), (.24, 1.49, .24)); c.mesh("gold", .009, lambda P, d: d + .004 * np.sin(P[..., 1] * 170)); strap((.17, 1.47, .06), (-.16, 1.03, .12), "spot", .034, .15)
    lathe([(.126, -.012), (.142, -.012), (.142, .022), (.126, .022)], "gold", (0, 1.775, -.005), scale=(1, 1, 1.1))
    for i in range(5): a = -36 + 18 * i; c = Clay(); x = math.sin(math.radians(a)); y = math.cos(math.radians(a)); c.path([(x * .10, 1.82 + y * .02, .03), (x * .18, 1.82 + y * .15, .02), (x * .26, 1.81 + y * .235, -.01)], [.016, .030, .008], k=.02, flat=("z", .45)); c.mesh(("linen", "scarlet")[i % 2], .0085)
    arm(-1, (-.40, 1.16, .02), (-.44, 1.20, .24), "coat", "face3", bare=True, r=(.080, .060, .043)); spear((-.44, 1.20, .24), 2.14, L=.34, w=.050, m="steel"); arm(1, (.40, 1.16, .05), (.34, 1.05, .26), "coat", "face3", bare=True, r=(.080, .060, .043))
    for s in (-1, 1): torus((s * .345, 1.285, .01), .078, .012, "gold", (64, 0, s * 30)); 
    shield(O_(.205, .39), (.34, .92, .36), (4, 14, 0), (.21, .40), "hide", "leather", bow_=1.2, pattern=[(lambda x, y: np.maximum(np.abs(x) - .020, np.abs(y) - .34), "coat"), (lambda x, y: np.maximum(np.abs(np.abs(x) - .075) - .018, np.abs(np.sin(y * 32)) - .62), "coat")], boss=(.032, "iron"))
@fig
def indian():
    legs("linen", "scarlet", .15, (.110, .088, .060)); skirt("coat", .48, 1.08, .20, .315, 12, .028, split=.03); torso("coat"); belt("scarlet", 1.04, .212, "gold", .040); face("face2", mous="lacq", beard="lacq"); turban("scarlet", .98, jewel="gold")
    c = Clay(True); c.ell((0, 1.26, .005), (.248, .15, .172)); c.box((0, 1.26, 0), (.6, .13, .6), cut=False, k=0) if 0 else None; c.mesh("mail", .0095, rings); box((0, 1.27, .178), (.20, .19, .018), "silver", .03, (-4, 0, 0)); box((0, 1.27, .190), (.13, .12, .012), "gold", .03, (-4, 0, 0)); tube([(-.14, 1.47, .08), (-.09, 1.38, .165), (0, 1.345, .195), (.09, 1.38, .165), (.14, 1.47, .08)], .012, "gold")
    arm(-1, (-.41, 1.17, .02), (-.43, 1.16, .26), "coat", "face2", cuff="silver"); sword((-.43, 1.16, .26), (-.10, 1, .04), .66, curve=-.20, guard="gold", w=.032); arm(1, (.40, 1.16, .05), (.34, 1.05, .26), "coat", "face2", cuff="silver")
    bosses = [(lambda x, y, a=a: np.hypot(x - .10 * math.cos(a), y - .10 * math.sin(a)) - .028, "gold") for a in (.78, 2.36, 3.93, 5.5)]
    shield(O_(.245), (.35, 1.02, .35), (4, 14, 0), (.25, .25), rim="gold", bow_=1.0, k=2, pattern=bosses + [(lambda x, y: np.abs(np.hypot(x, y) - .178) - .006, "gold")])
@fig
def jaguar():
    legs("spot", "leather", .16, warp=None); torso("spot", 1.03, None); skirt("coat", .66, 1.02, .20, .25, 10, .012); belt("linen", 1.01, .212, None); c = Clay(); c.cap((0, .98, .19), (0, .60, .21), .055, .070, flat=("z", .25)); c.mesh("coat", .011); face("face2")
    rng = np.random.RandomState(4)
    for i in range(60):                                                                       # the spots of the pelt
        y = .98 + .46 * (i // 10 + .2 + .6 * rng.rand()) / 6; a = math.radians(-10 + 20 * (i % 10 + .2 + .6 * rng.rand())); t = (y - 1.27) / .24; r = .236 * math.sqrt(max(.05, 1 - t * t)) if y > 1.16 else .196; sph((r * math.cos(a), y, .005 + r * .70 * math.sin(a)), rng.uniform(.013, .021), "lacq", (1, 1.2, .8))
    c = Clay(True); c.ell((0, 1.765, -.03), (.165, .155, .165)); c.ell((0, 1.80, .14), (.092, .060, .095), k=.05); c.ell((.10, 1.91, -.02), (.040, .050, .025), k=.02); c.ell((0, 1.655, .17), (.105, .100, .14), cut=True, k=.02); c.ell((.062, 1.845, .125), (.022, .014, .03), cut=True, k=.01); c.cap((.12, 1.70, .02), (.11, 1.58, .04), .05, .035, k=.03); c.mesh("spot", .0085)
    for s in (-1, 1):
        sph((s * .060, 1.846, .118), .017, "gold"); point((s * .050, 1.705, .195), (0, -1, 0), .060, .012, "bone"); sph((s * .052, 1.50, .11), .020, "jadeg")
    sph((0, 1.815, .232), .020, "lacq", (1.5, 1, .8))
    for i in range(7): a = -54 + 18 * i; x = math.sin(math.radians(a)); y = math.cos(math.radians(a)); c = Clay(); c.path([(x * .13, 1.84 + y * .06, -.08), (x * .22, 1.82 + y * .17, -.11), (x * .29, 1.80 + y * .25, -.15)], [.014, .030, .010], k=.02, flat=("z", .4)); c.mesh(("jadeg", "scarlet")[i % 2], .0085)
    arm(-1, (-.41, 1.16, .02), (-.43, 1.15, .26), "spot", "face2", warp=None); box((-.455, 1.47, .27), (.085, .52, .028), "wood", .012, (0, 0, 3))
    for s in (-1, 1):
        for i in range(6): box((-.455 + s * .052 - .0, 1.27 + .078 * i, .27), (.034, .062, .014), "black", .004, (0, 0, 3))
    arm(1, (.40, 1.16, .05), (.34, 1.05, .26), "spot", "face2", warp=None); shield(O_(.235), (.35, 1.02, .35), (4, 14, 0), (.24, .24), rim="gold", bow_=.3, pattern=[(lambda x, y: np.maximum(np.abs(y - .10 * np.sign(np.sin(x * 38)) * .35) - .030, np.abs(x) - .3), "linen"), (lambda x, y: np.hypot(x, y - .12) - .030, "gold"), (lambda x, y: np.hypot(x, y + .12) - .030, "gold")])
    for i in range(7): c = Clay(); x = .17 + .055 * i; c.path([(x, .84, .37), (x + .004, .72, .36), (x, .62, .35)], [.016, .026, .006], k=.01, flat=("z", .4)); c.mesh(("linen", "jadeg")[i % 2], .0085)
@fig
def knight():
    legs("mail", "silver", .46, warp=rings); skirt("mail", .58, 1.04, .195, .26, 7, .010, warp=rings); skirt("coat", .46, 1.06, .205, .31, 9, .026, split=.06); torso("mail", 1.0, rings); torso("coat", 1.08, folds, y0=1.0); belt("leather", r=.222); cap_ = Clay(); cap_.cap((0, 1.46, 0), (0, 1.60, 0), .11, .10); cap_.mesh("mail", .01, rings)
    for s in (-1, 1): c = Clay(); c.ell((s * .270, 1.405, 0), (.100, .095, .115)); c.mesh("silver", .0095)
    lathe([(.0, -.20), (.120, -.20), (.145, -.17), (.150, -.02), (.145, .09), (.118, .150), (.060, .170), (0, .172)], "silver", (0, 1.72, .005), scale=(1, 1, 1.12)); box((0, 1.735, .166), (.25, .018, .03), "black", .006); box((0, 1.66, .170), (.020, .29, .020), "gold", .006); box((0, 1.757, .165), (.235, .014, .026), "gold", .006)
    for i in range(4):
        for s in (-1, 1): sph((s * (.045 + .022 * (i % 2)), 1.655 - .030 * i, .158), .008, "black")
    c = Clay()
    for s in (-1, 1): c.path([(s * .03, 1.885, 0), (s * .10, 1.96, 0), (s * .16, 2.06, -.02)], [.030, .034, .006], k=.02)
    c.mesh("coat", .0095); torus((0, 1.868, 0), .062, .022, "coat", (90, 0, 0))
    arm(-1, (-.41, 1.17, .02), (-.43, 1.16, .26), "mail", "steel", warp=rings, cuff="silver"); sword((-.43, 1.16, .26), (-.07, 1, .05), .76, w=.032); arm(1, (.40, 1.15, .05), (.33, 1.05, .24), "mail", "steel", warp=rings, cuff="silver")
    shield(heater(.215, .29), (.34, .98, .36), (4, 14, 0), (.22, .30), "linen", "silver", bow_=1.4, pattern=[(lambda x, y: np.minimum(np.abs(x) - .034, np.abs(y - .07) - .034), "coat")])
@fig
def rus():
    legs("buff", "scarlet", .40); skirt("mail", .60, 1.04, .20, .285, 7, .012, warp=rings); torso("mail", 1.04, rings); belt("leather", r=.214); cloak("coat", .30, .38); face("face", beard="blond")
    dome([(.150, -.01), (.152, .03), (.140, .09), (.102, .155), (.045, .23), (.014, .31), (.010, .36), (0, .365)], "silver"); lathe([(.14, -.016), (.162, -.014), (.162, .018), (.14, .024)], "gold", (0, 1.772, -.004), scale=(1, 1, 1.1)); box((0, 1.705, .176), (.028, .10, .016), "gold", .006); aventail("mail", 1.49, .205, .092); sph((0, 2.075, -.004), .016, "scarlet")
    for s in (-1, 1): c = Clay(); c.ell((s * .270, 1.395, 0), (.092, .085, .11)); c.mesh("silver", .0095)
    arm(-1, (-.40, 1.16, .02), (-.44, 1.20, .24), "mail", warp=rings, cuff="leather"); u = spear((-.44, 1.20, .24), 2.14, L=.26, w=.040, m="steel"); arm(1, (.40, 1.16, .05), (.34, 1.05, .26), "mail", warp=rings)
    shield(kite(.20, .43), (.34, .90, .36), (4, 14, 0), (.21, .44), rim="gold", bow_=1.3, pattern=[(lambda x, y: np.minimum(np.maximum(np.abs(x) - .016, np.abs(y - .18) - .13), np.maximum(np.abs(y - .20) - .016, np.abs(x) - .09)), "gold"), (lambda x, y: np.abs(np.hypot(x, y - .20) - .125) - .008, "gold")])
@fig
def sipahi():
    legs("linen", "scarlet", .36, (.118, .100, .060)); skirt("coat", .44, 1.06, .20, .32, 10, .028, split=.07); torso("coat"); torso("mail", 1.10, rings, y0=1.04); belt("scarlet", 1.045, .218, "gold", .040); face("face2", mous="hair", beard="hair")
    c = Clay(); c.cap((0, 1.27, .185), (0, 1.27, .188), .085, flat=None); c.box((0, 1.27, .30), (.3, .3, .100), cut=True, k=.005); c.mesh("silver", .009); torus((0, 1.27, .194), .085, .009, "gold")
    dome([(.140, .06), (.120, .14), (.080, .20), (.045, .255), (.016, .32), (.008, .39), (0, .395)], "silver"); turban("linen", .96, 1.835); aventail("mail", 1.50, .195, .094)
    for s in (-1, 1): c = Clay(); c.ell((s * .270, 1.395, 0), (.092, .085, .11)); c.mesh("silver", .0095)
    arm(-1, (-.41, 1.17, .02), (-.43, 1.16, .26), "coat", "face2", cuff="silver"); sword((-.43, 1.16, .26), (-.12, 1, .04), .70, curve=-.20, guard="gold", w=.030); arm(1, (.40, 1.16, .05), (.34, 1.05, .26), "coat", "face2", cuff="silver")
    shield(O_(.245), (.35, 1.02, .35), (4, 14, 0), (.25, .25), rim="gold", bow_=.9, k=2, boss=(.060, "gold"), pattern=[(lambda x, y: (np.hypot(x, y) - .135 - .022 * np.sin(np.arctan2(y, x) * 8)), "linen"), (lambda x, y: np.hypot(x, y) - .100, "coat")])
@fig
def mongol():
    legs("navy", "leather", .42); skirt("coat", .46, 1.06, .205, .31, 9, .022, split=.05); torso("coat"); torso("leather", 1.14, lambda P, d: lames(P, d, .060, 24, .009), y0=1.0); belt("lacq", r=.236, buckle="silver"); face("face2", mous="lacq", beard=None, hair="lacq")
    dome([(.148, .0), (.150, .03), (.138, .10), (.100, .165), (.050, .22), (.018, .27), (.010, .33), (0, .335)], "steel"); c = Clay(); c.path([(.155 * math.cos(u), 1.782, -.005 + .172 * math.sin(u)) for u in [6.283 * j / 20 for j in range(21)]], .036, k=.01); c.mesh("fur", .0095); c = Clay(True); c.cap((.135, 1.72, -.01), (.125, 1.58, .01), .038, .046, k=.01, flat=("x", .6)); c.mesh("leather", .0095)
    c = Clay(); c.path([(0, 2.03, 0), (-.02, 2.09, -.03), (-.03, 2.05, -.11), (-.02, 1.95, -.16)], [.012, .030, .034, .008], k=.03); c.mesh("scarlet", .0095)
    for s in (-1, 1): c = Clay(); c.ell((s * .280, 1.375, 0), (.095, .13, .115)); c.mesh("leather", .0095, lambda P, d: lames(P, d, .05, 14, .008))
    arm(-1, (-.41, 1.18, .02), (-.33, 1.08, .24), "coat", "face2", cuff="leather"); sword((-.33, 1.08, .24), (-.30, -1, .05), .56, curve=.14); arm(1, (.42, 1.20, .06), (.44, 1.24, .30), "coat", "face2", cuff="leather"); bow((.44, 1.24, .30), 1.05, "hide", depth=.20); quiver((-.24, 1.0, .02), "leather")
@fig
def ming():
    legs("scarlet", "lacq", .34); skirt("coat", .32, 1.06, .205, .325, 9, .018, warp=lambda P, d: lames(P, d, .075, 30, .006)); torso("coat", 1.06, lambda P, d: lames(P, d, .06, 24, .007)); belt("gold", r=.226, buckle="jadeg"); face("face", mous="hair", beard="hair"); torus((0, 1.475, .01), .13, .036, "scarlet", (84, 0, 0))
    sph((0, 1.28, .172), .065, "gold", (1, 1, .35)); torus((0, 1.28, .182), .062, .010, "scarlet")
    dome([(.150, .0), (.152, .03), (.142, .09), (.106, .155), (.050, .205), (.022, .24), (.022, .28), (0, .29)], "silver"); lathe([(.145, -.018), (.205, -.030), (.205, -.016), (.145, .012)], "gold", (0, 1.782, -.004), scale=(1, 1, 1.08)); c = Clay(); c.fn(lambda P: np.maximum(np.maximum(np.abs(np.hypot(P[..., 0], P[..., 2]) - .15 - .35 * (1.74 - P[..., 1])) - .012, np.maximum(1.54 - P[..., 1], P[..., 1] - 1.74)), np.where(P[..., 2] > 0, .10 - np.abs(P[..., 0]), -9)), (-.25, 1.54, -.25), (.25, 1.74, .25)); c.mesh("coat", .009, lambda P, d: lames(P, d, .05, 24, .005))
    pole((0, 1.98, 0), (0, 2.08, 0), .008, "gold"); c = Clay(); c.path([(0, 2.04, 0), (-.03, 2.11, -.02), (-.07, 2.08, -.08), (-.07, 2.0, -.13)], [.012, .032, .030, .006], k=.02); c.mesh("scarlet", .0095)
    for s in (-1, 1): c = Clay(); c.ell((s * .280, 1.385, 0), (.100, .12, .12)); c.mesh("gold", .0095, lambda P, d: lames(P, d, .045, 14, .008))
    arm(-1, (-.40, 1.16, .02), (-.44, 1.20, .24), "coat", cuff="gold"); pole((-.44, .03, .24), (-.44, 1.72, .24)); c = Clay(); c.path([(-.44, 1.70, .24), (-.435, 1.84, .24), (-.45, 2.0, .24), (-.50, 2.13, .24)], [.022, .046, .048, .004], k=.01, flat=("z", .28)); c.mesh("silver", .0085); sph((-.44, 1.66, .24), .036, "scarlet", (1, 1.6, 1)); lathe([(0, -.012), (.045, -.012), (.045, .012), (0, .012)], "gold", (-.44, 1.715, .24))
    arm(1, (.41, 1.17, .03), (.27, 1.07, .22), "coat", cuff="gold"); sword((.27, 1.07, .22), (.55, -1, -.15), .55, grip="scarlet", m="lacq", guard="gold", w=.028)
@fig
def samurai():
    legs("navy", "lacq", .44); skirt("coat", .56, 1.06, .21, .31, 8, .012, split=.02, warp=lambda P, d: lames(P, d, .072, 34, .010)); torso("navy"); torso("coat", 1.14, lambda P, d: lames(P, d, .060, 30, .009), y0=1.0); belt("linen", 1.04, .240, None, .026); face("face", mous="lacq")
    c = Clay(True); c.ell((0, 1.605, .085), (.088, .060, .080)); c.ell((0, 1.655, .20), (.06, .03, .08), cut=True, k=.01); c.mesh("lacq", .0085)
    dome([(.152, .0), (.154, .04), (.142, .10), (.104, .150), (.045, .175), (.020, .195), (0, .20)], "lacq"); c = Clay()
    for i in range(4): c.fn(lambda P, i=i: np.maximum(np.maximum(np.abs(np.hypot(P[..., 0], P[..., 2]) - .162 - .026 * i - .30 * (1.735 - .045 * i - P[..., 1])) - .010, np.maximum(1.67 - .045 * i - P[..., 1], P[..., 1] - 1.735 + .045 * i)), np.where(P[..., 2] > 0, .085 + .012 * i - np.abs(P[..., 0]), -9)), (-.32, 1.50, -.32), (.32, 1.74, .32), 0)
    c.mesh("coat", .0085); ext([(-.14, 0), (-.05, .02), (.05, .02), (.14, 0), (.10, -.035), (-.10, -.035)], .014, "lacq", (0, 1.775, .172), .006, (-58, 0, 0))
    for s in (-1, 1): tube([(s * .020, 1.80, .175), (s * .085, 1.85, .17), (s * .145, 1.95, .15), (s * .150, 2.07, .12)], .020, "gold", radii=[1, 1.1, .9, .2])
    sph((0, 1.815, .178), .030, "gold", (1, 1, .5))
    for s in (-1, 1): c = Clay(); c.box((s * .345, 1.31, .005), (.030, .145, .125), .02, rot=(0, 0, s * 14)); c.mesh("coat", .0095, lambda P, d: d + .012 * ((P[..., 1] / .058) % 1 - .5))
    arm(-1, (-.42, 1.15, .04), (-.40, 1.12, .28), "navy", cuff="lacq"); sword((-.40, 1.12, .28), (-.12, 1, .10), .78, curve=-.10, grip="linen", guard="gold", w=.022); arm(1, (.42, 1.15, .04), (.30, 1.05, .24), "navy", cuff="lacq"); sword((.27, 1.02, .22), (.60, -1, -.55), .62, grip="scarlet", m="lacq", guard="gold", w=.022, curve=.06)
def _coatman(coat="coat", breech="linen", boot="lacq", top=.42, y1=.56, cross="linen", face_="face", split=.10, back=.0):
    legs(breech, boot, top); skirt(coat, y1, 1.08, .20, .30, 9, .020, split=split, back=back); torso(coat); face(face_, hair="hair")
    if cross: strap((.17, 1.47, .06), (-.17, 1.02, .13), cross, .024, .165); strap((-.17, 1.47, .06), (.17, 1.02, .13), cross, .024, .165)
def _present(old=True, bay=.22, m="wood", cuff="linen", coat="coat", skin="face", clip=False):
    """the gun held across the body"""
    arm(-1, (-.42, 1.15, .02), (-.19, 1.06, .27), coat, skin, cuff=cuff); arm(1, (.41, 1.17, .05), (.20, 1.27, .29), coat, skin, cuff=cuff); gun((-.36, .88, .25), (.50, 1.75, .30), bay, old, m, clip)
def _shoulder(old=True, bay=.25, coat="coat", skin="face", cuff="linen"):
    """the gun upright at the side"""
    arm(-1, (-.41, 1.15, .0), (-.40, .95, .16), coat, skin, cuff=cuff); gun((-.40, .58, .16), (-.43, 1.72, .12), bay, old); arm(1, (.40, 1.14, .01), (.33, .93, .09), coat, skin, cuff=cuff)
@fig
def musketeer():
    _coatman(breech="linen", y1=.50, split=.12); skirt("linen", .74, 1.06, .19, .225, 7, .010); belt("linen", 1.03, .214, "brass", .024); buttons(0, 1.36, 1.10, 4, .185); c = Clay(True); c.cap((.03, 1.465, .07), (.11, 1.44, .09), .035, k=.02); c.cap((0, 1.49, .085), (0, 1.38, .15), .032, .020, k=.02); c.mesh("linen", .0095)
    c = Clay(True); c.ell((0, 1.80, -.005), (.135, .105, .145)); c.mesh("lacq", .0095); c = Clay()
    def brim(P):
        a = np.arctan2(P[..., 0], P[..., 2]); r = np.hypot(P[..., 0], P[..., 2]); tri = .225 + .060 * np.cos(3 * a); up = .075 * np.clip((r - .12) / .12, 0, 1) * (1.0 - np.cos(3 * a)); return np.maximum(np.abs(P[..., 1] - 1.775 - up) - .012, np.maximum(r - tri, .11 - r)) * .6
    c.fn(brim, (-.30, 1.74, -.30), (.30, 1.96, .30)); c.mesh("lacq", .0085); c = Clay()
    c.fn(lambda P: np.maximum(brim(P) - .004, .225 + .060 * np.cos(3 * np.arctan2(P[..., 0], P[..., 2])) - .020 - np.hypot(P[..., 0], P[..., 2])), (-.30, 1.74, -.30), (.30, 1.96, .30)); c.mesh("gold", .0085); sph((.10, 1.86, .14), .030, "scarlet", (1, 1, .5)); c = Clay(); c.cap((0, 1.66, -.14), (0, 1.48, -.17), .028, .018); c.mesh("grey", .0095)
    _present(cuff="scarlet")
@fig
def pikeman():
    legs("scarlet", "leather", .30, (.120, .070, .054)); c = Clay(True); c.ell((.135, .82, .02), (.140, .19, .145)); c.mesh("coat", .0115, lambda P, d: d + .012 * np.sin(np.arctan2(P[..., 2], np.abs(P[..., 0]) - .135) * 9)); torso("coat"); c = Clay(True); c.ell((0, 1.26, .01), (.255, .24, .185)); c.cap((0, 1.30, .17), (0, 1.02, .20), .03, .03, k=.06); c.ell((0, 1.06, .005), (.215, .12, .165), k=.05); c.box((0, 1.72, 0), (1, .27, 1), cut=True, k=.01); c.mesh("silver", .0095)
    lathe([(.18, .03), (.215, .02), (.27, -.06), (.25, -.065), (.19, -.01)], "silver", (0, 1.02, .005), scale=(1, 1, .82)); belt("leather", 1.04, .222, "brass", .018); face("face", beard="hair"); lathe([(.07, .0), (.135, .012), (.165, .035), (.135, .050), (.07, .045)], "linen", (0, 1.475, .005), seg=40, scale=(1, 1, 1.05))
    dome([(.146, .01), (.148, .05), (.132, .12), (.090, .18), (.030, .215), (0, .225)], "steel"); c = Clay(); c.fn(lambda P: np.maximum(np.abs(P[..., 1] - 1.735 - 1.6 * P[..., 2] ** 2 + .8 * P[..., 0] ** 2) - .009, np.maximum(np.hypot(P[..., 0] / .80, P[..., 2] / 1.18) - .225, .13 - np.hypot(P[..., 0], P[..., 2] / 1.1))) * .7, (-.2, 1.68, -.3), (.2, 1.88, .3)); c.mesh("steel", .0085)
    c = Clay(); c.fn(lambda P: np.maximum(np.abs(P[..., 0]) - .010, np.hypot(P[..., 1] - 1.76, P[..., 2] / 1.05) - .245) * .8, (-.02, 1.80, -.27), (.02, 2.02, .27)); c.mesh("gold", .0085); c = Clay(); c.path([(.10, 1.80, -.13), (.14, 1.92, -.20), (.18, 1.93, -.30)], [.02, .04, .008], k=.03); c.mesh("scarlet", .0095)
    for s in (-1, 1): c = Clay(); c.ell((s * .285, 1.385, 0), (.100, .11, .115)); c.mesh("coat", .0105, lambda P, d: d + .010 * np.sin(np.arctan2(P[..., 2], P[..., 1] - 1.385) * 9))
    arm(-1, (-.40, 1.16, .02), (-.44, 1.20, .24), "scarlet", cuff="linen"); spear((-.44, 1.20, .24), 2.16, L=.22, w=.024); arm(1, (.42, 1.16, .0), (.32, 1.02, .16), "scarlet", cuff="linen"); sword((.30, 1.0, .15), (.35, -1, -.35), .58, m="lacq")
@fig
def strelets():
    legs("navy", "scarlet", .34); skirt("coat", .30, 1.06, .205, .33, 9, .020, split=.025); torso("coat"); belt("leather", r=.218); strap((.17, 1.47, .06), (-.17, 1.04, .13), "leather", .024, .17); face("face", beard="hair")
    for i in range(5): y = 1.40 - .075 * i; box((0, y, .186 - .05 * (1.27 - y) ** 2), (.17, .016, .014), "gold", .006)
    for i in range(4): cyl((.10 - .065 * i, 1.345 - .10 * i, .205), .018, .075, "wood", bev=.008, seg=20)
    c = Clay(); c.path([(.150 * math.cos(u), 1.790, -.005 + .168 * math.sin(u)) for u in [6.283 * j / 20 for j in range(21)]], .040, k=.01); c.mesh("fur", .0095); c = Clay(); c.cap((0, 1.83, -.01), (0, 1.94, -.02), .125, .070, k=.04); c.cap((0, 1.94, -.02), (.06, 2.01, -.06), .060, .030, k=.05); c.mesh("coat", .0105)
    arm(-1, (-.40, 1.16, .02), (-.44, 1.14, .24), "coat", cuff="fur"); pole((-.44, .03, .24), (-.44, 1.86, .24), .016); c = Clay(); c.fn(lambda P: np.maximum(np.maximum(np.hypot((P[..., 0] + .36) / .62, P[..., 1] - 1.62) - .34, .30 - np.hypot((P[..., 0] + .22) / .62, P[..., 1] - 1.60)), np.abs(P[..., 2] - .24) - .010) * .6, (-.60, 1.27, .22), (-.30, 1.98, .26)); c.mesh("silver", .0085)
    arm(1, (.41, 1.16, .05), (.31, 1.05, .22), "coat", cuff="fur"); gun((.27, .78, .24), (.43, 1.80, -.06), 0, True)
@fig
def janissary():
    legs("scarlet", "buff", .28, (.120, .095, .058)); skirt("coat", .36, 1.06, .20, .325, 10, .026, split=.09); torso("coat"); belt("scarlet", 1.04, .218, None, .050); face("face2", mous="hair"); buttons(0, 1.40, 1.12, 6, .180, "gold"); c = Clay(True); c.cap((.03, 1.46, .09), (.11, 1.10, .155), .018, k=.01); c.mesh("gold", .0095)
    lathe([(.128, -.01), (.146, -.01), (.146, .050), (.128, .055)], "gold", (0, 1.765, -.004), scale=(1, 1, 1.1)); c = Clay(); c.cap((0, 1.84, -.01), (0, 1.96, -.02), .128, .108, k=.03); c.path([(0, 2.0, -.04), (0, 1.97, -.17), (0, 1.80, -.20), (0, 1.55, -.20)], [.085, .075, .085, .095], k=.05, flat=("z", .5)); c.mesh("linen", .0105); box((0, 1.845, .140), (.026, .14, .016), "gold", .008)
    _present(cuff="gold", skin="face2", bay=0); sword((.16, 1.02, .16), (.75, -1, -.3), .46, curve=.10, m="lacq", guard="gold", grip="bone")
@fig
def grenadier():
    _coatman(breech="linen", boot="lacq", top=.46, y1=.60, split=.16); skirt("linen", .86, 1.05, .195, .212, 5, .004); box((0, 1.26, .175), (.20, .30, .022), "linen", .02, (-3, 0, 0)); buttons(-.075, 1.38, 1.14, 5, .200); buttons(.075, 1.38, 1.14, 5, .200); strap((.17, 1.47, .06), (-.17, 1.02, .16), "linen", .022, .20); strap((-.17, 1.47, .06), (.17, 1.02, .16), "linen", .022, .20); box((0, 1.25, .225), (.06, .06, .014), "gold", .01)
    lathe([(.060, .0), (.092, .0), (.098, .075), (.060, .078)], "scarlet", (0, 1.475, .0), scale=(1, 1, 1.1)); lathe([(.0, -.01), (.138, -.01), (.140, .02), (.132, .10), (.140, .20), (.158, .265), (.158, .28), (0, .285)], "lacq", (0, 1.775, -.006), scale=(1, 1, 1.06)); lathe([(.14, .0), (.163, .0), (.163, .022), (.14, .024)], "gold", (0, 2.035, -.006), scale=(1, 1, 1.06)); ext([(-.13, 0), (.13, 0), (.095, -.07), (0, -.092), (-.095, -.07)], .014, "lacq", (0, 1.772, .135), .006, (-62, 0, 0)); sph((0, 1.905, .140), .050, "gold", (1, 1.15, .35))
    c = Clay(); c.cap((0, 2.04, .12), (0, 2.10, .12), .022, .028); c.mesh("scarlet", .0095); tube([(-.13, 1.99, .06), (-.07, 1.93, .145), (0, 1.915, .16), (.07, 1.93, .145), (.13, 1.99, .06)], .010, "linen")
    for s in (-1, 1): sph((s * .275, 1.465, 0), .085, "gold", (1.05, .35, 1.0)); c = Clay(); [c.cap((s * (.30 + .045 * math.sin(a)), 1.455, .085 * math.cos(a)), (s * (.315 + .05 * math.sin(a)), 1.385, .095 * math.cos(a)), .013, k=.006) for a in [math.pi * i / 9 for i in range(10)]]; c.mesh("gold", .0085)
    _shoulder(cuff="scarlet")
@fig
def rifleman():
    _coatman(breech="scarlet", boot="lacq", top=.26, y1=.46, cross=None, split=.10); belt("leather", 1.04, .214, "brass", .024); buttons(-.055, 1.38, 1.12, 5, .180); buttons(.055, 1.38, 1.12, 5, .180); strap((.17, 1.47, .06), (-.17, 1.02, .13), "linen", .020, .165); torus((-.02, 1.27, -.10), .24, .050, "buff", (10, 20, 30)) if 0 else None; c = Clay(True); c.cap((.16, 1.0, .125), (.10, 1.0, .165), .045, k=.01); c.mesh("leather", .0095); face("face", mous="hair", hair="hair")
    lathe([(.078, .0), (.095, .0), (.100, .055), (.078, .058)], "scarlet", (0, 1.475, .0), scale=(1, 1, 1.1)); lathe([(0, -.005), (.142, -.005), (.144, .05), (.134, .125), (.122, .15), (0, .152)], "coat", (0, 1.785, -.010), (10, 0, 0), scale=(1, 1, 1.08)); lathe([(.13, -.010), (.148, -.010), (.149, .030), (.13, .030)], "scarlet", (0, 1.785, -.010), (10, 0, 0), scale=(1, 1, 1.08)); ext([(-.115, 0), (.115, 0), (.085, -.065), (0, -.085), (-.085, -.065)], .012, "lacq", (0, 1.800, .135), .005, (-66, 0, 0)); sph((0, 1.855, .142), .026, "gold", (1, 1, .5))
    for s in (-1, 1): box((s * .225, 1.480, .0), (.11, .016, .10), "scarlet", .010, (0, 0, -s * 12))
    _present(False, .24, cuff="scarlet")
@fig
def fezman():
    legs("linen", "buff", .30, (.135, .115, .060)); skirt("coat", .76, 1.06, .20, .255, 9, .012); torso("coat"); belt("scarlet", 1.03, .216, None, .052); face("face2", mous="hair", beard="hair"); c = Clay(True); c.path([(.04, 1.46, .09), (.06, 1.28, .185), (.045, 1.10, .165)], .012, k=.01); c.mesh("gold", .0085)
    lathe([(0, 0), (.136, 0), (.140, .02), (.118, .165), (.110, .175), (0, .177)], "scarlet", (0, 1.785, -.010), (-6, 0, 4), scale=(1, 1, 1.08)); c = Clay(); c.path([(0, 1.965, -.02), (.06, 1.965, .03), (.125, 1.92, .06), (.140, 1.80, .065)], [.008, .008, .009, .020], k=.01); c.mesh("lacq", .0085); strap((-.17, 1.47, .06), (.17, 1.02, .13), "leather", .022, .165)
    for i in range(6): cyl((-.10 + .040 * i, 1.36 - .050 * i, .205), .011, .045, "brass", bev=.004, seg=16)
    _present(False, .24, cuff="gold", skin="face2")
@fig
def helmet():
    legs("coat", "lacq", .28, (.118, .082, .060)); skirt("coat", .80, 1.06, .205, .245, 7, .008); torso("coat", 1.03); belt("web", 1.03, .222, "iron", .028); face("face"); c = Clay(True); c.cap((.03, 1.465, .07), (.115, 1.43, .09), .034, k=.02); c.cap((.03, 1.45, .09), (.05, 1.39, .13), .022, k=.01); c.mesh("coat", .0095)
    for s in (-1, 1): strap((s * .13, 1.475, .08), (s * .11, 1.05, .165), "web", .016, .10); box((s * .11, 1.0, .185), (.095, .10, .045), "web", .014); box((s * .09, 1.26, .182), (.10, .10, .018), "coat", .014); sph((s * .09, 1.265, .196), .009, "iron")
    buttons(0, 1.38, 1.12, 5, .172, "iron", .010); c = Clay(); c.box((0, 1.28, -.215), (.16, .17, .075), .04); c.cap((-.17, 1.47, -.19), (.17, 1.47, -.19), .055, k=.02); c.mesh("web", .0115)
    lathe([(.140, -.03), (.166, -.040), (.172, -.030), (.160, .015), (.158, .06), (.136, .115), (.085, .155), (0, .168)], "olive", (0, 1.800, -.005), (-3, 0, 0), scale=(1, 1, 1.15)); c = Clay(True); c.path([(.130, 1.72, .03), (.105, 1.62, .07), (.02, 1.565, .11)], .010, k=.005); c.mesh("leather", .0085); _present(False, 0, cuff=None, clip=True)
@fig
def modern():
    legs("coat", "hide", .28, (.120, .088, .064)); torso("coat", 1.0); face("face2")
    for s in (-1, 1):
        kn = LEG[s][1]; sph((kn[0], kn[1] + .01, kn[2] + .066), .062, "rubber", (1, 1.25, .55))
    c = Clay(True); c.box((0, 1.25, .01), (.205, .20, .178), .06); c.cap((.13, 1.44, .07), (.14, 1.47, -.05), .038, k=.03); c.mesh("olive", .0105); c = Clay()
    for i in range(3): c.box((-.115 + .115 * i, 1.14, .205), (.048, .075, .034), .012, k=0)
    c.box((.07, 1.31, .195), (.07, .045, .018), .010, k=0); c.box((-.11, 1.33, .200), (.035, .06, .026), .010, k=0); c.mesh("khaki", .0085); belt("khaki", .99, .218, None, .030); box((.21, .93, .09), (.05, .15, .11), "khaki", .02); box((-.20, .80, .05), (.05, .16, .10), "rubber", .02); cyl((-.155, 1.44, .175), .008, .16, "rubber", bev=.002, seg=12)
    c = Clay(); c.box((0, 1.27, -.235), (.155, .19, .085), .04); c.mesh("khaki", .0115); c = Clay(True); c.ell((0, 1.775, -.010), (.160, .140, .180)); c.box((0, 1.60, .10), (.3, .125, .3), cut=True, k=.02); c.box((.145, 1.70, -.02), (.022, .055, .06), .02, k=.03); c.mesh("olive", .0085); box((0, 1.845, .158), (.060, .050, .030), "rubber", .008, (-25, 0, 0)); c = Clay(True); c.cap((0, 1.790, .165), (.085, 1.790, .140), .032, .030, k=.0, flat=("y", .8)); c.mesh("rubber", .0085); c = Clay(True); c.cap((.01, 1.792, .190), (.075, 1.790, .165), .020, k=0); c.mesh("blue", .0085)
    c = Clay(True); c.path([(.130, 1.70, .03), (.100, 1.60, .08), (.02, 1.565, .11)], .010, k=.005); c.mesh("rubber", .0085)
    arm(-1, (-.42, 1.15, .02), (-.16, 1.06, .29), "coat", "rubber"); arm(1, (.41, 1.17, .05), (.20, 1.22, .34), "coat", "rubber"); box((-.325, 1.33, .03), (.012, .085, .085), "linen", .004, (0, 0, -12)) if 0 else None
    o = [box((0, 0, 0), (.34, .070, .046), "rubber", .012), box((-.25, -.012, 0), (.17, .060, .036), "rubber", .014), box((.27, .005, 0), (.26, .052, .048), "rubber", .012), pole((.38, .006, 0), (.56, .006, 0), .011, "iron"), box((-.055, -.085, 0), (.038, .12, .034), "rubber", .010, (0, 0, -18)), box((.055, -.105, 0), (.050, .17, .030), "rubber", .010, (0, 0, 10)), box((.02, .062, 0), (.16, .030, .030), "rubber", .010), cyl((.03, .088, 0), .024, .13, "rubber", "X", .006, 24), cyl((.57, .006, 0), .017, .06, "iron", "X", .004, 20)]; group(o, (.0, 1.13, .345), (0, 12, 36))
@fig
def woodland():
    legs("buff", "buff", .10, (.098, .080, .060)); torso("coat"); skirt("coat", .74, 1.04, .20, .262, 9, .016); belt("hide", 1.03, .214, None, .034); strap((.17, 1.47, .06), (-.17, 1.05, .12), "hide", .020, .15)
    for i in range(15): a = math.radians(-82 + 11.7 * i); c = Clay(); x, z = .262 * math.sin(a), .215 * math.cos(a); c.path([(x, .775, z), (x * 1.04, .69, z * 1.05)], [.012, .006], k=.01); c.mesh("buff", .0085)          # the fringe of the shirt
    for s in (-1, 1):
        for i in range(8): y = .34 + .068 * i; c = Clay(); x = s * (.185 + .012 * i / 2); c.path([(x, y, .01), (x + s * .05, y - .045, .0)], [.010, .004], k=.01, flat=("z", .4)); c.mesh("buff", .008)
    face("face2"); c = Clay(); c.ell((0, 1.80, -.03), (.108, .075, .115)); c.mesh("lacq", .009)
    for i in range(9): a = math.radians(-18 + 17 * i); y = math.sin(math.radians(70) + (a - .6) * 0 ) ; c = Clay(); z = .11 - .030 * i; h0 = 1.845 + .026 * math.sin(math.pi * i / 8); c.path([(0, h0 - .03, z), (0, h0 + .055 + .030 * math.sin(math.pi * i / 8), z - .012)], [.022, .010], k=.01, flat=("x", .5)); c.mesh("scarlet", .0085)          # the roach
    for s, l in ((-.05, .17), (.03, .21)): c = Clay(); c.path([(s * .4, 1.86, -.10), (s * 1.6, 1.86 + l * .55, -.19), (s * 3.0, 1.86 + l, -.26)], [.008, .027, .008], k=.02, flat=("z", .30)); c.mesh("linen", .0085); sph((s * 3.0, 1.855 + l, -.26), .014, "lacq", (1, 1.5, .6))
    for i in range(9): a = math.radians(-64 + 16 * i); sph((.115 * math.sin(a), 1.475 - .035 * math.cos(a), .02 + .118 * math.cos(a)), .016, ("bone", "scarlet")[i % 3 == 1], (1, 1.5, 1))
    quiver((-.17, 1.10, -.14), "hide", 20, 6)
    arm(-1, (-.41, 1.16, .02), (-.45, 1.14, .27), "coat", "face2", cuff="buff"); bow((-.45, 1.14, .27), 1.02, "wood", 8, .17); arm(1, (.40, 1.15, .04), (.36, 1.02, .25), "coat", "face2", cuff="buff")
    a, b = np.array((.36, .86, .24)), np.array((.40, 1.42, .30)); pole(tuple(a), tuple(b), .013); c = Clay(); c.path([(.40, 1.37, .30), (.48, 1.375, .315), (.555, 1.36, .33)], [.020, .032, .052], k=.01, flat=("z", .28)); c.mesh("steel", .0085); sph((.37, 1.37, .295), .024, "steel"); c = Clay(); c.path([(.36, .90, .245), (.35, .80, .255), (.36, .70, .25)], [.010, .020, .005], k=.01, flat=("z", .4)); c.mesh("scarlet", .0085)
@fig
def pacific():
    legs("face2", "face2", .14, warp=None); torso("face2", 1.03, None); skirt("coat", .58, 1.03, .20, .29, 14, .026); belt("bone", 1.02, .213, None, .030); cloak("coat", .62, .33, None); face("face2", hair="lacq")
    c = Clay(); c.ell((0, 1.80, -.01), (.138, .095, .155)); c.ell((0, 1.60, .10), (.3, .125, .3), cut=True, k=.02); c.mesh("gold", .0085)
    c = Clay(); c.path([(0, 1.80, .155), (0, 1.915, .115), (0, 1.965, .0), (0, 1.915, -.13), (0, 1.79, -.19)], [.030, .038, .042, .038, .026], k=.03, flat=("x", .55)); c.mesh("scarlet", .0085)          # the crested helmet of feathers
    c = Clay(); c.path([(-.14, 1.47, .06), (-.08, 1.37, .15), (0, 1.335, .175), (.08, 1.37, .15), (.14, 1.47, .06)], [.020, .030, .036, .030, .020], k=.02, flat=("z", .55)); c.mesh("bone", .0085); point((0, 1.30, .195), (0, -1, 0), .075, .022, "bone")
    for s in (-1, 1):
        for i in range(2): torus((s * (.345 + .012 * i), 1.285 - .035 * i, .01), .074, .008, "lacq", (64, 0, s * 30))
        for i in range(7): a = math.radians(-60 + 20 * i); c = Clay(); x, z = s * .115 + .085 * math.sin(a), .01 + .085 * math.cos(a); c.path([(x, .37, z), (x * 1.06, .27, z * 1.2)], [.018, .010], k=.01); c.mesh("buff", .0085)
    arm(-1, (-.41, 1.17, .02), (-.45, 1.20, .25), "face2", "face2", bare=True, r=(.084, .066, .046)); spear((-.45, 1.20, .25), 2.15, L=.30, w=.034, m="wood"); arm(1, (.41, 1.16, .05), (.37, 1.04, .27), "face2", "face2", bare=True, r=(.084, .066, .046))
    c = Clay(); c.path([(.36, .80, .25), (.37, 1.04, .27), (.395, 1.26, .30), (.42, 1.44, .33), (.43, 1.52, .34)], [.020, .019, .030, .062, .046], k=.03, flat=("z", .42)); c.mesh("wood", .0085)
    for i in range(3): box((.405 + .010 * i, 1.33 + .065 * i, .355), (.085, .012, .010), "bone", .003, (0, 0, -8))
for f in (tanks.renault_ft, tanks.t34, tanks.sherman, tanks.tiger, tanks.abrams, tanks.t90, tanks.leopard): FIG[f.__name__] = f
ORDER = ["legionary", "celt", "parthian", "han", "african", "indian", "jaguar", "knight", "rus", "sipahi", "mongol", "ming", "samurai", "musketeer", "pikeman", "strelets", "janissary", "grenadier", "rifleman", "fezman", "helmet", "modern", "renault_ft", "t34", "sherman", "tiger", "abrams", "t90", "leopard", "woodland", "pacific"]

def render(out, names):
    for n in names:
        s = K.reset(CW * SS, CH * SS, 40); K.studio(1.5, .58); tank = FIG[n](); None if tank else heroic()
        p = os.path.join(out, n + ".png")
        if tank:                                                                             # as large as the cell allows, its tracks on the ground line
            group(list(K.PARTS), rot=(17, -36, 0)); bpy.context.view_layer.update(); lo, hi = K.bounds(); t = (hi[0] - lo[0]) * 1.035 * CH / CW; K.shoot(p, (0, 0, 0), frame=((lo[0] + hi[0]) / 2, lo[1] + t / 2 - .03, t))
        else: K.shoot(p, (7, -19, 0), frame=(-.02, TALL / 2 - .035, TALL))
        flat = {}
        for key, c in (("w", (1, 1, 1, 1)), ("b", (0, 0, 0, 1))): m = bpy.data.materials.new(key); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); e = t.nodes.new("ShaderNodeEmission"); e.inputs["Color"].default_value = c; o = t.nodes.new("ShaderNodeOutputMaterial"); t.links.new(e.outputs[0], o.inputs[0]); flat[key] = m
        for o in K.PARTS:
            for i, m in enumerate(o.data.materials): o.data.materials[i] = flat["w" if m.name.split(".")[0] in ("coat", "plate") else "b"]
        s.cycles.samples = 12; s.cycles.use_denoising = False; s.view_settings.view_transform = "Raw"; s.render.filepath = os.path.join(out, n + "_m.png"); bpy.ops.render.render(write_still=True); print("ok", n, flush=True)

def cells(out, n):
    from PIL import Image, ImageFilter
    a = Image.open(os.path.join(out, n + ".png")).convert("RGBA"); m = np.asarray(Image.open(os.path.join(out, n + "_m.png")).convert("RGBA"), float); A = np.asarray(a, float); k = m[..., 0] / 255 * (A[..., 3] > 0)
    f = lambda q: np.asarray(Image.fromarray(np.clip(q, 0, 255).astype("uint8"), "RGBA").resize((CW, CH), Image.LANCZOS), float)
    g = A[..., :3] @ np.array([.3, .55, .15]); lit = g[k > .5]; hi = np.percentile(lit, 93) if lit.size else 255; g = np.clip(g / hi, 0, 1.0) ** .84 * 255                        # the brightest cloth is white: the game's colour does the rest
    A[..., :3] = 255 * (A[..., :3] / 255) ** .86                                                          # small things on a dark map want more light
    coat = f(np.dstack([g, g, g, A[..., 3] * k])); body = A.copy(); body[..., :3] = A[..., :3] * (1 - k[..., None]) + (A[..., :3] * .30) * k[..., None]; body = f(body)
    b = Image.fromarray(np.clip(body, 0, 255).astype("uint8"), "RGBA"); rim = b.getchannel("A").filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(.9)); e = Image.new("RGBA", b.size, (12, 9, 7, 0)); e.putalpha(rim.point(lambda v: int(v * .85))); e.alpha_composite(b)
    return e, Image.fromarray(np.clip(coat, 0, 255).astype("uint8"), "RGBA")
def sheet(out):
    from PIL import Image
    rows = math.ceil(len(ORDER) / COLS); S = Image.new("RGBA", (CW * COLS, CH * rows * 2))
    for i, n in enumerate(ORDER):
        if not os.path.exists(os.path.join(out, n + ".png")): print("missing", n); continue
        b, c = cells(out, n); x, y = i % COLS * CW, i // COLS * 2 * CH; S.paste(b, (x, y)); S.paste(c, (x, y + CH))
    p = os.environ.get("SHEET", os.path.join(ROOT, "godot/data/soldiers.pic")); S.save(p, format="WEBP", quality=92, alpha_quality=96, method=6); print("sheet", S.size, os.path.getsize(p) // 1024, "KB")
if __name__ == "__main__":
    if sys.argv[1] == "render": os.makedirs(sys.argv[2], exist_ok=True); render(os.path.abspath(sys.argv[2]), sys.argv[3:] or ORDER)
    else: sheet(sys.argv[2])
