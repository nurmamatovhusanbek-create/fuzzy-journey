#!/usr/bin/env python3
"""The rulers' real portraits: paintings, busts and photographs in the public domain, from Wikimedia Commons.

  python3 -I tools/art/build_portraits.py <cache dir> [--check]

portraits.json   key -> who (which "age/nation" of godot/data/rulers.json), the centre of the face and the height of the cut (parts of the picture), and where it comes from
writes godot/data/portraits/<key>.pic, godot/data/portraits.json (what the game reads) and docs/PORTRAIT_CREDITS.md
A portrait that is there already is not made again; delete it to have it remade."""
import io, json, os, re, sys, time, urllib.request, urllib.error
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, 'godot/data/portraits'); UA = {'User-Agent': 'asset-fetcher/1.0'}
W, H = 312, 400


def fetch(url, path):
    for i in range(40):
        try:
            raw = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60).read()
            open(path + '.part', 'wb').write(raw); os.replace(path + '.part', path); return
        except urllib.error.HTTPError as e:
            if e.code != 429: raise
            time.sleep(float(e.headers.get('retry-after') or 5) + 0.5)
        except OSError: time.sleep(3)


def make(k, s, cache):
    from PIL import Image
    import numpy as np
    dst = os.path.join(OUT, k + '.pic'); cx, cy, ch = s['cut']
    if os.path.exists(dst): return
    p = os.path.join(cache, 'P_' + k + '.img')
    if not os.path.exists(p):
        need = H / min(ch, 1.0) * s['w'] / s['h']; fits = [n for n in (500, 960, 1280, 1920, 3840) if n < s['w']]; step = next((n for n in fits if n >= need), fits[-1] if fits else 0)       # the sizes kept ready; originals are handed out much more slowly
        fetch(re.sub(r'/\d+px-', '/%dpx-' % step, s['thumb']) if step and re.search(r'/\d+px-', s['thumb']) else s['url'], p); print(k, flush=True); time.sleep(0.3)
    im = Image.open(p).convert('RGB'); w, h = im.size; q = ch * h; q *= min(1, h / q, w / (q * W / H)); cw = q * W / H
    x = min(max(cx * w - cw / 2, 0), w - cw); y = min(max(cy * h - q * 0.40, 0), h - q)
    a = np.asarray(im.crop((round(x), round(y), round(x + cw), round(y + q))).resize((W, H), Image.LANCZOS)).astype(np.float32) / 255
    # one hand graded them all; a photograph takes a little warmth so that it hangs beside the paintings
    L = np.array([0.30, 0.59, 0.11], np.float32); l = a @ L; lo, hi = np.percentile(l, 1), np.percentile(l, 99)
    a = (a - lo) * min(0.90 / max(hi - lo, 0.2), 1.6) + 0.03; a = np.clip(a, 0, 1); m = float(np.median(a @ L)); a = a ** np.clip(np.log(0.36) / np.log(np.clip(m, 0.06, 0.92)), 0.72, 1.6)
    l = (a @ L)[..., None]; grey = float(np.abs(a - l).mean()) < 0.03
    a = l + (a - l) * 0.90 + (l - 0.2) * np.array([0.05, 0.015, -0.055], np.float32) * (1.6 if grey else 0.6)
    yy, xx = np.mgrid[0:H, 0:W]; d = np.hypot((xx / W - 0.5) * 1.25, yy / H - 0.44); a *= (1 - 0.42 * np.clip((d - 0.34) / 0.42, 0, 1) ** 1.4)[..., None]        # the light falls on the face
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(dst, 'WEBP', quality=80, method=6)


def main():
    cache = sys.argv[1]; S = json.load(open(os.path.join(HERE, 'portraits.json'), encoding='utf-8')); R = json.load(open(os.path.join(ROOT, 'godot/data/rulers.json'), encoding='utf-8'))
    bad = [k for k, s in S.items() if not re.search(r'public domain|cc0|\bpd\b|no restrictions', s['lic'], re.I)]; assert not bad, 'not free: %s' % bad
    J = {}
    for k, s in S.items():
        for w in s['who']:
            era, nat = w.split('/'); r = [r for r in R[era] if r['nation'] == nat]; assert r, 'no such ruler: ' + w
            J[w.lower()] = {'n': r[0]['name']['en'], 'f': k}
    if '--check' in sys.argv:
        miss = [k for k in S if not os.path.exists(os.path.join(OUT, k + '.pic'))]; print('missing', miss); sys.exit(bool(miss))
    os.makedirs(OUT, exist_ok=True); os.makedirs(cache, exist_ok=True)
    for k, s in S.items(): make(k, s, cache)
    json.dump(J, open(os.path.join(ROOT, 'godot/data/portraits.json'), 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'), sort_keys=True)
    with open(os.path.join(ROOT, 'docs/PORTRAIT_CREDITS.md'), 'w', encoding='utf-8') as f:
        f.write('# The rulers\' portraits\n\nPaintings, busts and photographs in the public domain (or released as CC0), from Wikimedia Commons and the Cleveland Museum of Art. Cropped and graded by `tools/art/build_portraits.py`.\n\n| ruler | picture | by | licence |\n|---|---|---|---|\n')
        for k in sorted(S): s = S[k]; f.write('| %s | [%s](%s) | %s | %s |\n' % (k.replace('_', ' '), s['file'].replace('_', ' ').rsplit('.', 1)[0].replace('|', '/'), s['page'], (s['artist'] or 'unknown').replace('|', '/'), s['lic']))
    print(len(S), 'portraits for', len(J), 'rulers', sum(os.path.getsize(os.path.join(OUT, k + '.pic')) for k in S) // 1024, 'KB')


if __name__ == '__main__': main()
