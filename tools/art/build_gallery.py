#!/usr/bin/env python3
"""The game's pictures: real paintings and photographs in the public domain, from Wikimedia Commons,
the Art Institute of Chicago, the Cleveland Museum of Art, the Library of Congress and NASA.

  python3 -I tools/art/build_gallery.py <cache dir> [--check]

gallery.txt   which picture is for what (kinds of event, ages, lands, dated events) and the height that must stay in view
places.txt    where on the map each one is from, and of which year its dress and guns are
sources.json  where each one comes from: file, page, artist, title, year, licence (tools/art keeps only public domain and CC0)
writes godot/data/art/<key>.pic, godot/data/art.json (what the game reads) and docs/ART_CREDITS.md
A picture that is there already is not made again; delete it to have it remade."""
import io, json, os, re, sys, time, urllib.request, urllib.error, concurrent.futures as cf
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, 'godot/data/art'); UA = {'User-Agent': 'asset-fetcher/1.0'}
WIDE = 1040; KEY_WIDE = 1920; FLAT = 2.5                      # a picture is never kept flatter than FLAT : 1 nor taller than 1.45 : 1


def table():
    for l in open(os.path.join(HERE, 'gallery.txt'), encoding='utf-8'):
        l = l.strip()
        if l and l[0] != '#':
            k, kinds, ages, lands, ev, fy = (l.split('|') + [''] * 6)[:6]
            yield k, [x for x in kinds.split(',') if x], [int(x) for x in ages.split(',') if x], lands.split(','), [x for x in ev.split(',') if x], float(fy or 0.55)


def places():
    """places.txt: key -> (lon, lat, year or None, a nation's own hour, not before this year)"""
    out = {}
    for l in open(os.path.join(HERE, 'places.txt'), encoding='utf-8'):
        l = l.strip()
        if not l or l[0] == '#': continue
        a, b = l.split('|'); _, lon, lat = a.split()
        for x in b.split():
            x, _, since = x.partition('>'); k, _, y = x.partition('@'); assert k.rstrip('!') not in out, 'two places: ' + k; out[k.rstrip('!')] = (float(lon), float(lat), int(y) if y else None, k[-1] == '!', int(since) if since else None)
    return out


def fetch(url, path):
    """one at a time, and as slowly as the server asks"""
    for i in range(60):
        try:
            raw = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60).read()
            open(path + '.part', 'wb').write(raw); os.replace(path + '.part', path); return
        except urllib.error.HTTPError as e:
            if e.code != 429: raise
            time.sleep(float(e.headers.get('retry-after') or 5) + 0.5)
        except OSError: time.sleep(3)


def address(src, kinds):
    big = KEY_WIDE if 'key' in kinds else WIDE
    if 'wikimedia' not in src['url']: return src['url']                                 # a museum or an archive: one ready size
    fits = [s for s in (960, 1280, 1920, 3840) if s < src['w']]                        # the sizes the server keeps ready; the originals themselves are handed out much more slowly
    step = next((s for s in fits if s >= big), fits[-1] if fits else 0)
    return src['url'] if not step else re.sub(r'/\d+px-', '/%dpx-' % step, src['thumb'])


def make(job):
    k, kinds, fy, src, cache = job
    dst = os.path.join(OUT, k + '.pic'); size = None
    from PIL import Image
    import numpy as np
    if os.path.exists(dst): return k, Image.open(dst).size
    big = KEY_WIDE if 'key' in kinds else WIDE
    im = Image.open(os.path.join(cache, k + '.img')).convert('RGB')
    a = np.asarray(im).astype(np.float32) / 255
    cut = src.get('cut', [0.012, 0.012, 0.012, 0.012]); h, w = a.shape[:2]            # the rim of a scan: left, top, right, bottom
    a = a[int(h * cut[1]):h - int(h * cut[3]), int(w * cut[0]):w - int(w * cut[2])]; h, w = a.shape[:2]
    if w / h < 1.45: nh = int(w / 1.45); y = int((h - nh) * fy); a = a[y:y + nh]
    if w / h > FLAT: nw = int(h * FLAT); x = int((w - nw) * src.get('fx', 0.5)); a = a[:, x:x + nw]
    # one hand graded them all: the darks deep, the lights not burnt, a hint of warmth in the lights and of cold in the darks
    lum = a @ np.array([0.30, 0.59, 0.11], np.float32); lo, hi = np.percentile(lum, 1.5), np.percentile(lum, 98.5)
    gain = min(0.90 / max(hi - lo, 0.2), 1.7); a = (a - lo) * gain + 0.035
    m = float(np.median(np.clip(a, 0, 1) @ np.array([0.30, 0.59, 0.11], np.float32))); g = np.clip(np.log(0.40) / np.log(np.clip(m, 0.08, 0.9)), 0.72, 1.45)
    a = np.clip(a, 0, 1) ** g; l = (a @ np.array([0.30, 0.59, 0.11], np.float32))[..., None]
    a = l + (a - l) * 0.94; a *= 1 + (l - 0.45) * np.array([0.10, 0.03, -0.12], np.float32)
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)); w = min(big, im.width)
    im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS); im.save(dst, 'WEBP', quality=76 if big > WIDE else 66, method=6)
    small(k)
    return k, im.size


def small(k):                                    # the same for the cards of a window, where a dozen stand side by side
    from PIL import Image
    im = Image.open(os.path.join(OUT, k + '.pic')).convert('RGB'); w = 384; os.makedirs(os.path.join(OUT, 's'), exist_ok=True)
    im.resize((w, round(im.height * w / im.width)), Image.LANCZOS).save(os.path.join(OUT, 's', k + '.pic'), 'WEBP', quality=64, method=6)


def main():
    cache = sys.argv[1]; check = '--check' in sys.argv; S = json.load(open(os.path.join(HERE, 'sources.json'), encoding='utf-8')); T = list(table())
    bad = [k for k, *_ in T if k not in S or not re.search(r'public domain|cc0|\bpd\b|no (known )?restrictions', S[k]['lic'], re.I)]
    assert not bad, 'no source or not free: %s' % bad
    P = places(); lost = [k for k in P if k not in {t[0] for t in T}]; assert not lost, 'places.txt speaks of no picture: %s' % lost
    if check:
        miss = [k for k, *_ in T if not os.path.exists(os.path.join(OUT, k + '.pic')) or not os.path.exists(os.path.join(OUT, 's', k + '.pic'))]; J = json.load(open(os.path.join(ROOT, 'godot/data/art.json'), encoding='utf-8')); old = [k for k, kinds, ages, lands, *_ in T if J.get(k, {}).get('a') != ages or J[k]['w'] != lands or J[k].get('h', 0) != (k in P and P[k][3]) or J[k].get('s') != (P[k][4] if k in P else None) or J[k].get('p') != (list(P[k][:2]) if k in P else None)]
        print('missing', miss, 'out of date', old); sys.exit(bool(miss or old))
    os.makedirs(OUT, exist_ok=True); os.makedirs(cache, exist_ok=True)
    want = [(address(S[k], kinds), os.path.join(cache, k + '.img')) for k, kinds, *_ in T if not os.path.exists(os.path.join(OUT, k + '.pic'))]
    want = [w for w in want if not os.path.exists(w[1])]
    def lane(jobs):                              # one request at a time to each archive
        for u, p in jobs:
            try: fetch(u, p); print(os.path.basename(p)[:-4], flush=True); time.sleep(0.4)
            except Exception as e: print('no picture', u[:120], e, flush=True)
    by = {}
    for w in want: by.setdefault(w[0].split('/')[2], []).append(w)
    with cf.ThreadPoolExecutor(8) as ex: list(ex.map(lane, by.values()))
    with cf.ProcessPoolExecutor(3) as ex: size = dict(ex.map(make, [(k, kinds, fy, S[k], cache) for k, kinds, _, _, _, fy in T]))
    J = {k: {'k': kinds, 'a': ages, 'w': lands, 'e': ev, 'y': fy, 't': S[k]['title'], 'by': S[k]['artist'], 'on': S[k]['year'], **({'p': list(P[k][:2])} if k in P else {}), **({'n': P[k][2]} if k in P and P[k][2] is not None else {}), **({'h': 1} if k in P and P[k][3] else {}), **({'s': P[k][4]} if k in P and P[k][4] else {})} for k, kinds, ages, lands, ev, fy in T}
    json.dump(J, open(os.path.join(ROOT, 'godot/data/art.json'), 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
    with open(os.path.join(ROOT, 'docs/ART_CREDITS.md'), 'w', encoding='utf-8') as f:
        f.write('# Pictures in the game\n\nPaintings, prints and photographs in the public domain (or released as CC0), from Wikimedia Commons, the Art Institute of Chicago, the Cleveland Museum of Art, the Library of Congress and NASA. Cropped and graded by `tools/art/build_gallery.py`.\n\n| picture | by | year | licence |\n|---|---|---|---|\n')
        for k, *_ in sorted(T, key=lambda t: (S[t[0]]['artist'], S[t[0]]['title'])): s = S[k]; f.write('| [%s](%s) | %s | %s | %s |\n' % (s['title'].replace('|', '/'), s['page'], s['artist'].replace('|', '/'), s['year'], s['lic']))
    for n in os.listdir(OUT):
        if n.endswith('.pic') and n[:-4] not in size: print('not in the table:', n)
    print(len(size), 'pictures', sum(os.path.getsize(os.path.join(OUT, k + '.pic')) for k in size) // 1048576, 'MB')


if __name__ == '__main__': main()
