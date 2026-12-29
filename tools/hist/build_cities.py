#!/usr/bin/env python3
"""cities.txt -> godot/data/cities.json (province id -> [[from year, name], ...]) and the missing Russian / Uzbek forms in hist_ru.json / hist_uz.json.
A province that holds one of the world's great cities carries the city's name on the map, by year: Constantinople, then Istanbul; Edo, then Tokyo.
Run after build_hist_names.py (which writes the hist_* files anew)."""
import json, os
here = os.path.dirname(os.path.abspath(__file__)); data = os.path.join(here, "..", "..", "godot", "data")
ids = set(json.load(open(os.path.join(data, "world.json"), encoding="utf8"))["id"])
out = {}; loc = {"ru": {}, "uz": {}}
for line in open(os.path.join(here, "cities.txt"), encoding="utf8"):
    if not line.strip(): continue
    k, v = line.rstrip("\n").split(": ", 1)
    assert k in ids, k
    out[k] = []
    for e in v.split("; "):
        y, en, ru, uz = e.split("|")
        out[k].append([int(y), en]); loc["ru"][en] = ru; loc["uz"][en] = uz
json.dump(out, open(os.path.join(data, "cities.json"), "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
for l, m in loc.items():
    places = json.load(open(os.path.join(data, "i18n", "places_%s.json" % l), encoding="utf8"))
    f = os.path.join(data, "i18n", "hist_%s.json" % l); raw = open(f, encoding="utf8").read(); h = json.loads(raw)
    for en, t in m.items():
        h.setdefault(en, places.get(en, t))          # every capital stands in this table too; where the place table names it, both say the same
    open(f, "w", encoding="utf8").write(json.dumps(h, ensure_ascii=False, separators=(",", ":")) + ("\n" if raw.endswith("\n") else ""))
print(len(out), "provinces")
