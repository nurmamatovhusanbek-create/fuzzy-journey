#!/usr/bin/env python3
"""One rule for the names of provinces, in three languages.

  python3 tools/names/build.py [--check]

Reads the historical tables (tools/hist/part*.py, cities.txt) and today's names (godot/data/world.json, places_*.json here), puts every name into one form with modern.txt and old.txt, and writes
godot/data/cities.json (province id -> [[from year, city], ...]), godot/data/hist_names.json (province id -> {era code: English name, "*": the name of today}) and godot/data/i18n/hist_ru.json, hist_uz.json (English name -> Russian, Uzbek).

The form: a short atlas name, the same in all three languages. No brackets, no offices or states (province, kingdom, region), the English form where English has one, "X Lands" for the land of a people,
and no two provinces with one name in the same age. --check writes nothing and fails when a name breaks the rule or the files are out of date."""
import collections, glob, json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE)); GAME = os.path.join(ROOT, 'godot'); HIST = os.path.join(ROOT, 'tools', 'hist')
sys.path.insert(0, HIST)
import common
for f in sorted(glob.glob(os.path.join(HIST, 'part*.py'))): exec(open(f, encoding='utf-8').read(), {'__name__': 'part'} | {k: getattr(common, k) for k in dir(common) if not k.startswith('_')})
J = lambda p: json.load(open(os.path.join(GAME, p), encoding='utf-8'))
W = J('data/world.json'); IDS = W['id']; NAME = dict(zip(IDS, W['name'])); own = lambda f: json.load(open(os.path.join(HERE, f), encoding='utf-8')); PRU = own('places_ru.json'); PUZ = own('places_uz.json')
YEAR = dict(A=-218, R=117, M=1096, G=1300, T=1400, D=1492, U=1700, N=1804, V=1850, W=1914, X=1939, C=1947)
strip = lambda s: re.sub(r'\s*[\(\[][^\)\]]*[\)\]]', '', s).strip()
turn = lambda s: re.sub("[‘’'`]", 'ʼ', re.sub("(?<=[oOgG])[‘’'`]", 'ʻ', s))        # the two Uzbek signs, each in its own form

# ---- Russian -> Uzbek Latin, for names that reach Uzbek through Russian
TR = dict(zip('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', ['a', 'b', 'v', 'g', 'd', 'e', 'yo', 'j', 'z', 'i', 'y', 'k', 'l', 'm', 'n', 'o', 'p', 'r', 's', 't', 'u', 'f', 'x', 's', 'ch', 'sh', 'sh', '', 'i', '', 'e', 'yu', 'ya']))
WORDS = [(r'Острова (.+)', r'\1 orollari'), (r'Остров (.+)', r'\1 oroli'), (r'(.+?)ские острова', r'\1 orollari'), (r'Земли (.+)', r'\1 yerlari')]
SIDE = {'север': 'Shimoliy', 'юж': 'Janubiy', 'восточ': 'Sharqiy', 'запад': 'Gʻarbiy', 'централь': 'Markaziy', 'верх': 'Yuqori', 'ниж': 'Quyi', 'средн': 'Oʻrta', 'нов': 'Yangi'}
def letters(s):
    out = ''; low = s.lower()
    for i, c in enumerate(low):
        p = low[i - 1] if i else ' '
        t = TR.get(c, s[i])
        if c == 'е' and (p in ' -аеёиоуыэюяьъ\''): t = 'ye'
        if c == 'ц' and p in 'аеёиоуыэюя': t = 'ts'
        out += t[:1].upper() + t[1:] if s[i] != c else t
    return out
def uzbek(r):
    for a, b in WORDS:
        m = re.fullmatch(a, r)
        if m: return b.replace('\\1', uzbek(m.group(1)))
    w = r.split(' ')
    for k, v in SIDE.items():
        if len(w) > 1 and re.fullmatch(k + r'(н?)(ый|ий|ая|яя|ое|ее|ые|ие|ой)', w[0].lower()): return v + ' ' + uzbek(' '.join(w[1:]))
    return letters(r)

def rows(f):
    for l in open(os.path.join(HERE, f), encoding='utf-8'):
        l = l.strip()
        if l and l[0] != '#': yield [x.strip() for x in l.split('|')]
MOD = {}; seen = collections.defaultdict(int)
by = collections.defaultdict(list)
for i in IDS: by[(i.split('_')[0], NAME[i])].append(i)
bad = []
for r in rows('modern.txt'):
    if (r[0], r[1]) not in by: bad.append('modern.txt: no province %s | %s' % (r[0], r[1])); continue
    for i in by[(r[0], r[1])]: MOD[i] = (r[2], r[3], r[4] if len(r) > 4 else uzbek(r[3]))
RU_DROP = re.compile(r'\s*\(.*?\)|\s+(область|край|округ|воеводство|жупания)$')
def today(i):
    if i in MOD: return MOD[i]
    n = NAME[i]; ru = strip(PRU.get(n, '')); return (strip(n), ru, strip(PUZ[n]) if n in PUZ else uzbek(ru))
BY_ID = {}; BY_NAME = {}
for r in rows('old.txt'):
    v = None if r[1] == '=' else tuple(r[1:4])
    m = re.fullmatch(r'([a-z]{3}_[a-z_0-9]+):([A-Z]+)', r[0])
    if m:
        if m.group(1) not in NAME: bad.append('old.txt: no province ' + m.group(1))
        for e in m.group(2): BY_ID[(m.group(1), e)] = v
    else: BY_NAME[r[0]] = v
SMALL = {'of', 'the', 'de', 'del', 'da', 'do', 'des', 'en', 'and', 'el', 'la'}
big = lambda s: ' '.join(w if w in SMALL or not w[:1].islower() else w[0].upper() + w[1:] for w in s.split(' '))
LAND = re.compile(r'^(.+?) [Ll]ands?$')
def clean(en, ru, uz):
    for k in (en, strip(en)):
        if k in BY_NAME: return BY_NAME[k]
    e, r, u = strip(en), strip(ru), strip(uz); m = LAND.match(e)
    if m and r.startswith('Земли'): e = m.group(1) + ' Lands'
    return (big(e), r, u)
OUT = collections.defaultdict(dict); T = {}                # T: English -> votes for (Russian, Uzbek)
def put(i, e, v):
    v = (v[0], v[1], turn(v[2])); OUT[i][e] = v; T.setdefault(v[0], collections.Counter())[(v[1], v[2])] += 1
for cc, modern, codes, en, ru, uz in common.RULES:
    if not en: continue
    for i in by.get((cc, modern), []):
        for e in codes:
            v = BY_ID[(i, e)] if (i, e) in BY_ID else clean(en, ru, uz); put(i, e, v or today(i))
for (i, e), v in BY_ID.items():
    if e not in OUT[i]: put(i, e, v or today(i))
CITY = {}
for l in open(os.path.join(HIST, 'cities.txt'), encoding='utf-8'):
    l = l.strip()
    if not l or l[0] == '#': continue
    i, rest = l.split(':', 1); CITY[i] = [(int(y), e, r, u) for y, e, r, u in (x.strip().split('|') for x in rest.split(';'))]
    for y, e, r, u in CITY[i]: T.setdefault(e, collections.Counter())[(r, turn(u))] += 1000
for i in IDS: put(i, '*', today(i))
def shown(i, e):
    c = [x for x in CITY.get(i, []) if YEAR.get(e, 2026) >= x[0]]
    return c[-1][1] if c else OUT[i].get(e, OUT[i]['*'])[0]

# ---- the rule, checked
KNOWN = {'Cape Colony', 'Orange Free State'}                     # names every atlas prints so
STATE = re.compile(r'\b(Kingdom|Empire|Sultanate|Khanate|Emirate|Duchy|County of|Republic|Principality|Beylik|Captaincy|Province|Colony|Governorate|Confederacy|Vilayet|Sanjak|ASSR|SSR|Kommun\w*|Territory of)\b')
LAT = re.compile(r"^[A-Za-zÀ-ɏḀ-ỿ’'ʻʼ0-9 .,\-]+$"); CYR = re.compile(r"^[А-Яа-яЁё0-9 '’\-]+$"); UZB = re.compile(r"^[A-Za-z0-9ʻʼ' .,\-]+$")
for en, votes in T.items():
    (r, u) = votes.most_common(1)[0][0]
    if not en or '(' in en or (STATE.search(en) and en not in KNOWN) or ' and ' in en or not LAT.match(en) or len(en) > 24: bad.append('English form: %s' % en)
    if not r or not CYR.match(r) or len(r) > 27 and en not in KNOWN: bad.append('Russian form of %s: %s' % (en, r))
    if not u or not UZB.match(u): bad.append('Uzbek form of %s: %s' % (en, u))
for e in list(YEAR) + ['*']:
    c = collections.defaultdict(list)
    for i in IDS: c[shown(i, e)].append(i)
    for n, who in c.items():
        if len(who) > 1: bad.append('one name for several provinces in age %s: %s (%s)' % (e, n, ' '.join(who)))
    c = collections.defaultdict(set)
    for i in IDS: c[T[shown(i, e)].most_common(1)[0][0][0]].add(shown(i, e))
    for n, who in c.items():
        if len(who) > 1: bad.append('one Russian name for several in age %s: %s (%s)' % (e, n, ', '.join(sorted(who))))
bad = sorted(set(bad))
hist = {i: dict(sorted((e, v[0]) for e, v in OUT[i].items() if e == '*' or v[0] != OUT[i]['*'][0])) for i in IDS}
ru = {en: v.most_common(1)[0][0][0] for en, v in sorted(T.items())}; uz = {en: v.most_common(1)[0][0][1] for en, v in sorted(T.items())}
files = {'data/cities.json': {i: [[y, e] for y, e, r, u in c] for i, c in CITY.items()}, 'data/hist_names.json': hist, 'data/i18n/hist_ru.json': ru, 'data/i18n/hist_uz.json': uz}
text = {f: json.dumps(d, ensure_ascii=False, separators=(',', ':'), sort_keys=True) for f, d in files.items()}
if '--check' in sys.argv:
    for f, t in text.items():
        if open(os.path.join(GAME, f), encoding='utf-8').read() != t: bad.append('out of date: %s (run tools/names/build.py)' % f)
else:
    for f, t in text.items(): open(os.path.join(GAME, f), 'w', encoding='utf-8').write(t)
for b in bad: print('NAME ', b)
print('NAMES %s: %d provinces, %d names in three languages, %d against the rule' % ('OK' if not bad else 'FAIL', len(IDS), len(T), len(bad))); sys.exit(bool(bad))
