"""Build the present-day flag set from the flag-icons package (MIT, https://github.com/lipis/flag-icons).
usage: python3 tools/flags/modern.py <unpacked flag-icons folder>     then  node tools/flags/rasterize.mjs modern ; python3 tools/flags/attribution.py modern
Copies flags/4x3/<iso2>.svg to flags/src/modern_<code>.svg and writes tools/flags/modern_map.json (nation code of godot/data/world.json -> file)."""
import json, os, re, shutil, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
SRC = sys.argv[1]
# names the world file writes differently from the package
ALIAS = {'ALD': 'ax', 'BHS': 'bs', 'BLM': 'bl', 'BRN': 'bn', 'CIV': 'ci', 'CPV': 'cv', 'CUW': 'cw', 'CZE': 'cz', 'COD': 'cd', 'COG': 'cg', 'FSM': 'fm', 'GNB': 'gw', 'HKG': 'hk', 'IOT': 'io', 'KOS': 'xk', 'MAC': 'mo', 'MKD': 'mk',
         'PCN': 'pn', 'PSX': 'ps', 'SAH': 'eh', 'SDS': 'ss', 'SGS': 'gs', 'SHN': 'sh', 'SRB': 'rs', 'SWZ': 'sz', 'TLS': 'tl', 'TZA': 'tz', 'USA': 'us', 'VAT': 'va', 'VIR': 'vi', 'VGB': 'vg', 'ATF': 'tf', 'HMD': 'hm', 'UMI': 'um', 'MAF': 'mf',
         'SXM': 'sx', 'STP': 'st', 'SYR': 'sy', 'RUS': 'ru', 'TUR': 'tr', 'NLD': 'nl', 'GBR': 'gb', 'KOR': 'kr', 'PRK': 'kp', 'LAO': 'la', 'MDA': 'md', 'BOL': 'bo', 'VEN': 've', 'IRN': 'ir', 'VNM': 'vn', 'FLK': 'fk', 'TWN': 'tw', 'ATA': 'aq', 'CLP': 'cp'}
# small territories flown under the flag of the state that holds them
HELD = {'ATC': 'au', 'CSI': 'au', 'IOA': 'au', 'ESB': 'gb', 'WSB': 'gb', 'USG': 'us', 'KAB': 'kz', 'KAS': 'in', 'PGA': 'un'}
# not in the package: drawn here (plain geometry, CC0)
OWN = {'CYN': '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 600 400"><path fill="#fff" d="M0 0h600v400H0z"/><path fill="#e30a17" d="M0 40h600v40H0zM0 320h600v40H0z"/><circle cx="225" cy="200" r="90" fill="#e30a17"/><circle cx="248" cy="200" r="72" fill="#fff"/><path fill="#e30a17" d="m288 200 81-26-50 69v-86l50 69z"/></svg>',
       'SOL': '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 600 400"><path fill="#fff" d="M0 0h600v400H0z"/><path fill="#007a3d" d="M0 0h600v133H0z"/><path fill="#c8102e" d="M0 267h600v133H0z"/><path d="m300 146 32 98-84-61h104l-84 61z"/><path fill="none" stroke="#fff" stroke-width="7" d="M190 66h220M215 50q85 34 170 0"/></svg>'}
fold = lambda s: re.sub(r'[^a-z]', '', s.lower().replace('ç', 'c').replace('å', 'a').replace('the ', '').replace('islands', '').replace('saint', 'st').replace(' and ', ''))
by_name = {fold(c['name']): c['code'] for c in json.load(open(os.path.join(SRC, 'country.json')))}
w = json.load(open(os.path.join(ROOT, 'godot/data/world.json')))
out, bad = {}, []
for code, name in zip(w['natCode'], w['natName']):
    title = 'Modern %s.svg' % code; dst = os.path.join(ROOT, 'flags/src', 'modern_%s.svg' % code.lower())
    if code in OWN:
        os.makedirs(os.path.join(ROOT, 'flags/authored/modern'), exist_ok=True)
        open(os.path.join(ROOT, 'flags/authored/modern', code + '.svg'), 'w').write(OWN[code]); out[code] = {'title': '', 'note': name}; continue
    iso = ALIAS.get(code) or HELD.get(code) or by_name.get(fold(name))
    f = os.path.join(SRC, 'flags/4x3', '%s.svg' % iso)
    if not iso or not os.path.exists(f): bad.append((code, name, iso)); continue
    shutil.copyfile(f, dst); out[code] = {'title': title, 'note': name + (' (flag of the state that holds it)' if code in HELD else ''), 'iso': iso, 'source': 'flag-icons'}
json.dump(out, open(os.path.join(ROOT, 'tools/flags/modern_map.json'), 'w'), indent=1, ensure_ascii=False)
print(len(out), 'flags; without one:', bad)
