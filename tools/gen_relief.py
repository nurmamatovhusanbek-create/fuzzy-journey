#!/usr/bin/env python3
"""Builds the map's ground from public-domain sources:

  python3 tools/gen_relief.py <ETOPO_2022_v1_60s_N90W180_surface.tif> <NE2_LR_LC.tif> <ne_10m_rivers_lake_centerlines.shp> <ne_10m_lakes.shp> [parts] [earth-night.jpg]

  ETOPO 2022, 1 arc-minute, ice surface (NOAA)          https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO2022/
  Natural Earth II land cover, rivers and lakes 1:10m   https://www.naturalearthdata.com

  godot/data/relief.webp   8192 x 4096 grey  hill shading of the land and of the sea floor; flat ground = 0.5 (light from the north-west, like the globe's)
  godot/data/ground.webp   2048 x 1024 RGB   the colour of the ground: forest, grass, steppe, sand, rock, snow. Carried out over the sea, so nothing bleeds along a coast
  godot/data/cover.webp    2048 x 1024 RGB   what the close-up detail is made of: red = ruggedness, green = trees, blue = dunes
  godot/data/seabed.webp   2048 x 1024 grey  depth of the sea (white = shallow); land above the sea south of 60 S is pure white (Antarctica has no provinces)
  godot/data/lights.webp   2048 x 1024 grey  city lights at night, only made when a fifth picture is given (NASA's "Earth at night", public domain)
  godot/data/lakes.webp    4096 x 2048 grey  signed distance to the lakes' shores (0.5 = the shore, brighter = water)
  godot/data/rivers.bin.gz the rivers as lines

All equirectangular, 180 W at the left edge, like the province map. The map shader (godot/src/render/globe.gdshader, `relief`) reads them; without them the map is plain.
Needs numpy, scipy, pillow, tifffile, imagecodecs, pyshp."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
import shapefile, tifffile
Image.MAX_IMAGE_PIXELS = None
dem, cov, riv, lak = sys.argv[1:5]
only = set(sys.argv[5].split(",")) if len(sys.argv) > 5 else {"relief", "ground", "water"}
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "data")

def save(a, name, **kw):
    a = np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8)
    im = Image.fromarray(a).convert("RGB")
    p = os.path.join(out, name); im.save(p, "WEBP", method=6, **kw)
    print(name, im.size, os.path.getsize(p))

def shrink(a, w, h): return np.asarray(Image.fromarray(a.astype(np.float32), "F").resize((w, h), Image.BOX if a.shape[1] > w else Image.BICUBIC))
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def blur(a, s): return nd.gaussian_filter(a, (s, s), mode=("nearest", "wrap"))

if only & {"relief", "ground"}:
    Z = tifffile.imread(dem).astype(np.float32)

if "relief" in only:
    W, H = 8192, 4096
    z = shrink(Z, W, H)
    lat = (0.5 - (np.arange(H) + 0.5) / H) * np.pi
    m_x = (np.maximum(np.cos(lat), 0.12) * 40075016.0 / W)[:, None]; m_y = 20037508.0 / H
    land = z > 0
    def lit(h, k):
        """lambert light from several sides of the north-west, so a ridge that runs along the light still shows; 0 = flat"""
        dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * m_x) * k; dy = np.gradient(h, axis=0) / m_y * k
        n = 1.0 / np.sqrt(1 + dx * dx + dy * dy)
        s = np.zeros_like(h); el = np.radians(48)
        for az, w in ((315, 0.55), (280, 0.225), (350, 0.225)):
            a = np.radians(az); lx, ly = np.sin(a) * np.cos(el), np.cos(a) * np.cos(el)           # east, north
            s += w * ((-dx * lx + dy * ly) + np.sin(el)) * n
        return s - np.sin(el)
    # three scales: the ridges, the ranges, the great masses; the coarse ones hold the picture together when the globe is far away
    zl = np.maximum(z, 0)
    s = 0.62 * lit(zl, 16.0) + 0.42 * lit(blur(zl, 2.5), 22.0) + 0.30 * lit(blur(zl, 9), 34.0)
    # air: valleys sink, crests rise
    ao = np.clip((zl - blur(zl, 7)) / 900.0, -1, 1)
    s = s + 0.22 * ao
    s = np.tanh(s * 1.25) * 0.5
    zs = np.minimum(z, 0)
    f = 0.50 * lit(blur(zs, 0.8), 6.0) + 0.45 * lit(blur(zs, 5), 9.0)
    f = np.tanh(f * 1.2) * 0.42
    m = blur(land.astype(np.float32), 0.7)
    save(0.5 + s * m + f * (1 - m), "relief.webp", quality=80)

if "ground" in only:
    W, H = 2048, 1024
    z4 = shrink(Z, 4096, 2048)
    rough = shrink(np.sqrt(np.maximum(blur(z4 * z4, 3) - blur(z4, 3) ** 2, 0)) * (z4 > 0), W, H)
    z = shrink(np.maximum(Z, 0), W, H); land = shrink((Z > 0).astype(np.float32), W, H)
    latd = (0.5 - (np.arange(H) + 0.5) / H)[:, None] * 180 * np.ones((1, W))
    c = np.asarray(Image.open(cov).convert("RGB").resize((W, H), Image.BOX)).astype(np.float32) / 255.0
    ok = (c.min(-1) < 0.985)
    idx = nd.distance_transform_edt(~ok, return_distances=False, return_indices=True)
    c = c[idx[0], idx[1]]                                             # the land's colours, carried out over the sea
    # the raster's soft daylight colours are only read as a mixture of kinds of ground; the map has its own palette
    kinds = {                       # colour in the raster          colour on our map         trees  dunes
        "forest": ((0.55, 0.74, 0.58), (0.108, 0.176, 0.102), 1.00, 0.0),
        "wood":   ((0.63, 0.77, 0.61), (0.170, 0.232, 0.118), 0.65, 0.0),
        "grass":  ((0.77, 0.83, 0.62), (0.292, 0.318, 0.150), 0.18, 0.0),
        "steppe": ((0.88, 0.88, 0.65), (0.412, 0.372, 0.196), 0.04, 0.0),
        "dry":    ((0.89, 0.81, 0.67), (0.452, 0.362, 0.222), 0.00, 0.45),
        "sand":   ((0.97, 0.92, 0.84), (0.640, 0.520, 0.338), 0.00, 1.0),
        "red":    ((0.88, 0.76, 0.69), (0.470, 0.318, 0.206), 0.00, 0.35),
        "tundra": ((0.83, 0.83, 0.79), (0.318, 0.306, 0.236), 0.02, 0.0),
        "ice":    ((0.90, 0.93, 0.98), (0.760, 0.815, 0.860), 0.00, 0.0),
    }
    ws, col, tree, dune = 0, 0, 0, 0
    for a, b, t, d in kinds.values():
        w = np.exp(-((c - np.array(a)) ** 2).sum(-1) / (2 * 0.045 ** 2)) + 1e-9
        ws = ws + w; col = col + w[..., None] * np.array(b); tree = tree + w * t; dune = dune + w * d
    col /= ws[..., None]; tree /= ws; dune /= ws
    # height: bare rock on steep high ground, snow above a line that falls toward the poles
    a = np.abs(latd)
    snowline = np.interp(a, [0, 15, 30, 45, 55, 65, 72, 90], [5000, 5300, 5200, 3000, 2000, 1150, 650, 200])
    rock = sm(120, 420, rough) * sm(500, 1700, z)
    col = col * (1 - 0.72 * rock[..., None]) + np.array((0.300, 0.262, 0.226)) * 0.72 * rock[..., None]
    snow = sm(-500, 700, z - snowline + 1.2 * (rough - 150)) * land
    col = col * (1 - 0.88 * snow[..., None]) + np.array((0.780, 0.825, 0.865)) * 0.88 * snow[..., None]
    tree = tree * (1 - rock) * (1 - snow); dune = dune * (1 - 0.8 * sm(60, 220, rough))
    idx = nd.distance_transform_edt(land < 0.5, return_distances=False, return_indices=True)
    for k in range(3): col[..., k] = col[idx[0], idx[1], k]
    save(np.sqrt(np.clip(col, 0, 1)), "ground.webp", quality=88)       # square root: the dark greens keep their steps in 8 bits; the shader squares it
    save(np.stack([sm(10, 520, blur(rough, 1.0)), blur(tree, 0.8), blur(dune, 0.8)], -1), "cover.webp", quality=86)
    d = shrink(np.minimum(Z, 0), W, H)
    dep = 1.0 - np.clip((-d / 6200.0), 0, 1) ** 0.42                    # shelves take a large share of the scale
    dep = np.where((latd < -60) & (land > 0.5), 1.0, np.minimum(dep, 0.93))
    save(dep, "seabed.webp", quality=88)

if "water" in only:
    # rivers are lines, not pixels (src/render/river_layer.gd draws them): u16 number of lines, then for each u8 rank, u16 points, points as i16 lon, i16 lat (1/32767 of 180 degrees)
    import gzip, struct
    from shapely.geometry import LineString
    lines = []
    for s in shapefile.Reader(riv).iterShapeRecords():
        rk = s.record["scalerank"]
        if rk > 9 or s.record["featurecla"] == "Canal" or not s.shape.points: continue
        parts = list(s.shape.parts) + [len(s.shape.points)]
        for i in range(len(parts) - 1):
            p = s.shape.points[parts[i]:parts[i + 1]]
            if len(p) < 2: continue
            p = np.array(LineString(p).simplify(0.012).coords)
            if np.hypot(*np.ptp(p, axis=0)) > 0.12: lines.append((rk, p))
    b = struct.pack("<H", len(lines))
    for rk, p in lines: b += struct.pack("<BH", rk, len(p)) + np.round(p / 180 * 32767).astype("<i2").tobytes()
    with open(os.path.join(out, "rivers.bin.gz"), "wb") as fh: fh.write(gzip.compress(b, 9, mtime=0))
    print("rivers", len(lines), sum(len(p) for _, p in lines), os.path.getsize(os.path.join(out, "rivers.bin.gz")))
    W, H = 4096, 2048; REACH = 6.0; K = 4                                # lakes: drawn four times finer, then a signed distance, texels to either side of the shore
    L = Image.new("L", (W * K, H * K)); D = ImageDraw.Draw(L)
    for s in shapefile.Reader(lak).iterShapeRecords():
        if s.record["scalerank"] > 6 or not s.shape.points: continue
        parts = list(s.shape.parts) + [len(s.shape.points)]
        for i in range(len(parts) - 1):
            p = np.array(s.shape.points[parts[i]:parts[i + 1]])
            x, y = p[:, 0], p[:, 1]
            hole = np.sum(x[:-1] * y[1:] - x[1:] * y[:-1]) > 0             # shapefile: outer rings run clockwise
            D.polygon([((px / 360 + 0.5) * W * K, (0.5 - py / 180) * H * K) for px, py in p], fill=0 if hole else 255)
    m = np.asarray(L) > 127
    R = int(REACH * K)
    di = np.minimum(nd.distance_transform_edt(m), R).astype(np.float32); do = np.minimum(nd.distance_transform_edt(~m), R).astype(np.float32)
    save(0.5 + 0.5 * shrink((di - do) / R, W, H), "lakes.webp", quality=90)
if len(sys.argv) > 6:
    a = np.asarray(Image.open(sys.argv[6]).convert("RGB").resize((2048, 1024), Image.BOX)).astype(np.float32) / 255.0
    g = np.minimum(a[..., 0], a[..., 1])                                # the lamps are yellow; the raster's moonlit land is blue
    save(np.clip((g - 0.16) / 0.55, 0, 1) ** 0.8, "lights.webp", quality=84)
