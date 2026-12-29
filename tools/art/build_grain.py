#!/usr/bin/env python3
"""The grain of the interface's surfaces: a seamless grey tile (data/grain.pic), dark tooled leather seen close. Usage: python3 tools/art/build_grain.py (needs numpy, Pillow)"""
import io, os, sys
import numpy as np
from PIL import Image
N = 256
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "data", "grain.pic")
def noise(rng, lo, hi):                       # seamless noise: only the waves between lo and hi to the tile
    f = np.fft.fft2(rng.standard_normal((N, N))); k = np.fft.fftfreq(N) * N
    r = np.hypot(*np.meshgrid(k, k)); f[(r < lo) | (r > hi)] = 0
    a = np.real(np.fft.ifft2(f)); return a / a.std()
def main():
    rng = np.random.default_rng(1804)
    cell = noise(rng, 22, 46)                 # the pebbles of the hide, lit from the upper left
    h = -np.abs(cell) * 0.8 + noise(rng, 50, 110) * 0.18
    light = (h - np.roll(h, (1, 1), (0, 1)))
    a = light / light.std() * 0.55 + noise(rng, 1, 5) * 0.42
    al = np.clip(np.abs(a) * 17, 0, 60).astype(np.uint8)
    im = np.dstack([np.where(a > 0, 255, 0).astype(np.uint8)] * 3 + [al])
    im[..., :3] = np.where(im[..., :3] > 0, np.array([236, 222, 190]), 0)
    b = io.BytesIO(); Image.fromarray(im.astype(np.uint8), "RGBA").save(b, "WEBP", quality=90, method=6); open(OUT, "wb").write(b.getvalue()); print("grain.pic", len(b.getvalue()) >> 10, "KB")
if __name__ == "__main__": sys.exit(main())
