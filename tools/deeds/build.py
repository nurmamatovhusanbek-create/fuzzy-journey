"""Builds godot/data/deeds.json (the real deeds of history: who can do them, what they ask for, their words in three languages) from deeds_*.txt and places.txt.
Usage: python3 tools/deeds/build.py [--check] [--report]     --check: exit 1 when the data is stale; --report: what each nation already holds when the game starts
A line of deeds_*.txt:  id | nations (* = any) | grade 1-3 | year it happened | sign | conditions | name EN|RU|UZ | history EN|RU|UZ     (an age starts with @age)
Conditions, all of them asked for together (engine/deeds.gd reads them):
  hold place share   own that share of a place's provinces (places.txt)      lands N      own N provinces
  city place N       N levels of buildings in one province of the place      levels N     N levels of buildings in all
  bld type N         N levels of one building                                trade N      N trade routes
  ally N             N allies                                                gold N       N turns of the country's own output in the treasury
  peace N            N turns in a row without a war                          turn N       N turns have passed since the start
  stab N / happy N   the country's average order / mood                      pop X        the people are X times as many as at the start
  techup X           X tech levels above the start                           lead 1       the most advanced country of all
  free 1             no overlord                                             kill tag     that country is no more
  form stage         become that state (data/lineages.json)                  gov regime   have that form of government
  cont N             own land on N continents"""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); DATA = os.path.join(HERE, '..', '..', 'godot', 'data'); OUT = os.path.join(DATA, 'deeds.json')
ERAS = ['ancient', 'roman', 'medieval', 'mongol', 'timurid', 'discovery', 'gunpowder', 'napoleonic', 'victorian', 'ww1', 'ww2', 'coldwar', 'modern']
BLD = ['fortress', 'armory', 'port', 'market', 'watchtower', 'supplycamp', 'library', 'farm', 'workshop']
GOV = ['tribal', 'feudal', 'monarchy', 'republic', 'empire', 'democracy', 'communism', 'fascism', 'horde', 'citystate']
NUM = ['lands', 'levels', 'trade', 'ally', 'gold', 'peace', 'turn', 'stab', 'happy', 'pop', 'techup', 'lead', 'free', 'cont']
Q = "'‘’`´ʻʼ"
def uz(v):                                                   # the same rule as tools/uz_normalize.py, but a quotation mark is left alone
    out = []
    for i, ch in enumerate(v):
        if ch in Q: out.append('ʻ' if i > 0 and v[i - 1].lower() in ('o', 'g') else 'ʼ')
        else: out.append(ch)
    return ''.join(out)
def rows(name):
    for n, l in enumerate(open(os.path.join(HERE, name), encoding='utf-8'), 1):
        l = l.rstrip('\n')
        if l.strip() and not l.startswith('#'): yield name + ':' + str(n), l

world = json.load(open(os.path.join(DATA, 'world.json'))); ids = [x.lower() for x in world['id']]
stages = {s['id'] for s in json.load(open(os.path.join(DATA, 'lineages.json')))['stages']}
bad = []
def provinces(pat):
    got = []
    for w in pat.split():
        neg = w.startswith('-'); w = w.lstrip('-')
        m = [i for i, x in enumerate(ids) if (x.startswith(w[:-1]) if w.endswith('*') else x == w)]
        if not m: bad.append('no province for ' + w)
        got = [i for i in got if i not in m] if neg else got + [i for i in m if i not in got]
    return sorted(got)
places = {}
for at, l in rows('places.txt'):
    k, pat, en, ru, u = [x.strip() for x in l.split('|')]
    places[k] = {'p': provinces(pat), 'n': [en, ru, uz(u)]}
start = {}
for e in ERAS:
    if e == 'modern':
        codes = world['natCode']; start[e] = (2024, {c: i for i, c in enumerate(codes)}, world['provNat'])
    else:
        d = json.load(open(os.path.join(DATA, 'eras', e + '.json'))); start[e] = (d['year'], {n['id']: i + 1 for i, n in enumerate(d['nations'])}, d['owner'])

deeds, seen, era, used, report = [], set(), None, set(), []
for f in ('deeds_1.txt', 'deeds_2.txt', 'deeds_3.txt'):
    for at, l in rows(f):
        if l.startswith('@'): era = l[1:].strip(); assert era in ERAS, at; continue
        c = [x.strip() for x in l.split('|')]
        if len(c) != 12: bad.append('%s: %d fields, not 12' % (at, len(c))); continue
        i, tags, grade, year, icon, cond = c[:6]
        if i in seen: bad.append(at + ': twice ' + i)
        seen.add(i)
        y0, tag_of, owner = start[era]
        tl = [] if tags == '*' else tags.split(',')
        for t in tl:
            if t not in tag_of or tag_of[t] not in owner: bad.append('%s: no nation %s in %s' % (at, t, era))
        cs = []
        for q in cond.split(';'):
            a = q.split(); k = a[0]
            if k in ('hold', 'city'):
                if a[1] not in places: bad.append('%s: no place %s' % (at, a[1])); continue
                used.add(a[1]); cs.append([k, a[1], float(a[2]) if k == 'hold' else int(a[2])])
            elif k == 'bld': assert a[1] in BLD, at; cs.append([k, BLD.index(a[1]) + 1, int(a[2])])
            elif k == 'kill': assert a[1] in tag_of, at; cs.append([k, a[1]])
            elif k == 'form': assert a[1] in stages, (at, a[1]); cs.append([k, a[1]])
            elif k == 'gov': cs.append([k, GOV.index(a[1])])
            elif k in NUM: cs.append([k, float(a[1]) if '.' in a[1] else int(a[1])])
            else: bad.append('%s: condition %s' % (at, k))
        for t in tl:
            if t not in tag_of: continue
            hs = []
            for q in cs:
                if q[0] == 'hold':
                    ps = places[q[1]]['p']; hs.append((q[1], sum(1 for p in ps if owner[p] == tag_of[t]), len(ps), q[2]))
            own = sum(1 for o in owner if o == tag_of[t])
            full = [h for h in hs if h[1] >= h[2] * h[3] - 1e-6]
            report.append((era, i, t, own, hs, len(full) == len(cs)))
        deeds.append({'id': i, 'era': era, 'tags': tl, 'g': int(grade), 'y': int(year), 'i': icon, 'c': cs, 'n': [c[6], c[7], uz(c[8])], 'h': [c[9], c[10], uz(c[11])]})
for b in bad: print('!!', b)
if bad: sys.exit(1)
if '--report' in sys.argv:
    for e, i, t, own, hs, full in report:
        print(('** ' if full else '   ') + '%-10s %-18s %-34s own %3d  %s' % (e, i, t, own, '  '.join('%s %d/%d(%.2f)' % h for h in hs)))
    print('places not used:', ' '.join(k for k in places if k not in used)); print(len(deeds), 'deeds;', {e: sum(1 for x in deeds if x['era'] == e) for e in ERAS})
out = json.dumps({'places': {k: v for k, v in places.items() if k in used}, 'deeds': deeds}, ensure_ascii=False, separators=(',', ':'))
if '--check' in sys.argv:
    same = os.path.exists(OUT) and open(OUT, encoding='utf-8').read() == out
    print('deeds data up to date' if same else 'deeds.json is stale: run tools/deeds/build.py'); sys.exit(0 if same else 1)
open(OUT, 'w', encoding='utf-8').write(out); print(len(deeds), 'deeds,', len(out.encode()), 'bytes')
