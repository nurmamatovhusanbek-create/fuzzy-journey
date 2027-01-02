"""A small modelling bench on Blender (pip package `bpy`): materials, solids, a studio, one picture per object.
Everything faces +Z (the camera), +Y is up, an object lives in about -1..1."""
import math, os
import bpy, bmesh
from mathutils import Vector, Matrix, Euler

PARTS = []

def reset(w, h=None, samples=36):
    bpy.ops.wm.read_factory_settings(use_empty=True); PARTS.clear(); MATS.clear()
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = samples; s.cycles.use_denoising = True; s.cycles.seed = 7
    s.cycles.max_bounces = 4; s.render.film_transparent = True; s.render.resolution_x = w; s.render.resolution_y = h or w; s.render.resolution_percentage = 100
    s.view_settings.view_transform = "Standard"; s.view_settings.look = "None"
    s.render.image_settings.file_format = "PNG"; s.render.image_settings.color_mode = "RGBA"
    return s

# ------------------------------------------------------------------ materials
MATS = {}
def lin(hexs):
    v = [int(hexs[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in v) + (1,)
#            colour, light (worn edge), dark (hollow), metal, rough, bump, noise scale
SPEC = {
    "gold": ("D2902E", "FFE2A0", "4E2C0A", 1, .27, .10, 9), "brass": ("B98A3E", "F2D594", "46300F", 1, .34, .10, 8), "bronze": ("8A5E30", "D9AE74", "2C1B0B", 1, .40, .14, 7),
    "steel": ("AEB8C2", "F4F8FC", "39424C", 1, .24, .06, 9), "iron": ("5B5F66", "AAB2BC", "1B1D21", 1, .46, .18, 6), "dark": ("2A2622", "6A5A44", "0C0A08", .85, .45, .16, 6),
    "red": ("7C1C17", "C4553F", "2E0706", 0, .62, .22, 9), "wax": ("8E1712", "DE4C38", "3A0505", 0, .24, .14, 4), "blue": ("24416A", "6A8DB8", "0B1830", 0, .60, .22, 9), "green": ("44602E", "93AC5E", "16260E", 0, .6, .25, 8),
    "bone": ("D6C8A6", "FFF8E2", "5E4A30", 0, .5, .3, 6), "paper": ("D8BF8C", "FBEBC4", "6E5028", 0, .75, .2, 5), "marble": ("D9D3C6", "FFFFFF", "7C7264", 0, .36, .06, 4), "stone": ("9A9082", "D8D0C0", "453E35", 0, .8, .45, 9),
    "wood": ("62391C", "A8713F", "200F05", 0, .55, .4, 5), "leather": ("57261A", "9A5A3C", "1C0904", 0, .5, .3, 10), "glassy": ("16242A", "7FA6B0", "05090B", 0, .05, 0, 4), "glass": ("BFE0EA", "FFFFFF", "6AA0B4", 0, .05, 0, 4), "black": ("0C0A09", "2A2420", "000000", 0, .5, 0, 5),
    "ivory": ("DCCFAE", "FFFAEA", "2E1C0E", 0, .42, .12, 5), "tooth": ("E3D5B2", "FFFBEA", "5A3E22", 0, .30, .05, 6),
    "snow": ("EEF3F8", "FFFFFF", "8FA3BC", 0, .6, .2, 6), "rock": ("6E675E", "B2A894", "2A2622", 0, .85, .6, 6), "straw": ("CE9830", "FFDF88", "5E3A0C", 0, .5, .2, 8), "sea": ("1B4A6E", "5594BC", "08203A", 0, .24, .08, 6), "skin": ("B98862", "E8BE98", "5A3520", 0, .6, .08, 6),
    "fire": ("F08A1E", "FFE08A", "B8340A", 0, .5, .1, 4), "flame": ("D9480F", "F28A22", "9C2208", 0, .5, .06, 4), "flame2": ("F7A51E", "FFD45A", "DE6A10", 0, .5, .06, 4), "flame3": ("FFE58C", "FFF6CF", "F8B437", 0, .5, 0, 4), "hide": ("94683E", "D2A876", "3A2110", 0, .48, .25, 8), "felt": ("3D404A", "8E93A0", "14151A", 0, .75, .3, 8), "earth": ("4E3A26", "8C6E4A", "1E140B", 0, .9, .6, 6), "sand": ("E2B15A", "FFE3A0", "9A6A24", 0, .8, .1, 9), "pane": ("CFE4EA", "FFFFFF", "9FC0CC", 0, .04, 0, 4), "azure": ("1E7FA8", "7ED0EC", "0C3E58", 0, .12, 0, 4), "enamel": ("9C1620", "E0505A", "4A060C", 0, .16, .0, 4),
    "cloth": ("C2B08C", "F2E6C8", "5E4B2E", 0, .85, .25, 9), "emerald": ("0E7A4A", "5CE0A0", "04301C", 0, .08, 0, 4), "ruby": ("B0101C", "FF6A70", "42040A", 0, .08, 0, 4), "sapphire": ("1746B0", "78A8FF", "061A4C", 0, .08, 0, 4),
}
def mat(name):
    if name in MATS: return MATS[name]
    col, hi, lo, metal, rough, bump, scale = SPEC[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; n = nt.nodes; L = nt.links
    b = next(x for x in n if x.type == "BSDF_PRINCIPLED"); b.inputs["Metallic"].default_value = metal
    noise = n.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = scale; noise.inputs["Detail"].default_value = 5
    co = n.new("ShaderNodeTexCoord"); L.new(co.outputs["Object"], noise.inputs["Vector"])
    # tone: the hollows dark, the edges worn light
    ao = n.new("ShaderNodeAmbientOcclusion"); ao.samples = 3; ao.inputs["Distance"].default_value = .35
    r1 = n.new("ShaderNodeValToRGB"); r1.color_ramp.elements[0].color = lin(lo); r1.color_ramp.elements[1].color = lin(col); r1.color_ramp.elements[0].position = .15; r1.color_ramp.elements[1].position = .85
    L.new(ao.outputs["AO"], r1.inputs["Fac"])
    be = n.new("ShaderNodeBevel"); be.samples = 4; be.inputs["Radius"].default_value = .05
    geo = n.new("ShaderNodeNewGeometry"); dot = n.new("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"; L.new(be.outputs["Normal"], dot.inputs[0]); L.new(geo.outputs["Normal"], dot.inputs[1])
    mr = n.new("ShaderNodeMapRange"); mr.inputs["From Min"].default_value = .995; mr.inputs["From Max"].default_value = .86; L.new(dot.outputs["Value"], mr.inputs["Value"])
    mul = n.new("ShaderNodeMath"); mul.operation = "MULTIPLY"; mul.inputs[1].default_value = .75; L.new(mr.outputs["Result"], mul.inputs[0])
    mx = n.new("ShaderNodeMix"); mx.data_type = "RGBA"; L.new(mul.outputs[0], mx.inputs["Factor"]); L.new(r1.outputs["Color"], mx.inputs[6]); mx.inputs[7].default_value = lin(hi)
    # a slow change of tone over the piece
    mt = n.new("ShaderNodeMix"); mt.data_type = "RGBA"; mt.blend_type = "MULTIPLY"; mt.inputs["Factor"].default_value = .22 if metal else .40
    r2 = n.new("ShaderNodeValToRGB"); r2.color_ramp.elements[0].color = (.55, .5, .45, 1); r2.color_ramp.elements[1].color = (1.15, 1.12, 1.05, 1); r2.color_ramp.elements[0].position = .32; r2.color_ramp.elements[1].position = .62
    L.new(noise.outputs["Fac"], r2.inputs["Fac"]); L.new(mx.outputs[2], mt.inputs[6]); L.new(r2.outputs["Color"], mt.inputs[7]); L.new(mt.outputs[2], b.inputs["Base Color"])
    rr = n.new("ShaderNodeMapRange"); rr.inputs["To Min"].default_value = max(.03, rough - .08); rr.inputs["To Max"].default_value = min(1, rough + .14); L.new(noise.outputs["Fac"], rr.inputs["Value"]); L.new(rr.outputs["Result"], b.inputs["Roughness"])
    bp = n.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump * (.45 if metal else .8); bp.inputs["Distance"].default_value = .08; L.new(noise.outputs["Fac"], bp.inputs["Height"]); L.new(be.outputs["Normal"], bp.inputs["Normal"]); L.new(bp.outputs["Normal"], b.inputs["Normal"])
    if name == "glass": b.inputs["Transmission Weight"].default_value = .8; b.inputs["IOR"].default_value = 1.2
    if name == "pane": b.inputs["Alpha"].default_value = .13                                                         # glass one sees through: what is inside keeps its colour
    if name in ("sand", "azure"): L.new(mx.outputs[2], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = .45                       # behind glass, lit as if the glass were not there
    if name.startswith("flame"): L.new(mt.outputs[2], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = .62
    if name == "fire": L.new(mt.outputs[2], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 1.1
    MATS[name] = m; return m

# ------------------------------------------------------------------ solids
def _add(me, m, name="p", smooth=True, bev=0.0, seg=3):
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    if hasattr(me, "materials"): me.materials.append(mat(m))
    if bev > 0:
        md = o.modifiers.new("b", "BEVEL"); md.width = bev; md.segments = seg; md.limit_method = "ANGLE"; md.angle_limit = math.radians(35)
    if smooth and isinstance(me, bpy.types.Mesh):
        for p in me.polygons: p.use_smooth = True
        md = o.modifiers.new("w", "WEIGHTED_NORMAL"); md.keep_sharp = True
    PARTS.append(o); return o

def _bm(fn):
    bm = bmesh.new(); fn(bm); me = bpy.data.meshes.new("m"); bm.to_mesh(me); bm.free(); return me

def put(o, c=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    o.location = c; o.rotation_euler = Euler([math.radians(a) for a in rot]); o.scale = scale; return o

def box(c, s, m, bev=.03, rot=(0, 0, 0)):
    o = _add(_bm(lambda b: bmesh.ops.create_cube(b, size=1)), m, bev=0); 
    for v in o.data.vertices: v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
    if bev > 0: md = o.modifiers.new("b", "BEVEL"); md.width = bev; md.segments = 3; o.modifiers.move(len(o.modifiers) - 1, 0)
    return put(o, c, rot)

def sph(c, r, m, scale=(1, 1, 1), rot=(0, 0, 0)):
    return put(_add(_bm(lambda b: bmesh.ops.create_uvsphere(b, u_segments=48, v_segments=28, radius=r)), m), c, rot, scale)

def lathe(prof, m, c=(0, 0, 0), rot=(0, 0, 0), seg=72, scale=(1, 1, 1)):
    """profile [(radius, height)] turned round Y"""
    vs, fs, n = [], [], len(prof)
    for i in range(seg):
        a = 2 * math.pi * i / seg
        for r, y in prof: vs.append((r * math.cos(a), y, r * math.sin(a)))
    for i in range(seg):
        for j in range(n - 1):
            a, b = i * n + j, ((i + 1) % seg) * n + j; fs.append((a, a + 1, b + 1, b))
    me = bpy.data.meshes.new("l"); me.from_pydata(vs, [], fs); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o = _add(me, m); md = o.modifiers.new("s", "EDGE_SPLIT"); md.split_angle = math.radians(42); o.modifiers.move(1, 0)
    return put(o, c, rot, scale)

def cyl(c, r, h, m, axis="Y", bev=.03, seg=64, r2=None):
    r2 = r if r2 is None else r2; b = min(bev, h * .45, min(r, r2) * .9 if min(r, r2) > 0 else bev)
    pr = [(0, -h / 2), (max(r - b, 0), -h / 2)] + [(r - b + b * math.sin(t), -h / 2 + b - b * math.cos(t)) for t in (.5, 1.05, math.pi / 2)] + ([(r2 - b + b * math.cos(t), h / 2 - b + b * math.sin(t)) for t in (0, .5, 1.05)] + [(r2 - b, h / 2)] if r2 > b else [(r2, h / 2)]) + [(0, h / 2)]
    return lathe(pr, m, c, {"Y": (0, 0, 0), "Z": (90, 0, 0), "X": (0, 0, 90)}[axis], seg)

def ext(polys, depth, m, c=(0, 0, 0), bev=.03, rot=(0, 0, 0), scale=(1, 1, 1), smooth=False, res=2):
    """flat outlines (list of point lists; inner ones are holes) made thick, with rounded edges"""
    if not isinstance(polys[0][0], (tuple, list)): polys = [polys]
    cu = bpy.data.curves.new("c", "CURVE"); cu.dimensions = "2D"; cu.fill_mode = "BOTH"; cu.extrude = max(depth / 2 - bev, .001); cu.bevel_depth = bev; cu.bevel_resolution = res; cu.resolution_u = 12; cu.offset = -bev
    for pts in polys:
        if smooth:
            sp = cu.splines.new("BEZIER"); sp.bezier_points.add(len(pts) - 1)
            for p, q in zip(sp.bezier_points, pts): p.co = (q[0], q[1], 0); p.handle_left_type = p.handle_right_type = "AUTO"
        else:
            sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1)
            for p, q in zip(sp.points, pts): p.co = (q[0], q[1], 0, 1)
        sp.use_cyclic_u = True
    o = bpy.data.objects.new("e", cu); bpy.context.collection.objects.link(o); cu.materials.append(mat(m)); PARTS.append(o)
    return put(o, c, rot, scale)

def tube(pts, r, m, radii=None, cyclic=False, c=(0, 0, 0), rot=(0, 0, 0), straight=False):
    cu = bpy.data.curves.new("t", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 6; cu.use_fill_caps = True; cu.resolution_u = 16
    sp = cu.splines.new("POLY" if straight else "BEZIER")
    if straight:
        sp.points.add(len(pts) - 1)
        for i, (p, q) in enumerate(zip(sp.points, pts)): p.co = (*q, 1); p.radius = radii[i] if radii else 1
    else:
        sp.bezier_points.add(len(pts) - 1)
        for i, (p, q) in enumerate(zip(sp.bezier_points, pts)): p.co = q; p.handle_left_type = p.handle_right_type = "AUTO"; p.radius = radii[i] if radii else 1
    sp.use_cyclic_u = cyclic; sp.use_smooth = True
    o = bpy.data.objects.new("t", cu); bpy.context.collection.objects.link(o); cu.materials.append(mat(m)); PARTS.append(o)
    return put(o, c, rot)

def torus(c, R, r, m, rot=(0, 0, 0), n=48): return tube([(R * math.cos(2 * math.pi * i / 8), R * math.sin(2 * math.pi * i / 8), 0) for i in range(8)], r, m, cyclic=True, c=c, rot=rot)

def sheet(fn, m, nu=28, nv=28, thick=.03, c=(0, 0, 0), rot=(0, 0, 0)):
    """a cloth or a leaf: fn(u, v) -> point, u and v 0..1"""
    vs = [fn(i / nu, j / nv) for i in range(nu + 1) for j in range(nv + 1)]
    fs = [(i * (nv + 1) + j, i * (nv + 1) + j + 1, (i + 1) * (nv + 1) + j + 1, (i + 1) * (nv + 1) + j) for i in range(nu) for j in range(nv)]
    me = bpy.data.meshes.new("s"); me.from_pydata(vs, [], fs); o = _add(me, m)
    md = o.modifiers.new("t", "SOLIDIFY"); md.thickness = thick; md.offset = 0; o.modifiers.move(1, 0)
    return put(o, c, rot)

def blob(balls, m, vox=.035, smooth=6, noise=0.0, c=(0, 0, 0), rot=(0, 0, 0)):
    """ellipsoids [(centre, radii)] melted into one body"""
    bm = bmesh.new()
    for p, r in balls:
        r = r if isinstance(r, (tuple, list)) else (r, r, r); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1, matrix=Matrix.Translation(p) @ Matrix.Diagonal((*r, 1)))
    me = bpy.data.meshes.new("b"); bm.to_mesh(me); bm.free(); o = _add(me, m, smooth=False)
    md = o.modifiers.new("r", "REMESH"); md.mode = "VOXEL"; md.voxel_size = vox; md.use_smooth_shade = True; md = o.modifiers.new("s", "SMOOTH"); md.iterations = smooth; md.factor = .5
    if noise:
        t = bpy.data.textures.new("n", "CLOUDS"); t.noise_scale = .16; md = o.modifiers.new("d", "DISPLACE"); md.texture = t; md.strength = noise; md.mid_level = .5
    return put(o, c, rot)

def cut(o, tool, last=False):
    """take `tool` out of `o`"""
    PARTS.remove(tool); tool.hide_render = True
    md = o.modifiers.new("c", "BOOLEAN"); md.object = tool; md.operation = "DIFFERENCE"; md.solver = "EXACT"; (None if last else o.modifiers.move(len(o.modifiers) - 1, 0)); o["cutter"] = (o["cutter"] + "|" if "cutter" in o else "") + tool.name; return o

def group(parts, c=(0, 0, 0), rot=(0, 0, 0), k=1.0):
    """move a set of parts as one"""
    e = bpy.data.objects.new("g", None); bpy.context.collection.objects.link(e)
    for p in parts:
        top = p
        while top.parent is not None: top = top.parent
        if top is not e: top.parent = e
        for t in (p["cutter"].split("|") if "cutter" in p else []): bpy.data.objects[t].parent = bpy.data.objects[t].parent or e                 # every shape that was cut out turns with the body
    e.location = c; e.rotation_euler = Euler([math.radians(a) for a in rot]); e.scale = (k, k, k); return e

# ------------------------------------------------------------------ outlines
def star(n=5, R=1, r=.45, a0=90): return [((R if i % 2 == 0 else r) * math.cos(math.radians(a0 + 180 * i / n)), (R if i % 2 == 0 else r) * math.sin(math.radians(a0 + 180 * i / n))) for i in range(2 * n)]
def circ(R=1, n=48, c=(0, 0)): return [(c[0] + R * math.cos(2 * math.pi * i / n), c[1] + R * math.sin(2 * math.pi * i / n)) for i in range(n)]
def rect(x0, y0, x1, y1): return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]

# ------------------------------------------------------------------ studio
def area(loc, size, power, col, target=(0, 0, 0)):
    l = bpy.data.lights.new("a", "AREA"); l.shape = "RECTANGLE"; l.size, l.size_y = size; l.energy = power; l.color = col
    o = bpy.data.objects.new("a", l); o.location = loc; o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); bpy.context.collection.objects.link(o); return o

def studio(k=1.0, world=.55):
    """one large warm lamp from the upper left, a cool rim from behind the right shoulder, a room for the metal to mirror"""
    area((-3.2, 4.2, 4.6), (3.2, 2.4), 420 * k, (1, .93, .82)); area((3.8, 1.2, -1.2), (1.4, 4.5), 300 * k, (.72, .84, 1)); area((-3.6, -1.0, 1.0), (1.0, 4.0), 70 * k, (1, .75, .5)); area((0.4, -3.8, 3.2), (4.0, 1.2), 70 * k, (1, .8, .62))
    w = bpy.data.worlds.new("w"); bpy.context.scene.world = w; w.use_nodes = True; n = w.node_tree.nodes; L = w.node_tree.links; bg = next(x for x in n if x.type == "BACKGROUND")
    g = n.new("ShaderNodeTexCoord"); s = n.new("ShaderNodeSeparateXYZ"); r = n.new("ShaderNodeValToRGB"); m = n.new("ShaderNodeMapRange"); m.inputs["From Min"].default_value = -1
    L.new(g.outputs["Generated"], s.inputs[0]); L.new(s.outputs["Y"], m.inputs["Value"]); L.new(m.outputs["Result"], r.inputs["Fac"]); L.new(r.outputs["Color"], bg.inputs["Color"])
    e = r.color_ramp.elements; e[0].color = (.05, .035, .025, 1); e[1].color = (.62, .60, .58, 1); x = e.new(.5); x.color = (.16, .13, .11, 1); x = e.new(.56); x.color = (.42, .36, .30, 1); bg.inputs["Strength"].default_value = world

def bounds():
    dg = bpy.context.evaluated_depsgraph_get(); lo = [1e9] * 3; hi = [-1e9] * 3
    for o in PARTS:
        ev = o.evaluated_get(dg); me = ev.to_mesh()
        for v in me.vertices:
            p = ev.matrix_world @ v.co
            for i in range(3): lo[i] = min(lo[i], p[i]); hi[i] = max(hi[i], p[i])
        ev.to_mesh_clear()
    return lo, hi

def shoot(path, view=(0, 0, 0), margin=1.06, frame=None):
    """turn the whole object by `view`, fit it to the picture, render"""
    s = bpy.context.scene
    if any(view): group(list(PARTS), rot=view)
    bpy.context.view_layer.update()
    if frame is None: lo, hi = bounds(); cx, cy = (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2; w = max(hi[0] - lo[0], (hi[1] - lo[1])) * margin
    else: cx, cy, w = frame
    c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = w; o = bpy.data.objects.new("c", c); o.location = (cx, cy, 12); bpy.context.collection.objects.link(o); s.camera = o
    s.render.filepath = path; bpy.ops.render.render(write_still=True)
