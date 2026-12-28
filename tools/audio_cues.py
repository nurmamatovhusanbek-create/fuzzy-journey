#!/usr/bin/env python3
"""The sound cues of the game, made from the instruments in tools/audio_synth.py.   Usage: tools/audio_cues.py [cue ...]   -> godot/assets/sfx/<cue>.ogg.   Needs numpy + ffmpeg.
Small sounds for small things: what a hand touches is wood, paper and coin; what the world does is drums, horns, bells and steel. All musical cues are in D, the key of the score, so they never clash with it."""
import os, sys
import numpy as np
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audio_synth as A
from audio_synth import Stage, SR, TAU, secs, noise, band
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "sfx")

def st(d, rt=0.9): return Stage(d, 0.0, rt)
def e(d, k, a=0.001): t = secs(d); return np.minimum(1, t / a) * np.exp(-k * t) * np.minimum(1, (d - t) / 0.01)
def wood(f=900, d=0.09, k=60): t = secs(d); return (np.sin(TAU * f * t) + 0.6 * np.sin(TAU * f * 2.42 * t + 1) + 0.3 * np.sin(TAU * f * 3.9 * t) + 0.5 * band(noise(len(t)), 1200, 6000) * np.exp(-200 * t)) * e(d, k) * 0.5
def metal(fs, d, k): t = secs(d); return sum(np.sin(TAU * f * t + i) * np.exp(-k * (1 + 0.35 * i) * t) / (1 + 0.4 * i) for i, f in enumerate(fs)) * np.minimum(1, t / 0.0008) * np.minimum(1, (d - t) / 0.02) * 0.3
def coin1(f=3100): return metal((f, f * 1.47, f * 2.09, f * 2.71), 0.32, 17)
def swish(d, lo, hi, peak=0.4, k=2.0):
    t = secs(d) / d; x = noise(int(d * SR)); a = band(x, lo, hi) * (1 - t) + band(x, lo * 1.8, hi * 1.6) * t; w = np.where(t < peak, t / peak, np.clip((1 - t) / (1 - peak), 0, 1)) ** k; return a * w
def thud(f=62, d=0.4, k=11, snap=0.4): return A.drum(f, d, k, snap, 0.9, (150, 1500))
def steel(f): return metal((f, f * 1.34, f * 1.83, f * 2.57, f * 3.4, f * 4.61), 0.7, 8) + band(noise(int(0.7 * SR)), 3000, 12000) * e(0.7, 60) * 0.5
def shot(k=22): d = 0.35; return band(noise(int(d * SR)), 250, 7000) * e(d, k, 0.0006) + A.drum(130, d, 22, 0.2, 1.0) * 0.5
def boom(f=44, d=1.8): t = secs(d); return A.drum(f, d, 3.2, 0.5, 1.4, (80, 700)) + band(noise(len(t)), 40, 420) * e(d, 3.0, 0.004) * 0.9 + band(noise(len(t)), 600, 3000) * e(d, 16) * 0.35

def tap(): s = st(.12); s.put(wood(1150, .07, 85), 0, .5, 0, .1); s.put(metal((4200, 6100), .08, 60), .002, .18, 0, .1); return s, -27
def select(): s = st(.2); s.put(wood(620, .1, 48), 0, .6, 0, .2); s.put(thud(150, .12, 34, .1), 0, .3, 0, .1); return s, -28
def open(): s = st(.42); s.put(swish(.26, 500, 3200, .45), 0, .30, -.1, .2); s.put(wood(760, .09, 60), .17, .30, .1, .2); return s, -29
def close(): s = st(.32); s.put(swish(.2, 700, 2600, .25), 0, .26, .1, .2); s.put(wood(560, .09, 60), .07, .28, 0, .2); return s, -30
def page(): s = st(.6); s.put(swish(.34, 1100, 6500, .55, 1.6), 0, .5, -.35, .2); s.put(swish(.2, 900, 4200, .2), .27, .4, .35, .2); return s, -27
def coin():
    s = st(.75)
    for i, (at, f) in enumerate(((0, 2950), (.055, 3420), (.13, 3180), (.2, 3650))): s.put(coin1(f), at, .5 - .07 * i, -.25 + .17 * i, .25)
    return s, -25
def deny(): s = st(.4); s.put(thud(118, .2, 24, .3), 0, .8, 0, .2); s.put(thud(98, .25, 22, .3), .11, .9, 0, .2); return s, -25
def build():
    s = st(1.0, 1.1)
    for i, at in enumerate((0, .24, .48)): s.put(wood(430 + 40 * i, .16, 30), at, .8, -.15 + .15 * i, .3); s.put(metal((2300, 3710, 5200), .3, 22), at + .002, .28, .15, .3); s.put(thud(90, .2, 22), at, .5, 0, .2)
    return s, -23
def recruit():
    s = st(1.5, 1.2); s.put(A.roll(.55, .15, .8, 24), 0, .55, .15, .3); s.put(A.snare(1), .6, .8, .15, .3); s.put(A.drum(66, .7, 8), .6, .9, 0, .35)
    for i, (n, at) in enumerate((("A3", .58), ("D4", .72))): s.put(A.brass(n, .14 if i == 0 else .4), at, .38, -.2, .45)
    return s, -21
def march():
    s = st(1.0, .8)
    for k in range(4):
        for j in range(7): s.put(band(noise(1800), 180, 1500) * np.exp(-np.arange(1800) / 330), .01 + k * .2 + A.rng.uniform(0, .03), .3, A.rng.uniform(-.6, .6), .15)
        s.put(thud(85, .16, 28, .1), k * .2 + .01, .34, 0, .2)
    return s, -26
def stamp(): s = st(1.0, 1.3); s.put(swish(.12, 300, 2000, .8), 0, .3, 0, .1); s.put(thud(58, .6, 9, .7), .1, 1.2, 0, .3); s.put(wood(240, .2, 26), .1, .8, 0, .3); s.put(A.drum(41, .8, 6, .1), .1, .8, 0, .4); return s, -19
def decree(): s = st(1.15, 1.1); s.put(swish(.16, 2200, 8000, .5), 0, .30, -.2, .1); s.put(swish(.22, 2600, 9000, .4), .17, .34, .1, .1); s.put(thud(72, .45, 11, .6), .5, 1.0, 0, .3); s.put(wood(300, .16, 30), .5, .6, 0, .25); s.put(A.bell("D5", .6, .6), .52, .12, .2, .4); return s, -22
def turn(): # the great dial: three ratchet clicks, the wheel falls home, a low bell rings on
    s = st(2.2, 2.0)
    for i in range(3): s.put(wood(1500 - 120 * i, .05, 110), i * .055, .4, -.2 + .2 * i, .15); s.put(metal((3600, 5150), .07, 60), i * .055, .2, 0, .15)
    s.put(thud(64, .7, 8, .5), .19, 1.0, 0, .4); s.put(A.bell("D3", 2.0, .7), .19, .5, 0, .5); s.put(A.bell("A3", 1.8, .4), .2, .16, .2, .5); return s, -20
def event():
    s = st(2.0, 1.8)
    for i, n in enumerate(("D4", "A4", "D5", "F5", "A5")): s.put(A.harp(n, 1.5), i * .075, .5, -.3 + .15 * i, .5)
    s.put(A.bell("D6", 1.6, .5), .36, .14, .2, .6); return s, -22
def alert(): s = st(1.1, 1.2); s.put(A.horn("A3", .16, .02, .1), 0, .6, -.1, .4); s.put(A.horn("D4", .5, .02, .3), .2, .7, .1, .4); s.put(A.timp("D3", .7), .2, .35, 0, .3); return s, -21
def war():
    s = st(3.4, 2.4)
    for i, (at, v) in enumerate(((0, 1), (.45, .7), (.62, .8), (.8, 1.1), (1.35, 1.3))): s.put(A.taiko(v), at, .7 * v, (-1) ** i * .15, .4)
    for n, g in (("D3", .5), ("A3", .42), ("D4", .3)): s.put(A.brass(n, .32, .05, .1), .02, g, -.2, .5); s.put(A.brass(n, 1.35, .09, .7), .8, g * 1.1, .15, .5)
    s.put(A.brass("Eb4", .5, .05, .15), .8, .16, .3, .5); s.put(A.cymbal(2.0), 1.35, .14, .3, .4); return s, -17
def win():
    s = st(2.8, 2.2)
    for i, (n, at, d) in enumerate((("D4", 0, .16), ("D4", .2, .1), ("F#4", .34, .2), ("A4", .58, 1.1))): s.put(A.brass(n, d, .03, .25), at, .5, -.15, .5); s.put(A.brass(A.midi(n) - 5 if i == 3 else A.midi(n) - 12, d, .03, .25), at, .32, .25, .5)
    s.put(A.brass("D5", 1.1, .05, .5), .58, .34, .1, .5); s.put(A.timp("D2", 1.2), .58, .7, .1, .4); s.put(A.cymbal(1.9), .58, .2, .3, .4); s.put(A.roll(.5, .1, .5), .08, .18, .2, .3); return s, -18
def clash():
    s = st(1.6, 1.3)
    for at, f, p, g in ((0, 1350, -.4, .8), (.11, 1720, .35, .6), (.27, 1180, .1, .8), (.4, 2050, -.2, .5), (.56, 1480, .4, .7)): s.put(steel(f), at, .6 * g, p, .3); s.put(thud(105, .22, 20, .7), at + .01, .6 * g, p * .6, .3)
    s.put(band(noise(int(1.2 * SR)), 250, 1300) * np.hanning(int(1.2 * SR)), 0, .22, 0, .4); return s, -19
def clash_gun():
    s = st(2.4, 1.8)
    for k in range(15): s.put(shot(A.rng.uniform(18, 30)), .04 + A.rng.beta(1.4, 2.6) * .55, A.rng.uniform(.25, .55), A.rng.uniform(-.8, .8), .35)
    s.put(boom(48, 1.6), .72, 1.0, -.2, .4); s.put(boom(55, 1.3), 1.0, .6, .5, .5); return s, -18
def clash_mod():
    s = st(2.7, 2.0); s.put(swish(.34, 900, 5000, .95, 1.4), 0, .25, .5, .3); s.put(boom(38, 2.0), .3, 1.3, .1, .45); s.put(boom(46, 1.6), .95, .8, -.5, .5)
    for k in range(9): s.put(shot(34), .55 + k * .085 + A.rng.uniform(0, .008), .34, .55, .3)
    return s, -18
def gain():
    s = st(1.9, 1.7)
    for i, n in enumerate(("D4", "F#4", "A4", "D5")): s.put(A.harp(n, 1.3), i * .07, .5, -.2 + .13 * i, .45)
    s.put(A.horn("A3", .7, .06, .4), .18, .42, -.15, .5); s.put(A.horn("D4", .7, .06, .4), .18, .42, .15, .5); return s, -20
def loss():
    s = st(2.0, 1.8)
    for i, (n, at) in enumerate((("F4", 0), ("D4", .26), ("Bb3", .52))): s.put(A.strings(n, .5 + .3 * (i == 2), .05, .35), at, .30, -.2, .5); s.put(A.basses(A.midi(n) - 12, .5 + .3 * (i == 2), .05, .35), at, .32, .2, .4)
    s.put(A.timp("Bb2", 1.2), .52, .5, 0, .4); return s, -21
def defeat():
    s = st(4.0, 3.0); s.put(A.bell("D3", 3.8, .5), 0, .8, 0, .6); s.put(A.taiko(.5), 0, .6, 0, .5); s.put(A.basses("D2", 2.2, .5, 1.2), .1, .4, 0, .5); s.put(A.strings("F3", 2.2, .6, 1.2), .1, .2, -.3, .6); s.put(A.strings("A3", 2.0, .7, 1.2), .2, .16, .3, .6); return s, -19
def bell():
    s = st(3.0, 2.4)
    for i, (n, at) in enumerate((("A4", 0), ("D5", .32), ("F#5", .64))): s.put(A.bell(n, 2.2, .8), at, .5, -.25 + .25 * i, .5)
    s.put(A.horn("D4", 1.0, .2, .6), .6, .22, 0, .5); return s, -21
def low():
    s = st(1.5, 1.3); s.put(coin1(2600), 0, .4, -.3, .3); s.put(coin1(2250), .13, .4, 0, .3); s.put(coin1(1900), .29, .36, .25, .3)
    for n, at in (("A2", .3), ("D2", .55)): s.put(A.pluck(n, .9, .5, .994), at, .8, 0, .35)
    return s, -22
def coalition():
    s = st(3.2, 2.4)
    for i, n in enumerate(("D3", "Ab3", "D4", "Eb4")): s.put(A.brass(n, 1.7, .9, .6), i * .16, .36, -.45 + .3 * i, .5)
    s.put(A.roll(1.6, .02, .5), .1, .25, .2, .4); s.put(A.taiko(1.2), 1.85, 1.0, 0, .45); return s, -19
def capital():
    s = st(4.2, 3.0)
    for at in (0, 1.15): s.put(A.bell("C3", 3.0, .9), at, .75, -.15 + .2 * at, .55); s.put(A.bell("G2", 3.0, .4), at, .35, .1, .55)
    s.put(boom(40, 1.8), 0, .8, 0, .4); s.put(band(noise(int(2.6 * SR)), 60, 380) * np.hanning(int(2.6 * SR)), .2, .4, 0, .4); return s, -18
def unrest():
    s = st(2.0, 1.4); n = int(1.8 * SR); t = np.arange(n) / SR
    for k in range(7): f = A.rng.uniform(110, 230); s.put(A.voices(A.midi("A2") + A.rng.uniform(-4, 9), 1.2, .3, .5), A.rng.uniform(0, .3), .13, A.rng.uniform(-.8, .8), .35)
    s.put(band(noise(n), 300, 1500) * np.hanning(n) * (1 + .5 * np.sin(TAU * 3.1 * t)), 0, .4, 0, .3)
    for at in (.1, .45, .8, 1.15): s.put(thud(92, .3, 15, .6), at, .7, .2, .3)
    return s, -21
def offer(): s = st(1.0, 1.1); s.put(wood(520, .12, 42), 0, .6, -.1, .3); s.put(wood(520, .12, 42), .15, .7, -.1, .3); s.put(A.bell("A5", .8, .5), .32, .16, .2, .5); s.put(A.harp("D5", .7), .32, .3, .1, .4); return s, -24
def research():
    s = st(2.2, 2.0)
    for i, n in enumerate(("D5", "E5", "A5", "D6", "E6")): s.put(A.bell(n, 1.3, .3), i * .09, .26, -.4 + .2 * i, .6)
    s.put(A.strings("D4", .9, .3, .6), .1, .16, -.2, .6); s.put(A.strings("A4", .9, .3, .6), .1, .14, .2, .6); return s, -23

CUES = {f.__name__: f for f in (tap, select, open, close, page, coin, deny, build, recruit, march, stamp, decree, turn, event, alert, war, win, clash, clash_gun, clash_mod, gain, loss, defeat, bell, low, coalition, capital, unrest, offer, research)}
def make(nm):
    A.rng = np.random.default_rng(sum(ord(c) * (i + 3) for i, c in enumerate(nm))); s, lufs = CUES[nm](); y = s.mix(False); n = y.shape[1]; k = min(n // 4, int(.12 * SR)); y[:, -k:] *= np.linspace(1, 0, k) ** 2
    if n < .45 * SR: y = np.pad(y, ((0, 0), (0, int(.45 * SR) - n)))
    y = A.master(y, lufs + 5, .8, 30, .3); f = os.path.join(OUT, nm + ".ogg"); A.save(f, y, 3)
    m = np.abs(y).max(0); on = np.argmax(m > .1 * m.max()) / SR * 1000
    return "%-10s %4.2f s  %.1f LUFS  peak %.2f  onset %3.0f ms  %3d KB" % (nm, y.shape[1] / SR, A.loudness(y), m.max(), on, os.path.getsize(f) // 1024)
if __name__ == "__main__":
    with ProcessPoolExecutor(3) as ex:
        for r in ex.map(make, sys.argv[1:] or list(CUES)): print(r, flush=True)
