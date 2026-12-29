#!/usr/bin/env python3
"""Who does what when under the new sky (A1). Pictures are counted from the flash."""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'common')); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, sky, story
from paths import *
from c64art import pack
GEN = sky.GEN; out = sky.out; EV = story.EV
stay, rest, pose, star, glints = sky.pictures(); POSES = list(pose); num = {n: i for i, n in enumerate(POSES)}
REVEAL, SCROLL = 40, 264; ROWS_ALL = 43 + 2; GONE = SCROLL + ROWS_ALL * 16 + 16      # the credits have gone
RISE = GONE + 125; RISEN = RISE + 330; LAND = RISEN + 40; END = LAND + 420
print('credits gone', GONE, 'rise', RISE, 'land', LAND, 'end', END, 'seconds', (END + story.END) / 50)
def wing(i, shift, side, open_=False): b = [0, 1, 2, 1][(i // 2 + shift) % 4]; return num[f'{side}1o'] if open_ else num[f'{side}{b}']
def poses(path, shift, n, eat=()):
    """beating wings, looking where it flies; three pictures of turning in between"""
    vx = np.gradient(path[:, 0])[2::E][:n]; side = 'R' if vx[0] >= 0 else 'L'; names = []; hold = 0; k = 3
    while len(names) < n:
        i = len(names); ahead = vx[min(n - 1, i + 2)]
        if (ahead > .25 and side == 'L') or (ahead < -.25 and side == 'R'):
            names += [num[t] for t in (('T1', 'T1', 'T2', 'T2', 'T3', 'T3') if side == 'R' else ('T3', 'T3', 'T2', 'T2', 'T1', 'T1'))]; side = 'L' if side == 'R' else 'R'; continue
        names.append(wing(i, shift, side, any(a <= i * E < b for a, b in eat)))
    return names[:n]
def size(name, start, stop, seq, f):    # one of a row of sizes, by time
    u = (f - start) / (stop - start); return seq[int(np.clip(u * len(seq), 0, len(seq) - 1))]
UP = ['Re0', 'Re0', 'Rd0', 'Rd0', 'Rc0', 'Rc1', 'Rb0', 'Rb0', 'Ra0', 'Ra0']; DOWN = ['Ra0', 'Ra0', 'Rb0', 'Rb0', 'Rc0', 'Rc1', 'Rc0', 'Rd0', 'Rd0', 'Re0', 'Re0']
E = 8; STOP = LAND + 176; n = STOP // E    # a step of the flight takes eight pictures here, the flight is over when both are down
# first dragon: out of the light at the horizon, round the credits, then waits for the planet and lands on it
PX, PY = 160, 152                       # where they land (a sprite's place), on the bright side of the planet
A = [(0, 176, 262), (52, 176, 262), (70, 178, 232), (110, 214, 176), (150, 262, 150), (190, 246, 172), (225, 200, 184), (260, 120, 176), (300, 44, 150), (340, 40, 108), (380, 88, 80), (430, 200, 84), (480, 286, 112), (530, 290, 170), (580, 230, 204), (640, 120, 190), (690, 44, 150),
     (740, 60, 92), (790, 150, 66), (850, 262, 84), (900, 284, 140), (950, 236, 190), (GONE, 140, 180), (RISE + 10, 52, 150), (RISE + 90, 42, 110), (RISE + 180, 56, 86), (RISE + 260, 48, 100), (LAND - 10, 60, 92), (LAND + 40, 96, 78), (LAND + 90, 140, 96), (LAND + 128, PX, PY), (LAND + 170, PX, PY)]
B = [(0, 176, 262), (72, 172, 262), (92, 168, 234), (130, 128, 186), (170, 74, 160), (205, 52, 178), (240, 88, 196), (290, 196, 194), (340, 284, 160), (380, 292, 112), (430, 250, 70), (480, 140, 62), (530, 52, 92), (580, 36, 150), (640, 92, 186), (700, 214, 176), (750, 288, 130),
     (800, 270, 76), (850, 170, 90), (900, 70, 128), (950, 60, 176), (GONE, 150, 206), (RISE + 10, 238, 170), (RISE + 90, 282, 104), (RISE + 180, 268, 82), (RISE + 260, 284, 92), (LAND + 10, 276, 84), (LAND + 50, 236, 66), (LAND + 100, 196, 88), (LAND + 142, PX + 22, PY + 10), (LAND + 170, PX + 22, PY + 10)]
places, names = [], []
for d, (keys, rise, land) in enumerate(((A, 52, LAND + 128), (B, 72, LAND + 142))):
    p = spline(keys, STOP); p[:rise] = keys[0][1:]; p[land:] = keys[-1][1:]; ts = np.arange(len(p)); k = np.clip((ts - rise - 40) / 40, 0, 1) * np.clip((GONE + 60 - ts) / 60, 0, 1); low = np.where(p[:, 1] > 96, 96 + (p[:, 1] - 96) * .60, p[:, 1]); p[:, 1] = p[:, 1] * (1 - k) + low * k   # above the lines where the sky changes its colour
    w = poses(p, d, n, eat=((560, 600),) if d == 0 else ((620, 650),))
    for i in range(n):
        t = i * E
        if t < rise: w[i] = 0
        elif t < rise + 48: w[i] = num[size('', rise, rise + 48, UP, t)]
        elif t >= land + 12: w[i] = 0
        elif t >= land: w[i] = num['puff0' if t < land + 6 else 'puff1']
        elif t >= land - 80: w[i] = num[size('', land - 80, land, DOWN, t)]
        elif t >= GONE - 8 and w[i] in (num['T1'], num['T2'], num['T3']): w[i] = wing(i, d, 'L' if p[min(len(p) - 1, t + 24), 0] < p[t, 0] else 'R')   # only a few pictures stay when the planet comes
    places.append(p); names.append(w)
vis = [(places[d][i * E], POSES[names[d][i]]) for d in (0, 1) for i in range(n) if names[d][i]]; print('x', min(q[0][0] for q in vis), max(q[0][0] for q in vis), 'y', min(q[0][1] for q in vis), max(q[0][1] for q in vis))
data = flight([p[REVEAL:] for p in places], [w[REVEAL // E:] for w in names], E); z = pack(data); out('sky-flight.lz', z); print('flight', len(data), '->', len(z))
# ---- the light sinks behind the horizon ----
GREY = {13: 1}
ev = [(0, 'part', 4), (0, 'colour0', 5), (0, 'colour1', 10), (REVEAL, 'reveal', 0)]
for i in range(5): ev.append((REVEAL + 74 + i * 7, 'logo', i))
for i in range(4): ev.append((REVEAL + 150 + i * 8, 'sea', i))
ev += [(SCROLL, 'scroll', 1), (GONE - 230, 'dusk', 0), (GONE - 130, 'dusk', 1), (GONE - 110, 'dusk', 2), (GONE - 10, 'dusk', 3), (GONE, 'scroll', 0), (GONE, 'light', 0), (RISE, 'rise', 9)]
for i, v in enumerate((8, 7, 6, 5, 4, 3, 2)): ev.append((RISE + 170 + i * 22, 'rise', v))
ev += [(LAND + 128, 'boom', 1), (LAND + 142, 'boom', 1), (LAND + 150, 'dusk', 4), (LAND + 205, 'dusk', 5), (LAND + 175, 'words', 0), (LAND + 160, 'glint', 0), (LAND + 330, 'glint', 1)]
z = events([(a, EV[b], c) for a, b, c in ev]); out('sky-events.bin', z); print('events', len(z))
# ---- sparks: places on the ring and the ball
c, q = np.cos(-.27), np.sin(-.27); spots = []
for e in (2.2, 1.75, 2.45):                                                       # where no colours change: middle in lines 130-145 or 186-194
    for k in range(180):
        a = k * np.pi / 90; u, v = 52 * e * np.cos(a), 52 * e * .25 * np.sin(a); x, y = 24 + 160 + u * c - v * q, 112 + 68 - (u * q + v * c)
        if (130 <= y <= 145 or 186 <= y <= 193) and not (np.hypot(u, v) < 53 and v > 0): spots.append((int(x - 11) // 2, int(y - 11)))
spots = [spots[i] for i in np.random.default_rng(4).permutation(len(spots))[:16]]
out('glints.bin', bytes(s[0] for s in spots) + bytes(s[1] for s in spots))
# ---- colours of the zones: 16 lines each
def zone(a, b): return [b if c == '#' else a for c in '...#..#.#.##.###']
SEAS = [zone(3, 1), [1, 1, 3, 1, 1, 3, 1, 3, 1, 3, 3, 1, 3, 3, 3, 3], [1, 3, 1, 3, 3, 1, 3, 3, 14, 3, 14, 3, 14, 14, 14, 14], [1, 3, 3, 1, 3, 14, 3, 14, 14, 3, 14, 6, 14, 6, 6, 6],        # the light becomes a sea
        [3, 14, 3, 3, 14, 14, 3, 14, 6, 14, 14, 6, 14, 6, 6, 6], [14, 3, 14, 14, 3, 14, 14, 6, 14, 6, 14, 6, 6, 6, 6, 6]]                                                                  # under a darker sky
out('zones.bin', b''.join(bytes(z) for z in [zone(0, 6), zone(6, 14), zone(14, 3)] + SEAS))
# ---- stars: bands of three sprites; twelve bands follow each other ----
r = np.random.default_rng(12); band = bytearray()
for b in range(12):
    xs = (np.arange(3) * 106 + r.integers(0, 86, 3) + 28) // 2
    for x in xs: band += bytes([int(min(160, x)), star[int(r.integers(0, 2))]])
out('star-bands.bin', bytes(band))
LEFT = 149; assert sorted(set(sum((pose[f'L{i}'] for i in range(3)), ()))) == list(range(sky.REST, sky.REST + 4))
later = {p: tuple(q - sky.REST + LEFT if sky.REST <= q < sky.REST + 4 else q for q in pose[p]) for p in POSES}
t = lambda k, pose=pose: ', '.join(str(pose[p][k]) for p in POSES)
open(GEN + '/sky.inc', 'w').write(f'; made by skystory.py\nS_POSE_LEFT: .byte {t(0)}\nS_POSE_RIGHT: .byte {t(1)}\nP_POSE_LEFT: .byte {t(0, later)}\nP_POSE_RIGHT: .byte {t(1, later)}\nLEFT = {LEFT}\nS_POSES = {len(POSES)}\nREST = {sky.REST}\nSTAY = {sky.STAY}\nGLINT = {glints[0]}\nREST_COUNT = {len(rest)}\nPLANET_ROWS = {sky.ROWS}\n')
