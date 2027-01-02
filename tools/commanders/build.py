#!/usr/bin/env python3
"""The commanders of history who offer themselves for an army (TBGenerals.candidates) -> godot/data/commanders.json.   usage: tools/commanders/build.py [--check]
One line per man:  nations (codes of the era files, | between them) ; first year ; last year ; stars he starts with ; what he is known for ; English ; Russian ; Uzbek
Rules: the order is the id a save keeps, so new men are added at the END; nobody who held command after 1975 (no living people); stars are 2, or 3 for the great ones.
--check: the file is up to date, every nation code exists in an era whose years meet his, every gift is one of TBGenerals.TRAIT_IDS."""
import json, os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot')
TRAITS = ["", "stormer", "raider", "hillman", "rock", "engineer", "provider", "pursuer", "tireless", "tactician"]
ROWS = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'commanders.txt'), encoding='utf-8').read()
START = {"ancient": -218, "roman": 117, "medieval": 1096, "mongol": 1300, "timurid": 1400, "discovery": 1492, "gunpowder": 1700, "napoleonic": 1804, "victorian": 1850, "ww1": 1914, "ww2": 1939, "coldwar": 1947}                  # the present day has no list: nobody living is put in command

def rows():
    out = []
    for ln in ROWS.splitlines():
        if not ln.strip() or ln.startswith('#'): continue
        f = [x.strip() for x in ln.split(';')]
        assert len(f) == 8, ln
        out.append({"nat": f[0].split('|'), "from": int(f[1]), "to": int(f[2]), "s": int(f[3]), "t": TRAITS.index(f[4]), "n": [f[5], f[6], f[7].replace("o'", "oʻ").replace("g'", "gʻ").replace("O'", "Oʻ").replace("G'", "Gʻ").replace("'", "ʼ")]})
    return out

def codes():
    """era -> the nation codes of its file"""
    out = {}
    for e in START:
        d = json.load(open(os.path.join(ROOT, 'data', 'eras', e + '.json'), encoding='utf-8'))
        ns = d.get('nations', d.get('nats', []))
        out[e] = {(n.get('code') or n.get('id')) if isinstance(n, dict) else n for n in (ns if isinstance(ns, list) else ns.keys())}
    return out

def main():
    r = rows(); bad = 0; cs = codes(); seen = set()
    for m in r:
        if m["n"][0] in seen: print("twice:", m["n"][0]); bad += 1
        seen.add(m["n"][0])
        if not 2 <= m["s"] <= 3 or m["to"] > 1975 or m["from"] >= m["to"]: print("out of bounds:", m); bad += 1
        for c in m["nat"]:
            if not any(c in cs[e] and START[e] - 5 <= m["to"] and START[e] + 90 >= m["from"] for e in START): print("no such nation in his years:", c, m["n"][0]); bad += 1
    txt = json.dumps({"men": r}, ensure_ascii=False, separators=(',', ':'))
    p = os.path.join(ROOT, 'data', 'commanders.json')
    if '--check' in sys.argv:
        if not os.path.exists(p) or open(p, encoding='utf-8').read() != txt: print("commanders.json is out of date"); bad += 1
    else: open(p, 'w', encoding='utf-8').write(txt)
    print(len(r), "commanders,", bad, "problems"); sys.exit(1 if bad else 0)
main()
