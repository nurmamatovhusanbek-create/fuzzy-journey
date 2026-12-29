#!/usr/bin/env python3
"""The little figures that stand on the army counters: one for each age, cast like tin soldiers.

  python3 -I tools/art/build_soldiers.py      writes godot/data/soldiers.pic

A sheet of 8 columns (legionary, knight, turbaned warrior, warrior in lamellar, musketeer, rifleman, helmeted soldier, tank) and 2 rows:
above what keeps its own colour, below the coat in grey, which the game tints with the country's colour. Light from the left."""
import os
from PIL import Image, ImageDraw, ImageFilter
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CW, CH, K = 96, 128, 6                                    # a cell, and how much larger it is drawn; coordinates below are 48 x 64
STEEL, STEEL_D, SKIN, SKIN_D, BRASS, WOOD, DARK, BONE, RED = (206, 210, 212), (120, 128, 134), (226, 184, 148), (168, 124, 94), (214, 172, 88), (122, 82, 50), (38, 34, 32), (238, 228, 206), (178, 52, 40)
SOFT, MID, DEEP = (255, 255, 255), (196, 196, 196), (132, 132, 132)


class Cell:
    def __init__(s): s.b = Image.new('RGBA', (CW * K, CH * K)); s.c = Image.new('RGBA', (CW * K, CH * K)); s.u = CW * K / 48 * 0.93
    def _d(s, coat): return ImageDraw.Draw(s.c if coat else s.b)
    def _over(s, coat, f):                                 # what is painted later hides the other layer too
        f(s._d(coat)); o = Image.new('L', s.b.size, 0); f2 = ImageDraw.Draw(o); f(f2, 255); t = s.b if coat else s.c
        t.paste((0, 0, 0, 0), (0, 0), o)
    def poly(s, pts, col, coat=False): p = [((x + 1.8) * s.u, (y + 4.4) * s.u) for x, y in pts]; s._over(coat, lambda d, m=None: d.polygon(p, fill=col if m is None else m))
    def oval(s, x, y, rx, ry, col, coat=False): b = [(x + 1.8 - rx) * s.u, (y + 4.4 - ry) * s.u, (x + 1.8 + rx) * s.u, (y + 4.4 + ry) * s.u]; s._over(coat, lambda d, m=None: d.ellipse(b, fill=col if m is None else m))
    def line(s, pts, w, col, coat=False): p = [((x + 1.8) * s.u, (y + 4.4) * s.u) for x, y in pts]; s._over(coat, lambda d, m=None: d.line(p, fill=col if m is None else m, width=round(w * s.u), joint='curve'))
    def done(s):
        full = Image.alpha_composite(s.b, s.c).getchannel('A'); rim = full.filter(ImageFilter.MaxFilter(K * 2 + 1)).filter(ImageFilter.GaussianBlur(K * 0.5))     # a dark casting line around the whole figure
        base = Image.new('RGBA', s.b.size, (16, 13, 10, 0)); base.putalpha(rim); base = Image.alpha_composite(base, s.b)
        f = lambda i: i.resize((CW, CH), Image.LANCZOS)
        return f(base), f(s.c)


def legs(q, col, boot, coat=False, dark=None):
    q.poly([(18, 40), (24, 40), (23, 57), (18.5, 57)], col, coat); q.poly([(24, 40), (30, 40), (31, 57), (26.5, 57)], dark or col, coat)
    q.poly([(17.5, 54), (23.3, 54), (23.3, 61), (15.5, 61)], boot); q.poly([(26, 54), (31.3, 54), (33.5, 61), (26, 61)], boot)

def head(q, x=24, y=14, r=5): q.oval(x, y, r, r * 1.12, SKIN); q.poly([(x + 1, y - r), (x + r, y - 2), (x + r - .6, y + 3), (x + 1.5, y + r)], SKIN_D)

def legionary(q):
    q.line([(38, 2), (38, 61)], 1.5, WOOD); q.poly([(38, -1), (40, 5), (38, 9), (36, 5)], STEEL)
    legs(q, SKIN, WOOD, dark=SKIN_D)
    q.poly([(15, 24), (33, 24), (32, 41), (34, 47), (14, 47), (16, 41)], MID, True); q.poly([(26, 24), (33, 24), (32, 41), (34, 47), (26, 47)], DEEP, True)
    q.poly([(16.5, 21), (31.5, 21), (32, 38), (16, 38)], STEEL); q.poly([(25, 21), (31.5, 21), (32, 38), (25, 38)], STEEL_D)
    for y in (25, 29, 33): q.line([(16, y), (32, y)], .8, DARK)
    q.line([(32, 24), (38, 31)], 4, SKIN_D); head(q)
    q.poly([(18, 15), (18, 8), (21, 5), (27, 5), (30, 8), (30, 12), (22, 12), (21, 18), (18, 18)], STEEL); q.poly([(25, 5), (27, 5), (30, 8), (30, 12), (25, 12)], STEEL_D)
    q.poly([(15, 8), (17, 2), (24, -1), (31, 2), (33, 7), (28, 5), (24, 4), (19, 6)], RED)
    q.poly([(6, 25), (13, 22), (20, 25), (20, 47), (13, 51), (6, 47)], SOFT, True); q.poly([(13, 22), (20, 25), (20, 47), (13, 51)], MID, True)
    q.line([(6, 25), (13, 22), (20, 25), (20, 47), (13, 51), (6, 47), (6, 25)], 1.2, BRASS); q.oval(13, 36.5, 3, 3.4, BRASS)

def knight(q):
    q.line([(38, 0), (38, 61)], 1.5, WOOD); q.poly([(38, 0), (48, 3), (43, 6), (48, 9), (38, 12)], SOFT, True)
    legs(q, STEEL, STEEL_D, dark=STEEL_D)
    q.poly([(15, 22), (33, 22), (33, 40), (35, 50), (13, 50), (15, 40)], SOFT, True); q.poly([(25, 22), (33, 22), (33, 40), (35, 50), (25, 50)], MID, True)
    q.line([(14.5, 38), (33.5, 38)], 1.8, WOOD); q.line([(32, 25), (38, 32)], 4.4, STEEL_D); q.oval(16, 24, 3.6, 3.4, STEEL)
    q.poly([(17.5, 20), (17.5, 8), (20, 4), (28, 4), (30.5, 8), (30.5, 20), (24, 22.5)], STEEL); q.poly([(25, 4), (28, 4), (30.5, 8), (30.5, 20), (25, 22)], STEEL_D)
    q.line([(18, 12.4), (30, 12.4)], 1.7, DARK); q.line([(24.5, 12), (24.5, 20)], 1, BRASS)
    q.poly([(5, 27), (20, 27), (20, 38), (12.5, 52), (5, 38)], BONE); q.poly([(11, 27), (14, 27), (14, 49), (12.5, 52), (11, 49)], SOFT, True); q.poly([(5, 33), (20, 33), (20, 36.4), (5, 36.4)], SOFT, True)
    q.line([(5, 27), (20, 27), (20, 38), (12.5, 52), (5, 38), (5, 27)], 1.1, STEEL_D)

def turban(q):
    q.line([(37, 0), (37, 61)], 1.4, WOOD); q.poly([(37, -2), (39.2, 4), (37, 8), (34.8, 4)], STEEL); q.oval(37, 10, 2, 2.6, RED)
    q.poly([(17, 44), (31, 44), (32, 56), (16, 56)], BONE); q.poly([(16, 54), (22.8, 54), (23, 61), (13.5, 61)], RED); q.poly([(25.4, 54), (32, 54), (34.5, 61), (25.4, 61)], RED)
    q.poly([(15.5, 21), (32.5, 21), (33, 38), (37, 53), (11, 53), (15, 38)], SOFT, True); q.poly([(25, 21), (32.5, 21), (33, 38), (37, 53), (25, 53)], MID, True)
    q.line([(24, 21), (24, 53)], 1.1, BRASS); q.poly([(14.8, 35), (33.4, 35), (33.4, 39.5), (14.8, 39.5)], BRASS)
    q.line([(32, 24), (37, 32)], 4.4, DEEP, True); q.line([(10, 36), (18, 41), (24, 50)], 2, STEEL)
    head(q, 24, 15); q.poly([(19.5, 16.5), (28.5, 16.5), (27, 23), (24, 25), (21, 23)], DARK); q.oval(24, 8, 8.2, 5.4, BONE); q.poly([(24, 3), (31, 5), (32, 9), (28, 12.5), (20, 12.5)], (206, 194, 170)); q.line([(17, 9.5), (24, 6), (31, 8)], 1, (170, 156, 132)); q.poly([(23, 6), (25.4, 6), (26, -1), (24, 1), (22, -1)], RED)

def lamellar(q):
    q.line([(38, 2), (38, 61)], 1.5, WOOD); q.poly([(38, -2), (40, 4), (39, 10), (37, 10), (36, 4)], STEEL); q.poly([(39, 4), (46, 7), (39, 10)], RED)
    q.poly([(17, 44), (31, 44), (31.5, 56), (16.5, 56)], (92, 74, 60)); q.poly([(16, 53), (22.8, 53), (23, 61), (14.5, 61)], DARK); q.poly([(25.4, 53), (32, 53), (33.6, 61), (25.4, 61)], DARK)
    q.poly([(15.5, 21), (32.5, 21), (33, 38), (36, 51), (12, 51), (15, 38)], SOFT, True); q.poly([(25, 21), (32.5, 21), (33, 38), (36, 51), (25, 51)], MID, True)
    for y in (24.5, 28.5, 32.5): q.line([(16, y), (32, y)], 1, DARK)
    for x, y in ((15, 41), (13.8, 46)): q.line([(x, y), (22, y)], 1, DARK); q.line([(26, y), (48 - x, y)], 1, DARK)
    q.poly([(14.8, 35), (33.4, 35), (33.4, 38.6), (14.8, 38.6)], RED); q.oval(24, 36.8, 2, 2, BRASS)
    q.poly([(10, 23), (17, 21), (18, 31), (9.6, 32)], DEEP, True); q.line([(10, 27), (17.4, 26)], 1, DARK); q.poly([(31, 21), (38, 23), (38, 31), (30.6, 30)], DEEP, True); q.line([(31, 26), (38, 27)], 1, DARK)
    q.line([(11, 44), (21, 34)], 2.2, DARK); q.line([(20, 35), (23, 32)], 2.4, BRASS)
    head(q, 24, 15); q.line([(22, 18.4), (26.6, 18.4)], 1, DARK); q.poly([(16.4, 13), (18, 8), (24, 1.6), (30, 8), (31.6, 13), (32.6, 19.6), (29, 18), (29, 12.6), (19, 12.6), (19, 18), (15.4, 19.6)], STEEL); q.poly([(24, 1.6), (30, 8), (31.6, 13), (32.6, 19.6), (29, 18), (29, 12.6), (24.6, 12.6)], STEEL_D); q.line([(17, 12.4), (31, 12.4)], 1.4, BRASS); q.line([(24, 2.6), (24, -1)], 1, BRASS); q.oval(24, -1.4, 2.2, 1.8, RED)


def musketeer(q):
    legs(q, BONE, DARK, dark=(196, 186, 164))
    q.poly([(16, 21), (32, 21), (32.5, 38), (35, 49), (27, 49), (24, 40), (21, 49), (13, 49), (15.5, 38)], SOFT, True); q.poly([(25, 21), (32, 21), (32.5, 38), (35, 49), (27, 49), (25, 42)], MID, True)
    q.poly([(21.5, 21), (26.5, 21), (26, 39), (22, 39)], BONE); q.line([(17, 22), (31, 38)], 1.9, (250, 246, 234)); q.line([(31, 22), (17, 38)], 1.9, (250, 246, 234)); q.oval(24, 30, 1.5, 1.5, BRASS)
    q.line([(16.5, 24), (13, 34), (18, 38)], 4, MID, True); q.oval(16.5, 23, 3, 1.7, BRASS); q.oval(31.5, 23, 3, 1.7, BRASS)
    q.line([(31.5, 24), (35, 32), (33, 40)], 4, DEEP, True); q.line([(35.5, 43), (37.5, 9)], 2, WOOD); q.line([(37.5, 10), (38.3, -1)], 1, STEEL); q.oval(34, 40, 2, 2, SKIN)
    head(q, 24, 15); q.poly([(18.5, 12), (18, 1), (30, 1), (29.5, 12)], DARK); q.poly([(17.5, 12), (30.5, 12), (31, 14), (17, 14)], (20, 18, 17)); q.oval(24, 7, 2, 2.4, BRASS); q.line([(24, 1), (24, -2)], 2, RED)

def rifleman(q):
    legs(q, MID, DARK, True, DEEP); q.line([(18.6, 50), (22.8, 50)], 1, DARK)
    q.poly([(15.5, 21), (32.5, 21), (33, 45), (15, 45)], SOFT, True); q.poly([(25, 21), (32.5, 21), (33, 45), (25, 45)], MID, True)
    q.poly([(14.8, 35), (33.2, 35), (33.2, 38.4), (14.8, 38.4)], WOOD); q.oval(24, 36.7, 1.8, 1.8, BRASS); q.line([(17, 22), (30, 35)], 1.7, WOOD)
    for y in (26, 30, 42): q.oval(24.4, y, .8, .8, BRASS)
    q.line([(16.5, 24), (13.6, 33), (22, 33)], 4, MID, True); q.line([(31.5, 24), (34.6, 31), (28, 34)], 4, DEEP, True)
    q.line([(10, 43), (34, 14)], 2.2, WOOD); q.line([(29, 20), (40, 6.6)], 1.2, STEEL_D); q.line([(39, 8), (44, 1.6)], 1, STEEL); q.oval(22, 32, 2, 2, SKIN); q.oval(28, 27, 2, 2, SKIN)
    head(q, 24, 15); q.poly([(18, 12.5), (18.6, 5), (29.4, 5), (30, 12.5)], SOFT, True); q.poly([(25, 5), (29.4, 5), (30, 12.5), (25, 12.5)], MID, True); q.poly([(17.6, 11.6), (30.4, 11.6), (31.6, 14), (16.6, 14)], DARK); q.oval(24, 8.4, 1.5, 1.5, BRASS)

def helmet(q):
    legs(q, MID, DARK, True, DEEP)
    q.poly([(15, 21), (33, 21), (33.5, 45), (14.5, 45)], SOFT, True); q.poly([(25, 21), (33, 21), (33.5, 45), (25, 45)], MID, True)
    q.line([(18.5, 21), (18.5, 36)], 1.6, (92, 80, 58)); q.line([(29.5, 21), (29.5, 36)], 1.6, (74, 64, 46)); q.poly([(14.4, 35), (33.6, 35), (33.6, 39), (14.4, 39)], (92, 80, 58))
    for x in (16.5, 21, 27.5, 31): q.poly([(x - 1.7, 35.4), (x + 1.7, 35.4), (x + 1.7, 40.6), (x - 1.7, 40.6)], (124, 108, 78))
    q.line([(16.3, 24), (13, 33), (21, 34)], 4.2, MID, True); q.line([(31.7, 24), (35, 31), (29, 33)], 4.2, DEEP, True)
    q.line([(11, 40), (18, 34)], 3.2, WOOD); q.line([(17, 35), (38, 19)], 2, DARK); q.poly([(23, 32), (26, 30), (28, 36), (25.6, 38)], DARK); q.oval(21, 33.6, 2, 2, SKIN); q.oval(30, 26.4, 2, 2, SKIN)
    head(q, 24, 15); q.poly([(16, 13), (17, 7.6), (20.4, 4), (27.6, 4), (31, 7.6), (32, 13)], (98, 104, 84)); q.poly([(25, 4), (27.6, 4), (31, 7.6), (32, 13), (25, 13)], (66, 71, 57)); q.line([(15.6, 13), (32.4, 13)], 1.2, (52, 55, 45)); q.line([(19.6, 14), (21, 20.4), (26.6, 20.4), (28.4, 14)], .8, DARK)

def tank(q):
    q.poly([(2, 48), (6, 42), (42, 42), (46, 48), (42, 58), (6, 58)], (48, 46, 42)); q.poly([(5, 48), (8, 44.6), (40, 44.6), (43, 48), (40, 55.6), (8, 55.6)], (86, 82, 74))
    for x in (10, 17, 24, 31, 38): q.oval(x, 51, 3.4, 3.4, (40, 38, 35)); q.oval(x, 51, 1.6, 1.6, (128, 122, 110))
    q.poly([(4, 42), (8, 34), (36, 34), (45, 42)], SOFT, True); q.poly([(24, 34), (36, 34), (45, 42), (28, 42)], MID, True); q.poly([(3, 41.4), (45.6, 41.4), (45.6, 44), (3, 44)], DEEP, True)
    q.line([(29, 28.6), (47, 25.4)], 2.4, (92, 94, 90)); q.oval(46.4, 25.5, 1.4, 1.8, (52, 52, 50))
    q.poly([(9, 34.4), (12, 25), (25, 23), (32, 27), (33, 34.4)], SOFT, True); q.poly([(21, 23.6), (25, 23), (32, 27), (33, 34.4), (22, 34.4)], MID, True); q.poly([(14, 25), (15, 21.4), (21, 21), (22, 24)], DEEP, True)
    q.line([(12, 25), (10, 6)], .8, DARK); q.poly([(10, 6), (19, 8.4), (10.8, 12)], SOFT, True)


if __name__ == '__main__':
    F = [legionary, knight, turban, lamellar, musketeer, rifleman, helmet, tank]; S = Image.new('RGBA', (CW * len(F), CH * 2))
    for i, f in enumerate(F):
        q = Cell(); f(q); b, c = q.done(); S.paste(b, (i * CW, 0)); S.paste(c, (i * CW, CH))
    S.save(os.path.join(ROOT, 'godot/data/soldiers.pic'), format='PNG', optimize=True); print('soldiers', S.size, os.path.getsize(os.path.join(ROOT, 'godot/data/soldiers.pic')) // 1024, 'KB')
