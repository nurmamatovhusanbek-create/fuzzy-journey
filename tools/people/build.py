#!/usr/bin/env python3
"""tools/people/people.txt -> godot/data/people.json: the names TBPeople gives to rulers and commanders whom history does not supply.   usage: tools/people/build.py [--check]
--check: the file is up to date; every name stands in three languages and their own letters; nobody has more than 16 names in a line (the id packs four bits)."""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', '..', 'godot', 'data', 'people.json')
RU = re.compile(r"[А-Яа-яЁё' -]+"); UZ = re.compile("[A-Za-z\u02bb\u02bc -]+"); EN = re.compile("[A-Za-z\u00c0-\u024f\u1e00-\u1eff\u02bb' -]+")

def main():
    folk = []; bad = 0
    for n, ln in enumerate(open(os.path.join(HERE, 'people.txt'), encoding='utf-8'), 1):
        ln = ln.rstrip('\n')
        if not ln.strip() or ln[0] == '#': continue
        if ln[0] == '@': w = ln[1:].split(); folk.append({'id': w[0], 'last': int('last' in w), 'nonum': int('nonum' in w), 'k': [], 'g': [], 'f': []}); continue
        names = [x.strip().split('/') for x in ln[2:].split(',')]; seen = set()
        for x in names:
            if len(x) != 3 or not EN.fullmatch(x[0]) or not RU.fullmatch(x[1]) or not UZ.fullmatch(x[2]): print('line', n, 'not a name in three languages:', x); bad += 1
            if x[0] in seen: print('line', n, 'twice:', x[0]); bad += 1
            seen.add(x[0])
        if len(names) > 16: print('line', n, 'too many names'); bad += 1
        folk[-1][ln[0]] = names
    for f in folk:
        if not f['k'] or len(f['g']) < 5: print(f['id'], 'has too few names'); bad += 1
    txt = json.dumps({'folk': folk}, ensure_ascii=False, separators=(',', ':'))
    if '--check' in sys.argv:
        if not os.path.exists(OUT) or open(OUT, encoding='utf-8').read() != txt: print('people.json is out of date'); bad += 1
    else: open(OUT, 'w', encoding='utf-8').write(txt)
    print('PEOPLE', 'FAIL' if bad else 'OK', len(folk), 'peoples,', sum(len(f[x]) for f in folk for x in 'kgf'), 'names'); sys.exit(1 if bad else 0)
main()
