#!/usr/bin/env python3
"""Who does what when in A2: two small dragons freeze beside a dying star; their parents bring grease, drop by drop it burns again; medals. 50 pictures are a second."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'common')); sys.path.insert(0, HERE)
from c64art import *
from paths import *
import sprites2
GEN = HERE + '/gen'; out = lambda n, b: open(f'{GEN}/{n}', 'wb').write(bytes(b))
EV = {n: i for i, n in enumerate('nothing part boom sound colour0 colour1 flare drop stars still throw medal line floor over'.split())}
pics, pose, names = sprites2.pictures(); POSES = list(pose); num = {n: i for i, n in enumerate(POSES)}; E = 4
# ---- the music: the menu's tune, and when the star flares up the victory: two bars of shouting, then a march of 12 bars
MENU_BAR, WIN_BAR = 83.6, 88.6                  # pictures (as the player has them)
FLARE = round(11 * MENU_BAR); beat = lambda bar: round(FLARE + WIN_BAR * bar)   # bars of the victory
RISE, RISEN = 60, 360                           # the ground comes into the picture
HIT = 22; MEDAL = [beat(b) - HIT for b in (5, 7, 9)]; LAST = beat(10.5); END = beat(14) // 4 * 4       # a medal arrives with the first beat of a bar
FALL = 32; DROPS = [round(MENU_BAR * (5.5 + .5 * i)) for i in range(12)]; assert DROPS[-1] == FLARE   # every second beat a drop reaches the star, with the last one it flares up
# ---- the parents: out of the dark, then round and round over the star, one on each side
n = FLARE // E + 1; N = n * E + 1; w = 2 * np.pi / (4 * 41.8)
def around(d, t): a = w * (t - DROPS[0] + FALL) + np.pi * d; return 160 - 104 * np.cos(a), 82 + 22 * np.sin(2 * a) - 6 * d
START = [[(0, -60, 88), (70, 60, 96), (140, 96, 74), (210, 120, 104), (290, 236, 96)], [(0, -60, 150), (50, -58, 150), (120, 34, 138), (190, 62, 126), (260, 40, 112), (320, 70, 92)]]
AWAY = [(56, 128), (254, 128)]                  # there they are in the picture that comes
def wing(i, shift, side, o): return num[f'{side}{[0, 1, 2, 1][(i // 2 + shift) % 4]}' + ('o' if o else '')]
places, seq = [], []
for d in range(2):
    keys = START[d] + [(t, *around(d, t)) for t in range(400, FLARE - 50, 20)] + [(FLARE - 6, *AWAY[d]), (N, *AWAY[d])]; p = spline(keys, N); p[:50 if d else 0] = keys[0][1:]; look, side, turn = [], 'R', []; vx = np.gradient(p[:, 0]); throws = [t - FALL for t in DROPS[d::2]]
    for i in range(n):
        t = i * E; v = vx[min(N - 1, t + 10)]; new = 'R' if v > .25 else 'L' if v < -.25 else side
        if new != side and not turn: turn = ['T1', 'T1', 'T2', 'T2', 'T3', 'T3'][::1 if side == 'R' else -1]; side = new
        o = any(-10 <= t - h <= 12 for h in throws); look.append(0 if t >= FLARE else num[turn.pop(0)] if turn else wing(i, d, side, o))
    places.append(p); seq.append(look)
f = flight(places, seq, E); out('flight.bin', f); print('flight', len(f), 'x', [round(float(v)) for p in places for v in (p[:, 0].min(), p[:, 0].max())])
# ---- how far down the ground still is, soft at both ends
def way(dots, frames):                  # steps of 1/128 dot per picture; the program stops exactly at 0
    u = np.arange(frames + 1) / frames; k = np.where(u < .3, u * u / .6, u - .15); k = k / k[-1]; m = u > .55; e = (u - .55) / .45; k2 = k.copy(); a = np.interp(.55, u, k); k2[m] = a + (1 - a) * (1 - (1 - e[m]) ** 1.8); k = np.maximum.accumulate(k2)
    s = np.diff(np.round(k * dots * 128)).astype(int); assert s.max() < 255, s.max(); return bytes(int(v) for v in s) + bytes([255])
out('drop.bin', way(178, RISEN - RISE))
ev = [(0, 'part', 0), (FLARE, 'part', 1), (0, 'colour0', 5), (0, 'colour1', 10), (0, 'stars', 1), (RISE, 'drop', 1), (RISEN - 90, 'stars', 2), (RISEN - 60, 'stars', 3), (RISEN - 30, 'stars', 0), (RISEN + 6, 'still', 0), (FLARE, 'flare', 0), (FLARE, 'boom', 4), (LAST, 'line', 1), (LAST - 16, 'floor', 1), (END, 'over', 0)]
ev += [(t - FALL, 'throw', i % 2) for i, t in enumerate(DROPS)] + [(t - FALL, 'sound', 10) for t in DROPS] + [(m, 'medal', i) for i, m in enumerate(MEDAL)] + [(m + HIT, 'sound', 13) for m in MEDAL]
out('events.bin', events([(a, EV[b], c) for a, b, c in ev]))
# ---- a drop's way: how much higher than the straight line; a medal falls and bounces, HIT pictures until it arrives; the numbers count up, slower and slower
hump = [round(4 * 26 * (i / FALL) * (1 - i / FALL)) for i in range(FALL + 1)]
fall = [round(4 + 48 * (i / (HIT - 1)) ** 2) for i in range(HIT)]
for h, l in ((14, 16), (5, 10), (2, 6)): fall += [round(52 - 4 * h * (i / l) * (1 - i / l)) for i in range(1, l + 1)]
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
open(GEN + '/story.inc', 'w').write(f'; made by story2.py\n.segment "DATA"\nPOSE_LEFT: .byte {t(0)}\nPOSE_RIGHT: .byte {t(1)}\nMEDAL_FALL: .byte {row(fall)}\nCOUNTS: .byte {row(count)}\nHUMP: .byte {row(hump)}\nFALL_LEN = {len(fall)}\nCOUNT_LEN = {COUNT}\nPOSES = {len(POSES)}\nHIT = {HIT}\nFALL = {FALL}\n' + '\n'.join(f'{k} = {v}' for k, v in names.items()) + '\n')
print('drops', DROPS, 'medals', MEDAL, 'last line', LAST, 'end', END)
