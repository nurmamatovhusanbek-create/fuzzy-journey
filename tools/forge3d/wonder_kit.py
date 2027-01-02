"""The workshop for the wonders (wonders.py): stone that is laid in courses and weathers, tile, metal, leaves, ground, the light, and the parts every building needs.
Units: a model is about 2 wide and stands on y = 0, +Z is its front. Import needs bpy."""
import math, os, random
import numpy as np
import bpy
from mathutils import Vector
import kit3d as K
from sculpt import Clay
from kit3d import box, sph, lathe, ext, tube, sheet, group, put
SIN, COS, PI, TAU = math.sin, math.cos, math.pi, 2 * math.pi
R = random.Random(5)

# name: colour, rough, metal, patchiness, laying, size of a course, what lies between (darkness), bump
#   laying: "" plain, "ash" cut blocks in courses, "brick", "rub" stones as they came, "line" thin courses only, "pan" panels, "seam" upright seams
INK = {
    "lime": ("D2B98A", .9, 0, .30, "ash", .045, .42, 1), "lime2": ("DDCDA6", .88, 0, .22, "ash", .050, .25, .8), "lime_s": ("E2D3AE", .85, 0, .18, "", 0, 0, .5), "sand": ("CFA872", .95, 0, .28, "ash", .036, .45, 1), "sand_r": ("C79F68", .95, 0, .30, "ash", .030, .60, 1.4), "sand_s": ("D6B27C", .95, 0, .2, "", 0, 0, .8),
    "lattice": ("A49B87", .97, 0, .3, "lattice", .30, .8, .6), "rose_s": ("CF8C68", .9, 0, .25, "", 0, 0, .6), "rose": ("BE7350", .95, 0, .40, "strata", .10, .3, 1.6), "rose2": ("CB8660", .9, 0, .30, "strata", .16, .15, .7), "grey": ("A09A8C", .97, 0, .45, "", 0, 0, 2.2), "grey_a": ("A39C8C", .97, 0, .35, "rub", .075, .55, 1.5), "andes": ("AA9C85", .97, 0, .35, "rub", .034, .50, 1.3), "thatch_s": ("958B78", .97, 0, .35, "line", .012, .40, 1.0), "stack": ("A99F8C", .97, 0, .32, "ash", .016, .55, 2.0), "girih": ("DCC79C", .30, 0, .06, "girih", .013, .2, .3), "girih2": ("CDA66A", .60, 0, .12, "girih2", .016, .25, .5), "spiral": ("CDA66A", .55, 0, .10, "spiral", .016, .25, .4),
    "basalt": ("968D7B", .97, 0, .40, "ash", .030, .50, 1.3), "basalt2": ("B3A892", .97, 0, .40, "ash", .030, .45, 1.2), "marble": ("E0D8C8", .50, 0, .14, "ash", .060, .18, .35), "marble_s": ("E4DCCD", .48, 0, .12, "", 0, 0, .2), "white": ("ECE6DA", .62, 0, .08, "", 0, 0, .25), "plaster": ("E8DFCF", .9, 0, .16, "", 0, 0, .8),
    "brick": ("A4553A", .92, 0, .25, "brick", .022, .35, .8), "mud": ("C2945E", .97, 0, .22, "", 0, 0, 1.6), "tuff": ("A66A50", .97, 0, .35, "", 0, 0, 2.0), "dry": ("B8AE9A", .97, 0, .30, "rub", .020, .30, 1.0), "tuff2": ("C48A68", .95, 0, .28, "", 0, 0, 1.0), "ochre": ("CF9A73", .92, 0, .25, "ash", .036, .30, .8), "pinkish": ("BE8C76", .85, 0, .15, "pan", .09, .20, .4),
    "lead": ("6C7C84", .50, .35, .22, "seam", .035, .35, .8), "lead_s": ("72828A", .48, .35, .22, "", 0, 0, .4), "slate": ("4D565E", .65, 0, .28, "line", .022, .45, .9), "tile": ("B2563A", .78, 0, .30, "tile", .030, .50, 1.2), "tile_m": ("DAD2C2", .55, 0, .18, "tile", .036, .30, .8), "yellow": ("D99A28", .32, 0, .22, "", 0, 0, .3),
    "lacquer": ("9C2A20", .42, 0, .12, "", 0, 0, .2), "jade": ("2C6E5E", .5, 0, .15, "", 0, 0, .2), "turq": ("2A98A2", .22, 0, .18, "glaze", .016, .25, .3), "blue": ("2A559A", .28, 0, .16, "glaze", .016, .25, .3), "glazed": ("C9A268", .6, 0, .16, "glaze", .020, .30, .4),
    "gold": ("E2A83C", .26, .95, .12, "", 0, 0, .25), "bronze": ("7E5A34", .42, .85, .35, "", 0, 0, .5), "patina": ("82B09B", .68, .1, .28, "", 0, 0, .6), "verd": ("7F9A7C", .60, .35, .55, "", 0, 0, 1.0),
    "green": ("667A3E", .97, 0, .5, "grass", 0, 0, 1), "leaf": ("56703A", .85, 0, .3, "leaf", 0, 0, 0), "leaf2": ("6E8440", .85, 0, .3, "leaf", 0, 0, 0), "petal": ("E2B4B4", .85, 0, .2, "leaf", 0, 0, 0), "leaf3": ("3F5A34", .85, 0, .3, "leaf", 0, 0, 0), "rock": ("8C8271", .97, 0, .5, "", 0, 0, 2.6), "dark": ("241D18", .95, 0, 0, "", 0, 0, 0), "shade": ("4E3D2E", .95, 0, .1, "", 0, 0, 0), "pane": ("33424E", .12, .3, .2, "", 0, 0, 0),
    "iron": ("86654A", .55, .35, .12, "", 0, 0, 0), "orange": ("C2452E", .48, .1, .10, "", 0, 0, 0), "glass": ("86A6BC", .10, .62, .12, "floors", .020, .5, .2), "steel": ("D2DAE0", .22, .85, .06, "", 0, 0, 0), "ivory": ("EED9B6", .40, 0, .10, "", 0, 0, .15), "red": ("B03A2C", .6, 0, .14, "", 0, 0, .2), "water": ("2F6C86", .08, .1, .2, "", 0, 0, 0),
    "wood": ("60432C", .85, 0, .25, "", 0, 0, .8), "concrete": ("CBC1B0", .88, 0, .18, "", 0, 0, .5), "soap": ("D9D2C2", .75, 0, .14, "mosaic", .012, .18, .2), "fire": ("FFB040", .5, 0, 0, "", 0, 0, 0), "straw": ("BFA162", .97, 0, .35, "thatch", .012, .35, 1.5), "maroon": ("7A2C24", .85, 0, .15, "", 0, 0, .6), "granite": ("A59C8A", .97, 0, .35, "rub", .038, .55, 1.4),
    "sail": ("EFEBE0", .30, 0, .06, "pan", .035, .14, .25), "grn2": ("4A7E54", .4, 0, .12, "", 0, 0, .2), "asphalt": ("55565A", .9, 0, .12, "", 0, 0, .3), "cloth": ("E9E0CC", .9, 0, .1, "", 0, 0, .2)}

def ink(name):
    if name in K.MATS: return K.MATS[name]
    col, rough, metal, patch, lay, size, gap, bump = INK[name]; m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; n = nt.nodes; L = nt.links
    b = next(x for x in n if x.type == "BSDF_PRINCIPLED"); b.inputs["Metallic"].default_value = metal
    def node(t, **kw):
        x = n.new("ShaderNode" + t)
        for k, v in kw.items(): setattr(x, k, v)
        return x
    def math_(op, a, c=None):
        x = node("Math", operation=op); 
        for i, v in enumerate((a, c)):
            if v is None: continue
            if isinstance(v, (int, float)): x.inputs[i].default_value = v
            else: L.new(v, x.inputs[i])
        return x.outputs[0]
    def ramp(f, p0, c0, p1, c1):
        r = node("ValToRGB"); e = r.color_ramp.elements; e[0].position, e[1].position = p0, p1; g = lambda c: (*c, 1) if isinstance(c, tuple) else (c, c, c, 1); e[0].color, e[1].color = g(c0), g(c1); L.new(f, r.inputs["Fac"]); return r.outputs["Color"]
    def times(a, c, f=1.0): x = node("Mix", data_type="RGBA", blend_type="MULTIPLY"); x.inputs["Factor"].default_value = f; L.new(a, x.inputs[6]); L.new(c, x.inputs[7]); return x.outputs[2]
    def noise(scale, detail=5, vec=None, rgh=.55): x = node("TexNoise"); x.inputs["Scale"].default_value = scale; x.inputs["Detail"].default_value = detail; x.inputs["Roughness"].default_value = rgh; L.new(vec or obj, x.inputs["Vector"]); return x.outputs["Fac"]
    co = node("TexCoord"); obj = co.outputs["Object"]; info = node("ObjectInfo"); sx = node("SeparateXYZ"); L.new(obj, sx.inputs[0]); sn = node("SeparateXYZ"); L.new(co.outputs["Normal"], sn.inputs[0]); X, Y, Z = sx.outputs; nx, ny, nz = [math_("ABSOLUTE", o) for o in sn.outputs]
    rgb = node("RGB"); rgb.outputs[0].default_value = K.lin(col); out = rgb.outputs[0]; heights = []
    side = math_("GREATER_THAN", nx, nz); top = math_("GREATER_THAN", ny, .72)
    def pick(f, a, c): x = node("Mix"); L.new(f, x.inputs[0]); L.new(a, x.inputs[2]); L.new(c, x.inputs[3]); return x.outputs[0]                 # a, or c where f is 1
    u = pick(side, X, Z); u = pick(top, u, X); v = pick(top, Y, Z); uv = node("CombineXYZ"); L.new(u, uv.inputs[0]); L.new(v, uv.inputs[1]); uv = uv.outputs[0]
    if lay in ("ash", "brick", "tile", "pan", "glaze", "mosaic", "floors"):
        br = node("TexBrick"); wide = {"ash": 2.3, "brick": 2.8, "tile": .55, "pan": 1.3, "glaze": 1.0, "mosaic": 1.0, "floors": 1.6}[lay]; br.offset = 0 if lay in ("pan", "tile", "floors") else .5
        for k, w in {"Scale": 1, "Mortar Size": size * {"ash": .045, "brick": .09, "tile": .10, "pan": .02, "glaze": .06, "mosaic": .06, "floors": .11}[lay], "Mortar Smooth": .35, "Brick Width": size * wide, "Row Height": size, "Bias": 0}.items(): br.inputs[k].default_value = w
        d = {"ash": .17, "brick": .22, "tile": .20, "pan": .05, "glaze": .16, "mosaic": .07, "floors": .20}[lay]; br.inputs["Color1"].default_value = (1 - d, 1 - d, 1 - d * 1.05, 1); br.inputs["Color2"].default_value = (1 + d * .55, 1 + d * .52, 1 + d * .45, 1); g = 1 - gap * 1.25; br.inputs["Mortar"].default_value = (g, g * .96, g * .90, 1)
        wob = node("VectorMath", operation="ADD"); nn = node("TexNoise"); nn.inputs["Scale"].default_value = 9; L.new(obj, nn.inputs["Vector"]); sc = node("VectorMath", operation="SCALE"); sc.inputs["Scale"].default_value = size * .16 if lay in ("ash",) else 0; L.new(nn.outputs["Color"], sc.inputs[0]); L.new(uv, wob.inputs[0]); L.new(sc.outputs[0], wob.inputs[1]); L.new(wob.outputs[0], br.inputs["Vector"])
        out = times(out, br.outputs["Color"]); heights.append((math_("SUBTRACT", 1, br.outputs["Fac"]), size * .11))
    elif lay in ("girih", "girih2", "spiral"):                                                                                        # glazed tiles among bare brick, in stars and steps
        k = 1 / size; a_ = math_("MULTIPLY", u if lay != "spiral" else math_("MULTIPLY", math_("ARCTAN2", Z, X), 24 * size * k / TAU / k), k); c_ = math_("MULTIPLY", v, k); i_, j_ = math_("FLOOR", a_), math_("FLOOR", c_); P_ = 8 if lay != "spiral" else 6
        md_ = lambda q: math_("FLOORED_MODULO", q, P_); dx, dy = math_("ABSOLUTE", math_("SUBTRACT", md_(i_), P_ / 2)), math_("ABSOLUTE", math_("SUBTRACT", md_(j_), P_ / 2)); s_ = math_("ADD", dx, dy) if lay != "spiral" else md_(math_("ADD", i_, j_))
        hit = lambda n_: math_("COMPARE", s_, n_); cols = {"girih": ((4, "24509A"), (1, "2A98A2"), (6, "24509A"), (7, "2A98A2"), (0, "F2EAD8")), "girih2": ((4, "2A98A2"), (0, "24509A"), (8, "24509A")), "spiral": ((0, "24509A"), (1, "24509A"), (3, "2A98A2"))}[lay]
        for n_, cc in cols: f_ = node("Math", operation="COMPARE"); L.new(s_, f_.inputs[0]); f_.inputs[1].default_value = n_; f_.inputs[2].default_value = .4; x = node("Mix", data_type="RGBA"); L.new(f_.outputs[0], x.inputs["Factor"]); L.new(out, x.inputs[6]); x.inputs[7].default_value = K.lin(cc); out = x.outputs[2]
        ja = math_("ABSOLUTE", math_("SUBTRACT", math_("FRACT", a_), .5)); jb = math_("ABSOLUTE", math_("SUBTRACT", math_("FRACT", c_), .5)); jt = math_("MAXIMUM", ja, jb); out = times(out, ramp(jt, .40, 1.0, .50, 1 - gap * 1.4)); heights.append((math_("SUBTRACT", 1, jt), size * .08))
    elif lay == "lattice":                                                                                                            # a bell of stone pierced with diamonds
        an = math_("MULTIPLY", math_("ARCTAN2", Z, X), 10 / TAU); up = math_("DIVIDE", Y, size); f1 = math_("ABSOLUTE", math_("SUBTRACT", math_("FRACT", math_("ADD", an, up)), .5)); f2 = math_("ABSOLUTE", math_("SUBTRACT", math_("FRACT", math_("SUBTRACT", an, up)), .5)); e = math_("MAXIMUM", f1, f2); w_ = math_("MAXIMUM", math_("GREATER_THAN", e, .30), math_("MAXIMUM", math_("LESS_THAN", Y, .30), math_("GREATER_THAN", Y, 1.16))); out = times(out, ramp(w_, 0, .10, 1, 1.0))
    elif lay == "rub":
        vo = node("TexVoronoi", feature="DISTANCE_TO_EDGE"); vc = node("TexVoronoi"); sq = node("VectorMath", operation="MULTIPLY"); sq.inputs[1].default_value = (1, 1.7, 1); L.new(obj, sq.inputs[0])
        for q in (vo, vc): q.inputs["Scale"].default_value = .75 / size; q.inputs["Randomness"].default_value = .75; L.new(sq.outputs[0], q.inputs["Vector"])
        ed = ramp(vo.outputs["Distance"], .01, 1 - gap * 1.2, .09, 1.0); out = times(out, ed); hs = node("SeparateColor"); L.new(vc.outputs["Color"], hs.inputs[0]); out = times(out, ramp(hs.outputs[0], 0, .74, 1, 1.18)); heights.append((ramp(vo.outputs["Distance"], 0, 0.0, .16, 1.0), size * .22))
    elif lay in ("line", "strata", "seam", "thatch"):
        q = node("TexWave"); q.bands_direction = "Y" if lay in ("line", "strata") else "X"; q.inputs["Scale"].default_value = .315 / size; q.inputs["Distortion"].default_value = {"line": .6, "strata": 5.0, "seam": 0, "thatch": 3.0}[lay]; q.inputs["Detail"].default_value = 3; L.new(obj if lay in ("line", "strata") else uv, q.inputs["Vector"])
        out = times(out, ramp(q.outputs["Fac"], .05 if lay != "strata" else .2, 1 - gap, .45 if lay != "strata" else .8, 1.04)); heights.append((q.outputs["Fac"], size * (.10 if lay != "strata" else .05)))
    elif lay == "leaf":
        at_ = node("Attribute", attribute_name="tone"); out = times(out, ramp(at_.outputs["Fac"], 0, (.34, .40, .34), 1, (1.55, 1.50, 1.15))); out = times(out, ramp(info.outputs["Random"], 0, (.82, .88, .85), 1, (1.18, 1.10, .95)))
    elif lay == "grass": out = times(out, ramp(noise(28, 6), .30, (.62, .66, .60), .70, (1.22, 1.18, 1.05))); out = times(out, ramp(noise(2.5, 3), .35, (.80, .86, .80), .65, (1.22, 1.10, .86)))
    if patch and lay != "leaf": lo, hi = 1 - patch * .95, 1 + patch * .50; out = times(out, ramp(noise(4.2, 7, rgh=.62), .32, (lo, lo * .975, lo * .94), .68, (hi, hi, hi * .99)))
    if bump and lay not in ("leaf", "grass") and not metal: fine = noise(55, 4); out = times(out, ramp(fine, .30, 1 - .16 * min(bump, 1.3), .70, 1 + .09 * min(bump, 1.3))); heights.append((fine, .0035 * bump)); heights.append((noise(14, 5), .010 * bump))
    if lay in ("ash", "brick", "") and patch and not metal and name not in ("white", "fire", "water", "dark", "shade"):                       # rain runs down a wall and leaves its marks
        st = node("VectorMath", operation="MULTIPLY"); st.inputs[1].default_value = (26, 1.3, 26); L.new(obj, st.inputs[0]); out = times(out, ramp(noise(1, 3, st.outputs[0]), .52, 1.0, .74, .80), .8)
    if lay not in ("leaf",):
        ao = node("AmbientOcclusion"); ao.samples = 4; ao.inputs["Distance"].default_value = .16; out = times(out, ramp(ao.outputs["AO"], .08, (.27, .21, .18), .78, (1, 1, 1)))
    if patch and name not in ("leaf", "green", "water", "glass", "pane") and lay != "leaf":                                                      # edges wear light
        be = node("Bevel", samples=3); be.inputs["Radius"].default_value = .009; geo = node("NewGeometry"); dt = node("VectorMath", operation="DOT_PRODUCT"); L.new(be.outputs["Normal"], dt.inputs[0]); L.new(geo.outputs["Normal"], dt.inputs[1]); x = node("Mix", data_type="RGBA", blend_type="MULTIPLY"); L.new(ramp(dt.outputs["Value"], .78, .55, .985, 0.0), x.inputs["Factor"]); L.new(out, x.inputs[6]); x.inputs[7].default_value = (1.55, 1.50, 1.40, 1); out = x.outputs[2]
    L.new(out, b.inputs["Base Color"]); rr = node("MapRange"); rr.inputs["To Min"].default_value = max(.04, rough - .07); rr.inputs["To Max"].default_value = min(1, rough + .10); L.new(noise(9), rr.inputs["Value"]); L.new(rr.outputs["Result"], b.inputs["Roughness"])
    last = None
    for h, dist in heights:
        bp = node("Bump"); bp.inputs["Strength"].default_value = .85; bp.inputs["Distance"].default_value = dist; L.new(h, bp.inputs["Height"])
        if last: L.new(last, bp.inputs["Normal"])
        last = bp.outputs["Normal"]
    if last: L.new(last, b.inputs["Normal"])
    if name == "fire": L.new(out, b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 3
    K.MATS[name] = m; return m
K.mat = ink

# ------------------------------------------------------------ ground that fades out into the map
GROUND = {"grass": ("6B7A42", "8A8A4C"), "sand": ("CDAE78", "B9945E"), "earth": ("A08A62", "857048"), "pave": ("C6BAA2", "AC9E85"), "stone": ("A39A88", "857C6C"), "dust": ("C2AC86", "A58F6A"), "sea": ("2C667F", "3F8499")}
def ground(kind, rx, rz=None, c=(0, 0), seed=0, solid=.55, y=.004):
    """a patch of ground round the building, whole in the middle and gone at its rim"""
    rz = rz or rx; me = bpy.data.meshes.new("gr"); N = 96; vs = [(0, 0, 0)] + [(rx * COS(TAU * i / N), 0, rz * SIN(TAU * i / N)) for i in range(N)]; me.from_pydata(vs, [], [(0, (i + 1) % N + 1, i + 1) for i in range(N)]); o = bpy.data.objects.new("gr", me); bpy.context.collection.objects.link(o); o.location = (c[0], y, c[1]); o["flat"] = 1
    m = bpy.data.materials.new("g_" + kind); m.use_nodes = True; nt = m.node_tree; n = nt.nodes; L = nt.links; b = next(x for x in n if x.type == "BSDF_PRINCIPLED"); b.inputs["Roughness"].default_value = .96 if kind != "sea" else .10
    co = n.new("ShaderNodeTexCoord"); a, d = GROUND[kind]
    def nz(s, det=5): x = n.new("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = s; x.inputs["Detail"].default_value = det; L.new(co.outputs["Object"], x.inputs["Vector"]); return x.outputs["Fac"]
    def rp(f, p0, c0, p1, c1): r = n.new("ShaderNodeValToRGB"); e = r.color_ramp.elements; e[0].position, e[1].position = p0, p1; e[0].color, e[1].color = c0, c1; L.new(f, r.inputs["Fac"]); return r.outputs["Color"]
    def mul(p, q): x = n.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs["Factor"].default_value = 1; L.new(p, x.inputs[6]); L.new(q, x.inputs[7]); return x.outputs[2]
    col = mul(rp(nz(3.2), .35, K.lin(d), .65, K.lin(a)), rp(nz(34, 6), .3, (.70, .70, .68, 1), .7, (1.15, 1.15, 1.1, 1)))
    if kind == "pave":
        br = n.new("ShaderNodeTexBrick"); mp = n.new("ShaderNodeMapping"); mp.inputs["Rotation"].default_value = (PI / 2, 0, 0); L.new(co.outputs["Object"], mp.inputs["Vector"]); L.new(mp.outputs[0], br.inputs["Vector"])
        for k, w in {"Scale": 1, "Mortar Size": .003, "Brick Width": .11, "Row Height": .07}.items(): br.inputs[k].default_value = w
        br.inputs["Color1"].default_value = (.86, .86, .85, 1); br.inputs["Color2"].default_value = (1.1, 1.1, 1.08, 1); br.inputs["Mortar"].default_value = (.55, .52, .48, 1); col = mul(col, br.outputs["Color"])
    ao = n.new("ShaderNodeAmbientOcclusion"); ao.samples = 4; ao.inputs["Distance"].default_value = .14; col = mul(col, rp(ao.outputs["AO"], .1, (.42, .36, .31, 1), .85, (1, 1, 1, 1))); L.new(col, b.inputs["Base Color"])
    bp = n.new("ShaderNodeBump"); bp.inputs["Distance"].default_value = .010 if kind != "sea" else .016; L.new(nz(40 if kind != "sea" else 16, 4), bp.inputs["Height"]); L.new(bp.outputs["Normal"], b.inputs["Normal"])
    mp = n.new("ShaderNodeVectorMath"); mp.operation = "MULTIPLY"; mp.inputs[1].default_value = (1 / rx, 0, 1 / rz); L.new(co.outputs["Object"], mp.inputs[0]); ln = n.new("ShaderNodeVectorMath"); ln.operation = "LENGTH"; L.new(mp.outputs[0], ln.inputs[0]); ad = n.new("ShaderNodeMath"); ad.operation = "ADD"; L.new(ln.outputs["Value"], ad.inputs[0]); sc = n.new("ShaderNodeMath"); sc.operation = "MULTIPLY_ADD"; sc.inputs[1].default_value = .34; sc.inputs[2].default_value = -.17; L.new(nz(5 + seed, 6), sc.inputs[0]); L.new(sc.outputs[0], ad.inputs[1])
    L.new(rp(ad.outputs[0], solid, (.96, .96, .96, 1), .93, (0, 0, 0, 1)), b.inputs["Alpha"]); me.materials.append(m); K.PARTS.append(o); return o

# ------------------------------------------------------------ leaves
_TREE = {}
def leaves(balls, n, size, m="leaf", seed=1):
    """a crown: small leaves on and in some ellipsoids [(centre, radii)], lighter above and outside; a dark heart keeps it closed"""
    r = np.random.RandomState(seed); vs, fs, tone = [], [], []; vol = np.array([np.prod(np.array(q) ** .67) for _, q in balls]); vol /= vol.sum(); lo = min(c[1] - q[1] for c, q in balls); hi = max(c[1] + q[1] for c, q in balls)
    for (c, q), part in zip(balls, vol):
        k = int(n * part); d = r.normal(size=(k, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; rad = r.uniform(.72, 1.06, k); P = np.array(c) + d * np.array(q) * rad[:, None]
        for p, dd, ra in zip(P, d, rad):
            nrm = dd * .9 + r.normal(size=3) * .45 + np.array([0, .25, 0]); nrm /= np.linalg.norm(nrm); t = np.cross(nrm, r.normal(size=3)); t /= np.linalg.norm(t) + 1e-9; w = np.cross(nrm, t); s = size * r.uniform(.6, 1.25); i = len(vs)
            vs += [p - t * s, p + w * s * .55, p + t * s, p - w * s * .55]; fs.append((i, i + 1, i + 2, i + 3)); g = .20 + .42 * (p[1] - lo) / max(1e-6, hi - lo) + .22 * (ra - .72) / .34 + r.uniform(-.10, .16); tone += [g] * 4
    for c, q in balls:
        i = len(vs); U, V = 10, 6
        for a in range(V + 1):
            for e in range(U): f = PI * a / V; h = TAU * e / U; vs.append((c[0] + q[0] * .80 * SIN(f) * COS(h), c[1] + q[1] * .80 * COS(f), c[2] + q[2] * .80 * SIN(f) * SIN(h))); tone.append(.10 + .12 * (COS(f) + 1))
        fs += [(i + a * U + e, i + a * U + (e + 1) % U, i + (a + 1) * U + (e + 1) % U, i + (a + 1) * U + e) for a in range(V) for e in range(U)]
    me = bpy.data.meshes.new("lv"); me.from_pydata([tuple(map(float, p)) for p in vs], [], fs); at_ = me.attributes.new("tone", "FLOAT", "POINT"); at_.data.foreach_set("value", np.array(tone, "f")); me.materials.append(ink(m)); return me
def _proto(kind, k):
    key = (kind, k)
    if key in _TREE and _TREE[key].name in bpy.data.meshes: return _TREE[key]
    q = random.Random(k * 7 + len(kind)); u = q.uniform
    if kind == "round": me = leaves([((u(-.35, .35), 1.15 + u(-.15, .5), u(-.35, .35)), (u(.50, .70), u(.42, .58), u(.50, .70))) for _ in range(6)], 1500, .085, "leaf", k)
    elif kind == "broad": me = leaves([((u(-.75, .75), 1.2 + u(0, .25), u(-.75, .75)), (u(.42, .60), u(.22, .32), u(.42, .60))) for _ in range(8)], 1500, .075, "leaf2", k)
    elif kind == "cypress": me = leaves([((0, .35 + i * .42, 0), (.30 - .045 * i, .42, .30 - .045 * i)) for i in range(6)], 1500, .070, "leaf3", k)
    elif kind == "pine": me = leaves([((u(-.1, .1) * i, .8 + i * .42, u(-.1, .1) * i), (.72 - .13 * i, .20, .72 - .13 * i)) for i in range(5)], 1500, .075, "leaf3", k)
    elif kind == "cherry": me = leaves([((u(-.45, .45), 1.15 + u(-.15, .45), u(-.45, .45)), (u(.45, .62), u(.34, .48), u(.45, .62))) for _ in range(6)], 1500, .080, "petal", k)
    else: me = leaves([((u(-.5, .5), .32 + u(0, .22), u(-.5, .5)), (u(.38, .55), u(.28, .42), u(.38, .55))) for _ in range(5)], 1100, .080, "leaf" if k % 2 else "leaf2", k)
    _TREE[key] = me; return me
def tree(x, y, z, s, kind="round", k=None):
    """s: about half the width of the crown"""
    k = R.randrange(4) if k is None else k; o = bpy.data.objects.new("t", _proto(kind, k)); bpy.context.collection.objects.link(o); K.PARTS.append(o); q = s * R.uniform(.85, 1.15); o.location = (x, y - (.34 * s if kind in ("round", "broad", "pine", "cherry") else 0), z); o.rotation_euler = (0, R.uniform(0, TAU), 0); o.scale = (q, q * R.uniform(.9, 1.15), q)
    if kind in ("round", "broad", "pine", "cherry"): C(x, y - .1 * s, z, s * .10, s * 1.1, "wood", s * .06, 8)
    return o
def trees(pts, k=.07, m="leaf", tall=1.0, kind=None):
    for i, (x, y, z) in enumerate(pts): tree(x, y, z, k * .62, kind or ("round" if i % 3 else "bush"))
def scrub(f, n, rx, rz, s=.03, ok=lambda x, z: True, kinds=("bush", "round", "bush")):
    """bushes and trees strewn over a hill f(x, z)"""
    for i in range(n):
        a, q = R.uniform(0, TAU), R.random() ** .5; x, z = rx * q * COS(a), rz * q * SIN(a)
        if ok(x, z): tree(x, f(x, z) - s * .15, z, s * R.uniform(.6, 1.25), kinds[i % len(kinds)])
def palm(x, y, z, h):
    L = h * .5; tube([(x, y, z), (x + .02 * h, y + h * .5, z), (x + .07 * h, y + h, z)], h * .026, "wood", [1.25, .9, .75]); X, Y = x + .07 * h, y + h; vs, fs, tone = [], [], []
    for i in range(17):
        a = TAU * i / 17 + R.uniform(-.15, .15); up = R.uniform(.05, .55); n = 11
        for j in range(n):
            t = (j + 1) / n; r = L * t; yy = Y + L * (up * t - (.55 + up) * t * t); c = np.array([X + r * COS(a), yy, z + r * SIN(a)]); w = np.array([-SIN(a), -.45, COS(a)]) * L * .24 * (1 - .55 * abs(t - .4) / .6) * (1 - t * .45)
            f = np.array([COS(a), 0, SIN(a)]) * L * .10
            for s in (-1, 1): i0 = len(vs); ww = w * np.array([s, 1, s]); vs += [tuple(c), tuple(c + ww * .6 + f * .9), tuple(c + ww + f * 1.2), tuple(c + ww * .5 - f * .1)]; fs.append((i0, i0 + 1, i0 + 2, i0 + 3)); tone += [.40 + .25 * up + .2 * R.random()] * 4
    me = bpy.data.meshes.new("pl"); me.from_pydata(vs, [], fs); at_ = me.attributes.new("tone", "FLOAT", "POINT"); at_.data.foreach_set("value", np.array(tone, "f")); me.materials.append(ink("leaf2")); o = bpy.data.objects.new("pl", me); bpy.context.collection.objects.link(o); K.PARTS.append(o); return o

# ------------------------------------------------------------ parts
def B(x, y, z, w, h, d, m, bev=.004, ry=0): return box((x, y + h / 2, z), (w, h, d), m, bev, (0, ry, 0))                        # a block standing on y
def C(x, y, z, r, h, m, r2=None, seg=24): return K.cyl((x, y + h / 2, z), r, h, m, bev=.002, seg=seg, r2=r2)
def copy(o, x, y, z, ry=0, k=1.0):
    q = o.copy(); q.parent = None; bpy.context.collection.objects.link(q); K.PARTS.append(q); q.location = (x, y, z); q.rotation_euler = (o.rotation_euler[0], math.radians(ry), o.rotation_euler[2]); q.scale = (k, k, k); return q
def drop(*os_):
    for o in os_: K.PARTS.remove(o); bpy.data.objects.remove(o)
def many(w, h, d, m, pts, bev=.0015):
    """one mesh of many blocks [(x, y of the foot, z, heading)]: windows, balusters, merlons"""
    if not pts: return None
    b = [(-.5, 0, -.5), (.5, 0, -.5), (.5, 0, .5), (-.5, 0, .5), (-.5, 1, -.5), (.5, 1, -.5), (.5, 1, .5), (-.5, 1, .5)]; f = [(3, 2, 1, 0), (4, 7, 6, 5), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]; f = [(3, 2, 1, 0)[::-1], (4, 5, 6, 7)[::-1], (0, 1, 5, 4)[::-1], (1, 2, 6, 5)[::-1], (2, 3, 7, 6)[::-1], (3, 0, 4, 7)[::-1]]; vs, fs = [], []
    for p in pts:
        x, y, z, ry = (*p, 0)[:4]; r = math.radians(ry); i = len(vs); vs += [(x + a * w * COS(r) + c * d * SIN(r), y + e * h, z - a * w * SIN(r) + c * d * COS(r)) for a, e, c in b]; fs += [tuple(i + q for q in g) for g in f]
    me = bpy.data.meshes.new("mn"); me.from_pydata(vs, [], fs); me.validate(); o = K._add(me, m, smooth=False); bm_fix(o)
    if bev: md = o.modifiers.new("b", "BEVEL"); md.width = bev; md.segments = 1
    return o
def bm_fix(o):
    import bmesh
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
def rods(segs, r, m, sides=5):
    """one mesh of many thin bars [(a, b)] or [(a, b, radius)]"""
    vs, fs = [], []
    for s in segs:
        a, b = np.array(s[0], float), np.array(s[1], float); q = s[2] if len(s) > 2 else r; d = b - a; L = np.linalg.norm(d)
        if L < 1e-6: continue
        d /= L; u = np.cross(d, (0, 1, 0) if abs(d[1]) < .9 else (1, 0, 0)); u /= np.linalg.norm(u); w = np.cross(d, u); i = len(vs)
        for e in (a, b): vs += [tuple(e + q * (u * COS(TAU * k / sides) + w * SIN(TAU * k / sides))) for k in range(sides)]
        fs += [(i + k, i + (k + 1) % sides, i + sides + (k + 1) % sides, i + sides + k) for k in range(sides)] + [tuple(range(i, i + sides))[::-1], tuple(range(i + sides, i + 2 * sides))]
    me = bpy.data.meshes.new("rd"); me.from_pydata(vs, [], fs); o = K._add(me, m, smooth=False); bm_fix(o); return o
def frus(x, y, z, w, d, h, tw, td, m):                                                                                             # a block with sloping sides
    v = [(-w / 2, 0, -d / 2), (w / 2, 0, -d / 2), (w / 2, 0, d / 2), (-w / 2, 0, d / 2), (-tw / 2, h, -td / 2), (tw / 2, h, -td / 2), (tw / 2, h, td / 2), (-tw / 2, h, td / 2)]
    me = bpy.data.meshes.new("f"); me.from_pydata(v, [], [(0, 1, 2, 3), (7, 6, 5, 4), (4, 5, 1, 0), (5, 6, 2, 1), (6, 7, 3, 2), (7, 4, 0, 3)]); o = K._add(me, m, smooth=False); bm_fix(o); return put(o, (x, y, z))
def rough(o, k=.05, scale=.2, lev=5, world=True):
    """a face as weather leaves it"""
    t = bpy.data.textures.new("n", "CLOUDS"); t.noise_scale = scale; t.noise_depth = 4; md = o.modifiers.new("s", "SUBSURF"); md.subdivision_type = "SIMPLE"; md.levels = md.render_levels = lev; md = o.modifiers.new("d", "DISPLACE"); md.texture = t; md.strength = k; md.mid_level = .5; md.texture_coords = "GLOBAL" if world else "LOCAL"; return o
def gable(x, y, z, w, h, d, m, ry=0): return ext([(-w / 2, 0), (w / 2, 0), (0, h)], d, m, (x, y, z), .002, (0, ry, 0))                # a roof with its ridge along z
def slopes(x, y, z, w, h, d, m, ry=0, t=.014, over=.0):
    """the two planes of a saddle roof, ridge along z, each laid with its tiles"""
    a = math.degrees(math.atan2(h, w / 2)); L = math.hypot(h, w / 2) + over; ps = []
    for s in (-1, 1): cx, cy = s * (w / 4 + over / 2 * COS(math.radians(a))), h / 2 - over / 2 * SIN(math.radians(a)); ps.append(box((cx, cy + t / 2, 0), (L, t, d), m, .002, (0, 0, -s * a)))
    ps.append(tube([(0, h + t, -d / 2), (0, h + t, d / 2)], t * .7, m, straight=True)); group(ps, (x, y, z), (0, ry, 0)); return ps
ONION = [(.78, 0), (.95, .10), (1.0, .22), (.96, .34), (.80, .47), (.56, .59), (.32, .70), (.15, .80), (.05, .90), (0, 1)]; BULB = [(.90, 0), (.975, .08), (1.0, .18), (.99, .30), (.93, .44), (.82, .58), (.66, .71), (.46, .83), (.24, .93), (0, 1)]
def curve(q, n=40):
    P = np.array(q, float); t = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))]); T = np.linspace(0, t[-1], n); d = np.gradient(P, t, axis=0); o = []
    for x in T: i = min(max(int(np.searchsorted(t, x)) - 1, 0), len(P) - 2); h = t[i + 1] - t[i]; s = (x - t[i]) / h; o.append((2 * s ** 3 - 3 * s ** 2 + 1) * P[i] + (s ** 3 - 2 * s ** 2 + s) * h * d[i] + (-2 * s ** 3 + 3 * s ** 2) * P[i + 1] + (s ** 3 - s ** 2) * h * d[i + 1])
    return [(max(0.0, float(a)), float(b)) for a, b in o]
def profile(kind): return [(COS(a), SIN(a)) for a in np.linspace(0, PI / 2, 24)] if kind == "half" else curve(ONION if kind == "onion" else BULB)
def dome(x, y, z, r, m, kind="half", h=None, seg=64): h = h or r * {"half": 1, "onion": 2.3, "bulb": 1.5}[kind]; return lathe([(r * a, h * b) for a, b in profile(kind)], m, (x, y, z), seg=seg)
def ribs(x, y, z, r, m, n=24, kind="bulb", h=None, t=.06, twist=0.0):
    h = h or r * {"half": 1, "onion": 2.3, "bulb": 1.5}[kind]; q = profile(kind)[::2]
    for i in range(n): a = TAU * i / n; tube([(x + r * p * COS(a + twist * b), y + h * b, z + r * p * SIN(a + twist * b)) for p, b in q], r * t, m, [min(1, p * 2.2 + .08) for p, b in q])
def gores(x, y, z, r, ms, n=12, kind="onion", h=None, twist=0.0, swell=.10, seg=10):
    """a dome of swelling gores, each in its turn of colour: ms = materials"""
    h = h or r * {"half": 1, "onion": 2.3, "bulb": 1.5}[kind]; q = profile(kind)
    for c, m in enumerate(ms):
        vs, fs = [], []
        for g in range(c, n, len(ms)):
            i0 = len(vs)
            for p, b in q:
                for s in range(seg + 1): u = s / seg; a = TAU * (g + u) / n + twist * b; rr = r * p * (1 + swell * SIN(PI * u) ** .7 - swell * .4); vs.append((rr * COS(a), h * b, rr * SIN(a)))
            fs += [(i0 + j * (seg + 1) + s, i0 + (j + 1) * (seg + 1) + s, i0 + (j + 1) * (seg + 1) + s + 1, i0 + j * (seg + 1) + s + 1) for j in range(len(q) - 1) for s in range(seg)]
        me = bpy.data.meshes.new("go"); me.from_pydata(vs, [], fs); put(K._add(me, m), (x, y, z))
def arch(w, h, pointed=False, n=14):                                                                                                # the outline of an opening standing on y = 0
    r = w / 2
    if pointed: top = [(r - t * r, h - w * .62 + w * .62 * math.sqrt(max(0, 1 - (1 - t) ** 2)) ** 1.15) for t in np.linspace(0, 1, n)]; top += [(-a, b) for a, b in reversed(top[:-1])]
    else: top = [(r * COS(a), h - r + r * SIN(a)) for a in np.linspace(0, PI, n)]
    return [(r, 0)] + top + [(-r, 0)]
def at(pts, x, y): return [(a + x, b + y) for a, b in pts]
def circ(r, x=0, y=0, n=32): return [(x + r * COS(a), y + r * SIN(a)) for a in np.linspace(0, TAU, n + 1)[:-1]]
def front(w, h, holes, depth, m, c, ry=0, bev=.002): return ext([[(-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)]] + holes, depth, m, c, bev, (0, ry, 0))      # a wall with openings
def hoop(w, h, t, d, m, c, ry=0, pointed=False):                                                                                    # the moulding round an arched opening
    A = arch(w + 2 * t, h + t, pointed); I = arch(w, h, pointed); return ext(A + list(reversed(I)), d, m, c, .001, (0, ry, 0))
def column(x, y, z, r, h, m, flutes=14, order="ion"):
    """a fluted shaft that swells a little, on its base, under its capital"""
    q = [(.0, 1.0), (.33, 1.01), (.66, .94), (1, .84)]; y0, y1 = (h * .045, h * .935) if order != "dor" else (0, h * .93); vs, fs = [], []; n = flutes * 2; k = 7; F = .90 if r > .012 else 1
    for j in range(k): t = j / (k - 1); rr = r * float(np.interp(t, *zip(*q))); vs += [(rr * (F if i % 2 else 1.0) * COS(TAU * i / n), y0 + (y1 - y0) * t, rr * (F if i % 2 else 1.0) * SIN(TAU * i / n)) for i in range(n)]
    fs = [(j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n) for j in range(k - 1) for i in range(n)]
    def turn(p, seg=20):
        i0 = len(vs); g = len(p)
        for i in range(seg): vs.extend([(a * COS(TAU * i / seg), b, a * SIN(TAU * i / seg)) for a, b in p])
        fs.extend([(i0 + i * g + j, i0 + i * g + j + 1, i0 + (i + 1) % seg * g + j + 1, i0 + (i + 1) % seg * g + j) for i in range(seg) for j in range(g - 1)])
    def slab(w, a, b): i0 = len(vs); vs.extend([(sx * w, yy, sz * w) for yy in (a, b) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]); fs.extend([tuple(i0 + q for q in f) for f in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7))])
    if order != "dor": slab(r * 1.42, 0, h * .014); turn([(0, h * .014), (r * 1.36, h * .014), (r * 1.40, h * .022), (r * 1.18, h * .029), (r * 1.26, h * .037), (r * 1.05, h * .046)])
    if order == "dor": turn([(r * .85, y1), (r * 1.02, h * .945), (r * 1.34, h * .968), (r * 1.34, h * .972)]); slab(r * 1.40, h * .970, h)
    elif order == "ion":
        turn([(r * .86, y1), (r * 1.02, h * .945), (r * 1.10, h * .955)]); slab(r * 1.28, h * .983, h)
        for s in (-1, 1):                                                                                                          # the two rolls
            i0 = len(vs); g = 12
            for zz in (-1, 1): vs.extend([(s * r * 1.15 + r * .42 * COS(TAU * i / g), h * .958 + r * .42 * SIN(TAU * i / g), zz * r * 1.12) for i in range(g)])
            fs.extend([(i0 + i, i0 + (i + 1) % g, i0 + g + (i + 1) % g, i0 + g + i) for i in range(g)] + [tuple(range(i0, i0 + g)), tuple(range(i0 + g, i0 + 2 * g))])
        slab(r * 1.12, h * .958, h * .985)
    else: turn([(r * .86, y1 - h * .05), (r * 1.0, y1 - h * .03), (r * .95, y1 - .01 * h), (r * 1.18, h * .95), (r * 1.10, h * .965), (r * 1.40, h * .985)]); slab(r * 1.42, h * .985, h)
    me = bpy.data.meshes.new("col"); me.from_pydata(vs, [], fs); o = K._add(me, m, smooth=False); bm_fix(o); return put(o, (x, y, z))
def hill(f, m, rx=1.0, rz=None, n=120, noise=.03, scale=.12):
    """a hill: f(x, z) -> height; its rim runs out flat"""
    rz = rz or rx
    def p(u, v): a = TAU * u; q = v ** .85; x, z = rx * q * COS(a), rz * q * SIN(a); return (x, f(x, z) * (1 - q ** 6) - .03 * q ** 6, z)
    vs = [p(i / (2 * n), j / n) for i in range(2 * n) for j in range(n + 1)]; w = n + 1; fs = [(i * w + j, i * w + j + 1, (i + 1) % (2 * n) * w + j + 1, (i + 1) % (2 * n) * w + j) for i in range(2 * n) for j in range(n)]; me = bpy.data.meshes.new("hl"); me.from_pydata(vs, [], fs); o = K._add(me, m); 
    for md in list(o.modifiers): o.modifiers.remove(md)
    for sc, st in ((scale, noise), (scale * .3, noise * .35)): t = bpy.data.textures.new("n", "CLOUDS"); t.noise_scale = sc; t.noise_depth = 3; md = o.modifiers.new("d", "DISPLACE"); md.texture = t; md.strength = st; md.mid_level = .5; md.direction = "Y"
    return o
land = lambda f, m, r=1.0, n=90, rz=None, seed=3: hill(f, m, r, rz, n)
def ring(rx, rz, n):                                                                                                               # n places round an ellipse at even steps: x, z, heading
    A = np.linspace(0, TAU, 2001); X, Z = rx * np.cos(A), rz * np.sin(A); L = np.concatenate([[0], np.cumsum(np.hypot(np.diff(X), np.diff(Z)))]); S = np.linspace(0, L[-1], n + 1)[:-1] + L[-1] / n / 2; a = np.interp(S, L, A)
    return [(rx * COS(t), rz * SIN(t), math.degrees(math.atan2(COS(t) / rx, SIN(t) / rz))) for t in a], L[-1] / n
def band(rx, rz, y, h, t, m, n=96):                                                                                                # an oval wall without openings
    o = [(rx * COS(TAU * i / n), rz * SIN(TAU * i / n)) for i in range(n)]; q = [((rx - t) * COS(TAU * i / n), (rz - t) * SIN(TAU * i / n)) for i in range(n)]
    return ext([o, q], h, m, (0, y + h / 2, 0), .003, (-90, 0, 0))
def steps(x, y, z, w, d, h, n, top, m, bev=.003):
    for i in range(n): f = 1 - (1 - top) * i / (n - 1 if n > 1 else 1); B(x, y + i * h / n, z, w * f, h / n, d * f, m, bev)
def stair(w, y0, y1, z0, z1, m, n=16, x=0, ry=0, rail=True):                                                                         # steps climbing from (y0, z0) back to (y1, z1); ry turns them round the middle
    ps = [B(x, y0 - .01, z0 + (z1 - z0) * (i + .5) / n, w, (y1 - y0) * (i + 1) / n + .01, abs(z1 - z0) / n + .002, m, .0012) for i in range(n)]
    if rail:
        L = math.hypot(y1 - y0, z1 - z0); a = math.degrees(math.atan2(y1 - y0, z0 - z1))
        for s in (-1, 1): ps.append(box((x + s * (w / 2 + .018), (y0 + y1) / 2 + .010, (z0 + z1) / 2), (.034, .05, L), m, .004, (a, 0, 0)))
    if ry: group(ps, (0, 0, 0), (0, ry, 0))
    return ps
def rubble(n, x, z, s, m, y=.0):
    for _ in range(n): k = R.uniform(.5, 1.3) * s; box((R.uniform(*x), y + k * .3, R.uniform(*z)), (k * R.uniform(.8, 1.8), k * .8, k), m, k * .12, (R.uniform(-15, 15), R.uniform(0, 90), R.uniform(-12, 12)))

# ------------------------------------------------------------ the light, the camera
def light():
    s = bpy.data.lights.new("s", "SUN"); s.energy = 4.1; s.angle = .035; s.color = (1, .89, .71); o = bpy.data.objects.new("s", s); bpy.context.collection.objects.link(o); o.rotation_euler = Vector((.66, -.84, -.58)).to_track_quat("-Z", "Y").to_euler()
    w = bpy.data.worlds.new("w"); bpy.context.scene.world = w; w.use_nodes = True; nt = w.node_tree; bg = next(x for x in nt.nodes if x.type == "BACKGROUND"); co = nt.nodes.new("ShaderNodeTexCoord"); sp = nt.nodes.new("ShaderNodeSeparateXYZ"); r = nt.nodes.new("ShaderNodeValToRGB"); mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs["From Min"].default_value = -1
    nt.links.new(co.outputs["Generated"], sp.inputs[0]); nt.links.new(sp.outputs["Y"], mr.inputs["Value"]); nt.links.new(mr.outputs["Result"], r.inputs["Fac"]); nt.links.new(r.outputs["Color"], bg.inputs["Color"]); e = r.color_ramp.elements; e[0].color = (.34, .29, .22, 1); e[1].color = (.36, .50, .80, 1); q = e.new(.50); q.color = (.62, .60, .56, 1); q = e.new(.62); q.color = (.52, .62, .80, 1); bg.inputs["Strength"].default_value = .62
    K.area((3.6, 1.6, -2.4), (2, 4), 90, (1, .84, .66))
def bounds():
    dg = bpy.context.evaluated_depsgraph_get(); lo = np.full(3, 1e9); hi = -lo
    for o in K.PARTS:
        if "flat" in o: continue
        ev = o.evaluated_get(dg); me = ev.to_mesh(); k = len(me.vertices)
        if k: P = np.empty(k * 3, "f"); me.vertices.foreach_get("co", P); M = np.array(ev.matrix_world); Q = P.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]; lo = np.minimum(lo, Q.min(0)); hi = np.maximum(hi, Q.max(0))
        ev.to_mesh_clear()
    return lo, hi
