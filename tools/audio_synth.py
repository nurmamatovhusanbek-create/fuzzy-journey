#!/usr/bin/env python3
"""The instruments, the room and the mastering behind the game's sound (tools/audio_score.py = the music, tools/audio_cues.py = the cues).
Everything is synthesised with numpy: no samples, no third-party audio. Times are seconds, pitches are MIDI numbers (60 = middle C) or names ("D4", "Bb3")."""
import os, re, subprocess, wave
import numpy as np
SR = 44100
TAU = 2 * np.pi
rng = np.random.default_rng(7)

_N = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
def midi(x):
    if not isinstance(x, str): return x
    m = re.match(r"([A-G])([#b]?)(-?\d)$", x)
    return 12 * (int(m.group(3)) + 1) + _N[m.group(1)] + {"": 0, "#": 1, "b": -1}[m.group(2)]
def hz(m): return 440.0 * 2 ** ((midi(m) - 69) / 12)
def secs(d): return np.arange(int(d * SR)) / SR
def noise(n): return rng.uniform(-1, 1, n)

# ------------------------------------------------------------------ filters (in the frequency domain: no phase shift, no state)
def band(x, lo=0.0, hi=1e9, soft=0.35):
    """keeps lo..hi Hz; the edges fall off over `soft` octaves (a raised cosine)"""
    n = len(x); m = 1 << int(np.ceil(np.log2(n + 2048)))
    X = np.fft.rfft(x, m); f = np.maximum(np.fft.rfftfreq(m, 1 / SR), 1e-3); g = np.ones_like(f)
    if lo > 0: g *= 0.5 - 0.5 * np.cos(np.pi * np.clip(np.log2(f / lo) / soft + 1, 0, 1))
    if hi < SR / 2: g *= 0.5 + 0.5 * np.cos(np.pi * np.clip(np.log2(f / hi) / soft, 0, 1))
    return np.fft.irfft(X * g, m)[:n]

# ------------------------------------------------------------------ oscillators
_tabs = {}
def _table(f, weights):
    """one cycle of a wave whose harmonics have the given weights (a function of harmonic number and its frequency); nothing above 15 kHz"""
    key = (round(12 * np.log2(f / 440.0)), weights.__name__)
    if key not in _tabs:
        p = np.arange(4096) / 4096; t = np.zeros(4096)
        for j in range(1, max(2, int(min(60, 15000 / f)) + 1)): t += weights(j, f * j) * np.sin(TAU * j * p + 0.7 * j)
        _tabs[key] = t / np.sqrt(np.mean(t ** 2)) * 0.35
    return _tabs[key]
def osc(freq, weights, phase=0.0):
    """freq: an array (Hz for each sample)"""
    ph = (np.cumsum(freq) / SR + phase) % 1.0
    return np.interp(ph * 4096, np.arange(4097), _wrap(float(np.mean(freq)), weights))
_wr = {}
def _wrap(f, weights):
    key = (round(12 * np.log2(f / 440.0)), weights.__name__)
    if key not in _wr: t = _table(f, weights); _wr[key] = np.append(t, t[0])
    return _wr[key]

def w_strings(j, f): return (1.0 / j) * (1 + 0.8 * np.exp(-((f - 500) / 260) ** 2) + 0.6 * np.exp(-((f - 1300) / 500) ** 2)) / (1 + (f / 2600) ** 2.4)
def w_low(j, f): return (1.0 / j) * (1 + 0.6 * np.exp(-((f - 250) / 160) ** 2)) / (1 + (f / 1300) ** 2.2)
def w_horn(j, f): return (1.0 / j ** 1.15) * (1 + 1.1 * np.exp(-((f - 420) / 220) ** 2)) / (1 + (f / 900) ** 2.6)
def w_brass(j, f): return (1.0 / j ** 0.75) * (1 + 0.9 * np.exp(-((f - 1200) / 600) ** 2)) / (1 + (f / 2900) ** 3)
def w_reed(j, f): return ((1.0 if j % 2 else 0.35) / j ** 0.8) * (1 + 1.3 * np.exp(-((f - 1100) / 350) ** 2) + 0.6 * np.exp(-((f - 2800) / 500) ** 2)) / (1 + (f / 3800) ** 3)
def w_flute(j, f): return (1.0, 0.32, 0.1, 0.035, 0.012)[j - 1] if j <= 5 else 0.0
def w_voice(j, f): return (1.0 / j) * (0.25 + 1.6 * np.exp(-((f - 620) / 150) ** 2) + 1.0 * np.exp(-((f - 1050) / 160) ** 2) + 0.35 * np.exp(-((f - 2600) / 300) ** 2)) / (1 + (f / 3200) ** 4)

# ------------------------------------------------------------------ instruments: each returns one mono note
def _swell(n, a, r):
    t = np.arange(n) / SR; d = n / SR
    return np.sin(np.pi / 2 * np.clip(t / max(a, 1e-3), 0, 1)) ** 2 * np.sin(np.pi / 2 * np.clip((d - t) / max(r, 1e-3), 0, 1)) ** 2
def _bow(m, dur, weights, voices, det, a, r, vib, vib_in=0.35):
    n = int((dur + r) * SR); t = np.arange(n) / SR; f = hz(m); o = np.zeros(n)
    for v in range(voices):
        c = det * ((v / max(1, voices - 1)) * 2 - 1) if voices > 1 else 0.0
        rate = 5.0 + rng.uniform(-0.5, 0.5); dep = vib * np.clip(t / vib_in - 0.4, 0, 1)
        drift = np.interp(t, np.linspace(0, n / SR, 6), rng.uniform(-0.0012, 0.0012, 6))
        fr = f * (1 + c + drift + dep * np.sin(TAU * rate * t + rng.uniform(0, TAU)))
        o += osc(fr, weights, rng.uniform())
    return o / np.sqrt(voices) * _swell(n, a, r)
def strings(m, dur, a=0.16, r=0.35): return _bow(m, dur, w_strings, 6, 0.0038, a, r, 0.0032)
def basses(m, dur, a=0.12, r=0.3): return _bow(m, dur, w_low, 4, 0.003, a, r, 0.002) * 1.15
def viol(m, dur, a=0.09, r=0.22): return _bow(m, dur, w_strings, 1, 0, a, r, 0.0055)
def horn(m, dur, a=0.09, r=0.28): return _bow(m, dur, w_horn, 3, 0.0022, a, r, 0.0012) * 1.1
def voices(m, dur, a=0.5, r=0.8): return _bow(m, dur, w_voice, 7, 0.0055, a, r, 0.004)
def reed(m, dur, a=0.04, r=0.1):
    x = _bow(m, dur, w_reed, 1, 0, a, r, 0.006, 0.3); return x + 0.02 * band(noise(len(x)), 1500, 5000) * _swell(len(x), a, r)
def brass(m, dur, a=0.05, r=0.2):
    """the tone opens with loudness: a dark horn that brightens as the note swells"""
    d = _bow(m, dur, w_horn, 3, 0.002, a, r, 0.001); b = _bow(m, dur, w_brass, 3, 0.002, a * 2.2, r, 0.001)
    n = len(b); t = np.arange(n) / SR; return d * 0.8 + b * 0.55 * np.clip(0.35 + t / max(0.3, dur) * 0.9, 0, 1)
def flute(m, dur, a=0.05, r=0.12):
    x = _bow(m, dur, w_flute, 1, 0, a, r, 0.005, 0.45); e = _swell(len(x), a, r)
    br = band(noise(len(x)), hz(m) * 0.9, hz(m) * 4); chiff = np.exp(-np.arange(len(x)) / SR * 28)
    return x * 0.95 + br * e * 0.045 + br * chiff * 0.12
_plk = {}
def pluck(m, dur=2.4, bright=0.5, damp=0.997, pos=0.22, body=(180, 5200)):
    """a plucked string (Karplus-Strong, a whole period at a time): gut = bright 0.35, wire = 0.8; `pos` = where the string is plucked"""
    key = (midi(m), round(dur, 2), bright, damp, pos, body)
    if key not in _plk:
        f = hz(m); L = max(8, int(SR / f)); n = int(dur * SR); reps = n // L + 3
        b = noise(L); k = max(1, int((1 - bright) * 9)); b = np.convolve(np.concatenate([b, b]), np.ones(k) / k, "same")[:L]
        b = b - np.roll(b, int(L * pos)); b -= b.mean(); b /= np.max(np.abs(b)) + 1e-9
        out = np.empty(reps * L); g = damp ** (440.0 / f if f > 440 else 1.0) ; s = 0.5 * bright + 0.25
        for i in range(reps): out[i * L:(i + 1) * L] = b; b = g * ((1 - s) * 0.5 * np.roll(b, 1) + s * b + (1 - s) * 0.5 * np.roll(b, -1))
        x = np.interp(np.arange(n) * (f * L / SR), np.arange(len(out)), out); t = np.arange(n) / SR
        x = band(x, body[0] * 0.6 if f > body[0] * 0.7 else 40, body[1])
        x *= np.minimum(1, t / 0.0015) * np.minimum(1, (dur - t) / 0.25); _plk[key] = x / (np.max(np.abs(x)) + 1e-9) * 0.8
    return _plk[key]
def lyre(m, dur=2.2): return pluck(m, dur, 0.35, 0.994, 0.3, (160, 3600))
def lute(m, dur=2.0): return pluck(m, dur, 0.5, 0.9955, 0.2, (170, 4600))
def harp(m, dur=3.2): return pluck(m, dur, 0.4, 0.9982, 0.42, (120, 4200))
def cembalo(m, dur=1.6): return pluck(m, dur, 0.92, 0.9965, 0.11, (200, 9500)) * 0.8 + 0.3 * pluck(midi(m) + 12, dur, 0.92, 0.996, 0.13, (300, 10000))
_pno = {}
def piano(m, dur=3.0, vel=0.7):
    """struck strings: stretched partials, each with its own decay, a felt knock; softer strokes are darker"""
    key = (midi(m), round(dur, 2), round(vel, 2))
    if key not in _pno:
        f = hz(m); t = secs(dur + 0.3); o = np.zeros(len(t)); B = 0.00035 * 2 ** ((midi(m) - 60) / 18)
        for j in range(1, 22):
            fj = f * j * np.sqrt(1 + B * j * j)
            if fj > 11000: break
            a = (1 / j ** (1.9 - 0.75 * vel)) * abs(np.sin(np.pi * j * 0.12)) * 3.2; dk = 0.55 + 0.22 * j + f / 900
            for c in (-0.00035, 0.00035): o += a * np.sin(TAU * fj * (1 + c) * t + rng.uniform(0, TAU)) * (0.8 * np.exp(-dk * 1.7 * t) + 0.2 * np.exp(-dk * 0.35 * t))
        o += band(noise(len(t)), 90, 900) * np.exp(-60 * t) * 0.35 * vel
        o *= np.minimum(1, t / 0.002) * np.clip((dur + 0.3 - t) / 0.3, 0, 1); _pno[key] = o / (np.max(np.abs(o)) + 1e-9) * 0.75
    return _pno[key] * (0.45 + 0.55 * vel)
def bell(m, dur=4.0, bright=1.0):
    t = secs(dur); f = hz(m); o = np.zeros(len(t))
    for r, a, d in ((0.5, 0.5, 0.5), (1, 1, 0.8), (1.19, 0.7, 1.1), (1.5, 0.45, 1.5), (2.0, 0.75, 1.3), (2.51, 0.35 * bright, 2.2), (3.01, 0.3 * bright, 2.9), (4.1, 0.2 * bright, 4.2), (5.4, 0.12 * bright, 6)):
        o += a * np.sin(TAU * f * r * t + r) * np.exp(-d * t) + 0.35 * a * np.sin(TAU * f * r * 1.0021 * t) * np.exp(-d * t)
    return o * np.minimum(1, t / 0.002) * np.minimum(1, (dur - t) / 0.3) * 0.24

# ------------------------------------------------------------------ drums and noises
def drum(f0=80, dur=0.7, decay=8, snap=0.3, bend=0.6, skin=(300, 2600)):
    t = secs(dur); f = f0 * (1 + bend * np.exp(-34 * t)); ph = TAU * np.cumsum(f) / SR
    o = np.sin(ph) * np.exp(-decay * t) + 0.45 * np.sin(1.59 * ph + 1) * np.exp(-decay * 1.7 * t) + 0.25 * np.sin(2.14 * ph) * np.exp(-decay * 2.4 * t)
    return (o + snap * band(noise(len(t)), *skin) * np.exp(-55 * t) * 2.2) * np.minimum(1, t / 0.0012) * np.minimum(1, (dur - t) / 0.05) * 0.7
def frame(hi=False): return drum(165 if hi else 98, 0.5, 13 if hi else 10, 0.55 if hi else 0.35, 0.25, (500, 4200))
def taiko(v=1.0): return drum(56, 1.4, 4.6, 0.35 * v, 0.7, (150, 1700))
def timp(m, dur=1.8): return drum(hz(m), dur, 2.9, 0.18, 0.06, (120, 900))
def snare(v=1.0):
    t = secs(0.24); return (0.4 * np.sin(TAU * 188 * t) * np.exp(-30 * t) + band(noise(len(t)), 900, 8500) * (np.exp(-26 * t) * 0.8 + np.exp(-90 * t))) * 0.6 * v
def roll(dur, v0=0.15, v1=1.0, rate=22):
    o = np.zeros(int((dur + 0.3) * SR)); k = 0; at = 0.0
    while at < dur: s = snare(v0 + (v1 - v0) * at / dur) * rng.uniform(0.75, 1); i = int(at * SR); o[i:i + len(s)] += s[:len(o) - i] * 0.6; at += 1 / rate * rng.uniform(0.93, 1.07); k += 1
    return o
def cymbal(dur=3.0, swell=0.0):
    t = secs(dur); x = band(noise(len(t)), 2600, 13000) * 0.6
    for f in (3170, 4230, 5410, 6890, 8120): x += 0.09 * np.sin(TAU * f * t + 3 * np.sin(TAU * f * 0.37 * t))
    e = np.exp(-1.6 * np.maximum(0, t - swell)) * (np.clip(t / swell, 0, 1) ** 2.4 if swell > 0 else np.minimum(1, t / 0.002)); return x * e * np.minimum(1, (dur - t) / 0.4) * 0.5

# ------------------------------------------------------------------ the stage: a stereo mix with a send to one hall
def _hall(rt, seed=11, pre=0.018, dark=3600):
    r = np.random.default_rng(seed); n = int((rt * 1.25 + pre) * SR); t = np.arange(n) / SR; ir = np.zeros((2, n))
    for c in range(2):
        x = r.normal(0, 1, n)
        for lo, hi, k in ((60, 500, 1.0), (500, 2000, 0.85), (2000, dark * 2, 0.5)): ir[c] += band(x, lo, hi) * np.exp(-6.9 * t / (rt * k)) * (1.0 if lo < 2000 else 0.55)
        ir[c] *= np.minimum(1, t / 0.012)
        for d, g in ((0.011, .5), (0.019, .42), (0.027, .36), (0.041, .3), (0.057, .24)): ir[c][int((d + c * 0.0023) * SR)] += g * 9
        ir[c] = np.concatenate([np.zeros(int(pre * SR)), ir[c]])[:n]
        ir[c] /= np.sqrt(np.sum(ir[c] ** 2))
    return ir
def _conv(x, h):
    n = len(x) + len(h); m = 1 << int(np.ceil(np.log2(n))); return np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(h, m), m)[:len(x)]

class Stage:
    def __init__(self, length, tail=5.0, rt=2.4):
        self.n = int(length * SR); self.total = self.n + int(tail * SR); self.dry = np.zeros((2, self.total)); self.send = np.zeros((2, self.total)); self.rt = rt
    def put(self, x, at, gain=1.0, pan=0.0, wet=0.35, human=0.0):
        """pan -1..1 (equal power, and the far ear hears it 0.4 ms later); human = seconds of random lateness"""
        i = max(0, int((at + (rng.uniform(0, human) if human else 0)) * SR)); j = min(self.total, i + len(x))
        if i >= self.total: return
        x = x[:j - i] * gain; a = (pan + 1) * np.pi / 4; late = int(abs(pan) * 0.0004 * SR)
        for c, g in ((0, np.cos(a)), (1, np.sin(a))):
            d = late if (c == 0) == (pan > 0) else 0; k = min(self.total, j + d); y = x[:k - i - d] * g
            self.dry[c, i + d:k] += y; self.send[c, i + d:k] += y * wet
    def mix(self, loop=True, hall=1.0):
        ir = _hall(self.rt); y = self.dry + np.array([_conv(self.send[c], ir[c]) for c in range(2)]) * hall * 0.85
        if loop:                                              # the ring of the last notes is laid over the beginning, so the end flows into the start
            o = y[:, :self.n].copy(); tail = y[:, self.n:]; o[:, :tail.shape[1]] += tail; return o
        return y

# ------------------------------------------------------------------ mastering
def master(y, lufs=-18.0, ceiling=0.84, low=32.0, air=0.0):
    """high-pass, a shelf of `air` above 1.8 kHz, set the loudness (BS.1770 gated measure), and a soft limiter on the few peaks that go over the ceiling"""
    y = np.array([band(c, low, 1e9, 0.5) + air * band(c, 1800, 1e9, 1.5) for c in y]); y = y * 10 ** ((lufs - loudness(y)) / 20)
    pk = np.max(np.abs(y), axis=0); k = 256; m = len(pk) // k + 1; blk = np.pad(pk, (0, m * k - len(pk))).reshape(m, k).max(1)
    g = np.minimum(1, ceiling / np.maximum(blk, 1e-9)); p = np.pad(g, 6, mode="edge"); g = np.min([p[i:i + m] for i in range(13)], axis=0)     # the gain is down 35 ms before the peak and back after it
    g = np.convolve(np.pad(g, 6, mode="edge"), np.ones(13) / 13, "valid"); gg = np.interp(np.arange(len(pk)), (np.arange(m) + 0.5) * k, g)
    return np.clip(y * gg, -0.97, 0.97)
def loudness(y):
    f = lambda x: band(x, 60, 1e9, 1.2) + 0.58 * band(x, 1700, 1e9, 1.0)                       # close to the K weighting
    z = sum(f(c) ** 2 for c in np.atleast_2d(y)); b = int(0.4 * SR)
    if len(z) < b: return -0.691 + 10 * np.log10(np.mean(z) + 1e-12)
    cs = np.cumsum(np.insert(z, 0, 0)); p = np.array([(cs[i + b] - cs[i]) / b for i in range(0, len(z) - b, b // 4)]) + 1e-12
    q = p[-0.691 + 10 * np.log10(p) > -70]; rel = -0.691 + 10 * np.log10(q.mean()) - 10; return -0.691 + 10 * np.log10(q[-0.691 + 10 * np.log10(q) > rel].mean())
def save(path, y, q=2):
    y = np.atleast_2d(y); os.makedirs(os.path.dirname(path) or ".", exist_ok=True); wav = path[:-4] + ".tmp.wav"
    with wave.open(wav, "wb") as w:
        w.setnchannels(len(y)); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(y, -1, 1).T * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", str(q), path], check=True); os.remove(wav)
