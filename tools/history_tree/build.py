"""Builds godot/data/history_tree.json (the words of the history tree) from spec.txt. Usage: python3 tools/history_tree/build.py [--check]"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', 'godot', 'data', 'history_tree.json')
COMMON = ['crown1', 'crown2a', 'crown2b', 'crown3a', 'crown3b', 'war1', 'war2a', 'war2b', 'war3a', 'war3b', 'gold1', 'gold2a', 'gold2b', 'gold3a', 'gold3b',
          'mind1', 'mind2a', 'mind2b', 'mind3a', 'mind3b', 'legacy']
OWN = ['own1', 'own2a', 'own2b', 'own3']
Q = "'‘’`´ʻʼ"

def uz(v):                                   # the same rule as tools/uz_normalize.py
    out = []
    for i, ch in enumerate(v):
        if ch in Q: out.append('ʻ' if i > 0 and v[i - 1].lower() in ('o', 'g') else 'ʼ')
        else: out.append(ch)
    return ''.join(out)

def parse(path):
    ages, own, cur, want = {}, [], None, None
    lines = [l.rstrip('\n') for l in open(path, encoding='utf-8') if l.strip() and not l.startswith('#')]
    i = 0
    while i < len(lines):
        l = lines[i]
        if l.startswith('@own '):
            _, key, y0, y1, *tags = l.split()
            cur = {}; own.append({'id': key, 'from': int(y0), 'to': int(y1), 'tags': [] if tags == ['*'] else tags, 'text': cur}); i += 1; continue
        if l.startswith('@'):
            cur = ages.setdefault(l[1:].strip(), {}); i += 1; continue
        rec = {}
        for k, lang in enumerate(['en', 'ru', 'uz']):
            a, b = [x.strip() for x in lines[i + 1 + k].split(' | ')]
            if lang == 'uz': a, b = uz(a), uz(b)
            rec[lang] = [a, b]
        assert l not in cur, l
        cur[l] = rec; i += 4
    for k, v in ages.items(): assert sorted(v) == sorted(COMMON), (k, set(COMMON) ^ set(v))
    for o in own: assert sorted(o['text']) == sorted(OWN), o['id']
    return {'ages': ages, 'own': own}

d = json.dumps(parse(os.path.join(HERE, 'spec.txt')), ensure_ascii=False, separators=(',', ':'))
if '--check' in sys.argv:
    same = open(OUT, encoding='utf-8').read() == d
    print('history tree data up to date' if same else 'history_tree.json is stale: run tools/history_tree/build.py'); sys.exit(0 if same else 1)
open(OUT, 'w', encoding='utf-8').write(d); print(len(d), 'bytes')
