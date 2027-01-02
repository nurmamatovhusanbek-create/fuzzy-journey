#!/usr/bin/env python3
"""The app icon and the start picture, made from the game's own globe (godot/tests/icon_globe.gd) in a graduated brass ring.

  python3 -I tools/icon/build.py globe.png      writes godot/assets/icons/*"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'godot/assets/icons')
N = 2048; C = N / 2
NIGHT, BONE = (12, 11, 9), (233, 223, 200)
LO, MID, HI = (92, 66, 28), (190, 146, 70), (250, 226, 160)


def mix(a, b, t): return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def brass(t):
    t = max(0, min(1, t)); return mix(LO, MID, t * 2) if t < .5 else mix(MID, HI, t * 2 - 1)


def ring(r0, r1, bevel):
    """a turned brass ring lit from the upper left: `bevel` -1 falls inwards, 1 outwards, 0 is round"""
    im = Image.new('RGBA', (N, N)); px = im.load(); light = math.radians(-125)
    for y in range(N):
        for x in range(N):
            dx, dy = x + .5 - C, y + .5 - C; r = math.hypot(dx, dy); a = min(1, max(0, r - r0 + .5)) * min(1, max(0, r1 - r + .5))
            if a <= 0: continue
            k = (r - r0) / (r1 - r0) * 2 - 1; s = k if bevel == 0 else bevel * .7
            d = math.cos(math.atan2(dy, dx) - light); px[x, y] = (*brass(.42 + .5 * d * s + .12 * (1 - abs(k)) + .10 * math.cos(2 * (math.atan2(dy, dx) - light))), round(a * 255))
    return im


def emblem(globe, R, simple=False):
    """globe of radius R * .78 in a ring of radius R, clear around it"""
    im = Image.new('RGBA', (N, N)); rg = R * (.86 if simple else .775)
    sh = Image.new('L', (N, N)); ImageDraw.Draw(sh).ellipse([C - R, C - R, C + R, C + R], fill=255); im.paste((*NIGHT, 255), (0, 0), sh)
    gl = Image.new('L', (N, N)); ImageDraw.Draw(gl).ellipse([C - rg * 1.05, C - rg * 1.05, C + rg * 1.05, C + rg * 1.05], fill=150)          # the air round the globe
    im = Image.alpha_composite(im, Image.merge('RGBA', [Image.new('L', (N, N), v) for v in (70, 130, 190)] + [gl.filter(ImageFilter.GaussianBlur(R * .035))]))
    g = globe.resize((round(rg * 2),) * 2, Image.LANCZOS); m = Image.new('L', (N, N)); ImageDraw.Draw(m).ellipse([C - rg, C - rg, C + rg, C + rg], fill=255)
    lay = Image.new('RGBA', (N, N)); lay.paste(g, (round(C - rg),) * 2); lay.putalpha(m.filter(ImageFilter.GaussianBlur(1.5))); im = Image.alpha_composite(im, lay)
    im = Image.alpha_composite(im, ring(R * .93, R, 0)); im = Image.alpha_composite(im, ring(R * .90, R * .925, -1))
    d = ImageDraw.Draw(im)
    if not simple:
        for i in range(72):
            a = math.tau * i / 72; lo = i % 6 == 0; r0, r1 = R * (.845 if lo else .868), R * .888; w = R * (.010 if lo else .006)
            d.line([C + math.cos(a) * r0, C + math.sin(a) * r0, C + math.cos(a) * r1, C + math.sin(a) * r1], fill=(*BONE, 235 if lo else 150), width=round(w))
    s = R * (.10 if not simple else .15); y = C - R * .965                                                                                   # the index at the top
    d.polygon([(C, y - s * 1.25), (C + s * .8, y), (C, y + s * 1.25), (C - s * .8, y)], fill=(*HI, 255)); d.polygon([(C, y - s * 1.25), (C, y + s * 1.25), (C - s * .8, y)], fill=(*MID, 255))
    return im


def plate():
    """the ground of the square icon: night, a little lighter where the light falls, with a fine brass edge"""
    im = Image.new('RGBA', (N, N)); q = Image.new('L', (256, 256)); p = q.load()
    for y in range(256):
        for x in range(256): p[x, y] = round(max(0, 1 - math.hypot(x - 90, y - 70) / 230) * 255)
    q = q.resize((N, N), Image.BICUBIC); im = Image.merge('RGBA', [q.point(lambda v, a=a, b=b: round(a + (b - a) * v / 255)) for a, b in zip(NIGHT, (58, 50, 38))] + [Image.new('L', (N, N), 255)])
    return im


def rounded(im, rad, edge=True):
    m = Image.new('L', (N, N)); ImageDraw.Draw(m).rounded_rectangle([0, 0, N - 1, N - 1], rad, fill=255)
    if edge: ImageDraw.Draw(im).rounded_rectangle([10, 10, N - 11, N - 11], rad - 10, outline=(*MID, 255), width=12)
    im.putalpha(m); return im


def main():
    g = Image.open(sys.argv[1]).convert('RGB'); g = ImageEnhance.Contrast(ImageEnhance.Brightness(g).enhance(1.14)).enhance(1.06)
    full, small = emblem(g, N * .43), emblem(g, N * .47, True); pl = plate()
    icon = rounded(Image.alpha_composite(pl, full), N * .18); tiny = rounded(Image.alpha_composite(pl, small), N * .18, False)
    def size(im, n): return im.resize((n, n), Image.LANCZOS)
    size(icon, 512).save(f'{OUT}/icon_512.png', optimize=True); size(icon, 192).save(f'{OUT}/android_main_192.png', optimize=True)
    size(pl, 432).convert('RGB').save(f'{OUT}/android_bg_432.png', optimize=True); size(emblem(g, N * .30), 432).save(f'{OUT}/android_fg_432.png', optimize=True)          # the launcher cuts its own shape: all of it inside the safe circle
    size(full, 384).save(f'{OUT}/splash_384.png', optimize=True)
    sizes = [256, 128, 64, 48, 32, 16]; ims = [size(icon if n > 64 else tiny, n) for n in sizes]; ims[0].save(f'{OUT}/icon.ico', sizes=[(n, n) for n in sizes], append_images=ims[1:])
    print('icons written')


main()
