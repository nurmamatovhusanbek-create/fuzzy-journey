#!/usr/bin/env python3
"""The forge: renders the few crafted pieces of the interface from height maps (docs/DESIGN_SYSTEM.md, section 6): one to a window at most.

Every part is a height field lit by one lamp from the upper left, with contact shade in its hollows and wear on its edges, coloured through a ramp of one metal.
Output: godot/assets/forge/*.png (RGBA, straight alpha). Deterministic: the same sources give the same pictures.

  python3 tools/forge/forge.py            render everything
  python3 tools/forge/forge.py laurel     only the parts whose name starts with one of the words
Needs numpy, scipy, pillow.
"""
import math, os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "godot", "assets", "forge")

def hexc(s): return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float) / 255.0
# dark -> light, five stops each; the brass is the interface's own (P_BRASS)
RAMP = {
    "gold": ["1C1206", "5E431A", "B48B3C", "EACB7E", "FFF6D8"],
    "bronze": ["0F0C08", "382C1A", "78613A", "BDA36C", "F3E6C2"],
    "iron": ["0B0A09", "24211C", "4C473D", "8F8775", "DDD5C2"],
}
STOPS = np.array([0.0, 0.25, 0.52, 0.78, 1.0])

def ramp(v, name):
    cs = np.array([hexc(c) for c in RAMP[name]]); v = np.clip(v, 0, 1)
    return np.stack([np.interp(v, STOPS, cs[:, i]) for i in range(3)], -1)

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def noise(shape, scales, seed):
    rng = np.random.default_rng(seed); out = np.zeros(shape)
    for s, k in scales: 
        n = ndi.gaussian_filter(rng.standard_normal(shape), s, mode="wrap"); out += k * n / (n.std() + 1e-9)
    return out

def shade(h, ss=2.0, ao_k=1.0, gloss=1.0, wear=0.05, seed=1, base=0.0):
    """height field (pixels) -> brightness 0..1"""
    n1 = noise(h.shape, [(0.8, 0.35), (3.0, 0.5), (9.0, 0.6)], seed)
    hh = h + n1 * 0.045 * ss
    gy, gx = np.gradient(ndi.gaussian_filter(hh, 0.55 * ss))
    nz = 1.0 / np.sqrt(gx * gx + gy * gy + 1.0); nx = -gx * nz; ny = -gy * nz
    l = np.array([-0.46, -0.70, 0.55]); l /= np.linalg.norm(l)
    dif = np.clip(nx * l[0] + ny * l[1] + nz * l[2], 0, 1)
    rx, ry = 2 * nz * nx, 2 * nz * ny
    box = np.exp(-((rx + 0.50) ** 2 + (ry + 0.72) ** 2) / 0.16)                  # the window the metal mirrors
    strip = np.exp(-((ry - 0.86) ** 2) / 0.05) * 0.30                            # the light that comes back from below
    sky = smooth(0.35, -1.0, ry)
    v = 0.10 + 0.50 * dif ** 1.25 + 0.20 * sky + gloss * (0.42 * box + strip) + base
    ao = np.zeros_like(h)
    for s, k in [(2.0, 0.050), (5.0, 0.045), (13.0, 0.022)]:
        ao += np.clip(ndi.gaussian_filter(h, s * ss * 0.5) - h, 0, None) * k / ss * 2
    edge = np.clip(h - ndi.gaussian_filter(h, 1.6 * ss), 0, None) / ss            # worn bright where hands touch it
    v = v * np.exp(-ao * 3.2 * ao_k) + edge * 0.16 + n1 * wear * 0.35
    return np.clip(v, 0, 1)

def down(rgba, ss):
    a = rgba[..., 3:4]; p = rgba.copy(); p[..., :3] *= a
    h, w = p.shape[0] // ss, p.shape[1] // ss
    p = p[:h * ss, :w * ss].reshape(h, ss, w, ss, 4).mean((1, 3))
    a = p[..., 3:4]; p[..., :3] = np.where(a > 1e-4, p[..., :3] / np.maximum(a, 1e-4), 0); return p

def save(name, rgba, ss=1):
    if ss > 1: rgba = down(rgba, ss)
    # colour bleeds under the edge, so a scaled picture has no dark fringe
    a = rgba[..., 3]; solid = a > 0.02
    if solid.any() and not solid.all():
        i = ndi.distance_transform_edt(~solid, return_distances=False, return_indices=True); rgba = np.dstack([rgba[..., :3][tuple(i)], a])
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"), optimize=True)
    print(name, rgba.shape[1], rgba.shape[0], flush=True)

def comp(rgb, a): return np.dstack([rgb, np.clip(a, 0, 1)])
def over(top, bot):
    ta, ba = top[..., 3:4], bot[..., 3:4]; a = ta + ba * (1 - ta)
    rgb = (top[..., :3] * ta + bot[..., :3] * ba * (1 - ta)) / np.maximum(a, 1e-5); return np.dstack([rgb, a[..., 0]])
def shadow(alpha, dx, dy, s, k):
    b = ndi.gaussian_filter(np.roll(alpha, (int(dy), int(dx)), (0, 1)), s) * k
    return comp(np.zeros(alpha.shape + (3,)) + hexc("060504"), b)
def grid(n, m=None):
    y, x = np.mgrid[0:n, 0:(m or n)].astype(float); return x + 0.5, y + 0.5
def aa(d): return np.clip(0.5 - d, 0, 1)                                          # signed distance (pixels, inside < 0) -> cover

# ------------------------------------------------------------------------------------------------ laurel
def laurel(metal, name, broken=False):
    ss = 2; N = 1024 * ss; H = np.zeros((N, N), np.float32); A = np.zeros((N, N), np.float32); u = N / 1024.0
    rng = np.random.default_rng(7)
    def leaf(px, py, ang, L, W, lift, bend, twist):
        R = int(L * 1.15); x0, y0 = int(px) - R, int(py) - R; x1, y1 = int(px) + R, int(py) + R
        cx0, cy0, cx1, cy1 = max(x0, 0), max(y0, 0), min(x1, N), min(y1, N)
        if cx1 <= cx0 or cy1 <= cy0: return
        yy, xx = np.mgrid[cy0:cy1, cx0:cx1].astype(np.float32); xx = xx + 0.5 - px; yy = yy + 0.5 - py
        c, s = math.cos(ang), math.sin(ang); t = (xx * c + yy * s) / L; q = (-xx * s + yy * c) / L
        q = q - bend * t * t                                                      # the blade curves
        tt = np.clip(t, 0, 1); half = W / L * (np.clip(np.sin(np.pi * tt ** 0.80), 0, 1) ** 0.82) * (1 - 0.16 * tt) + 0.004
        inside = (t > 0) & (t < 1); d = np.where(inside, np.abs(q) - half, 9.0) * L; m = np.clip(0.5 - d, 0, 1) * inside
        e = np.clip(1 - np.abs(q) / np.maximum(half, 1e-4), 0, 1)
        prof = np.sqrt(np.clip(1 - (1 - e) ** 2, 0, 1)) * 0.80                    # a full, rounded blade
        rib = np.exp(-(q * L / (2.6 * u)) ** 2) * (1 - 0.6 * tt)                  # the midrib, raised, in a groove
        groove = np.exp(-(q * L / (7.0 * u)) ** 2)
        side = np.sin((t * 15.0 - np.abs(q) * 34.0) * 2 * np.pi) * 0.5 * smooth(0.04, 0.3, e) * smooth(0, 0.15, tt) * smooth(1, 0.75, tt)
        hh = lift + u * (15.0 * prof * np.sin(np.pi * np.clip(tt * 0.92 + 0.06, 0, 1)) ** 0.5 - 4.6 * groove + 6.0 * rib + 0.55 * side + twist * q * 60.0 + 7.0 * tt)
        sl = (slice(cy0, cy1), slice(cx0, cx1)); w = m
        H[sl] = np.where(w > 0.5, np.maximum(hh, 0), H[sl]); A[sl] = np.maximum(A[sl], w)
    def ball(px, py, r, lift):
        x0, y0, x1, y1 = [int(v) for v in (px - r - 2, py - r - 2, px + r + 2, py + r + 2)]
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32); d = np.hypot(xx + 0.5 - px, yy + 0.5 - py); m = np.clip(0.5 - (d - r), 0, 1)
        sl = (slice(y0, y1), slice(x0, x1)); hh = lift + np.sqrt(np.clip(r * r - d * d, 0, None)) * 0.9
        H[sl] = np.where(m > 0.5, hh, H[sl]); A[sl] = np.maximum(A[sl], m)
    C = N / 2; Rb = 356 * u
    def on(side, t):                                                             # the branch: from the crossing at the foot round to beside the crown
        a = math.radians(93 - 152 * t); r = Rb * (1.0 + 0.035 * math.sin(t * 3.0)); return C + side * (math.cos(a) * r + 0), C + 6 * u + math.sin(a) * r, a
    for side in (-1, 1):
        for k in range(240):                                                      # the stem
            t = -0.035 + 1.0 * k / 239; x, y, a = on(side, t); ball(x, y, (9.5 - 6.0 * max(t, 0)) * u, 4 * u)
    n = 15
    for i in range(n):
        t = 0.015 + 0.955 * i / (n - 1)
        for side in (-1, 1):
            x, y, a = on(side, t); tang = math.atan2(-math.cos(a), math.sin(a) * side)
            L = (128 - 34 * t) * u; W = (27 - 6 * t) * u
            if i == n - 1:
                leaf(x, y, tang, L * 0.95, W * 0.95, 14 * u, 0.02 * side, 0); continue
            if broken and rng.random() < 0.30: continue
            j = rng.normal(0, 0.05, 3)
            leaf(x, y, tang + side * (0.66 + j[0]), L * (0.96 + j[2]), W, 8 * u, -0.16 * side, 0.5 * side)          # outer
            leaf(x, y, tang - side * (0.60 + j[1]), L * 0.88, W * 0.95, 11 * u, 0.16 * side, -0.5 * side)          # inner
            if i % 2 == 0 and 0 < i < n - 2 and not broken:                        # berries in the axils
                ox, oy = math.cos(tang + side * 1.35), math.sin(tang + side * 1.35); ball(x + ox * 25 * u, y + oy * 25 * u, 9.5 * u, 26 * u)
            leaf(x + math.cos(tang) * 16 * u, y + math.sin(tang) * 16 * u, tang + side * 0.03, L * 0.86, W * 0.86, 19 * u, 0.05 * side * (1 if i % 2 else -1), 0)
    # the ribbon that ties the branches: a knot, two loops, two tails
    if not broken:
        X, Y = grid(N); X = X - C; Y = Y - (C + 6 * u + Rb)
        def band(fx, w, y_lift, z):
            nonlocal H, A
            pts = np.array(fx) * u; best = np.full(X.shape, 1e9, np.float32); along = np.zeros(X.shape, np.float32); acc = 0
            sl = (slice(int(C + Rb - 130 * u), min(N, int(C + Rb + 170 * u))), slice(int(C - 240 * u), int(C + 240 * u)))
            xs, ys = X[sl], Y[sl]; b = np.full(xs.shape, 1e9); al = np.zeros(xs.shape)
            for (ax, ay), (bx, by) in zip(pts[:-1], pts[1:]):
                dx, dy = bx - ax, by - ay; L2 = dx * dx + dy * dy; s = np.clip(((xs - ax) * dx + (ys - ay) * dy) / L2, 0, 1)
                d = np.hypot(xs - ax - dx * s, ys - ay - dy * s); k = d < b; b = np.where(k, d, b); al = np.where(k, acc + s * math.sqrt(L2), al); acc += math.sqrt(L2)
            hw = w * u; e = np.clip(1 - b / hw, 0, 1); m = np.clip(0.5 - (b - hw), 0, 1)
            hh = z * u + u * (9 * np.sqrt(np.clip(1 - (1 - e) ** 2, 0, 1)) + 1.6 * np.sin(b / u * 0.9)) + u * 3.0 * np.sin(al / u * 0.045)
            H[sl] = np.where(m > 0.5, hh, H[sl]); A[sl] = np.maximum(A[sl], m)
        def curve(p, k=26):                                                       # quadratic pieces through control points
            out = []
            for a, b, c in p:
                for i in range(k + 1): t = i / k; out.append(((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * b[0] + t * t * c[0], (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * b[1] + t * t * c[1]))
            return [q for i, q in enumerate(out) if i == 0 or q != out[i - 1]]
        for s in (-1, 1):
            band(curve([((0, 4), (26 * s, 46), (62 * s, 66)), ((62 * s, 66), (92 * s, 82), (118 * s, 120))]), 13, 0, 24)
            band(curve([((0, 0), (52 * s, -58), (92 * s, -30)), ((92 * s, -30), (112 * s, -4), (78 * s, 12)), ((78 * s, 12), (36 * s, 26), (0, 4))]), 11, 0, 32)
        band([(-13, 2), (13, 2)], 19, 0, 50)
    v = shade(H, ss, ao_k=0.85, gloss=1.0, wear=0.05, seed=3)
    im = over(comp(ramp(v, metal), A), shadow(A, 0, 7 * u, 9 * u, 0.62)); save(name, im, ss)

# ------------------------------------------------------------------------------------------------ round parts
def annulus(X, Y, C, prof):
    """height from a radial profile [(r, h), ...] (pixels)"""
    r = np.hypot(X - C, Y - C); return np.interp(r, [p[0] for p in prof], [p[1] for p in prof]), r

def rim(name, metal, seed=21):
    """the frame of a flag or a portrait: a moulding, a bead course, an inner lip; hollow in the middle"""
    ss = 2; n = 512; N = n * ss; C = N / 2; X, Y = grid(N); R = C * 0.955
    prof = [(0, 0), (R * .800, 0), (R * .806, 13), (R * .826, 17), (R * .842, 6), (R * .850, 5), (R * .905, 5), (R * .912, 12), (R * .935, 24), (R * .968, 25), (R * .985, 17), (R, 0), (R * 3, 0)]
    h, r = annulus(X, Y, C, [(a, b * ss * .55) for a, b in prof]); th = np.arctan2(Y - C, X - C)
    k = 72; rb = R * .8785; step = 2 * np.pi / k; dth = (th / step - np.round(th / step)) * step; d = np.hypot((r - rb), dth * rb); br = R * .0225
    h = np.maximum(h, 5 * ss * .55 + np.sqrt(np.clip(br * br - d * d, 0, None)) * 0.95); h = ndi.gaussian_filter(h, 0.55 * ss)
    A = aa(r - R) * aa(R * .800 - r); v = shade(h, ss, seed=seed)
    # the shade the frame throws on what lies in it
    inn = np.clip(ndi.gaussian_filter(np.roll(A, int(5 * ss), 0), 5 * ss), 0, 1) * (r < R * .81) * 0.75
    im = over(comp(ramp(v, metal), A), over(comp(np.zeros(A.shape + (3,)), inn), shadow(A * (r > R * .5), 0, 5 * ss, 6 * ss, 0.55) * np.where(r[..., None] < R * .81, 0, 1))); save(name, im, ss)

def dial(name):
    """the ring of orders on the map: a broad bronze band with an engraved scale between two mouldings"""
    ss = 2; n = 640; N = n * ss; C = N / 2; X, Y = grid(N); R = C * 0.955
    prof = [(0, 0), (R * .690, 0), (R * .697, 13), (R * .715, 18), (R * .732, 8), (R * .738, 7), (R * .925, 7), (R * .931, 14), (R * .950, 23), (R * .975, 23), (R, 0), (R * 3, 0)]
    h, r = annulus(X, Y, C, [(a, b * ss * .55) for a, b in prof]); th = np.arctan2(X - C, -(Y - C)); cut = np.zeros(r.shape)
    for k, l0, w in [(120, .872, 1.25), (24, .835, 1.9), (8, .80, 2.8)]:
        st = 2 * np.pi / k; dt = np.abs((th / st - np.round(th / st)) * st) * r; cut = np.maximum(cut, smooth(w * ss, w * ss * .35, dt) * (r > R * l0) * (r < R * .908))
    cut = np.maximum(cut, smooth(1.5 * ss, .5 * ss, np.abs(r - R * .912))); cut = np.maximum(cut, smooth(1.3 * ss, .4 * ss, np.abs(r - R * .752)))
    h = ndi.gaussian_filter(h - cut * 5.5 * ss * .55, 0.5 * ss); A = aa(r - R) * aa(R * .69 - r); v = shade(h, ss, seed=31, wear=.09)
    rgb = ramp(v * 1.12 + .04, "bronze"); band = smooth(R * .738, R * .748, r) * smooth(R * .925, R * .915, r)
    rgb = rgb * (1 - band[..., None] * 0.22); rgb = rgb * (1 - 0.70 * cut[..., None]) + ramp(np.full(r.shape, .05), "bronze") * 0.70 * cut[..., None]
    inn = np.clip(ndi.gaussian_filter(np.roll(A, int(6 * ss), 0), 6 * ss), 0, 1) * (r < R * .70) * 0.8
    im = over(comp(rgb, A), over(comp(np.zeros(A.shape + (3,)), inn), shadow(A, 0, 6 * ss, 9 * ss, 0.70) * np.where(r[..., None] < R * .70, 0, 1))); save(name, im, ss)

JOBS = {
    "laurel": lambda: laurel("gold", "laurel"), "laurel_iron": lambda: laurel("iron", "laurel_iron", True),
    "rim": lambda: rim("rim", "gold"), "rim_iron": lambda: rim("rim_iron", "iron"), "dial": lambda: dial("dial"),
}

def run(k): JOBS[k]()
if __name__ == "__main__":
    want = [k for k in JOBS if len(sys.argv) < 2 or any(k == a or (a.endswith("*") and k.startswith(a[:-1])) for a in sys.argv[1:])]
    with ProcessPoolExecutor(3) as ex: list(ex.map(run, want))
