#!/usr/bin/env python3
"""The ground close up: hill shading twice as fine as data/relief.webp, cut into tiles that the map loads only where the camera stands (src/render/relief_tiles.gd).

  python3 tools/gen_relief_tiles.py <ETOPO_2022_v1_60s_N90W180_surface.tif>       (the same source as gen_relief.py: NOAA, public domain)

  godot/data/relief_hi.bin   16384 x 8192 as 32 x 16 tiles of 512. u32 offsets[513], then the tiles as WebP; a tile without land is empty.
  A tile is 520 x 1040 grey: the upper half the light (0.5 = flat), the lower half the snow. Four texels on each side repeat the neighbours, so no seam shows.

Needs numpy, scipy, pillow, tifffile, imagecodecs."""
import io, os, struct, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
from scipy import ndimage as nd
import tifffile
W, H, T, G, PAD = 16384, 8192, 512, 4, 72
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "data", "relief_hi.bin")

def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def blur(a, s): return nd.gaussian_filter(a, s, mode="nearest")

def lit(h, k, mx, my):
    dx = np.gradient(h, axis=1) / mx * k; dy = np.gradient(h, axis=0) / my * k
    n = 1.0 / np.sqrt(1 + dx * dx + dy * dy); s = np.zeros_like(h); el = np.radians(48)
    for az, w in ((315, 0.55), (280, 0.225), (350, 0.225)):
        a = np.radians(az); s += w * ((-dx * np.sin(a) * np.cos(el) + dy * np.cos(a) * np.cos(el)) + np.sin(el)) * n
    return s - np.sin(el)

def tile(job):
    ty, z = job                                                       # one row of tiles, with a margin all round
    y0 = ty * T - PAD
    lat = (0.5 - (np.clip(np.arange(z.shape[0]) + y0, 0, H - 1) + 0.5) / H) * np.pi
    mx = (np.maximum(np.cos(lat), 0.12) * 40075016.0 / W)[:, None]; my = 20037508.0 / H
    land = z > 0; zl = np.maximum(z, 0)
    s = 0.34 * lit(zl, 9.0, mx, my) + 0.36 * lit(blur(zl, 1.2), 15.0, mx, my) + 0.40 * lit(blur(zl, 5), 22.0, mx, my) + 0.30 * lit(blur(zl, 18), 34.0, mx, my)
    s += 0.22 * np.clip((zl - blur(zl, 14)) / 900.0, -1, 1) + 0.10 * np.clip((zl - blur(zl, 4)) / 260.0, -1, 1)
    d = zl - blur(zl, 3); sd = np.sqrt(np.maximum(blur(d * d, 14), 0))                                        # plains: what little shape they have, raised until it can be seen
    s += 0.13 * lit(blur(zl, 0.8), 60.0, mx, my) * sm(0.6, 5.0, sd) * (1 - sm(18, 70, sd))
    s = np.tanh(s * 1.25) * 0.5
    a = np.abs(np.degrees(lat))[:, None]
    line = np.interp(a, [0, 15, 30, 45, 55, 65, 72, 90], [5000, 5300, 5200, 3000, 2000, 1150, 650, 200])
    rough = np.sqrt(np.maximum(blur(zl * zl, 6) - blur(zl, 6) ** 2, 0))
    snow = sm(120, 900, zl - line + 0.9 * (np.minimum(rough, 320) - 170) + 1.1 * (zl - blur(zl, 9))) * land
    m = blur(land.astype(np.float32), 0.7)
    s = 0.5 + s * m
    res = []
    for tx in range(W // T):
        x = PAD + tx * T - G; y = PAD - G; sl = (slice(y, y + T + 2 * G), slice(x, x + T + 2 * G))
        if not land[sl].any(): res.append(b""); continue
        im = np.concatenate([s[sl], snow[sl]], 0); b = io.BytesIO()
        Image.fromarray(np.clip(im * 255 + 0.5, 0, 255).astype(np.uint8)).convert("RGB").save(b, "WEBP", quality=66, method=6); res.append(b.getvalue())
    return res

if __name__ == "__main__":
    Z = tifffile.imread(sys.argv[1]).astype(np.float32)
    Z = np.asarray(Image.fromarray(Z, "F").resize((W, H), Image.BICUBIC))
    Z = np.pad(np.pad(Z, ((0, 0), (PAD, PAD)), mode="wrap"), ((PAD, PAD), (0, 0)), mode="edge")
    jobs = ((ty, Z[ty * T:ty * T + T + 2 * PAD].copy()) for ty in range(H // T))
    with ProcessPoolExecutor(4) as ex: tiles = [t for row in ex.map(tile, jobs) for t in row]
    off = [4 * (len(tiles) + 1)]
    for t in tiles: off.append(off[-1] + len(t))
    with open(out, "wb") as fh: fh.write(struct.pack("<%dI" % len(off), *off) + b"".join(tiles))
    print("tiles", sum(1 for t in tiles if t), "of", len(tiles), os.path.getsize(out))
