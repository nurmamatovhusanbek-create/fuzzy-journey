#!/usr/bin/env python3
"""The title face: Spectral SC 700 as shipped for the map (display-latin-700), with lining figures as its ordinary ones. Needs fonttools, brotli.
Writes godot/assets/fonts/caps-latin-700-normal.woff2 and caps-cyrillic-700-normal.woff2."""
import os
from fontTools.ttLib import TTFont
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "fonts")
f = TTFont(os.path.join(D, "display-latin-700-normal.woff2"))
DIGITS = ("zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine")
g = f["GSUB"].table                        # the face lowers its figures through "ccmp", which no program can switch off: take the figures out of that rule
for r in g.FeatureList.FeatureRecord:
    if r.FeatureTag != "ccmp": continue
    for li in r.Feature.LookupListIndex:
        for st in g.LookupList.Lookup[li].SubTable:
            st = getattr(st, "ExtSubTable", st); m = getattr(st, "mapping", None)
            if m:
                for k in [k for k in m if k.split(".")[0] in DIGITS]: del m[k]
for t in f["cmap"].tables:                 # and the evenly set ones are the ordinary ones
    for i, n in enumerate(DIGITS):
        if 48 + i in t.cmap and n + ".LP" in f.getGlyphOrder(): t.cmap[48 + i] = n + ".LP"


def out(font, name):
    """a tight line: the drawn face leaves half a line of air above and below, too much for a title of two lines"""
    font["hhea"].ascent, font["hhea"].descent, font["hhea"].lineGap = 930, -290, 0
    o = font["OS/2"]; o.sTypoAscender, o.sTypoDescender, o.sTypoLineGap, o.usWinAscent, o.usWinDescent = 930, -290, 0, 930, 290
    font.flavor = "woff2"; font.save(os.path.join(D, name + ".woff2"))


out(f, "caps-latin-700-normal")
out(TTFont(os.path.join(D, "display-cyrillic-700-normal.woff2")), "caps-cyrillic-700-normal")
