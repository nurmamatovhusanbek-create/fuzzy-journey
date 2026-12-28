"""Uzbek (Latin) apostrophes, one way: oʻ and gʻ use U+02BB, the tutuq belgisi (maʼno, eʼlon, qalʼa) uses U+02BC. Any of ' ‘ ’ ` ´ ʻ ʼ in the Uzbek files of godot/data/i18n is rewritten by that rule.
Usage: python3 tools/uz_normalize.py [--check]   (--check only reports; exit 1 when something would change)"""
import json, re, sys
FILES = ['godot/data/i18n/%s.json' % f for f in ('uz', 'names_uz', 'hist_uz', 'places_uz')]
Q = "'‘’`´ʻʼ"
def fix(v: str) -> str:
    out = []
    for i, ch in enumerate(v):
        if ch in Q:
            pre = v[i - 1] if i > 0 else ''
            out.append('ʻ' if (pre.lower() in ('o', 'g') and pre.isalpha()) else 'ʼ')
        else: out.append(ch)
    return ''.join(out)
todo = 0
for P in FILES:
    raw = open(P, encoding='utf-8').read()
    d = json.loads(raw)
    chg = sorted({v for v in d.values() if isinstance(v, str) and fix(v) != v})
    print(len(chg), 'strings change in', P); todo += len(chg)
    if '--check' in sys.argv: continue
    for v in chg: raw = raw.replace(json.dumps(v, ensure_ascii=False), json.dumps(fix(v), ensure_ascii=False))
    open(P, 'w', encoding='utf-8').write(raw)
if '--check' in sys.argv: sys.exit(1 if todo else 0)
