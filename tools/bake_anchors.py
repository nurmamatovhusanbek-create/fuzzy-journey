#!/usr/bin/env python3
"""A few provinces' map points lie outside their own land (Andijan's in Osh, Ferghana's in Batken, some island groups' in the sea): the town, the name and the camera would stand on a neighbour.
Writes godot/data/anchors.json: {province index: [lon, lat]}, the place deepest inside the province. Only the picture uses it (TBWorld.vlon / vlat); the rules keep the old points, so games play out the same.
Needs numpy and scipy."""
import gzip, json, os
import numpy as np
from scipy import ndimage as nd
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "data")
w = json.load(open(os.path.join(D, "world.json"))); W, H = w["W"], w["H"]
ids = np.frombuffer(gzip.open(os.path.join(D, "ids.bin.gz")).read(), "<u2").reshape(H, W)
box = nd.find_objects(ids.astype(np.int32)); out = {}
for p in range(w["P"]):
    x = int((w["lon"][p] + 180) / 360 * W) % W; y = min(H - 1, max(0, int((90 - w["lat"][p]) / 180 * H)))
    if ids[y, x] == p + 1 or box[p] is None: continue
    m = np.pad(ids[box[p]] == p + 1, 1); d = nd.distance_transform_edt(m)
    yy, xx = np.nonzero(d >= d.max() - 0.3)
    ox, oy = x - box[p][1].start + 1, y - box[p][0].start + 1
    i = np.argmin((xx - ox) ** 2 + (yy - oy) ** 2)                     # of the deepest places the one nearest the old point
    out[p] = [round((box[p][1].start + xx[i] - 1 + 0.5) / W * 360 - 180, 3), round(90 - (box[p][0].start + yy[i] - 1 + 0.5) / H * 180, 3)]
json.dump(out, open(os.path.join(D, "anchors.json"), "w"), separators=(",", ":"))
print("anchors", len(out))
