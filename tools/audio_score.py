#!/usr/bin/env python3
"""The score: a title theme, five ages with a peace and a war piece each, a victory and a defeat, and the sea bed.
Usage: tools/audio_score.py [piece ...]        (default: all, four at a time)   -> godot/assets/music/<piece>.ogg.   Needs numpy + ffmpeg.
One theme (D minor, eight bars) runs through all of it: lyre and reed in antiquity, a hidden line under the medieval lute, strings and horns in the age of steam, a piano today; it turns to major in the victory.
The peace and the war piece of an age share key and tempo, so a crossfade between them stays on the beat. The peace style is plucked strings and the war style a march of drums and brass: the owner's choice."""
import os, sys
import numpy as np
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audio_synth as A
from audio_synth import Stage, midi
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "music")

THEME_A = "D4/2 A4/2 | G4/1.5 F4/.5 E4/1 F4/1 | G4/2 C5/1 Bb4/1 | A4/4 | D5/2 C5/1 A4/1 | Bb4/1.5 A4/.5 G4/1 F4/1 | E4/2 G4/1 E4/1 | D4/4"
CH_A = "Dm Gm C F Bb Gm A Dm"
THEME_B = "F5/2 E5/1 D5/1 | E5/1.5 D5/.5 C5/2 | D5/1.5 C5/.5 A4/2 | C5/2 A4/1 G4/1 | Bb4/2 D5/1 Bb4/1 | A4/2 F4/1 A4/1 | G4/1 Bb4/1 A4/1 G4/1 | A4/4"
CH_B = "Bb C Dm Am Gm F Gm A"
FOLIA = "D5/1 D5/1.5 E5/.5 | C#5/2 C#5/1 | D5/1 D5/1.5 E5/.5 | E5/2 E5/1 | F5/1 F5/1.5 G5/.5 | E5/2 E5/1 | D5/1 E5/.5 D5/.5 C#5/.5 D5/.5 | C#5/2 C#5/1 | " \
        "D5/1 D5/1.5 E5/.5 | C#5/2 C#5/1 | D5/1 D5/1.5 E5/.5 | E5/2 E5/1 | F5/1 F5/1.5 G5/.5 | E5/2 E5/1 | D5/.5 E5/.5 D5/1 C#5/1 | D5/3"
CH_FOLIA = "Dm A Dm C F C Dm A Dm A Dm C F C A Dm"                     # La Folia: the ground every court of Europe varied from about 1500 to 1800 (traditional)

_R = {"C": 0, "C#": 1, "Db": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}
def chord(nm, low=48):
    """the root (from `low` up), third, fifth"""
    mi = nm.endswith("m"); r = _R[nm[:-1] if mi else nm]; b = low + (r - low) % 12; return [b, b + (3 if mi else 4), b + 7]
def near(notes, lo, hi):
    """every octave of the chord's notes inside lo..hi"""
    return [n for n in range(lo, hi + 1) if n % 12 in {x % 12 for x in notes}]
def notes(line):
    at = 0.0
    for tok in line.replace("|", " ").split():
        p, d = tok.split("/"); d = float(d)
        if p != "R": yield at, p, d
        at += d

class Piece:
    def __init__(self, bpm, beats, rt=2.4, tail=6.0): self.b = 60.0 / bpm; self.st = Stage(beats * self.b, tail, rt)
    def hit(self, x, beat, gain=1.0, pan=0.0, wet=0.35, human=0.006): self.st.put(x, beat * self.b, gain, pan, wet, human)
    def line(self, line, inst, start, gain, pan=0.0, wet=0.4, shift=0, legato=1.02, vary=0.12):
        for at, p, d in notes(line):
            acc = 1.0 + vary * (1 if at % 4 == 0 else 0.3 if at % 2 == 0 else -0.6)
            self.hit(inst(midi(p) + shift, d * self.b * legato), start + at, 1.22 * gain * acc, pan, wet, 0.012)
    def pads(self, chords, inst, start, per, gain, lo, hi, wet=0.5, width=0.7, over=1.06):
        for k, c in enumerate(chords.split()):
            ns = near(chord(c), lo, hi)
            for i, n in enumerate(ns): self.hit(inst(n, per * self.b * over), start + k * per, gain / np.sqrt(len(ns)), width * ((i / max(1, len(ns) - 1)) * 2 - 1), wet, 0.02)
    def bass(self, chords, inst, start, per, gain, low=36, rhythm=((0, 1.0),), wet=0.3, fifth=False):
        for k, c in enumerate(chords.split()):
            r = chord(c, low)[0]
            for i, (at, d) in enumerate(rhythm): self.hit(inst(r + (7 if fifth and i % 2 else 0), d * per * self.b), start + k * per + at * per, gain, 0, wet)
    def arp(self, chords, inst, start, per, gain, lo, hi, order, step=0.5, pan=0.0, wet=0.35, human=0.01, accent=0.25):
        for k, c in enumerate(chords.split()):
            ns = near(chord(c), lo, hi)
            for i in range(int(per / step)):
                j = order[i % len(order)]
                if j is None: continue
                self.hit(inst(ns[min(j, len(ns) - 1)]), start + k * per + i * step, gain * (1 + accent * (i == 0) - 0.12 * (i % 2)), pan + 0.12 * ((j % 3) - 1), wet, human)
    def drums(self, pat, inst, start, bars, per, gain, pan=0.0, wet=0.3, step=0.5):
        """pat: one character for each step: . rest, x soft, X loud"""
        for b in range(bars):
            for i, ch in enumerate(pat):
                if ch != ".": self.hit(inst(), start + b * per + i * step, gain * (1.0 if ch == "X" else 0.55) * A.rng.uniform(0.88, 1.05), pan, wet, 0.007)

# ================================================================== title: the whole theme, grown from a harp to the full band (30 bars at 72)
def title():
    p = Piece(72, 120, 2.9)
    p.pads("Dm Dm Bb A", A.basses, 0, 4, 0.30, 38, 50, 0.5); p.pads("Dm Dm Bb A", A.voices, 0, 4, 0.12, 57, 70, 0.8)
    p.arp("Dm Dm Bb A", A.harp, 0, 4, 0.34, 50, 77, (0, 2, 4, 6, 7, 6, 4, 2))
    # A: a solo horn over harp and low strings
    p.line(THEME_A, A.horn, 16, 0.34, -0.25, 0.6); p.arp(CH_A, A.harp, 16, 4, 0.30, 50, 77, (0, 2, 4, 5, 6, 5, 4, 2), pan=0.3); p.pads(CH_A, A.strings, 16, 4, 0.13, 50, 65, 0.6); p.bass(CH_A, A.basses, 16, 4, 0.26, 36)
    # B: the violins take it up; the voices behind
    p.line(THEME_B, A.strings, 48, 0.27, -0.3, 0.5); p.line(THEME_B, A.strings, 48, 0.12, 0.3, 0.6, -12); p.pads(CH_B, A.voices, 48, 4, 0.13, 57, 72, 0.8); p.pads(CH_B, A.strings, 48, 4, 0.15, 48, 64, 0.5)
    p.arp(CH_B, A.harp, 48, 4, 0.24, 50, 80, (0, 2, 4, 6, 7, 6, 5, 3), pan=0.35); p.bass(CH_B, A.basses, 48, 4, 0.30, 36, ((0, .5), (.5, .5)))
    p.hit(A.roll(4 * p.b, 0.02, 0.35), 76, 0.32, 0.2, 0.6); p.hit(A.cymbal(5.5, 4 * p.b), 76, 0.20, 0.3, 0.6)
    # A again: everyone
    p.line(THEME_A, A.brass, 80, 0.25, 0.2, 0.5); p.line(THEME_A, A.strings, 80, 0.22, -0.35, 0.5, 12); p.line(THEME_A, A.horn, 80, 0.20, -0.1, 0.5, -12)
    p.pads(CH_A, A.strings, 80, 4, 0.20, 50, 69, 0.5); p.pads(CH_A, A.voices, 80, 4, 0.15, 57, 74, 0.8); p.bass(CH_A, A.basses, 80, 4, 0.36, 36, ((0, .5), (.5, .25), (.75, .25)))
    for k, c in enumerate(CH_A.split()):
        r = chord(c, 38)[0]; p.hit(A.timp(r), 80 + 4 * k, 0.5, 0.15, 0.5); p.hit(A.timp(r), 80 + 4 * k + 3, 0.26, 0.15, 0.5); p.hit(A.timp(r), 80 + 4 * k + 3.5, 0.32, 0.15, 0.5)
    # two bars that open back to the beginning
    p.pads("Dm A", A.strings, 112, 4, 0.16, 45, 69, 0.7); p.arp("Dm A", A.harp, 112, 4, 0.30, 50, 77, (7, 6, 5, 4, 3, 2, 1, 0)); p.pads("Dm A", A.basses, 112, 4, 0.28, 38, 45)
    return p.st.mix(), -19.0

# ================================================================== antiquity: lyre and reed on a dark scale (D, Eb, F, G, A, Bb, C) over a drone, 66
ANC_1 = "A4/3 Bb4/.5 A4/.5 | G4/1.5 F4/.5 Eb4/2 | F4/1 G4/1 A4/1 G4/.5 F4/.5 | D4/4 | D5/2 C5/.5 Bb4/.5 A4/1 | Bb4/1 A4/.5 G4/.5 A4/2 | G4/.5 F4/.5 G4/1 F4/.5 Eb4/.5 F4/1 | D4/4"
ANC_2 = "D5/1.5 Eb5/.5 D5/2 | C5/1 Bb4/.5 C5/.5 A4/2 | Bb4/1.5 C5/.5 D5/1 Bb4/1 | A4/4 | G4/1 A4/.5 Bb4/.5 C5/1 Bb4/1 | A4/2 F4/1 G4/1 | F4/1 Eb4/1 F4/.5 Eb4/.5 C4/1 | D4/4"
CH_ANC = "Dm Eb Dm Dm Bb Gm Eb Dm"
def ancient():
    p = Piece(66, 88, 2.2); D = A.lyre
    for k in range(11): p.hit(A.basses("D2", 8.4 * p.b, 1.2, 1.4), 8 * k, 0.15, -0.1, 0.5); p.hit(A.voices("A2", 8.4 * p.b, 1.6, 1.6), 8 * k, 0.045, 0.3, 0.8)
    pat = (0, 3, 4, 5, 3, 4, 2, 3)
    p.arp("Dm Dm", D, 0, 4, 0.52, 50, 74, pat, pan=-0.25)
    for s, ln, ins, g in ((8, ANC_1, A.reed, 0.21), (40, ANC_2, A.flute, 0.24)):
        p.arp(CH_ANC, D, s, 4, 0.46, 50, 74, pat, pan=-0.25); p.line(ln, ins, s, g, 0.25, 0.6)
    p.arp("Gm Eb Dm Dm", D, 72, 4, 0.5, 50, 74, (5, 4, 3, 2, 3, 4, 1, 0), pan=-0.2)
    p.drums("X..x..x.", lambda: A.frame(), 24, 4, 4, 0.18, 0.35, 0.4); p.drums("X..x..x.", lambda: A.frame(), 40, 8, 4, 0.22, 0.35, 0.4); p.drums("...x..xx", lambda: A.frame(True), 56, 4, 4, 0.10, 0.45, 0.4)
    return p.st.mix(), -20.5
def ancient_war():
    p = Piece(66, 64, 2.0)
    for k in range(8): p.hit(A.basses("D2", 8.3 * p.b, 0.6, 0.8), 8 * k, 0.26, 0, 0.4); p.hit(A.voices("D3", 8.3 * p.b, 1, 1), 8 * k, 0.07, 0.2, 0.7)
    p.drums("X...x...X..xx...", lambda: A.taiko(), 0, 16, 4, 0.62, -0.15, 0.35, 0.25); p.drums("..x.X.x...x.X.xx", lambda: A.frame(), 8, 14, 4, 0.30, 0.3, 0.3, 0.25); p.drums("x.xxx.x.x.xxx.xx", lambda: A.frame(True), 32, 8, 4, 0.17, 0.5, 0.3, 0.25)
    call = "D4/1 D4/.5 Eb4/.5 F4/2 | Eb4/1 D4/3 | D4/1 F4/.5 G4/.5 A4/2 | Bb4/1 A4/3 | A4/1 Bb4/.5 A4/.5 G4/1 F4/1 | G4/1 F4/.5 Eb4/.5 F4/2 | Eb4/1 F4/1 Eb4/1 C4/1 | D4/4"
    p.line(call, A.horn, 8, 0.32, -0.3, 0.6, -12); p.line(call, A.brass, 32, 0.24, -0.25, 0.5); p.line(call, A.horn, 32, 0.24, 0.25, 0.5, -12); p.line(call, A.reed, 32, 0.07, 0.4, 0.5, 12)
    p.arp("Dm " * 8, lambda m: A.basses(m, 0.22, 0.02, 0.1), 32, 4, 0.22, 38, 45, (0, 0, 1, 0, 0, 0, 1, 0))
    return p.st.mix(), -18.5

# ================================================================== the middle ages: lute and recorder in D dorian, three beats to the bar, 96
MED_1 = "D4/2 E4/1 | F4/2 G4/1 | A4/2 B4/1 | A4/3 | C5/2 B4/1 | A4/1 G4/1 F4/1 | E4/2 F4/1 | D4/3"
MED_1B = "D4/2 E4/1 | F4/2 G4/1 | A4/2 B4/1 | A4/3 | C5/2 B4/1 | A4/1 G4/1 E4/1 | F4/1 E4/1 C4/1 | D4/3"
MED_2 = "A4/2 D5/1 | C5/2 B4/1 | A4/1 B4/1 C5/1 | B4/3 | G4/2 C5/1 | B4/1 A4/1 G4/1 | A4/2 F4/1 | E4/3"
CH_M1 = "Dm Dm F F C Dm Am Dm"; CH_M1B = "Dm Dm F F C Am C Dm"; CH_M2 = "Dm Am F G C G F Am"
def medieval():
    p = Piece(96, 120, 2.6); o = (0, 3, 5, 6, 5, 3); L = A.lute
    p.arp("Dm Am Dm Dm", L, 0, 3, 0.5, 50, 74, o, pan=-0.2)
    s = 12
    for ch, ln, ins, g, pan in ((CH_M1, MED_1, A.flute, 0.25, 0.25), (CH_M1B, MED_1B, A.flute, 0.27, 0.25), (CH_M2, MED_2, A.viol, 0.23, -0.3), (CH_M1B, MED_1B, A.flute, 0.26, 0.25)):
        p.arp(ch, L, s, 3, 0.46, 50, 74, o, pan=-0.2); p.line(ln, ins, s, g, pan, 0.6, 12 if ins is A.flute else 0); p.bass(ch, lambda m, d: A.harp(m, 2.6), s, 3, 0.34, 38)
        if s >= 36: p.pads(ch, A.strings, s, 3, 0.07, 50, 62, 0.7)
        if s >= 36: p.drums("X..x.x", lambda: A.frame(), s, 8, 3, 0.13, 0.4, 0.4)
        s += 24
    p.line(MED_1, A.viol, 84, 0.10, -0.35, 0.6)                                        # the first tune under its own second verse
    p.arp("F C Dm Dm", L, 108, 3, 0.5, 50, 74, (0, 3, 5, 6, 5, 3), pan=-0.2)
    return p.st.mix(), -20.5
def medieval_war():
    p = Piece(96, 96, 2.2)
    for k in range(8): p.hit(A.basses("D2", 12.3 * p.b, 0.5, 0.8), 12 * k, 0.24, 0, 0.4); p.hit(A.basses("A2", 12.3 * p.b, 0.5, 0.8), 12 * k, 0.13, 0.2, 0.4)
    p.drums("X..x.x", lambda: A.taiko(), 0, 32, 3, 0.52, -0.1, 0.35); p.drums("..x.xx", lambda: A.frame(), 12, 28, 3, 0.26, 0.35, 0.3); p.drums("x.xxxx", lambda: A.frame(True), 48, 16, 3, 0.15, 0.5, 0.3)
    p.line(MED_1, A.horn, 12, 0.32, -0.25, 0.55, -12); p.line(MED_2, A.reed, 36, 0.13, 0.25, 0.5); p.line(MED_2, A.horn, 36, 0.32, -0.25, 0.5, -12)
    p.line(MED_1B, A.brass, 60, 0.25, -0.2, 0.5); p.line(MED_1B, A.reed, 60, 0.09, 0.3, 0.5, 12); p.pads(CH_M1B, A.strings, 60, 3, 0.17, 50, 62, 0.4)
    p.arp(CH_M1B, lambda m: A.strings(m, 0.16, 0.02, 0.1), 60, 3, 0.18, 50, 57, (0, 0, 1, 0, 0, 1)); p.hit(A.roll(3 * p.b, 0.05, 0.5), 93, 0.2, 0.2, 0.5)
    return p.st.mix(), -18.5

# ================================================================== the age of sail: variations on La Folia for harpsichord, viols and winds, three beats, 88
def sail():
    p = Piece(88, 144, 2.0)
    p.arp(CH_FOLIA, A.cembalo, 0, 3, 0.34, 50, 74, (0, 3, 5, 6, 5, 3), pan=-0.3); p.bass(CH_FOLIA, lambda m, d: A.basses(m, d * 0.85), 0, 3, 0.24, 36, ((0, 1.0),)); p.line(FOLIA, A.viol, 0, 0.23, 0.25, 0.5)
    p.arp(CH_FOLIA, A.cembalo, 48, 3, 0.30, 50, 77, (0, 4, 6, 7, 6, 4), pan=-0.3); p.line(FOLIA, A.flute, 48, 0.31, 0.3, 0.55); p.pads(CH_FOLIA, A.strings, 48, 3, 0.13, 50, 69, 0.55); p.bass(CH_FOLIA, lambda m, d: A.basses(m, d * 0.8), 48, 3, 0.26, 36, ((0, .66), (.66, .33)))
    # third time: running notes over plucked basses, the tune in the tenor
    for k, c in enumerate(CH_FOLIA.split()):
        ns = near(chord(c), 62, 81); run = (0, 1, 2, 3, 4, 3, 2, 1, 2, 3, 2, 1) if k % 2 == 0 else (4, 3, 2, 1, 0, 1, 2, 3, 4, 3, 2, 1)
        for i, j in enumerate(run): p.hit(A.cembalo(ns[min(j, len(ns) - 1)], 0.9), 96 + 3 * k + i * 0.25, 0.22 * (1.25 if i % 4 == 0 else 0.9), 0.3 - 0.06 * j, 0.35)
    p.line(FOLIA, A.strings, 96, 0.25, -0.25, 0.5, -12); p.pads(CH_FOLIA, A.strings, 96, 3, 0.09, 57, 69, 0.55); p.bass(CH_FOLIA, lambda m, d: A.basses(m, d * 0.8), 96, 3, 0.27, 36, ((0, .33), (.33, .33), (.66, .33)))
    return p.st.mix(), -20.0
FIFE = "D5/1 D5/.5 E5/.5 F5/1 E5/1 | D5/1 A4/1 A4/2 | F5/1 F5/.5 G5/.5 A5/1 G5/1 | F5/1 E5/1 E5/2 | D5/.5 E5/.5 F5/.5 G5/.5 A5/1 F5/1 | G5/1 E5/1 C5/1 E5/1 | F5/.5 E5/.5 D5/.5 E5/.5 C#5/1 A4/1 | D5/2 D5/2"
CH_FIFE = "Dm Dm F C Dm C A Dm"
def sail_war():
    p = Piece(88, 96, 2.0); sn = "X..xX.x.X..xXxxx"
    p.drums(sn, lambda: A.snare(), 0, 24, 4, 0.17, 0.3, 0.35, 0.25); p.drums("X...x...X...x...", lambda: A.drum(62, 0.9, 6, 0.3), 0, 24, 4, 0.55, -0.1, 0.35, 0.25)
    p.pads("Dm Dm", A.basses, 0, 4, 0.24, 38, 50, 0.4)
    for s, full in ((8, 0), (40, 1)):
        p.line(FIFE, A.flute, s, 0.34, 0.35, 0.5); p.bass(CH_FIFE, lambda m, d: A.basses(m, d * 0.7, 0.04, 0.12), s, 4, 0.30, 36, ((0, .25), (.25, .25), (.5, .25), (.75, .25)), fifth=True)
        p.pads(CH_FIFE, A.strings, s, 4, 0.13 + 0.05 * full, 50, 67, 0.45)
        if full: p.line(FIFE, A.brass, s, 0.17, -0.3, 0.5, -12); p.line(FIFE, A.strings, s, 0.14, -0.1, 0.5)
    p.line("Bb4/2 D5/1 Bb4/1 | A4/2 F4/2 | Bb4/1 C5/1 D5/2 | C#5/3 A4/1 | D5/4 | C#5/2 E5/2", A.horn, 72, 0.32, -0.25, 0.5, -12); p.pads("Gm Dm Gm A Dm A", A.strings, 72, 4, 0.19, 50, 67, 0.45); p.bass("Gm Dm Gm A Dm A", A.basses, 72, 4, 0.30, 36, ((0, .5), (.5, .5)))
    for k in range(6): p.hit(A.timp((43, 38, 43, 45, 38, 45)[k]), 72 + 4 * k, 0.42, 0.1, 0.45)
    p.hit(A.roll(4 * p.b, 0.05, 0.6), 92, 0.22, 0.25, 0.5)
    return p.st.mix(), -18.5

# ================================================================== the age of steam: strings, piano and horn carry the theme, 72
def steam():
    p = Piece(72, 104, 2.6); order = (0, 2, 3, 4, 5, 4, 3, 2); P = lambda m: A.piano(m, 2.2, 0.35)
    p.arp("Dm Bb", P, 0, 4, 0.40, 50, 74, order, pan=0.2)
    p.arp(CH_A, P, 8, 4, 0.36, 50, 74, order, pan=0.2); p.line(THEME_A, A.viol, 8, 0.23, -0.2, 0.55, 0); p.bass(CH_A, A.basses, 8, 4, 0.17, 36); p.pads(CH_A, A.strings, 8, 4, 0.07, 53, 65, 0.6)
    p.arp(CH_B, A.harp, 40, 4, 0.36, 50, 79, (0, 2, 4, 6, 7, 6, 4, 2), pan=0.3); p.line(THEME_B, A.strings, 40, 0.27, -0.3, 0.55); p.pads(CH_B, A.strings, 40, 4, 0.14, 48, 65, 0.55); p.bass(CH_B, A.basses, 40, 4, 0.22, 36, ((0, .5), (.5, .5)))
    p.arp(CH_A, P, 72, 4, 0.34, 50, 77, order, pan=0.2); p.line(THEME_A, A.horn, 72, 0.30, -0.2, 0.6, -12); p.line(THEME_A, A.flute, 72, 0.10, 0.35, 0.6, 12); p.pads(CH_A, A.strings, 72, 4, 0.12, 50, 69, 0.6); p.bass(CH_A, A.basses, 72, 4, 0.22, 36)
    return p.st.mix(), -20.0
def steam_war():
    p = Piece(72, 104, 2.2); st = lambda m: A.strings(m, 0.13, 0.015, 0.09); lo = lambda m: A.basses(m, 0.15, 0.015, 0.1)
    osti = (0, 0, 1, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 2, 1, 0)
    for s, ch in ((0, "Dm Dm"), (8, CH_A), (40, CH_B), (72, CH_A)):
        p.arp(ch, lo, s, 4, 0.36, 36, 48, osti, 0.25, 0.1, 0.25, 0.004); p.arp(ch, st, s, 4, 0.20, 50, 65, osti, 0.25, -0.35, 0.35, 0.004)
    p.drums("X...x.xxX...xxxx", lambda: A.snare(), 8, 24, 4, 0.13, 0.3, 0.4, 0.25); p.drums("X.....x.X.......", lambda: A.taiko(), 0, 26, 4, 0.50, -0.1, 0.35, 0.25)
    p.line(THEME_A, A.horn, 8, 0.32, -0.25, 0.55, -12); p.pads(CH_B, A.brass, 40, 4, 0.17, 50, 65, 0.5); p.line(THEME_B, A.strings, 40, 0.29, -0.3, 0.5); p.line(THEME_B, A.horn, 40, 0.16, 0.2, 0.5, -12)
    p.hit(A.cymbal(5.5, 4 * p.b), 68, 0.20, 0.3, 0.5); p.hit(A.roll(4 * p.b, 0.05, 0.7), 68, 0.22, 0.25, 0.5)
    p.line(THEME_A, A.brass, 72, 0.26, 0.15, 0.5); p.line(THEME_A, A.strings, 72, 0.19, -0.3, 0.5, 12); p.pads(CH_A, A.strings, 72, 4, 0.15, 50, 69, 0.5)
    for k, c in enumerate(CH_A.split()): p.hit(A.timp(chord(c, 38)[0]), 72 + 4 * k, 0.45, 0.15, 0.45); p.hit(A.timp(chord(c, 38)[0]), 74.5 + 4 * k, 0.26, 0.15, 0.45)
    return p.st.mix(), -18.5

# ================================================================== the present: piano, slow strings and a quiet pulse, 80
MOD = "A4/3 G4/1 | F4/4 | R/1 F4/1 G4/1 A4/1 | C5/2 A4/2 | Bb4/3 A4/1 | G4/2 D4/2 | R/1 E4/1 G4/1 E4/1 | D4/4"
CH_MOD = "Dm Bb F C Gm Gm A Dm"
def glow(m, d=2.4):                                                      # a soft electric bell: a sine with one decaying sideband
    t = A.secs(d); f = A.hz(m); return np.sin(A.TAU * f * t + 1.1 * np.exp(-4 * t) * np.sin(A.TAU * 2 * f * t)) * np.exp(-1.5 * t) * np.minimum(1, t / 0.006) * np.minimum(1, (d - t) / 0.2) * 0.5
def pulse(m, d=0.22, cut=900.0):                                         # a filtered saw, short
    t = A.secs(d); f = A.hz(m); x = sum(np.sin(A.TAU * f * j * t + j) / j / (1 + (f * j / cut) ** 3) for j in range(1, 24)); return x * np.minimum(1, t / 0.004) * np.exp(-9 * t) * np.minimum(1, (d - t) / 0.03) * 0.6
def modern():
    p = Piece(80, 104, 3.0); order = (0, 3, 5, 3, 4, 3, 5, 3)
    p.arp("Dm Bb", glow, 0, 4, 0.20, 57, 77, order, pan=0.3, wet=0.6)
    for s, ch in ((8, CH_MOD), (40, CH_MOD), (72, CH_B)): p.arp(ch, glow, s, 4, 0.15, 57, 77, order, pan=0.3, wet=0.6); p.pads(ch, A.strings, s, 4, 0.10 if s == 8 else 0.15, 48, 64, 0.7); p.bass(ch, A.basses, s, 4, 0.18, 36)
    PN = lambda m, d: A.piano(m, d + 1.2, 0.45)
    p.line(MOD, PN, 8, 0.62, -0.1, 0.5); p.line(MOD, PN, 40, 0.55, -0.1, 0.5, 12); p.line(MOD, A.viol, 40, 0.12, 0.25, 0.65); p.line(THEME_B, PN, 72, 0.50, -0.1, 0.5); p.line(THEME_B, A.strings, 72, 0.12, 0.2, 0.65, -12)
    p.drums("X.......x.......", lambda: A.drum(50, 0.6, 9, 0.05), 40, 16, 4, 0.22, 0, 0.2, 0.25)
    return p.st.mix(), -20.5
def modern_war():
    p = Piece(80, 104, 2.4); osti = (0, 0, 0, 1, 0, 0, 2, 0, 0, 0, 0, 1, 0, 2, 1, 0)
    for s, ch in ((0, "Dm Dm"), (8, CH_MOD), (40, CH_MOD), (72, CH_A)):
        p.arp(ch, pulse, s, 4, 0.34, 36, 48, osti, 0.25, 0, 0.12, 0.0); p.arp(ch, lambda m: A.strings(m, 0.11, 0.012, 0.08), s, 4, 0.18, 50, 65, osti, 0.25, -0.35, 0.35, 0.003)
        if s: p.pads(ch, A.basses, s, 4, 0.20, 38, 50, 0.4)
    p.drums("X.....X...x.....", lambda: A.taiko(), 0, 26, 4, 0.52, 0, 0.35, 0.25); p.drums("..x...x...x...xx", lambda: A.snare(0.7), 8, 24, 4, 0.10, 0.35, 0.3, 0.25)
    p.drums("x.x.x.x.x.x.x.x.", lambda: A.band(A.noise(2200), 6000, 14000) * np.exp(-np.arange(2200) / 380), 40, 16, 4, 0.045, 0.45, 0.2, 0.25)
    p.line(MOD, A.horn, 8, 0.30, -0.25, 0.6, -12); p.line(MOD, A.brass, 40, 0.24, -0.2, 0.5); p.line(MOD, A.strings, 40, 0.15, 0.3, 0.5, 12)
    p.hit(A.cymbal(5.0, 4 * p.b), 68, 0.20, 0.3, 0.5)
    p.line(THEME_A, A.brass, 72, 0.25, 0.1, 0.5); p.line(THEME_A, A.strings, 72, 0.19, -0.3, 0.5, 12); p.pads(CH_A, A.voices, 72, 4, 0.13, 57, 72, 0.7); p.pads(CH_A, A.strings, 72, 4, 0.13, 50, 65, 0.5)
    return p.st.mix(), -18.5

# ================================================================== the end: the theme in D major with the whole band; the theme broken off in the low strings. Played once
def victory():
    p = Piece(84, 44, 2.9, 5.0); ln = "D4/2 A4/2 | B4/1.5 A4/.5 G4/1 A4/1 | B4/2 D5/1 C#5/1 | A4/4 | D5/2 C#5/1 A4/1 | B4/1.5 A4/.5 G4/1 F#4/1 | E4/2 G4/1 C#5/1 | D5/4"; ch = "D G G D Bm G A D"
    p.hit(A.timp("D2"), 0, 0.7, 0.1, 0.5); p.hit(A.cymbal(3.5), 0, 0.28, 0.3, 0.5); p.hit(A.roll(3.5 * p.b, 0.05, 0.6), 28, 0.2, 0.2, 0.5)
    p.line(ln, A.brass, 0, 0.30, 0.15, 0.5); p.line(ln, A.strings, 0, 0.22, -0.3, 0.5, 12); p.line(ln, A.horn, 0, 0.24, -0.15, 0.5, -12); p.pads(ch, A.strings, 0, 4, 0.18, 50, 69, 0.5); p.pads(ch, A.voices, 0, 4, 0.16, 57, 74, 0.8)
    p.bass(ch, A.basses, 0, 4, 0.36, 36, ((0, .5), (.5, .25), (.75, .25))); p.arp(ch, A.harp, 0, 4, 0.22, 50, 81, (0, 2, 4, 6, 7, 6, 4, 2), pan=0.35)
    for k, c in enumerate(ch.split()): p.hit(A.timp(chord(c, 38)[0]), 4 * k, 0.4, 0.15, 0.5); p.hit(A.timp(chord(c, 38)[0]), 4 * k + 3, 0.24, 0.15, 0.5); p.hit(A.timp(chord(c, 38)[0]), 4 * k + 3.5, 0.3, 0.15, 0.5)
    for i, n in enumerate(("D2", "A2", "D3", "F#3", "A3", "D4", "F#4", "A4", "D5")): p.hit(A.strings(n, 7 * p.b, 0.1, 2.5) if i > 1 else A.basses(n, 7 * p.b, 0.1, 2.5), 32, 0.13, (i - 4) / 6, 0.6)
    for n in ("A3", "D4", "F#4"): p.hit(A.brass(n, 5 * p.b, 0.1, 2.0), 32, 0.15, 0.15, 0.5)
    p.hit(A.timp("D2"), 32, 0.75, 0.1, 0.5); p.hit(A.cymbal(4.5), 32, 0.3, 0.3, 0.5); p.hit(A.bell("D5", 5), 32, 0.25, -0.2, 0.7)
    return p.st.mix(False), -17.5
def defeat():
    p = Piece(54, 26, 3.4, 6.0)
    ln = "D4/2 A4/2 | G4/1.5 F4/.5 E4/1 F4/1 | Bb4/2 A4/1 G4/1 | A4/3 R/1 | D4/2 F4/1 E4/1 | D4/4"; ch = "Dm Gm Gm A Bb Dm"
    p.line(ln, A.viol, 0, 0.24, -0.15, 0.7, -12); p.pads(ch, A.strings, 0, 4, 0.10, 45, 60, 0.7); p.pads(ch, A.basses, 0, 4, 0.22, 36, 46, 0.5); p.pads("Dm Gm Gm A Bb Dm", A.voices, 0, 4, 0.06, 57, 67, 0.9)
    for b in (0, 8, 16, 20): p.hit(A.bell("D3", 6, 0.5), b, 0.40, 0.25, 0.7); p.hit(A.taiko(0.4), b, 0.35, 0, 0.5)
    return p.st.mix(False), -20.0

def sea():
    """a very quiet bed: broad noise that swells and draws back at two slow rates, wider than the music"""
    L = 32.0; n = int((L + 4) * A.SR); t = np.arange(n) / A.SR; y = []
    for c in range(2):
        a = A.band(A.noise(n), 90, 700, 1.2) * (0.5 + 0.5 * np.sin(A.TAU * t / 8 + c * 0.8) ** 2); b = A.band(A.noise(n), 900, 4200, 1.0) * np.clip(np.sin(A.TAU * t / 10.667 + 1.2 + c * 0.5), 0, 1) ** 2.2 * 0.5
        x = a + b; f = int(4 * A.SR); o = x[:n - f].copy(); r = np.linspace(0, 1, f); o[:f] = o[:f] * np.sqrt(r) + x[n - f:] * np.sqrt(1 - r); y.append(o)
    return np.array(y), -20.0

PIECES = {f.__name__: f for f in (title, ancient, ancient_war, medieval, medieval_war, sail, sail_war, steam, steam_war, modern, modern_war, victory, defeat, sea)}
def make(nm):
    A.rng = np.random.default_rng(abs(sum(ord(c) * (i + 3) for i, c in enumerate(nm)))); y, lufs = PIECES[nm](); y = A.master(y, lufs + 1.5, air=0.0 if nm == "sea" else 0.75); f = os.path.join(OUT, nm + ".ogg"); A.save(f, y, 0 if nm == "sea" else 2)
    return "%-13s %5.1f s  %.1f LUFS  peak %.2f  %4d KB" % (nm, y.shape[1] / A.SR, A.loudness(y), np.abs(y).max(), os.path.getsize(f) // 1024)
if __name__ == "__main__":
    with ProcessPoolExecutor(4) as ex:
        for r in ex.map(make, sys.argv[1:] or list(PIECES)): print(r, flush=True)
