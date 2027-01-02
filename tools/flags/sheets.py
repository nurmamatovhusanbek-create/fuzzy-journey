#!/usr/bin/env python3
"""One sheet of arms per age for the medals on the globe (src/render/globe_flags.gd): the round crop of every nation's flag, in the order the age lists its nations; and one sheet of whole flags
(<age>.land.pic), which fill the countries on the globe (src/render/flag_land.gd).

  python3 -I tools/flags/sheets.py [--check]

reads godot/assets/flags/<age>/<code>_c.png (an age without a flag for a nation takes the newest one there is, as TBFlags does), writes godot/data/medals/<age>.pic"""
import json, os, sys, hashlib
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FL = os.path.join(ROOT, 'godot/assets/flags'); OUT = os.path.join(ROOT, 'godot/data/medals')
AGES = ["modern", "coldwar", "ww2", "ww1", "victorian", "napoleonic", "gunpowder", "discovery", "timurid", "mongol", "medieval", "roman", "ancient"]
CELL = 72; COLS = 16; LW, LH = 192, 128


def codes(age):
    if age == 'modern':
        return [c for c in json.load(open(os.path.join(ROOT, 'godot/data/world.json')))['natCode'] if c]
    return [n['id'] for n in json.load(open(os.path.join(ROOT, f'godot/data/eras/{age}.json')))['nations']]


def files(age):
    return [next((p for p in (os.path.join(FL, a, c + '_c.png') for a in [age] + AGES) if os.path.exists(p)), None) for c in codes(age)]


def flat(f): return f[:-6] + '.png' if f and os.path.exists(f[:-6] + '.png') else f


def cloth(f):
    """the flag without the clear margin and the soft rim round it (a flag that is no rectangle, like Nepal's, keeps a ground of its own edge colour)"""
    s = Image.open(f).convert('RGBA'); b = s.getchannel('A').point(lambda v: 255 if v > 200 else 0).getbbox() or (0, 0) + s.size; s = s.crop((b[0] + 2, b[1] + 2, b[2] - 2, b[3] - 2))
    g = Image.new('RGBA', s.size, s.getpixel((2, s.height // 2))[:3] + (255,)); g.alpha_composite(s); return g.convert('RGB').resize((LW, LH), Image.LANCZOS)


def mark(fs):
    h = hashlib.sha256(b'2')
    for f in fs:
        h.update(os.path.basename(f or '-').encode())
        for x in (f, flat(f)): h.update(open(x, 'rb').read() if x else b'')
    return h.hexdigest()[:16]


def main():
    check = '--check' in sys.argv; bad = 0; os.makedirs(OUT, exist_ok=True); idx = os.path.join(OUT, 'index.json')
    have = json.load(open(idx)) if os.path.exists(idx) else {}; now = {}
    for a in AGES:
        fs = files(a); m = mark(fs); now[a] = {'n': len(fs), 'mark': m}; p = os.path.join(OUT, a + '.pic'); pl = os.path.join(OUT, a + '.land.pic')
        if have.get(a) == now[a] and os.path.exists(p) and os.path.exists(pl): continue
        if check: print(f'{a}: the sheet is out of date'); bad += 1; continue
        im = Image.new('RGB', (COLS * CELL, -(-len(fs) // COLS) * CELL), (20, 18, 15))
        land = Image.new('RGB', (COLS * LW, -(-len(fs) // COLS) * LH), (20, 18, 15))
        for i, f in enumerate(fs):
            if not f: print(f'{a}: nation {i + 1} has no arms'); bad += 1; continue
            s = Image.open(f).convert('RGBA'); k = min(s.size); s = s.crop(((s.width - k) // 2, (s.height - k) // 2, (s.width + k) // 2, (s.height + k) // 2)).resize((CELL, CELL), Image.LANCZOS)
            im.paste(s, (i % COLS * CELL, i // COLS * CELL), s)
            land.paste(cloth(flat(f)), (i % COLS * LW, i // COLS * LH))
        im.save(p, 'WEBP', quality=88, method=6); land.save(pl, 'WEBP', quality=84, method=6)
    if not check: json.dump(now, open(idx, 'w'), indent=0)
    print('medal sheets:', sum(x['n'] for x in now.values()), 'arms,', 'OK' if not bad else f'{bad} problems'); sys.exit(1 if bad else 0)


main()
