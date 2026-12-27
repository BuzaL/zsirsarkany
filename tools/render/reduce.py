#!/usr/bin/env python3
"""Turns the light values of render.c into C64 pictures: indexed PNG sheets in gfx/sheets/.
Usage: reduce.py RAWDIR SHEETDIR"""
import sys
import numpy as np
from c64 import *
RAW, OUT = sys.argv[1] + '/', sys.argv[2] + '/'
load = lambda name, *shape: np.fromfile(RAW + name + '.f', '<f4').reshape(shape).astype(float)
BAYER4 = (np.array([0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]).reshape(4, 4) + 0.5) / 16
BAYER8 = np.tile(BAYER4, (2, 2))
tiled = lambda m, h, w: np.tile(m, (h // len(m) + 1, w // len(m) + 1))[:h, :w]

def blur(a, s, axes=(-2, -1)):
    r = int(3 * s + 1); k = np.exp(-np.arange(-r, r + 1) ** 2 / (2 * s * s)); k /= k.sum()
    for ax in axes: a = np.apply_along_axis(lambda v: np.convolve(v, k, 'same'), ax, a)
    return a

# ---- sprites: 0 empty, 1 dark grey, 2 own colour, 3 white ------------------------------------
def quantise(light, cover, steps, soft=(0.012, 0.09, 0.13), sharpen=0.5, keep=0.025):
    """steps = brightness (after gamma) where black -> dark grey -> own colour -> white; soft = width of the
    dithered zone around each. The dither pattern stands still on the screen, and a pixel changes only when the
    light has passed its threshold by 'keep' (hysteresis along the loop), so nothing flickers."""
    F, H, W = light.shape
    g = np.clip(light, 0, 1.6) ** (1 / 2.2); w = np.maximum(cover, 1e-4)
    g = np.array([blur(a * b, 0.55, (0,)) / np.maximum(blur(b, 0.55, (0,)), 1e-3) for a, b in zip(g, w)])     # pixels are 2 wide: no finer rows
    near = np.array([blur(a * b, 1.3) / np.maximum(blur(b, 1.3), 1e-3) for a, b in zip(g, w)])
    g = g + sharpen * (g - near)                        # local contrast: craters survive the reduction
    pattern = tiled(np.array([[0, 2], [3, 1]]) / 3 * 2 - 1, H, W)
    solid = cover > 0.45
    for _ in range(3): solid &= sum(np.roll(solid, d, a).astype(int) for d in (1, -1) for a in (1, 2)) > 1             # no spikes one pixel thin
    inner = solid & (np.roll(solid, 1, 1) & np.roll(solid, -1, 1) & np.roll(solid, 1, 2) & np.roll(solid, -1, 2))
    out = np.zeros((F, H, W), int); level = lambda v: sum((v + pattern * s > t).astype(int) for t, s in zip(steps, soft)); prev = None
    for turn in range(3):
        for f in range(F):
            lev = level(g[f])
            if prev is not None: lev = np.where(solid[f - 1], np.clip(prev, level(g[f] - keep), level(g[f] + keep)), lev)
            prev = lev
            out[f] = np.where(solid[f], np.where(inner[f], lev, np.maximum(lev, 1)), 0)      # a closed outline
    return out

def tidy(p):                              # a single light pixel surrounded by one other level is dirt
    q = p.copy(); F, H, W = p.shape
    for f in range(F):
        for y in range(1, H - 1):
            for x in range(1, W - 1):
                n = [p[f, y - 1, x], p[f, y + 1, x], p[f, y, x - 1], p[f, y, x + 1]]
                if p[f, y, x] and p[f, y, x] not in n and len(set(n)) == 1 and n[0]: q[f, y, x] = n[0]
    return q

def sprite_tiles(p, own): return [np.repeat(np.array([0, 11, own, 1], 'u1')[a], 2, 1) for a in p]
def rock(name, W, H, F, steps, **k):
    a = load(name, F, H, W, 2); return tidy(quantise(a[..., 0], a[..., 1], steps, **k))

def fire(a):
    """Explosion: the picture cools down from frame to frame, so every frame has its own thresholds."""
    white, yellow, solid = (0.80, 0.78, 0.73, 0.66, 0.64, 9), (0.30, 0.62, 0.57, 0.53, 0.52, 0.56), (0.45, 0.45, 0.55, 0.72, 0.80, 0.50); out = []
    for f in range(6):
        g = np.clip(a[f, ..., 0], 0, 1.5) ** (1 / 2.2); m = np.maximum(a[f, ..., 1], 1e-3); g = g + 0.7 * (g - blur(g * m, 1.2) / np.maximum(blur(m, 1.2), 1e-3))
        out.append(np.where(a[f, ..., 1] > solid[f], 1 + (g > yellow[f]) + (g > white[f]), 0)); out[-1][19:] = 0       # rows 19-20 stay free
    return np.array(out)

# ---- character pictures: every 8x8 cell has one colour on black ---------------------------------
EYE = np.array([[0.2126, 0.7152, 0.0722], [0.35, -0.35, 0], [0.12, 0.12, -0.24]])                     # brightness, red-green, yellow-blue

def planet(P, colours, mask, crisp=1.5):
    """One bit per pixel, one colour per character row. The ring is solid, the ball is dithered, and a black
    line keeps them apart."""
    ball, ring, front = P[..., 0], P[..., 1], P[..., 2] > 0.35; H, W = ball.shape
    apart = front.copy()
    for d in (1, -1): apart |= np.roll(front, d, 0)
    lit = np.clip((np.clip(ball, 0, 1) ** 0.62 * 1.12 - 0.5) * crisp + 0.5, 0, 1); grain = tiled(mask, H, W)
    on = np.where(apart, False, (lit > grain)) | (np.clip((ring - 0.36) * 4 + 0.5, 0, 1) > grain)
    return on * np.repeat(np.array(colours, 'u1'), 8)[:, None]

def characters(light, colours, mask, limit, noise=0.35, crisp=1.0):
    """light: frames x height x width x RGB. Picks the colour of each cell (the same in all frames) that comes
    closest with a dither of that colour on black, then dithers with a pattern that stands still."""
    F, H, W, _ = light.shape; out = np.zeros((F, H, W), 'u1'); weight = []
    for cy in range(0, H, 8):
        for cx in range(0, W, 8):
            T = np.clip(light[:, cy:cy + 8, cx:cx + 8], 0, 1.2); best = None
            if T.max() < 0.004: continue
            for c in colours:
                C = LIN[c]; d = np.clip(T @ C / (C @ C), 0, 1)
                err = (((T - d[..., None] * C) @ EYE.T) ** 2).sum() + noise * (d * (1 - d)).sum() * (C @ EYE[0]) ** 2
                if best is None or err < best[0]: best = (err, c, d)
            d = np.clip((best[2] - 0.5) * crisp + 0.5, 0, 1) if crisp != 1 else best[2]
            on = (d > mask[cy % len(mask):cy % len(mask) + 8, cx % len(mask):cx % len(mask) + 8]) & (d > 0.06)
            if on.any(): out[:, cy:cy + 8, cx:cx + 8] = on * best[1]; weight.append((on.sum(), cy, cx))
    weight.sort(reverse=True)
    for _, cy, cx in weight[limit:]: out[:, cy:cy + 8, cx:cx + 8] = 0                   # too many characters: the faintest go
    return out, len(weight)

if __name__ == '__main__':
    less = dict(sharpen=0.4, soft=(0.012, 0.07, 0.035))
    for name, W, H, F, cols, k in (('big', 24, 42, 12, 6, {}), ('medium1', 12, 21, 12, 12, less), ('medium2', 12, 21, 8, 8, less), ('small', 12, 21, 8, 8, less)):
        p = rock(name, W, H, F, (0.20, 0.50, 0.95 if name == 'big' else 0.97), **k); save(OUT + f'rock-{name}.png', sheet(sprite_tiles(p, 12), cols))
    save(OUT + 'explosion.png', sheet(sprite_tiles(fire(load('boom', 6, 21, 12, 2)), 7), 6))
    save(OUT + 'planet.png', sheet([planet(load('planet', 40, 72, 3), [4, 10, 7, 10, 4], BAYER4)], 1, 8))
    for size in (5, 8, 11, 14):
        out, n = characters(load(f'hole{size}', 4, size * 8, size * 8, 3), [1, 7, 8, 10, 2, 9, 4, 6], BAYER8, 140, noise=0.2, crisp=1.15)
        print('hole', size, ':', n, 'characters'); save(OUT + f'hole-{size}.png', sheet(list(out), 4, 8))
