#!/usr/bin/env python3
"""Who does what when in A2: the stray black hole of the arrival spits the parents out over a desert; there two small dragons freeze beside a dying star; they bring grease, drop by drop it burns again; awards. 50 pictures are a second."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'common')); sys.path.insert(0, HERE)
from c64art import *
from paths import *
import sprites2
GEN = HERE + '/gen'; out = lambda n, b: open(f'{GEN}/{n}', 'wb').write(bytes(b))
EV = {n: i for i, n in enumerate('nothing part boom sound colour0 colour1 flare drop stars still throw medal over fade stray ink settle'.split())}
pics, pose, names = sprites2.pictures(); SMALL_FIRST = (0x5280 - 0x4000) // 64; small = eval(open(HERE + '/../arrive/gen/handover.txt').read()); pose.update({q: tuple(0 if k is None else SMALL_FIRST + k - 19 for k in v) for q, v in small.items()}); POSES = list(pose); num = {n: i for i, n in enumerate(POSES)}; E = 4
# ---- the music: the menu's tune, and when the star flares up the victory: two bars of shouting, then a march of 12 bars
MENU_BAR, WIN_BAR = 83.6, 88.6                  # pictures (as the player has them)
FLARE = round(12 * MENU_BAR); beat = lambda bar: round(FLARE + WIN_BAR * bar)   # bars of the victory
RISE, RISEN = 4, 250                            # the ground comes into the picture
HOLE, BURP = RISEN + 8, round(4 * MENU_BAR); LEAVES, SETTLED = BURP + 22, BURP + 96     # the hole comes, spits both of them out on the first beat of a bar, leaves
HIT = 22; MEDAL = [beat(b) - HIT for b in (4, 6, 8)]; CADENCE = beat(14); END = (CADENCE + 76) // 4 * 4       # the march comes home to D there, and it is over: the farewell begins in D minor; a medal arrives with the first beat of a bar
FALL = 32; DROPS = [round(MENU_BAR * (6.5 + .5 * i)) for i in range(12)]; assert DROPS[-1] == FLARE   # every second beat a drop reaches the star, with the last one it flares up
# ---- the hole: it comes from the right, feels sick, and that was it; then it stays where the picture has one (place.py), as far away as that is
SETTLE = 272, 124
H = spline([(0, 344, 66), (22, 300, 84), (44, 236, 62), (60, 192, 82), (BURP - HOLE, 194, 83), (LEAVES - HOLE, 194, 82), (LEAVES - HOLE + 16, 214, 66), (LEAVES - HOLE + 38, 262, 74), (LEAVES - HOLE + 58, 280, 108), (SETTLED - HOLE - 6, *SETTLE), (SETTLED - HOLE + 1, *SETTLE)], SETTLED - HOLE + 2)
for s in (BURP - 14, BURP): k = np.arange(len(H)) - (s - HOLE); H[:, 1] += np.where((k >= 0) & (k < 28), 7 * np.sin(k / 28 * 2 * np.pi) * np.exp(-k / 20), 0)
H[:, 1] += 2 * np.sin(np.arange(len(H)) / 11) * np.clip((SETTLED - HOLE - 10 - np.arange(len(H))) / 20, 0, 1)
hx, hy = np.clip(np.round(H[::2, 0] / 2), 0, 172).astype(int), np.round(H[::2, 1]).astype(int)
for i, y in enumerate(hy):              # its rows must not change where the chip fetches a row of the picture, nor where the letters end (stray.s)
    hy[i] = min((v for v in range(52, 140) if v % 8 not in (1, 6) and not 98 <= v <= 101), key=lambda v: (abs(v - H[i * 2, 1]), v))
assert hy.min() > 54 and len(hx) < 256; out('stray-x.bin', hx.tolist()); out('stray-y.bin', hy.tolist()); print('hole', len(hx), 'x', hx.min() * 2, hx.max() * 2, 'y', hy.min(), hy.max())
cx, cy = H[BURP - HOLE] + (36, 21)
# ---- the parents: out of it, one at the top, one at the bottom (nothing leaves a hole elsewhere), tumbling and larger and larger; both shake themselves. Then round and
# round over the star, one on each side. Places of the first sprite; OUT: of their middle, seen from the hole's
n = FLARE // E + 1; N = n * E + 1; w = 2 * np.pi / (4 * 41.8)
def around(d, t): a = w * (t - DROPS[0] + FALL) + np.pi * d; return 160 - 104 * np.cos(a), 82 + 22 * np.sin(2 * a) - 6 * d
OUT = [[(0, 0, -6), (8, -8, -32), (20, -22, -44), (40, -42, -40), (62, -62, -30), (84, -76, -28)], [(0, 0, 8), (8, -4, 34), (20, -14, 54), (40, -24, 57), (62, -28, 48), (84, -22, 40)]]
GROW = ['Re0', 'Rd0', 'Rc1', 'Rc0', 'Rb1', 'Rb0', 'Ra1', 'Ra0', 'T1', 'T2', 'T3']
SPIT = [GROW + ['L1', 'T3', 'T2', 'T1', 'R1', 'T1', 'T2', 'T3', 'L1', 'L1o', 'L1o'], GROW + ['L1', 'T3', 'T2', 'T1', 'R1', 'T1', 'T2', 'T2', 'T1', 'R1o', 'R1o']]
AWAY = [(56, 128), (254, 128)]                  # there they are in the picture that comes
def wing(i, shift, side, o): return num[f'{side}{[0, 1, 2, 1][(i // 2 + shift) % 4]}' + ('o' if o else '')]
places, seq = [], []
for d in range(2):
    keys = [(BURP + t, cx + x - 24, cy + y - 10) for t, x, y in OUT[d]] + [(t, *around(d, t)) for t in range(DROPS[0] - 60, FLARE - 50, 20)] + [(FLARE - 6, *AWAY[d]), (N, *AWAY[d])]; p = spline([(0, *keys[0][1:])] + keys, N); p[:BURP] = keys[0][1:]; look, side, turn = [], 'LR'[d], []; vx = np.gradient(p[:, 0]); throws = [t - FALL for t in DROPS[d::2]]
    for i in range(n):
        t = i * E; b = i - BURP // E - 1
        if b < len(SPIT[d]): look.append(num[SPIT[d][b]] if b >= 0 else 0); continue
        v = vx[min(N - 1, t + 10)]; new = 'R' if v > .25 else 'L' if v < -.25 else side
        if new != side and not turn: turn = ['T1', 'T1', 'T2', 'T2', 'T3', 'T3'][::1 if side == 'R' else -1]; side = new
        o = any(-10 <= t - h <= 12 for h in throws); look.append(0 if t >= FLARE else num[turn.pop(0)] if turn else wing(i, d, side, o))
    q = p.copy()
    for i in range(n): q[i * E:(i + 1) * E, 0] += 12 * (look[i] > 0 and pose[POSES[look[i]]][1] == 0)       # (a small one has only one sprite)
    places.append(q); seq.append(look)
f = flight(places, seq, E); out('flight.bin', f); print('flight', len(f), 'x', [round(float(v)) for p in places for v in (p[:, 0].min(), p[:, 0].max())])
# ---- how far down the ground still is, soft at both ends
def way(dots, frames):                  # steps of 1/128 dot per picture; the program stops exactly at 0
    u = np.arange(frames + 1) / frames; k = np.where(u < .3, u * u / .6, u - .15); k = k / k[-1]; m = u > .55; e = (u - .55) / .45; k2 = k.copy(); a = np.interp(.55, u, k); k2[m] = a + (1 - a) * (1 - (1 - e[m]) ** 1.8); k = np.maximum.accumulate(k2)
    s = np.diff(np.round(k * dots * 128)).astype(int); assert s.max() < 255, s.max(); return bytes(int(v) for v in s) + bytes([255])
out('drop.bin', way(178, RISEN - RISE))
ev = [(0, 'part', 0), (FLARE, 'part', 1), (0, 'colour0', 5), (0, 'colour1', 10), (0, 'stars', 1), (RISE, 'drop', 1), (RISEN - 90, 'stars', 2), (RISEN - 60, 'stars', 3), (RISEN - 30, 'stars', 0), (RISEN + 6, 'still', 0), (FLARE, 'flare', 0), (FLARE, 'boom', 4), (CADENCE + 10, 'fade', 0), (MEDAL[-1] + HIT + 40, 'over', 1), (END, 'over', 0)]
ev += [(HOLE, 'stray', 0), (HOLE + 12, 'sound', 7), (BURP - 14, 'ink', 10), (BURP - 9, 'ink', 0), (BURP, 'boom', 12), (BURP, 'ink', 1), (BURP + 6, 'ink', 7), (BURP + 14, 'ink', 0), (BURP + 30, 'sound', 10), (SETTLED - 5, 'ink', 9), (SETTLED, 'settle', 0)]
ev += [(t - FALL, 'throw', i % 2) for i, t in enumerate(DROPS)] + [(t - FALL, 'sound', 10) for t in DROPS] + [(m, 'medal', i) for i, m in enumerate(MEDAL)] + [(m + HIT, 'sound', 13) for m in MEDAL]
out('events.bin', events([(a, EV[b], c) for a, b, c in ev]))
# ---- a drop's way: how much higher than the straight line; the numbers count up, slower and slower
hump = [round(4 * 26 * (i / FALL) * (1 - i / FALL)) for i in range(FALL + 1)]
COUNT = 40; count = [min(255, round(256 * (1 - (1 - (i + 1) / COUNT) ** 2.2))) for i in range(COUNT)]    # 256ths of the number
# ---- the lines of the script on which the stars get their new places, for every height of the bands
LANE, KERNEL = 47, 45; free = lambda l: l + 1 if l % 5 == LANE % 5 else l; lines = np.zeros((72, 48), np.uint8)
def later(l, n=4):
    r = [l]
    for i in range(n - 1): r.append(free(r[-1] + 1))
    return r
for v in range(48):
    for b in range(4):
        n = b * 9; l = 0
        for first, many in ((8 + v + b * 48 + 18, 4), (8 + v + b * 48 + 33, 5)):
            l = free(max(first, KERNEL + 2, l))
            for i in range(many): lines[n, v] = min(l, 255); n += 1; l = free(l + 1)
        # once more, not 8 lines from the first ones: the places from the top, then those from the left; they must be there before the next band begins
        for at, m, to, end in ((b * 9, 4, 36 + b * 4, 0), (b * 9 + 4, 5, 52 + b * 5, 8 + v + b * 48 + 48)):
            l = free(int(lines[at + m - 1, v]) + 1)
            while any((l2 - int(lines[at + i, v])) % 8 == 0 for i, l2 in enumerate(later(l, m))): l = free(l + 1)
            for i, l2 in enumerate(later(l, m)): lines[to + i, v] = min(l2, 255)
            assert lines[to + m - 1, v] <= (end or lines[b * 9 + 4, v]) or v < 30 and not end or l2 < KERNEL + 20, (v, b, lines[to + m - 1, v], end)
    assert len(set(lines[:36, v])) == 36, v
out('starlines.bin', lines.tobytes())
t = lambda k: ', '.join(str(pose[p][k]) for p in POSES); row = lambda l: ', '.join(map(str, l))
open(GEN + '/story.inc', 'w').write(f'; made by story2.py\n.segment "DATA"\nPOSE_LEFT: .byte {t(0)}\nPOSE_RIGHT: .byte {t(1)}\nCOUNTS: .byte {row(count)}\nHUMP: .byte {row(hump)}\nCOUNT_LEN = {COUNT}\nPOSES = {len(POSES)}\nHIT = {HIT}\nFALL = {FALL}\n' + '\n'.join(f'{k} = {v}' for k, v in names.items()) + '\n')
print('drops', DROPS, 'medals', MEDAL, 'end', END)
# ---- the hole again: its colours, and the cells of the picture's own one, from row 9, column 30 on
import re; h = dict(re.findall(r'^HOLE_(\w+) = (\d+)', open(HERE + '/../arrive/gen/hole.inc').read(), re.M)); g = lambda n: np.fromfile(f'{GEN}/sand/first-{n}.bin', np.uint8).reshape(16, 40, -1); dots = g('dots').any(2)
cells = [r * 40 + c for r in range(7) for c in range(10) if dots[r, 30 + c] and (r < 5 or 3 <= c <= 5 or r == 5)]
open(GEN + '/stray.inc', 'w').write('; made by story2.py\n' + '\n'.join(f'STRAY_{k} = {h[k]}' for k in ('LEFT', 'MID', 'RIGHT', 'LOW', 'PHASES')) + f"\nSMALL_FIRST = {SMALL_FIRST}\nSTRAY_SPRITES = {os.path.getsize(HERE + '/../arrive/gen/handover.bin') // 64}\nSETTLE_CELLS = {len(cells)}\n.define SETTLE_LIST {', '.join(map(str, cells))}\n"); print('cells', len(cells))
