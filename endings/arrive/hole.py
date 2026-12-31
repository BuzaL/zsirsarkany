#!/usr/bin/env python3
"""The stray black hole of the arrival, out of the same light as those of the levels (tools/render/render.c): 3 x 2 sprites with single dots, each with a colour
of its own, over an enlarged black one; three pictures of its turning.   hole.py [PICTURE]   -> gen/hole.bin, gen/hole.inc       (needs a C compiler)"""
import sys, os, subprocess, tempfile; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'common'))
from c64art import *
SIZE, PHASES, W, H = 8.45, 3, 72, 42                              # (the size that just fits)
B8 = np.array([[0]])
for _ in range(3): B8 = np.block([[4 * B8, 4 * B8 + 2], [4 * B8 + 3, 4 * B8 + 1]])
B8 = np.tile((B8 + .5) / 64, (H // 8 + 1, W // 8)); LIN = linear(PAL); Y = np.array([.2126, .7152, .0722]); EYE = np.array([Y, [.35, -.35, 0], [.12, .12, -.24]])
def light():
    with tempfile.TemporaryDirectory() as t:
        subprocess.run(['cc', '-O3', '-ffast-math', '-o', t + '/render', ROOT + '/tools/render/render.c', '-lm'], check=True); subprocess.run([t + '/render', 'hole', str(SIZE), str(PHASES), t + '/h.f', '11'], check=True)
        n = int(np.ceil(SIZE)) * 8; P = np.fromfile(t + '/h.f', np.float32).reshape(PHASES, n, n, 3)
    ys, xs = np.where(P.max((0, 3)) > .03); x, y = (xs.min() + xs.max() + 1) // 2 + W - W // 2, (ys.min() + ys.max() + 1) // 2 + H - H // 2; return np.pad(P, ((0, 0), (H, H), (W, W), (0, 0)))[:, y:y + H, x:x + W]
def ink(T):                             # the colour of one sprite, in all pictures: as tools/render/reduce.py chooses that of a character
    best = None
    for c in (7, 8, 10, 9, 1):
        C = LIN[c]; d = np.clip(T @ C / (C @ C), 0, 1); e = (((T - d[..., None] * C) @ EYE.T) ** 2).sum() + .2 * (d * (1 - d)).sum() * (C @ Y) ** 2
        if best is None or e < best[0]: best = (e, c, d)
    return best[1:]
def ball(l):                            # what the light goes round: nearer to the middle than the outermost light in that direction. 48 x 42 dots as 24 x 21
    y, x = np.mgrid[0:H, 0:W]; r, t = np.hypot(x - W / 2 + .5, y - H / 2 + .5), np.arctan2(y - H / 2 + .5, x - W / 2 + .5); n = 72; k = ((t / 2 / np.pi + .5) * n).astype(int) % n
    m = np.array([r[l & (k == i)].max() if (l & (k == i)).any() else 0 for i in range(n)]); m = np.array([np.median([m[(i + j) % n] for j in (-1, 0, 1)]) for i in range(n)]); return (r <= m[k] + .3)[:, 12:60].reshape(21, 2, 24, 2).mean((1, 3)) > .6
def hole():
    P = light(); on = np.zeros(P.shape[:3], int); inks = []
    for r in range(2):
        for c in range(3): s = np.s_[:, r * 21:r * 21 + 21, c * 24:c * 24 + 24]; k, d = ink(np.clip(P[s], 0, 1.2)); inks.append(k); on[s] = (np.clip((d - .5) * 1.2 + .5, 0, 1) > B8[:H, :W][s[1:]]) & (d > .07)
    return on, inks, ball(P.max((0, 3)) > .22)
if __name__ == '__main__':
    on, inks, black = hole(); gen = os.path.join(HERE, 'gen'); open(gen + '/hole.bin', 'wb').write(b''.join(hires(on[p][r * 21:r * 21 + 21, c * 24:c * 24 + 24]) for p in range(PHASES) for r in range(2) for c in range(3)) + hires(black.astype(int)))
    assert inks[0] == inks[3] and inks[2] == inks[5], 'sky.s changes only the colour in the middle'
    open(gen + '/hole.inc', 'w').write(f'; made by hole.py\nHOLE_LEFT = {inks[0]}\nHOLE_MID = {inks[1]}\nHOLE_RIGHT = {inks[2]}\nHOLE_LOW = {inks[4]}                       ; the lower one in the middle\nHOLE_PHASES = {PHASES}\n')
    if len(sys.argv) > 1:
        a = np.full((PHASES, H, W), 6)
        for p in range(PHASES): a[p, :, 12:60][np.kron(black, np.ones((2, 2), bool))] = 0; a[p][on[p] > 0] = np.kron(np.array(inks).reshape(2, 3), np.ones((21, 24), int))[on[p] > 0]
        Image.fromarray(PAL[np.hstack(a)]).resize((W * PHASES * 5, H * 5), 0).save(sys.argv[1])
