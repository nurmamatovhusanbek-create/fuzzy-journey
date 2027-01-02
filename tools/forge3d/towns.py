"""Lights the town models of tools/gen_towns.py in the studio: a low warm sun from the north-west, a blue sky, soft shadows, light thrown from wall to wall.
The colours, the windows and the tiles stay gen_towns' own; this only says how bright each point is. Writes godot/data/towns_<age>.pic.
  <python with bpy, pillow> tools/forge3d/towns.py [ages]        OUT=dir, ROWS=0,4 (and ONLY=7,9, those columns, for a look)"""
import math, os, sys
H_ = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H_); sys.path.insert(0, os.path.dirname(H_))
import bpy
import numpy as np
from PIL import Image
import gen_towns as G
W, H, STRIDE, U = G.CW * G.SS, G.CH * G.SS, 1.25, 100.0
se, ce = math.sin(G.EL), math.cos(G.EL)

def to_cam(v): return (v[0], v[2] * ce - v[1] * se, v[1] * ce + v[2] * se)
def lights(models, samples=8, half=2):
    """models: [(Scene, scale)] of one row -> the light on every point of each cell, 1 = open ground"""
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = samples; s.render.threads_mode = "FIXED"; s.render.threads = int(os.environ.get("THREADS", 4)); s.cycles.use_denoising = True; s.cycles.max_bounces = 3; s.cycles.seed = 3; s.render.resolution_percentage = 100 // half
    s.view_settings.view_transform = "Raw"; s.render.image_settings.file_format = "PNG"; s.render.image_settings.color_mode = "RGB"; s.render.image_settings.color_depth = "16"; s.render.resolution_x = int(W * STRIDE * len(models)); s.render.resolution_y = H
    m = bpy.data.materials.new("clay"); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); b.inputs["Base Color"].default_value = (.62, .60, .57, 1); b.inputs["Roughness"].default_value = 1; b.inputs["Specular IOR Level"].default_value = 0
    def add(vs, fs): me = bpy.data.meshes.new("t"); me.from_pydata(vs, [], fs); me.materials.append(m); o = bpy.data.objects.new("t", me); bpy.context.collection.objects.link(o)
    for i, (sc, scale) in enumerate(models):
        k = scale * G.SS * G.CW / 128 / U; x0 = (i + .5) * W * STRIDE / U; vs = []
        for t in sc.t:
            for v in t[:3]: c = to_cam([float(q) * k for q in v]); vs.append((c[0] + x0, c[1], c[2]))
        add(vs, [(j, j + 1, j + 2) for j in range(0, len(vs), 3)])
    X = W * STRIDE * len(models) / U; add([to_cam(v) for v in ((-20, -60, -.004), (X + 20, -60, -.004), (X + 20, 60, -.004), (-20, 60, -.004))], [(0, 1, 2, 3)])
    from mathutils import Vector
    L = Vector(to_cam((-0.62, -0.30, 0.66))).normalized(); sun = bpy.data.lights.new("s", "SUN"); sun.energy = 3.4; sun.angle = math.radians(5); sun.color = (1, .90, .74); o = bpy.data.objects.new("s", sun); o.rotation_euler = L.to_track_quat("Z", "Y").to_euler(); bpy.context.collection.objects.link(o)
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs["Color"].default_value = (.60, .74, 1, 1); bg.inputs["Strength"].default_value = .55
    c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = X; c.clip_end = 400; o = bpy.data.objects.new("c", c); o.location = (X / 2, (H * G.FOOT - H / 2) / U, 120); bpy.context.collection.objects.link(o); s.camera = o
    p = os.path.join(os.environ.get("TMPDIR", "/tmp"), "towns_%d.png" % os.getpid()); s.render.filepath = p; s.view_settings.exposure = -1.0; bpy.ops.render.render(write_still=True)
    import imageio_png as ip
    a = ip.read16(p); os.remove(p)
    if half > 1: a = np.stack([np.asarray(Image.fromarray(a[..., i]).resize((a.shape[1] * half, a.shape[0] * half), Image.BILINEAR)) for i in range(3)], -1)          # light is soft: half the size does
    ref = np.median(a[:int(H * .12)].reshape(-1, 3), 0); a = a / ref; out = []
    for i in range(len(models)): x = int(round((i + .5) * W * STRIDE - W / 2)); out.append(a[:, x:x + W])
    return out

def grade(l):
    """light -> what the eye makes of it: shadows lifted and blue, the sunny side warm"""
    g = np.clip(l, 0, 2.2) ** .58 * 1.05; return (g * np.array([1.06, 1.0, .93]) * 1.0).astype(np.float32)

OLD = len(G.STYLES)          # a row more in the age of 1450-1830: the old cities of Mexico and Peru, which stand until the Spaniards come in 1521 (TBMapTowns.OLD_AMERICA)

def main():
    root = os.environ.get("OUT") or os.path.join(G.os.path.dirname(os.path.dirname(H_)), "godot/data"); ages = [int(a) for a in sys.argv[1:]] or range(G.AGES); rows = [int(r) for r in os.environ["ROWS"].split(",")] if "ROWS" in os.environ else range(len(G.STYLES)); cols = [int(c) for c in os.environ["ONLY"].split(",")] if "ONLY" in os.environ else range(len(G.COLS))
    for a in ages:
        atlas = np.zeros((G.CH * (len(G.STYLES) + (a == 2)), G.CW * len(G.COLS), 4), np.uint8); had = os.path.join(root, f"towns_{a}.pic")
        if "ROWS" in os.environ and os.path.exists(had): o = np.asarray(Image.open(had).convert("RGBA")); atlas[:min(len(o), len(atlas))] = o[:len(atlas)]          # the other rows stay as they are
        for r in [*rows] + ([OLD] if a == 2 and "ROWS" not in os.environ else []):
            G.HOOK = lambda sc, scale, ground, seed: (sc, scale, ground, seed)
            row = [G.cell(G.COLS[c], *((1, "mesoam") if r == OLD else (a, G.STYLES[r]))) for c in cols]; G.HOOK = None; ls = lights([(q[0], q[1]) for q in row])
            for c, q, l in zip(cols, row, ls): atlas[r * G.CH:(r + 1) * G.CH, c * G.CW:(c + 1) * G.CW] = G.render(*q, light=grade(l))
            print("age", a, "row", r, flush=True)
        p = os.path.join(root, f"towns_{a}.pic"); Image.fromarray(atlas).save(p, "WEBP", quality=90, method=6, exact=True); print(p, os.path.getsize(p) // 1024, "KB", flush=True)
if __name__ == "__main__": main()
