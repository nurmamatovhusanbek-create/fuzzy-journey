#!/usr/bin/env python3
"""tools/names/nations.txt -> godot/data/i18n/names_en.json, names_ru.json, names_uz.json (what TBI18n.nation says).   usage: python3 tools/names/nations.py [--check]
Names not in the table keep what the files have. --check also fails on: a country of any start without a name in Russian or Uzbek, a name with brackets, "minor", "hunter" or "culture" in it, foreign letters, two countries of one start with one name."""
import collections, glob, json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); G = os.path.join(HERE, '..', '..', 'godot', 'data'); P = lambda l: os.path.join(G, 'i18n', 'names_%s.json' % l)
load = lambda p: json.load(open(p, encoding='utf-8')) if os.path.exists(p) else {}
def main():
    new = {l: load(P(l)) for l in ('en', 'ru', 'uz')}; old = {l: dict(d) for l, d in new.items()}; new['en'] = {}; bad = 0
    for n, ln in enumerate(open(os.path.join(HERE, 'nations.txt'), encoding='utf-8'), 1):
        if not ln.strip() or ln[0] == '#': continue
        f = ln.rstrip('\n').split(' ; ')
        if len(f) != 4: print('line', n, 'is not four fields'); bad += 1; continue
        k = f[0]
        for l, v in zip(('en', 'ru', 'uz'), (x.strip() for x in f[1:])):
            if v == '=': continue
            if l == 'en' and v == k: continue
            new[l][k] = v
    say = lambda l, k, e: new[l].get(k + '@' + e, new[l].get(k, k if l == 'en' else None))
    w = load(os.path.join(G, 'world.json')); starts = {'modern': list(zip(w['natCode'], w['natName']))}
    for p in glob.glob(os.path.join(G, 'eras', '*.json')):
        d = load(p); own = set(d['owner'].values()) if isinstance(d['owner'], dict) else set(d['owner'])
        starts[d['id']] = [(x['id'], x['name']) for i, x in enumerate(d['nations']) if x['id'] in own or i in own]
    for e, ns in starts.items():
        for l in ('en', 'ru', 'uz'):
            c = collections.Counter()
            for code, k in ns:
                v = say(l, k, e)
                if v is None: print(e, l, 'no name for', k); bad += 1; continue
                c[v] += 1
                if re.search(r'[()\[\]]|\bminor\b|hunter|culture|[Мм]алые (?!острова)|культур|madaniyat|ovchi', v) or (l == 'ru' and re.search('[A-Za-z]', v)) or (l == 'uz' and re.search("[А-Яа-яёw'`’]", v)) or v != v.strip(): print(e, l, 'against the rule:', v); bad += 1
            for v, m in c.items():
                if m > 1: print(e, l, 'two countries called', v); bad += 1
    for l in new:
        if '--check' in sys.argv:
            if new[l] != old[l]: print('names_%s.json is out of date' % l); bad += 1
        else: open(P(l), 'w', encoding='utf-8').write(json.dumps(new[l], ensure_ascii=False, separators=(',', ':')))
    print('NATIONS', 'FAIL' if bad else 'OK', sum(len(v) for v in starts.values()), 'countries in', len(starts), 'starts'); sys.exit(1 if bad else 0)
main()
