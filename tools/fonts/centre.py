#!/usr/bin/env python3
"""Puts the middle of the line on the middle of what is read, in the interface faces themselves: a label, a button or a row that centres its line box then centres the words you see.
The line keeps its height; only the split into ascent and descent moves. `MID` = where the middle of the line falls on the capitals (0.5 = exactly; a little lower, because most letters are small ones).

  python3 tools/fonts/centre.py [--check] godot/assets/fonts        # after tools/fonts/build.py; needs fonttools and brotli. Running it twice changes nothing."""
import sys, glob, os
from fontTools.ttLib import TTFont
from fontTools.pens.boundsPen import BoundsPen
MID = 0.48
check = "--check" in sys.argv; root = [a for a in sys.argv[1:] if not a.startswith("--")][0]; bad = 0
def cap(f):
    gs = f.getGlyphSet(); cm = f.getBestCmap()
    for u in (0x48, 0x41D):                       # H, the Cyrillic En
        if u in cm:
            b = BoundsPen(gs); gs[cm[u]].draw(b); return b.bounds[3] - b.bounds[1]
    return None
caps = {}
files = sorted(glob.glob(root + "/ui-*.woff2") + glob.glob(root + "/title-*.woff2"))
fam = lambda p: (os.path.basename(p).split("-")[0], "italic" in p)
for p in files:
    if "-latin-ext-" in p: continue
    c = cap(TTFont(p)); caps.setdefault(fam(p), c / TTFont(p)["head"].unitsPerEm if c else None)
for p in files:
    f = TTFont(p); em = f["head"].unitsPerEm; h = f["hhea"]; o = f["OS/2"]
    line = h.ascent - h.descent; want = round((line + 2 * MID * caps[fam(p)] * em) / 2)      # ascent - descent = 2 MID caps
    off = abs(want - h.ascent) / em
    print("%-34s em %d  ascent %d descent %d -> %d  (moves %.1f%% of the size)" % (os.path.basename(p), em, h.ascent, h.descent, want, 100.0 * (want - h.ascent) / em))
    if off < 0.002: continue
    if check: bad += 1; continue
    h.ascent = want; h.descent = want - line
    o.sTypoAscender, o.sTypoDescender, o.sTypoLineGap = h.ascent, h.descent, h.lineGap
    o.usWinAscent, o.usWinDescent = h.ascent, -h.descent
    f.flavor = "woff2"; f.save(p)
sys.exit(1 if bad else 0)
