#!/usr/bin/env python3
"""Writes the province that contains each historical capital into godot/data/capitals.json: [lon, lat] -> [lon, lat, "province id"].
The city's point is read off the map's own province raster (a few cells around it when it falls on the coast), so the star stands where the city stood and not in the
neighbour whose middle happens to be nearer. Run again after the raster changes."""
import array, gzip, json, math, os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "data")
w = json.load(open(os.path.join(D, "world.json"), encoding="utf8"))
W, H = w["W"], w["H"]
a = array.array("H"); a.frombytes(gzip.open(os.path.join(D, "ids.bin.gz")).read()[:W * H * 2])
def at(lon, lat):
    x0 = int((lon + 180) / 360 * W); y0 = int((90 - lat) / 180 * H)
    best = None
    for dy in range(-6, 7):
        for dx in range(-6, 7):
            y = y0 + dy
            if not 0 <= y < H: continue
            v = a[y * W + (x0 + dx) % W]
            if v == 0 or w["area"][v - 1] < 8: continue
            d = math.hypot(dx * math.cos(math.radians(lat)), dy)
            if best is None or d < best[0]: best = (d, v - 1)
    return best[1] if best else -1
p = os.path.join(D, "capitals.json")
raw = open(p, encoding="utf8").read(); cap = json.loads(raw)
for k, v in cap.items():
    q = at(v[0], v[1])
    cap[k] = [v[0], v[1]] + ([w["id"][q]] if q >= 0 else [])
open(p, "w", encoding="utf8").write(json.dumps(cap, ensure_ascii=False, separators=(",", ":")) + ("\n" if raw.endswith("\n") else ""))
print(len(cap), "capitals,", sum(len(v) == 3 for v in cap.values()), "with a province")
