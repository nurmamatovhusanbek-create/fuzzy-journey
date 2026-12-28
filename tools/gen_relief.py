#!/usr/bin/env python3
"""Builds the map's relief pictures from Natural Earth rasters (public domain, naturalearthdata.com, 1:50m):

  python3 tools/gen_relief.py <SR_50M.tif> <NE1_50M_SR_W.tif> <OB_50M.tif>

  godot/data/relief.webp   4096 x 2048 grey  shaded relief of the land (the light comes from the north-west, like the globe's)
  godot/data/seabed.webp   2048 x 1024 grey  the sea floor with its shading (dark = deep)
  godot/data/climate.webp  1024 x 512  RGB   the colour of the ground (forest, steppe, desert, ice), without shading

All three are equirectangular, 180 W at the left edge, like the province map. The map shader (src/render/globe.gdshader, `relief`) reads them; without them the map is plain."""
import os, sys
import numpy as np
from PIL import Image, ImageFilter, ImageOps
Image.MAX_IMAGE_PIXELS = None
sr, ne, ob = sys.argv[1:4]
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "data")

def save(im, name, q):
    p = os.path.join(out, name)
    im.save(p, "WEBP", quality=q, method=6)
    print(name, im.size, im.mode, os.path.getsize(p))

r = Image.open(sr).convert("L").resize((4096, 2048), Image.LANCZOS)
save(r.convert("RGB"), "relief.webp", 82)

b = Image.open(ob).convert("RGB").resize((2048, 1024), Image.LANCZOS).convert("L")
b = ImageOps.autocontrast(b, cutoff=(0.5, 12))                      # the land is flat white in this raster: cut it off so the sea floor uses the whole range
save(b.convert("RGB"), "seabed.webp", 80)

# the ground's colour without the sea's: blur land pixels only, so no blue creeps in along the coasts
c = np.asarray(Image.open(ne).convert("RGB").resize((1024, 512), Image.LANCZOS)).astype(np.float32)
land = (c[..., 2] < c[..., 0] + 12).astype(np.float32)[..., None]
acc = np.zeros_like(c); wsum = np.zeros_like(land)
for rad, w in ((1.6, 1.0), (5.0, 0.05), (16.0, 0.002)):               # near land first; the wide passes only fill where the near ones found none
    blur = lambda a: np.asarray(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(rad))).astype(np.float32)
    for i in range(3): acc[..., i] += w * blur(c[..., i] * land[..., 0])
    wsum[..., 0] += w * blur(land[..., 0] * 255.0) / 255.0
c = np.where(wsum > 1e-5, acc / np.maximum(wsum, 1e-6), np.array([170.0, 170.0, 150.0]))
save(Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)), "climate.webp", 85)
