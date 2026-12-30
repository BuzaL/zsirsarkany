#!/usr/bin/env python3
"""Who does what when in A1: the way through the tunnel, the flight of the dragons, colours of the rings, events. 50 pictures are a second."""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'common')); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, sprites
from paths import *
GEN = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen'); out = lambda n, b: open(f'{GEN}/{n}', 'wb').write(bytes(b))
EV = {n: i for i, n in enumerate('nothing part boom sound speed paper colour0 colour1 spark light reveal logo sea scroll dusk rise words glint over fade home'.split())}

# ---- the tunnel ------------------------------------------------------------------------------
END = 689                               # the flash: twelve bars of the tune
FULL = 132                              # full speed from here on
t = np.arange(END + 64)
sx = 206 + 34 * np.sin(t / 61 + .5) + 8 * np.sin(t / 23); sy = 100 + 20 * np.sin(t / 47 + 2) + 7 * np.sin(t / 19)
calm = np.clip((t - 560) / 90, 0, 1); calm = calm * calm * (3 - 2 * calm); sx = sx * (1 - calm) + 200 * calm; sy = sy * (1 - calm) + 100 * calm
S, T = np.clip(248 - sx, 0, 96), np.clip(128 - sy, 0, 56)
(s0, ds), (t0, dt) = steps(S), steps(T); assert max(map(abs, ds + dt)) < 8
out('tunnel-way.bin', bytes([s0 & 255, s0 >> 8, t0 & 255, t0 >> 8]) + bytes((a & 15) << 4 | (b & 15) for a, b in zip(ds, dt)))   # one byte for four pictures
# rings, by number: the first 14 are there at the start (dark); one is born every six phases
FIRE, COLD = [0, 1, 2, 1], [3, 4, 5, 4]; born = lambda f: 13 + (min(f, FULL) // 2 + max(0, f - FULL)) / 6
rings = []
for n in range(144):
    s = FIRE[n % 4]
    if n < 14: s = 7
    elif n >= born(500): s = COLD[n % 4]
    elif n >= born(420): s = COLD[n % 4] if n % 2 else FIRE[n % 4]
    elif n >= born(330): s = 3 if n % 5 == 0 else FIRE[n % 4]
    if n in (14, 15) or int(born(330)) - 1 <= n <= int(born(330)) or int(born(500)) - 1 <= n <= int(born(500)): s = 6
    if n >= born(618): s = 8
    rings.append(s)
out('rings.bin', bytes(rings).ljust(256, b'\x08'))
# streaks of light: 16 ways, 20 steps, halves of a dot
r = 13 * 1.225 ** np.arange(16); way = (np.arange(16) + .5 * 0) * np.pi / 8
out('streaks.bin', b''.join(bytes(int(np.clip(round(v), -127, 127)) & 255 for v in np.cos(way) * k / 2) for k in r))

pics, pose, streak = sprites.tunnel(); POSES = ['none'] + list(pose); num = {n: i for i, n in enumerate(POSES)}
table = lambda k: ', '.join(str(([0, 0] if n == 'none' else pose[n])[k]) for n in POSES)
def wings(n, shift, fast=2, mouth=()):  # beating wings, one entry per four pictures
    beat = [0, 1, 2, 1]; return [num[f'R{beat[(i // fast + shift) % 4]}' + ('o' if any(a <= i * 4 < b for a, b in mouth) else '')] for i in range(n)]
N = END + 40; px, py = 24 + sx, 50 + sy
def dragon(keys, lag, phase):           # keys: picture, x, y away from the middle of the tunnel, how much it follows it
    k = spline(keys, N); f = np.arange(N); at = np.clip(f - lag, 0, len(px) - 1)
    return np.stack([k[:, 0] + 3 * np.sin(f / 13 + phase) * (f < 560), k[:, 1] + (py[at] - 150) * .8 + 150 + 4 * np.sin(f / 9 + phase) * (f < 560)], 1)
ax, ay = px[END], py[END]
one = dragon([(0, -60, -12), (60, -56, -12), (120, 60, -8), (200, 112, -26), (300, 74, -34), (390, 130, 6), (470, 96, 26), (560, 60, -30), (610, 92, -26), (END + 40, 200, -4)], 12, 0)
two = dragon([(0, -60, 30), (110, -56, 34), (190, 44, 38), (280, 40, 14), (360, 58, 44), (440, 50, -12), (520, 34, 34), (575, 26, 32), (625, 80, 26), (END + 40, 200, 2)], 20, 2)
def shrink(path, start, stop):          # into the light: smaller and smaller, straight to the middle
    p = path.copy(); names = []
    for f in range(start, N): u = min(1, (f - start) / (stop - start)); w = u * u * (3 - 2 * u); p[f] = path[start] * (1 - w) + np.array([ax - 12 - 12 * (u < .35), ay - 10]) * w + (path[f] - path[start]) * (1 - w) * .2
    for i in range(N // 4):
        u = (i * 4 - start) / (stop - start)
        if u >= 1: names.append('none')
        elif u > .25: names.append('R' + 'abcde'[min(4, int((u - .25) / .75 * 5))] + str(i // 2 % 2))
        else: names.append(None)
    return p, names
one, n1 = shrink(one, 588, 664); two, n2 = shrink(two, 604, 680)
P1, P2 = wings(N // 4, 0, mouth=[(140, 176), (330, 372)]), wings(N // 4, 1, mouth=[(210, 240), (336, 380)])
P1 = [num[a] if a else b for a, b in zip(n1, P1)]; P2 = [num[a] if a else b for a, b in zip(n2, P2)]
out('tunnel-flight.bin', flight([one, two], [P1, P2]))
ev = [(0, 'part', 0), (0, 'speed', 0), (0, 'spark', 7), (470, 'spark', 3), (0, 'colour0', 5), (0, 'colour1', 10), (FULL, 'speed', 1), (330, 'boom', 2), (500, 'boom', 4), (590, 'sound', 7), (606, 'sound', 8)]
for i, c in enumerate([11, 12, 15, 1]): ev.append((END - 16 + i * 4, 'paper', c))
ev += [(END - 6, 'boom', 8), (END, 'light', 0)]
out('tunnel-events.bin', events([(a, EV[b], c) for a, b, c in ev]))
open(f'{GEN}/tunnel.inc', 'w').write(f'; made by story.py\nT_POSE_LEFT: .byte {table(0)}\nT_POSE_RIGHT: .byte {table(1)}\nSTREAK = {streak}\nT_POSES = {len(POSES)}\n' + '\n'.join(f'EV_{k.upper()} = {v}' for k, v in EV.items()) + f'\nT_END = {END}\n')
# where the rings are in each phase: 15 places where a ring's colour begins, 14 places that say which colour it is
lim = lambda v, m: int(min(m, max(0, v))); starts = [[0] + [lim(-(-(48 * r + 8 * p - 7) // 6), 96) for r in range(0, 13)] + [96] for p in range(6)]
mids = [[lim((48 * r + 8 * p + 22) // 6, 95) for r in range(-1, 14)] for p in range(6)]
out('ringplaces.bin', b''.join(bytes(a).ljust(16, b'\x60') for a in starts) + b''.join(bytes(a).ljust(16, b'\x5f') for a in mids))
for n in ('tunnel-way.bin', 'tunnel-flight.bin', 'tunnel-events.bin', 'streaks.bin'): print(n, os.path.getsize(f'{GEN}/{n}'))
