#!/usr/bin/env python3
"""The real flags of 1700-1950 that no Commons file was fetched for, drawn here from their descriptions (plain geometry and simplified arms): no third-party artwork.
Usage: python3 tools/flags/historic.py [era ...]    -> flags/authored/<era>/<nation>.svg ; then  node tools/flags/rasterize.mjs <era> --only-authored
A file in flags/authored/<era>/ always wins over the nation's general authored flag and over a Commons file (rasterize.mjs)."""
import os, sys, math, re, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from author import rect, circ, poly, path, line, grp, star_pts, CH, ROOT
R = '#c8202f'; DR = '#aa151b'; B = '#1d4fa1'; NB = '#0b2a63'; LB = '#74acdf'; G = '#1f8a43'; DG = '#0f6b3a'; Y = '#f4c61f'; GO = '#dba72a'; W = '#ffffff'; K = '#15151a'; O = '#f08a24'; BR = '#6b4423'; PU = '#7a2a7a'

def h(*c, ratio=None, w=300, t=200):
    ratio = ratio or [1] * len(c); s = sum(ratio); y = 0; o = ''
    for col, k in zip(c, ratio): o += rect(0, y, w, t * k / s + .4, col); y += t * k / s
    return o
def v(*c, w=300, t=200): return ''.join(rect(i * w / len(c), 0, w / len(c) + .4, t, x) for i, x in enumerate(c))
def ch(name, col, acc, x, y, s, **k): return grp(CH[name](col, acc, **k), x, y, s)
def star(x, y, r, col=W, k=5, ri=.382, a0=-90): return poly(star_pts(k, ri, r, a0, x, y), col)
def cross(col, bar, x=150, t=40): return rect(0, 0, 300, 200, col) + rect(0, 100 - t / 2, 300, t, bar) + rect(x - t / 2, 0, t, 200, bar)
def saltire(col, bar, t=30): return rect(0, 0, 300, 200, col) + line('M0 0L300 200M300 0L0 200', bar, t, 'style="stroke-linecap:butt"')
# ---- arms, drawn in a box 100 wide and 120 high around (0, 0)
SH = 'M-50 -60H50V8C50 38 24 52 0 62C-24 52 -50 38 -50 8Z'
def arms(x, y, s, inner, rim=None, crown=True, cid=[0]):
    cid[0] += 1; i = f'a{cid[0]}'
    return grp(f'<defs><clipPath id="{i}"><path d="{SH}"/></clipPath></defs><g clip-path="url(#{i})">{inner}</g>' + path(SH, 'none', f'stroke="{rim or K}" stroke-width="4"') + (crowned(0, -62, 1) if crown else ''), x, y, s)
def crowned(x, y, s):
    return grp(path('M-40 0L-46 -30C-40 -42 -22 -44 0 -30C22 -44 40 -42 46 -30L40 0Z', R) + line('M-46 -30C-40 -46 -18 -46 0 -46C18 -46 40 -46 46 -30M0 -46V-6M-24 -42L-20 -6M24 -42L20 -6', GO, 6) + rect(-42, -8, 84, 12, GO) + rect(-3.5, -66, 7, 20, GO) + rect(-9, -60, 18, 7, GO), x, y, s)
def castle(x, y, s, col=Y): return ch('tower', col, DR, x, y, s)
def lion(col, tongue=R):
    """a lion walking to the left, one paw raised; about 2 wide and 1.4 high"""
    return (path('M-.98 -.32C-1 -.5 -.88 -.66 -.7 -.7C-.58 -.8 -.36 -.78 -.26 -.6C-.16 -.46 -.14 -.38 -.02 -.34C.2 -.3 .46 -.36 .64 -.26C.78 -.18 .8 0 .76 .16C.74 .3 .84 .4 .88 .56L.9 .7H.68L.64 .56C.56 .42 .46 .34 .44 .2C.24 .26 0 .26 -.14 .22L-.18 .5L-.12 .7H-.36L-.42 .3L-.5 .12L-.7 .22L-.72 .42H-.94L-.9 .1L-.66 -.06C-.72 -.12 -.8 -.14 -.86 -.16C-.94 -.18 -.98 -.24 -.98 -.32Z', col)
            + line('M.74 -.16C.98 -.24 1.02 -.5 .84 -.6C.76 -.66 .8 -.8 .92 -.78', col, .09) + circ(-.78, -.46, .045, W))
def sunlion(x, y, s, gold=GO, sword=True):
    rays = ''.join(poly([(.12 * math.cos(a) * 3 - .06 * math.sin(a), -.42 + .36 * math.sin(a) + .06 * math.cos(a)), (.36 * math.cos(a) + .06 * math.sin(a), -.42 + .36 * math.sin(a) - .06 * math.cos(a)), (.92 * math.cos(a), -.42 + .92 * math.sin(a))], gold) for a in [math.pi + k * math.pi / 10 for k in range(11)])
    return grp(grp(rays + circ(0, -.42, .46, gold), .25, 0) + grp(lion(gold), 0, .3, .95) + line('M-.82 .52C-1.2 .3 -1.24 -.1 -1.06 -.5', '#d8dde4', .1) * sword, x, y, s)
def elephant(x, y, s, col=W, trap=None):
    b = path('M-.95 -.1C-1 -.42 -.8 -.62 -.56 -.6C-.42 -.72 -.18 -.7 -.06 -.56C.2 -.7 .62 -.68 .82 -.4C.96 -.2 .94 .1 .9 .3L.92 .76H.62L.58 .34C.44 .42 .24 .44 .1 .4L.1 .76H-.2L-.24 .28C-.34 .22 -.44 .12 -.5 0C-.6 .08 -.72 .1 -.78 .06C-.8 .2 -.8 .34 -.86 .46C-.92 .58 -1.08 .56 -1.12 .44L-1.02 .4C-.98 .3 -.98 .1 -.95 -.1Z', col) + line('M.88 -.3C1.02 -.14 1 .08 .98 .22', col, .06)
    b += path('M-.4 -.5C-.2 -.54 -.1 -.3 -.16 -.06C-.2 .06 -.34 .02 -.42 -.12C-.48 -.24 -.5 -.46 -.4 -.5Z', 'none', 'stroke="#9a9a9a" stroke-width=".045"') + circ(-.66, -.32, .04, K) + path('M-.8 .02C-.92 .1 -1 .1 -1.08 .04', 'none', 'stroke="#f3e2a0" stroke-width=".07" stroke-linecap="round"')
    if trap: b += path('M.0 -.56C.2 -.66 .46 -.66 .62 -.58L.64 -.02C.44 .06 .2 .06 .04 0Z', trap, f'stroke="{GO}" stroke-width=".05"')
    return grp(b, x, y, s)
def savoy(x, y, s, crown=True): return arms(x, y, s, rect(-50, -60, 100, 125, R) + rect(-50, -14, 100, 22, W) + rect(-11, -60, 22, 125, W), B, crown)
def spain(x, y, s): return arms(x, y, s, rect(-50, -60, 50, 125, DR) + rect(0, -60, 50, 125, W) + castle(-25, -6, 17) + grp(lion(PU), 25, -4, 20), GO)
def portugal(x, y, s): return arms(x, y, s, rect(-50, -60, 100, 125, R) + ''.join(grp(CH['tower'](Y, R), a, b, 7) for a, b in ((-38, -46), (0, -48), (38, -46), (-39, -8), (39, -8), (-26, 32), (26, 32))) + path('M-28 -36H28V4C28 22 14 30 0 36C-14 30 -28 22 -28 4Z', W) + ''.join(path('M-6 -7H6V1C6 5 3 7 0 8C-3 7 -6 5 -6 1Z', B, f'transform="translate({a} {b})"') for a, b in ((0, -22), (0, -2), (0, 18), (-17, -2), (17, -2))), GO)
def hungary(x, y, s, crown=True): return arms(x, y, s, rect(-50, -60, 50, 125, W) + ''.join(rect(-50, -60 + i * 31.2, 50, 15.6, R) for i in range(4)) + rect(0, -60, 50, 125, R) + rect(22, -44, 7, 66, W) + rect(11, -32, 29, 7, W) + rect(6, -16, 39, 7, W) + path('M2 40C8 20 16 24 25 18C34 24 42 20 48 40V65H2Z', G), GO, crown)
def austria(x, y, s): return arms(x, y, s, rect(-50, -60, 100, 125, R) + rect(-50, -20, 100, 38, W), GO)
def usa(stars, stripes, w=300, t=200):
    o = ''.join(rect(0, i * t / stripes, w, t / stripes + .3, R if i % 2 == 0 else W) for i in range(stripes)); hh = t / stripes * (8 if stripes == 15 else 7); o += rect(0, 0, 124, hh, NB); n = sum(stars); rows = len(stars)
    for r, k in enumerate(stars):
        for c in range(k): o += star(124 * ((c + .5) / max(stars) + ((max(stars) - k) / 2) / max(stars)), hh * (r + .5) / rows, min(hh / rows, 124 / max(stars)) * .40)
    return o
def eagle_disc(): return h(K, W, R) + circ(150, 100, 44, W, f'stroke="{K}" stroke-width="2"') + ch('eagle', K, R, 150, 102, 36)
def taegeuk():
    y = circ(150, 100, 50, R) + path('M100 100A50 50 0 0 0 200 100A25 25 0 0 0 150 100A25 25 0 0 1 100 100Z', B); y = grp(y, 0, 0, 1); bars = ''
    for (x, yy, rot, pat) in ((62, 42, -56, '111'), (238, 158, -56, '000'), (238, 42, 56, '010'), (62, 158, 56, '101')):
        b = ''
        for i, p in enumerate(pat): b += rect(-22, -17 + i * 13, 44, 8, K) if p == '1' else rect(-22, -17 + i * 13, 19, 8, K) + rect(3, -17 + i * 13, 19, 8, K)
        bars += f'<g transform="translate({x} {yy}) rotate({rot})">{b}</g>'
    return rect(0, 0, 300, 200, W) + y + bars
def brazil(): return rect(0, 0, 300, 200, DG) + poly([(150, 8), (292, 100), (150, 192), (8, 100)], Y) + line('M108 60C92 100 100 140 146 156M192 60C208 100 200 140 154 156', DG, 11) + ''.join(circ(*p, 4, R) for p in ((103, 78), (100, 100), (105, 122), (197, 78), (200, 100), (195, 122))) + arms(150, 106, .62, rect(-50, -60, 100, 125, DG) + circ(0, 0, 36, 'none', f'stroke="{B}" stroke-width="14"') + circ(0, 0, 24, 'none', f'stroke="{GO}" stroke-width="5"') + rect(-3, -26, 6, 52, R) + rect(-26, -3, 52, 6, R), GO)
def venezuela(n):
    if n == 'ring': s = star(150, 100, 8) + ''.join(star(150 + 26 * math.cos(a), 100 + 26 * math.sin(a), 8) for a in [k * math.pi / 3 - math.pi / 2 for k in range(6)])
    else: s = ''
    return h('#f7d117', '#1f3f94', '#cf2030') + s
def tri_star(cols, col, k=5): return cols + star(150, 100, 30, col, k)
def mex(): return v('#0b6b45', W, '#c8202f') + ch('eagle', BR, GO, 150, 92, 34) + line('M122 134C136 146 164 146 178 134', DG, 7)
def seal_afg(): return rect(0, 0, 300, 200, K) + ''.join(poly([(150 + 74 * math.cos(a - .12), 100 + 74 * math.sin(a - .12)), (150 + 74 * math.cos(a + .12), 100 + 74 * math.sin(a + .12)), (150 + 88 * math.cos(a), 100 + 88 * math.sin(a))], W) for a in [k * math.pi / 8 for k in range(16)]) + circ(150, 100, 72, 'none', f'stroke="{W}" stroke-width="5"') + ch('mosque', W, K, 150, 96, 42) + line('M104 122C120 152 180 152 196 122', W, 6)
def serbia(): return h(R, B, W)
def azer(): return h('#2f9fd0', R, G) + path('M166 74A29 29 0 1 0 166 126A23 23 0 1 1 166 74Z', W) + star(176, 100, 15, W, 8, .5)
def georgia(): return rect(0, 0, 300, 200, '#7c1f2d') + rect(0, 0, 110, 40, K) + rect(0, 40, 110, 40, W)
def china5(): return h(R, Y, B, W, K)
def transvaal(): return h(R, W, B) + rect(0, 0, 75, 200, G)
def newgranada(): return v(R, B, Y) + star(150, 100, 36, W, 8, .55)
def ecuador45(): return v(W, B, W) + ''.join(star(150 + dx, y, 11) for dx, y in ((0, 40), (-20, 76), (20, 76), (0, 100), (-20, 124), (20, 124), (0, 160)))
def siam_chakra(): return rect(0, 0, 300, 200, '#a51931') + ch('wheel', W, '#a51931', 150, 100, 62)
def bourbon(): return rect(0, 0, 300, 200, W) + arms(150, 118, .9, rect(-50, -60, 100, 125, B) + ''.join(ch('fleur', Y, Y, a, b, 13) for a, b in ((-25, -34), (25, -34), (0, -4), (-22, 22), (22, 22))) + rect(-50, -60, 100, 6, R), GO)
def qing(): return rect(0, 0, 300, 200, '#f1bf1d') + dragon(160, 104, 1.0) + circ(48, 62, 12, R) + line('M48 44C54 38 50 32 56 26M36 50C30 46 32 40 26 36', R, 4)
def dragon(x, y, s, col='#1c56b4', belly='#e9eef7', fin=G):
    """the azure dragon of the Qing: a body in three coils that thins to the tail, a crest, four clawed legs, a horned head turned to the pearl"""
    N = 90; P = []
    for i in range(N + 1):
        t = i / N; P.append((-84 + 186 * t, 40 * math.sin(2 * math.pi * 1.28 * t - 1.0) * (1 - .25 * t) + 4, 14.5 * (1 - t) ** .55 * (.62 + .38 * min(1, t * 9)) + 1.6))
    def nrm(i):
        a = P[max(0, i - 1)]; b = P[min(N, i + 1)]; dx, dy = b[0] - a[0], b[1] - a[1]; l = math.hypot(dx, dy); return -dy / l, dx / l
    up = [(P[i][0] + nrm(i)[0] * -P[i][2] * -1, P[i][1] + nrm(i)[1] * P[i][2]) for i in range(N + 1)]; dn = [(P[i][0] - nrm(i)[0] * P[i][2], P[i][1] - nrm(i)[1] * P[i][2]) for i in range(N + 1)]
    o = ''.join(poly([(dn[i][0], dn[i][1]), (P[i + 2][0] - nrm(i + 2)[0] * (P[i + 2][2] + 9 * (1 - i / N) + 3), P[i + 2][1] - nrm(i + 2)[1] * (P[i + 2][2] + 9 * (1 - i / N) + 3)), (dn[i + 3][0], dn[i + 3][1])], fin) for i in range(4, N - 4, 4))
    for i, f in ((14, 1), (32, -1), (52, 1), (68, -1)):
        px, py, w = P[i]; nx, ny = nrm(i); a, b = px + nx * w * f * .5, py + ny * w * f * .5; ex, ey = a + 6 * f + nx * f * 20, b + ny * f * 20
        o += line(f'M{a:.1f} {b:.1f}Q{a - 9:.1f} {(b + ey) / 2:.1f} {ex:.1f} {ey:.1f}', col, 8) + ''.join(line(f'M{ex:.1f} {ey:.1f}L{ex + c:.1f} {ey + d * f:.1f}', GO, 2.6) for c, d in ((-9, 5), (-3, 9), (5, 8)))
    o += poly(up + dn[::-1], col) + poly([(P[i][0] + nrm(i)[0] * P[i][2] * .95, P[i][1] + nrm(i)[1] * P[i][2] * .95) for i in range(2, N - 6)] + [(P[i][0] + nrm(i)[0] * P[i][2] * .4, P[i][1] + nrm(i)[1] * P[i][2] * .4) for i in range(N - 7, 1, -1)], belly)
    tx, ty, _ = P[N]; o += ''.join(line(f'M{tx:.1f} {ty:.1f}q{c} {d} {c * 1.9:.1f} {d * .4:.1f}', fin, 4) for c, d in ((8, -10), (10, 0), (8, 10)))
    hx, hy, _ = P[0]
    head = line('M2 -10C10 -24 22 -26 30 -24M-3 -11C2 -24 10 -32 20 -34', GO, 3.4) + path('M16 -12C6 -18 -8 -16 -16 -9L-34 -6C-38 -4 -38 1 -33 3L-18 4L-30 9C-32 13 -28 16 -24 15L-4 14C8 14 18 8 18 0Z', col) + path('M-18 4L-30 9L-6 7Z', R) + ''.join(poly([(a, 3), (a + 4, 3), (a + 2, 8)], W) for a in (-30, -24, -18)) + circ(-9, -8, 4, W) + circ(-10, -8, 1.9, K) + line('M-33 -4C-44 -10 -42 -20 -50 -22M-32 2C-42 4 -44 14 -52 12', GO, 2.2) + ''.join(poly([(8, 8 + k * 0), (18 + 6 * k, 14 + 7 * k), (16, 2)], fin) for k in range(3))
    return grp(o + grp(head, hx - 2, hy, 1.15, 8), x, y, s)
def burgundy():
    """the ragged cross of Burgundy, the war flag of the Spanish Habsburgs"""
    a = math.atan2(200, 300); L = math.hypot(300, 200) / 2
    def arm(sx, sy):
        up = []; dn = []
        for i in range(11):
            t = -L + 10 + (2 * L - 20) * i / 10
            up += [(t, -9), (t + 3, -9), (t + 9, -20), (t + 14, -17), (t + 11, -9)]; dn += [(t + 6, 9), (t + 9, 9), (t + 3, 20), (t - 2, 17), (t + 2, 9)]
        return f'<g transform="translate(150 100) scale({sx} {sy}) rotate({math.degrees(a):.2f})">' + poly(up + dn[::-1], R) + rect(-L, -9, 2 * L, 18, R) + '</g>'
    return rect(0, 0, 300, 200, W) + arm(1, 1) + arm(-1, 1)
def black_yellow(): return h(K, '#f5c518') + arms(150, 108, .78, rect(-50, -60, 100, 125, '#f5c518') + ch('eagle2', K, R, 0, 2, 44), GO)
def prussia(): return h(K, W, K, ratio=[1, 8, 1]) + ch('eagle', K, GO, 150, 102, 58) + ch('crown', GO, R, 150, 38, 11)
def bogd(): return rect(0, 0, 300, 200, '#c8202f') + rect(22, 22, 256, 156, Y) + ch('wheel', R, Y, 150, 100, 48)
def finland(): return cross(W, '#18447e', 108, 52)
def alb(): return rect(0, 0, 300, 200, '#d0202c') + ch('eagle2', K, R, 150, 100, 74)
def muscovy(): return h(W, B, R) + ch('eagle2', GO, R, 150, 100, 66)
def hre(): return rect(0, 0, 300, 200, '#f3c318') + ch('eagle2', K, R, 150, 104, 80) + circ(119, 42, 12, 'none', f'stroke="{GO}" stroke-width="3"') + circ(181, 42, 12, 'none', f'stroke="{GO}" stroke-width="3"')
def pol(): return h(R, W, R) + arms(150, 106, .82, rect(-50, -60, 100, 125, R) + ch('eagle', W, GO, 0, 0, 40), GO)
def two_sicilies(): return bourbon()

ITALY = lambda: v('#1d8f4a', W, '#ce2b37') + savoy(150, 106, .72); SPAIN = lambda: h(DR, '#f1bf00', DR, ratio=[1, 2, 1]) + spain(104, 104, .66); PERSIA = lambda: h('#2a9a52', W, '#d0303a') + sunlion(150, 100, 38)
REICH = lambda: h(K, W, '#d21f2b'); PORT_W = lambda: rect(0, 0, 300, 200, W) + portugal(150, 118, .92); PORT_BW = lambda: rect(0, 0, 150, 200, '#1c3f94') + rect(150, 0, 150, 200, W) + portugal(150, 116, .84)
MOROCCO = lambda: rect(0, 0, 300, 200, '#bb2230'); SIAM = lambda: rect(0, 0, 300, 200, '#a51931') + elephant(152, 100, 78); DRAGON = qing; SUN = lambda: rect(0, 0, 300, 200, W) + circ(150, 100, 60, '#bc002d'); KOREA = taegeuk
FLAGS = {
 'gunpowder': {'spanish_habsburg': burgundy, 'philippines': burgundy, 'morocco': MOROCCO, 'austrian_empire': black_yellow, 'tsardom_of_muscovy': muscovy, 'holy_roman_empire': hre, 'polish_lithuanian_commonwealth': pol, 'manchu_empire': DRAGON, 'portugal': PORT_W, 'korea': KOREA, 'safavid_empire': lambda: rect(0, 0, 300, 200, '#1d8a4a') + sunlion(150, 104, 66), 'sardinia_piedmont': lambda: cross(R, W, 150, 44)},
 'napoleonic': {'austrian_empire': black_yellow, 'habsburg_austria': black_yellow, 'lombardy': black_yellow, 'venetia': black_yellow, 'prussia': prussia, 'morocco': MOROCCO, 'russian_empire': lambda: h(W, '#1c4fa8', '#d52b1e'), 'spain': SPAIN, 'viceroyalty_of_the_ri_o_de_la_plata': SPAIN, 'philippines': SPAIN, 'qing_empire': DRAGON, 'portugal': PORT_W, 'united_states_of_america': lambda: usa((3, 2, 3, 2, 3, 2), 15), 'japan': SUN,
    'persia': lambda: rect(0, 0, 300, 200, '#c22834') + sunlion(150, 104, 68, '#f0c040'), 'rattanakosin_kingdom': siam_chakra, 'korea': KOREA, 'kingdom_of_the_two_sicilies': two_sicilies, 'saxony': lambda: h(W, G), 'helvetic_republic': lambda: h(G, R, Y), 'batavian_republic': lambda: h('#ae1c28', W, '#21468b'), 'tuscany': lambda: h(R, W, R) + arms(150, 106, .7, rect(-50, -60, 100, 125, R) + rect(-50, -20, 100, 38, W), GO), 'maratha_confederacy': lambda: poly([(0, 0), (298, 0), (206, 100), (298, 200), (0, 200)], '#ee7f1c') + poly([(0, 0), (298, 0), (206, 100)], '#f59a3c')},
 'victorian': {'austria_hungary': black_yellow, 'spain': SPAIN, 'morocco': MOROCCO, 'bulgaria': lambda: h(W, '#0f8a5f', '#d21f2b'), 'paraguay': lambda: h('#d21f2b', W, '#1c4fa8') + star(150, 100, 24, Y), 'costa_rica': lambda: h('#1c3f94', W, R, W, '#1c3f94', ratio=[1, 1, 2, 1, 1]), 'philippines': SPAIN, 'spanish_guinea': SPAIN, 'manchu_empire': DRAGON, 'taiwan': DRAGON, 'portugal': PORT_BW, 'united_states_of_america': lambda: usa((6, 6, 6, 6, 6), 13), 'imperial_japan': SUN, 'persia': lambda: rect(0, 0, 300, 200, '#2a9a52') + rect(20, 20, 260, 160, W) + sunlion(150, 104, 56),
    'rattanakosin_kingdom': SIAM, 'korea': KOREA, 'italy': ITALY, 'germany': lambda: h(K, '#d21f2b', '#f7c600'), 'kingdom_of_brazil': brazil, 'mexico': mex, 'colombia': newgranada, 'peru': lambda: v('#d21f2b', W, '#d21f2b') + arms(150, 104, .6, rect(-50, -60, 50, 65, LB) + rect(0, -60, 50, 65, W) + rect(-50, 2, 100, 65, R) + ch('tree', G, G, 25, -28, 20) + ch('horn', Y, Y, 0, 26, 20) + ch('bull', BR, BR, -25, -28, 15), GO, False),
    'bolivia': lambda: h(Y, R, G), 'venezuela': lambda: venezuela(''), 'ecuador': ecuador45, 'argentina': lambda: h(LB, W, LB) + ch('sun_face', '#f0b030', BR, 150, 100, 26), 'transvaal': transvaal, 'serbia': serbia, 'romania': lambda: v('#1d3f94', '#f7c600', R), 'haiti': lambda: h('#1c3f94', '#d21f2b'), 'honduras': lambda: h('#1c5fb0', W, '#1c5fb0'), 'nicaragua': lambda: h('#1c5fb0', W, '#1c5fb0') + poly([(150, 76), (176, 122), (124, 122)], 'none', f'stroke="{GO}" stroke-width="5"'), 'guatemala': lambda: v(LB, W, LB), 'montenegro': serbia},
 'ww1': {'morocco': MOROCCO, 'mongolia': bogd, 'arabia_nejd': lambda: rect(0, 0, 300, 200, '#176b3a') + rect(0, 0, 34, 200, W) + line('M92 118C140 132 200 128 246 92', W, 8) + line('M84 104L104 132M92 118L70 122', W, 7), 'austria_hungary': lambda: rect(0, 0, 300, 67, R) + rect(0, 66, 300, 68, W) + rect(0, 133, 150, 67, R) + rect(150, 133, 150, 67, G) + austria(92, 104, .62) + hungary(208, 104, .62), 'italy': ITALY, 'spain': SPAIN, 'equatorial_guinea': SPAIN, 'spanish_morocco': SPAIN, 'rio_de_oro': SPAIN, 'persia': PERSIA, 'manchu_empire': china5, 'xinjiang': china5,
    'rattanakosin_kingdom': SIAM, 'kamerun': eagle_disc, 'german_south_west_africa': eagle_disc, 'togoland': eagle_disc, 'finland': finland, 'afghanistan': seal_afg, 'venezuela': lambda: venezuela('ring'), 'abyssinia': lambda: h(G, Y, R) + grp(lion(BR), 150, 98, 26), 'montenegro': serbia, 'albania': alb, 'azerbaijan': azer, 'georgia': georgia, 'armenia': lambda: h('#d21f2b', '#1c3f94', O), 'haiti': lambda: h('#1c3f94', '#d21f2b')},
 'ww2': {'germany': REICH, 'iran': PERSIA, 'italy': ITALY, 'libya': ITALY, 'spain': SPAIN, 'yugoslavia': lambda: h('#1c3f94', W, R), 'albania': alb},
 'coldwar': {'iran': PERSIA, 'hungary': lambda: h('#cd2a3e', W, '#436f4d') + hungary(150, 104, .62, False), 'romania': lambda: v('#1d3f94', '#f7c600', R)},
}
# a file that is already in flags/src (fetched for another era) and is the right one here too: the map entry is pointed at it
REUSE = {
 'ww1': {'canada': ('Canadian Red Ensign (1921–1957).svg', 'the Red Ensign; the arms are the later ones')},
 'ww2': {'canada': ('Canadian Red Ensign (1921–1957).svg', ''), 'chinese_warlords': ('Flag of the Republic of China.svg', 'the Nationalist government'), 'union_of_south_africa': ('Flag of South Africa (1928-1994).svg', ''), 'venezuela': ('Flag of Venezuela (1930–1954).svg', ''),
    'mongolia': ('Flag of Mongolia (1940–1945).svg', ''), 'czechoslovakia': ('Flag of Czechoslovakia.svg', ''), 'sudan': ('Flag of the United Kingdom (3-2).svg', 'Anglo-Egyptian Sudan')},
}
if __name__ == '__main__':
    n = 0
    slug = lambda t: re.sub(r'^_|_$', '', re.sub(r'[^A-Za-z0-9]+', '_', t[:-4])).lower()
    for era in sys.argv[1:] or FLAGS:
        mf = os.path.join(ROOT, 'tools/flags', era + '_map.json'); M = json.load(open(mf))
        d = os.path.join(ROOT, 'flags/authored', era); os.makedirs(d, exist_ok=True)
        for nat, f in FLAGS[era].items():
            assert nat in M, (era, nat)
            open(os.path.join(d, nat + '.svg'), 'w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 200">{f()}</svg>\n'); n += 1
            M[nat] = {'title': None, 'note': 'drawn from its description (historic.py)'}
        for nat, (t, note) in REUSE.get(era, {}).items():
            assert nat in M and os.path.exists(os.path.join(ROOT, 'flags/src', slug(t) + '.svg')), (era, nat, slug(t))
            M[nat] = {'title': t, 'note': note}
        json.dump(M, open(mf, 'w'), ensure_ascii=False, indent=1)
    print('wrote', n, 'flags')
