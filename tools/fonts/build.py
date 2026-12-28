#!/usr/bin/env python3
"""Builds the interface faces from the @fontsource packages (SIL OFL 1.1): Alegreya Sans (labels, buttons, figures, body) and Alegreya (titles, italic quotes).

Two changes: the sans is drawn 9 % larger in its em, and the digits of the character map point at the LINING figures (tabular in the sans, so a rolling number does not jitter), because the
families default to old-style figures, which read badly in a game that is mostly numbers.

  npm pack @fontsource/alegreya-sans @fontsource/alegreya      # unpack both, then:
  python3 tools/fonts/build.py <alegreya-sans/files> <alegreya/files> godot/assets/fonts
Needs fonttools and brotli."""
import sys, os
from fontTools.ttLib import TTFont

def lining(font, tabular):
    """digit -> replacement glyph name through the lnum (and tnum) single substitutions"""
    gsub = font["GSUB"].table if "GSUB" in font else None
    if gsub is None: return {}
    maps = {}
    for rec in gsub.FeatureList.FeatureRecord:
        if rec.FeatureTag not in ("lnum", "tnum"): continue
        for li in rec.Feature.LookupListIndex:
            for st in gsub.LookupList.Lookup[li].SubTable:
                st = getattr(st, "ExtSubTable", st)
                if hasattr(st, "mapping"): maps.setdefault(rec.FeatureTag, {}).update(st.mapping)
    cmap = font.getBestCmap(); out = {}
    for u in range(0x30, 0x3A):
        g = cmap[u]
        for tag in (["lnum", "tnum"] if tabular else ["lnum"]):
            g = maps.get(tag, {}).get(g, g)
        out[u] = g
    return out

def grow(f, k):
    """draws the face k times larger at the same nominal size (its x-height is small for a screen), keeping the line box it had"""
    f["head"].unitsPerEm = round(f["head"].unitsPerEm / k)
    for t, names in (("hhea", ("ascent", "descent", "lineGap")), ("OS/2", ("sTypoAscender", "sTypoDescender", "sTypoLineGap", "usWinAscent", "usWinDescent"))):
        for n in names: setattr(f[t], n, round(getattr(f[t], n) / k))

def build(src, dst, tabular=False):
    f = TTFont(src)
    if tabular: grow(f, 1.09)
    if "GSUB" in f and 0x30 in f.getBestCmap():
        m = lining(f, tabular)
        for t in f["cmap"].tables:
            if t.isUnicode():
                for u, g in m.items():
                    if u in t.cmap: t.cmap[u] = g
        print(os.path.basename(dst), m[0x31], m[0x34])
    f.flavor = "woff2"; f.save(dst)

sans, serif, out = sys.argv[1:4]
for sub in ("latin", "latin-ext", "cyrillic"):
    for w in (400, 500, 700, 800): build(f"{sans}/alegreya-sans-{sub}-{w}-normal.woff2", f"{out}/ui-{sub}-{w}-normal.woff2", True)
    for w in (700, 800): build(f"{serif}/alegreya-{sub}-{w}-normal.woff2", f"{out}/title-{sub}-{w}-normal.woff2")
    build(f"{serif}/alegreya-{sub}-400-italic.woff2", f"{out}/title-{sub}-400-italic.woff2")
    build(f"{serif}/alegreya-{sub}-500-italic.woff2", f"{out}/title-{sub}-500-italic.woff2")
