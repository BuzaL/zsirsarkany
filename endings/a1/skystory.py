#!/usr/bin/env python3
"""Who does what when under the sky. Pictures are counted from the flash.
skystory.py: the farewell (name of the game, credits, the planet; ../bye); skystory.py look: the end of the tunnel film: other stars, and nobody knows where"""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'common')); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, sky, story
from paths import *
GEN = sky.GEN; out = sky.out; EV = story.EV
new, pose, star, glints = sky.pictures(); POSES = list(pose); num = {n: i for i, n in enumerate(POSES)}
LOOK = 'look' in sys.argv; NAME = 'look' if LOOK else 'sky'; REVEAL, SCROLL = 48, 264; ROWS_ALL = 43 + 2; GONE = SCROLL + ROWS_ALL * 16 + 16      # the credits have gone
RISE = GONE + 72; TAIL = (10, 8, 6, 5, 4, 3); FAST = ((255 - 112) * 16 - 14 * sum(TAIL) + 20) // 12; RISEN = RISE + FAST + 14 * len(TAIL); LAND = RISEN + 30; END = LAND + 420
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
if LOOK: LAND, END = 10 ** 6, 560
E = 8; STOP = END if LOOK else LAND + 176; n = STOP // E    # a step of the flight takes eight pictures here, the flight is over when both are down
# first dragon: out of the light at the horizon, round the credits, then waits for the planet and lands on it
PX, PY = 160, 152                       # where they land (a sprite's place), on the bright side of the planet
A = [(0, 176, 262), (52, 176, 262), (70, 178, 232), (110, 214, 176), (150, 262, 150), (190, 246, 172), (225, 200, 184), (260, 120, 176), (300, 44, 150), (340, 40, 108), (380, 88, 80), (430, 200, 84), (480, 286, 112), (530, 290, 170), (580, 230, 204), (640, 120, 190), (690, 44, 150),
     (740, 60, 92), (790, 150, 66), (850, 262, 84), (900, 284, 140), (950, 236, 190), (GONE, 140, 180), (RISE + 10, 52, 150), (RISE + 90, 42, 110), (RISE + 160, 56, 86), (RISE + 215, 48, 100), (LAND - 10, 60, 92), (LAND + 40, 96, 78), (LAND + 90, 140, 96), (LAND + 128, PX, PY), (LAND + 170, PX, PY)]
B = [(0, 176, 262), (72, 172, 262), (92, 168, 234), (130, 128, 186), (170, 74, 160), (205, 52, 178), (240, 88, 196), (290, 196, 194), (340, 284, 160), (380, 292, 112), (430, 250, 70), (480, 140, 62), (530, 52, 92), (580, 36, 150), (640, 92, 186), (700, 214, 176), (750, 288, 130),
     (800, 270, 76), (850, 170, 90), (900, 70, 128), (950, 60, 176), (GONE, 150, 206), (RISE + 10, 238, 170), (RISE + 90, 282, 104), (RISE + 160, 268, 82), (RISE + 215, 284, 92), (LAND + 10, 276, 84), (LAND + 50, 236, 66), (LAND + 100, 196, 88), (LAND + 142, PX + 22, PY + 10), (LAND + 170, PX + 22, PY + 10)]
if LOOK:                                # they come out of the light, stop, look around, and fly on
    A = [(0, 176, 262), (52, 176, 262), (70, 174, 232), (110, 150, 172), (160, 112, 132), (205, 104, 116), (380, 104, 116), (400, 114, 114), (440, 200, 98), (490, 350, 76), (STOP, 420, 70)]
    B = [(0, 176, 262), (72, 172, 262), (92, 178, 234), (130, 212, 186), (180, 226, 138), (215, 216, 118), (392, 216, 118), (412, 228, 116), (450, 310, 104), (490, 400, 92), (STOP, 420, 90)]
    GAZE = [[(208, 'T1'), (216, 'T2'), (256, 'T3'), (264, 'L'), (304, 'T3'), (312, 'T2'), (352, 'T1'), (360, 'R')], [(176, 'L'), (232, 'T3'), (240, 'T2'), (280, 'T1'), (288, 'R'), (328, 'T1'), (336, 'T2'), (368, 'T1'), (376, 'R')]]
places, names = [], []
for d, (keys, rise, land) in enumerate(((A, 52, LAND + 128), (B, 72, LAND + 142))):
    p = spline(keys, STOP); p[:rise] = keys[0][1:]; p[land:] = keys[-1][1:]; ts = np.arange(len(p)); k = np.clip((ts - rise - 40) / 40, 0, 1) * np.clip((GONE + 60 - ts) / 60, 0, 1) * (not LOOK); low = np.where(p[:, 1] > 96, 96 + (p[:, 1] - 96) * .60, p[:, 1]); p[:, 1] = p[:, 1] * (1 - k) + low * k   # above the lines where the sky changes its colour
    w = poses(p, d, n, eat=() if LOOK else ((560, 600),) if d == 0 else ((620, 650),))
    if LOOK:
        for i in range(n):
            g = [q for t, q in GAZE[d] if t <= i * E]; w[i] = wing(i, d, 'R' if not g else g[-1]) if not g or len(g[-1]) == 1 else num[g[-1]]
            if p[i * E, 0] > 340: w[i] = 0
    for i in range(n):
        t = i * E
        if t < rise: w[i] = 0
        elif t < rise + 48: w[i] = num[size('', rise, rise + 48, UP, t)]
        elif t >= land + 12: w[i] = 0
        elif t >= land: w[i] = num['puff0' if t < land + 6 else 'puff1']
        elif t >= land - 80: w[i] = num[size('', land - 80, land, DOWN, t)]
        elif not LOOK and t >= GONE - 8 and w[i] in (num['T1'], num['T2'], num['T3']): w[i] = wing(i, d, 'L' if p[min(len(p) - 1, t + 24), 0] < p[t, 0] else 'R')   # only a few pictures stay when the planet comes
    places.append(p); names.append(w)
vis = [(places[d][i * E], POSES[names[d][i]]) for d in (0, 1) for i in range(n) if names[d][i]]; print('x', min(q[0][0] for q in vis), max(q[0][0] for q in vis), 'y', min(q[0][1] for q in vis), max(q[0][1] for q in vis))
data = flight([p[REVEAL:] for p in places], [w[REVEAL // E:] for w in names], E); (out('look-sprites.bin', b''.join(new)), out('look-flight.bin', data)) if LOOK else (out('sky-flight.bin', data), out('sky-sprites.bin', b''.join(new)))
# ---- the light sinks behind the horizon ----
GREY = {13: 1}
ev = [(0, 'colour0', 5), (0, 'colour1', 10), (REVEAL, 'reveal', 0)]                         # (the tune has begun with the light already, a1.s: dawn; twice would be a jump back)
for i in range(5): ev.append((REVEAL + 74 + i * 7, 'logo', i))
for i in range(4): ev.append((REVEAL + 150 + i * 8, 'sea', i))
ev += [(SCROLL, 'scroll', 1), (GONE - 230, 'dusk', 0), (GONE - 130, 'dusk', 1), (GONE - 110, 'dusk', 2), (GONE - 10, 'dusk', 3), (GONE, 'scroll', 0), (GONE, 'light', 0), (RISE, 'rise', 12)]
for i, v in enumerate(TAIL): ev.append((RISE + FAST + i * 14, 'rise', v))
ev += [(LAND + 128, 'boom', 1), (LAND + 142, 'boom', 1), (LAND + 150, 'dusk', 4), (LAND + 205, 'dusk', 5), (LAND + 160, 'glint', 0), (LAND + 178, 'home', 14), (LAND + 184, 'home', 3), (LAND + 190, 'home', 1), (LAND + 196, 'home', 7), (LAND + 290, 'words', 0), (LAND + 330, 'glint', 1), (LAND + 555, 'fade', 0), (LAND + 620, 'over', 0)]
if LOOK:                                # "logo": 0 the stars begin to twinkle (not before the dragons have left the edges of the sky's colours: with both there is no time for these), 1 and 2 the question marks come and go
    ev = [(0, 'part', 1), (0, 'colour0', 5), (0, 'colour1', 10), (REVEAL, 'reveal', 0), (REVEAL + 20, 'light', 0), (REVEAL + 120, 'logo', 0)] + [(REVEAL + 100 + i * 8, 'sea', i) for i in range(4)]
    ev += [(248, 'dusk', 1), (268, 'dusk', 2), (228, 'logo', 1), (228, 'sound', 7), (356, 'logo', 2), (364, 'words', 0), (END - 62, 'fade', 0), (END, 'over', 0)]
    ev += [(150, 'rise', 11), (170, 'rise', 8), (188, 'rise', 5), (204, 'rise', 3), (220, 'rise', 0)]       # the stars slow down and stop as the dragons do (sky.s: star_go)
z = events([(a, EV[b], c) for a, b, c in ev]); out(NAME + '-events.bin', z); print('events', len(z))
# ---- sparks: places on the ring and the ball
c, q = np.cos(sky.ROLL), np.sin(sky.ROLL); spots = []
for e in (2.1, 1.7, 2.28):                                                       # where no colours change: middle in lines 130-145 or 186-194
    for k in range(180):
        a = k * np.pi / 90; u, v = 49 * e * np.cos(a), 49 * e * sky.OPEN * np.sin(a); x, y = 24 + 160 + u * c - v * q, 112 + 68 - (u * q + v * c)
        if (130 <= y <= 145 or 186 <= y <= 193) and not (np.hypot(u, v) < 50 and v > 0): spots.append((int(x - 11) // 2, int(y - 11)))
spots = [spots[i] for i in np.random.default_rng(4).permutation(len(spots))[:16]]
if not LOOK:                            # the tunnel's sprites, but only those that are needed here
    old = open(GEN + '/tunnel-sprites.bin', 'rb').read(); need = {v - sky.OLD for p in pose.values() for v in p} | {v - sky.OLD for v in star}; out('sky-old.bin', b''.join(old[i * 64:i * 64 + 64] if i in need else b'\xff' + bytes(62) + b'\xff' for i in range(26)))    # ($ff: tools/film.js leaves out long rows of zeros, also those that a sprite ends with)
LOOK or out('glints.bin', bytes(s[0] for s in spots) + bytes(s[1] for s in spots))
# ---- colours of the zones: 16 lines each
def zone(a, b): return [b if c == '#' else a for c in '...#..#.#.##.###']
SEAS = [zone(3, 1), [1, 1, 3, 1, 1, 3, 1, 3, 1, 3, 3, 1, 3, 3, 3, 3], [1, 3, 1, 3, 3, 1, 3, 3, 14, 3, 14, 3, 14, 14, 14, 14], [1, 3, 3, 1, 3, 14, 3, 14, 14, 3, 14, 6, 14, 6, 6, 6],        # the light becomes a sea
        [3, 14, 3, 3, 14, 14, 3, 14, 6, 14, 14, 6, 14, 6, 6, 6], [14, 3, 14, 14, 3, 14, 14, 6, 14, 6, 14, 6, 6, 6, 6, 6]]                                                                  # under a darker sky
COLOUR = {6: 4, 14: 10, 3: 7} if LOOK else {}
out('look-zones.bin' if LOOK else 'zones.bin', b''.join(bytes(COLOUR.get(v, v) for v in z) for z in [zone(0, 6), zone(6, 14), zone(14, 3)] + SEAS))
# ---- stars: bands of three sprites; twelve bands follow each other ----
r = np.random.default_rng(12); band = bytearray()
for b in range(12):
    xs = (np.arange(3) * 106 + r.integers(0, 86, 3) + 28) // 2
    if b == 7 and not LOOK: xs = [14, 28, 156]                                    # this one stops right above the last line: a star over a letter would look like an accent
    for x in xs: band += bytes([int(min(160, x)), star[int(r.integers(0, 2))]])
LOOK or out('star-bands.bin', bytes(band))
t = lambda k: ', '.join(str(pose[p][k]) for p in POSES)
LOOK or open(GEN + '/sky.inc', 'w').write(f'; made by skystory.py\nS_POSE_LEFT: .byte {t(0)}\nS_POSE_RIGHT: .byte {t(1)}\nS_POSES = {len(POSES)}\nOLD_SPRITES = {sky.OLD}\nNEW_SPRITES = {sky.NEW}\nNEW_COUNT = {len(new)}\nGLINT = {glints[0]}\nPLANET_ROWS = {sky.ROWS}\n')
