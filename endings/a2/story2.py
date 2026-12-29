#!/usr/bin/env python3
"""Who does what when in A2: the way home, the descent, the landing, rain of grease, medals. 50 pictures are a second."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'common')); sys.path.insert(0, HERE)
from c64art import *
from paths import *
import sprites2, place
GEN = HERE + '/gen'; out = lambda n, b: open(f'{GEN}/{n}', 'wb').write(bytes(b))
EV = {n: i for i, n in enumerate('nothing part boom sound colour0 colour1 cue drop stars streak kid rain medal line over'.split())}
pics, pose, names = sprites2.pictures(); POSES = list(pose); num = {n: i for i, n in enumerate(POSES)}; E = 4
# ---- the music: the menu's tune, and when the first dragon lands the victory: two bars of shouting, then a march of 12 bars
MENU_BAR, WIN_BAR = 83.6, 88.6                  # pictures (as the player has them)
beat = lambda bar: round(LAND1 + WIN_BAR * bar)  # bars of the victory, counted from the landing
DARK, DESCENT, DOWN = 470, 504, 910             # the picture goes dark, the descent begins and ends
LAND1 = round(11 * MENU_BAR); LAND2 = beat(.5)
KID, RAIN, DRY = beat(1) - 14, beat(2), beat(6) + 20 # it rains with the march
HIT = 22; MEDAL = [beat(b) - HIT for b in (7, 8, 9)]; LAST = beat(10); END = beat(14) // 4 * 4    # a medal arrives with the first beat of a bar
def wing(i, shift, side='R', o=False): b = [0, 1, 2, 1][(i // 2 + shift) % 4]; return num[f'{side}{b}' + ('o' if o and side == 'R' else '')]
n = END // E; N = END + 1
# ---- in space, then into the picture's planet (its middle: x 238, y 187)
A = [(0, -60, 88), (70, 60, 96), (140, 96, 74), (210, 78, 104), (280, 104, 86), (330, 118, 92), (455, 222, 158), (DARK, 226, 160)]
B = [(0, -60, 150), (50, -58, 150), (120, 34, 138), (190, 62, 118), (260, 34, 142), (320, 62, 132), (360, 76, 128), (470, 236, 170), (DARK + 14, 238, 172)]
# ---- down through the sky, a round over the lake, landing
G = place.GROUND; X1, X2 = place.LANDS
A2 = [(DESCENT, 60, -40), (550, 120, 60), (600, 220, 100), (650, 270, 84), (700, 190, 64), (750, 90, 90), (800, 40, 124), (876, 66, 164), (LAND1, X1, G), (END, X1, G)]
B2 = [(DESCENT, 250, -40), (570, 250, 30), (620, 170, 66), (670, 70, 90), (720, 60, 130), (770, 150, 122), (820, 150, 96), (900, 40, 140), (LAND2, X2, G), (END, X2, G)]
SIZES = ['Ra0', 'Ra1', 'Rb0', 'Rb1', 'Rc0', 'Rc1', 'Rc0', 'Rd0', 'Rd1', 'Rd0', 'Re0', 'Re1', 'Re0', 'Re0']
places, seq = [], []; rng = np.random.default_rng(5)
for d, (k1, k2, go, gone, land) in enumerate(((A, A2, 330, 455, LAND1), (B, B2, 352, 470, LAND2))):
    p = np.zeros((N, 2)); a = spline(k1, N); b = spline(k2, N); cut = DESCENT; p[:cut] = a[:cut]; p[cut:] = b[cut:]; p[:50 if d else 0] = k1[0][1:]; p[land:] = k2[-1][1:]; w = []; side = 'R'; turn = []
    vx = np.gradient(p[:, 0])
    for i in range(n):
        t = i * E
        if t < cut:
            if t >= gone: w.append(0)
            elif t >= go: w.append(num[SIZES[min(len(SIZES) - 1, int((t - go) / (gone - go) * len(SIZES)))]])
            else: w.append(wing(i, d, 'R', 150 + 60 * d < t < 180 + 60 * d))
        elif t < land:
            v = vx[min(N - 1, t + 10)]; new = 'R' if v > .2 else 'L' if v < -.2 else side
            if new != side and not turn: turn = ['T1', 'T1', 'T2', 'T2', 'T3', 'T3'][::1 if side == 'R' else -1]; side = new
            w.append(num[turn.pop(0)] if turn else wing(i, d, side))
        else: w.append(None)
    # on the ground: they look around, hop for the small one, catch grease, are proud of the medals
    y = np.zeros(N); look = {}
    def hop(at, high=10, length=16):
        for f in range(length + 1):
            if at + f < N: y[at + f] = -round(4 * high * (f / length) * (1 - f / length))
    for i in range(land // E, n): look[i] = wing(0, 0) if (i // 3) % 9 else num['T1']
    for i in range(3): look[land // E + i] = num['T1']
    for t in range(KID + 60 + d * 12, RAIN, 36): hop(t // E * E, 12)
    for t in range(RAIN + 20 + d * 20, DRY, 44):
        t = t // E * E; hop(t, 14 + 6 * (t // 44 % 2))
        for i in range(t // E, t // E + 4): look[i] = num['R1o']
    for m in MEDAL:
        hop((m + 34 + d * 6) // E * E, 12)
        for i in range((m + 20) // E, (m + 70) // E): look[i] = num['T2']
    for t in range(LAST, END, 48):
        u = (t + d * 24) // E * E
        hop(u, 11)
    for i in range(LAST // E, n): look[i] = num['T2'] if ((i * E - LAST) // 48) % 2 else wing(0, 0)
    p[land:, 1] += y[land:]
    for i in range(n):
        if w[i] is None: w[i] = look[i]
    places.append(p); seq.append(w)
f = flight(places, seq, E); out('flight.bin', f); print('flight', len(f), 'x', [round(float(v)) for p in places for v in (p[:, 0].min(), p[:, 0].max())])
# ---- how far down: entry of the sky's table, soft at both ends
def way(dots, frames):                  # steps of 1/128 dot per picture, slow at the end; the program stops exactly at 0
    u = np.arange(frames + 1) / frames; k = np.where(u < .3, u * u / .6, u - .15); k = k / k[-1]; m = u > .55; e = (u - .55) / .45; k2 = k.copy(); a = np.interp(.55, u, k); sl = 1.0; k2[m] = a + (1 - a) * (1 - (1 - e[m]) ** 1.8); k = np.maximum.accumulate(k2)
    s = np.diff(np.round(k * dots * 128)).astype(int); assert s.max() < 255, s.max(); return bytes(int(v) for v in s) + bytes([255])
SKY_HOME = int(open(GEN + '/place.inc').read().split('SKY_HOME = ')[1].split()[0])
a, b = way(178, 300), way(SKY_HOME, DOWN - DESCENT); out('drop.bin', a + b)
ev = [(0, 'part', 0), (LAND1, 'part', 1), (0, 'colour0', 5), (0, 'colour1', 10), (0, 'stars', 1), (40, 'drop', 1), (DARK - 18, 'cue', 0), (DESCENT, 'drop', 2), (DESCENT + 105, 'stars', 2), (DESCENT + 125, 'stars', 3), (DESCENT + 145, 'stars', 0),
      (LAND1, 'sound', 12), (LAND2, 'sound', 12), (KID, 'kid', 1), (KID, 'sound', 5), (KID + 22, 'sound', 5), (KID + 44, 'sound', 5), (RAIN, 'rain', 1), (DRY - 70, 'rain', 0), (LAST, 'line', 1), (END, 'over', 0)]
ev += [(t, 'sound', 10) for t in [beat(b) + 2 for b in (3, 4, 5, 6)]] + [(m, 'medal', i) for i, m in enumerate(MEDAL)] + [(m + HIT, 'sound', 13) for m in MEDAL]
out('events.bin', events([(a, EV[b], c) for a, b, c in ev]))
# ---- a medal falls and bounces, HIT pictures until it arrives; the numbers count up, slower and slower; the small dragon's hops
fall = [round(4 + 48 * (i / (HIT - 1)) ** 2) for i in range(HIT)]
for h, l in ((14, 16), (5, 10), (2, 6)): fall += [round(52 - 4 * h * (i / l) * (1 - i / l)) for i in range(1, l + 1)]
COUNT = 40; count = [min(255, round(256 * (1 - (1 - (i + 1) / COUNT) ** 2.2))) for i in range(COUNT)]    # 256ths of the number
run_hop = [round(4 * 7 * (i / 11) * (1 - i / 11)) for i in range(12)]; up_hop = [round(4 * 12 * (i / 16) * (1 - i / 16)) for i in range(16)] + [0] * 24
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
t = lambda k: ', '.join(str(pose[p][k]) for p in POSES)
open(GEN + '/story.inc', 'w').write(f'; made by story2.py\n.segment "DATA"\nPOSE_LEFT: .byte {t(0)}\nPOSE_RIGHT: .byte {t(1)}\nMEDAL_FALL: .byte {', '.join(map(str, fall))}\nCOUNTS: .byte {', '.join(map(str, count))}\nRUN_HOP: .byte {', '.join(map(str, run_hop))}\nUP_HOP: .byte {', '.join(map(str, up_hop))}\nFALL_LEN = {len(fall)}\nCOUNT_LEN = {COUNT}\nUP_LEN = {len(up_hop)}\nPOSES = {len(POSES)}\nHIT = {HIT}\nDROP2 = {len(a)}\nRISE_DOTS = 178\n' + '\n'.join(f'{k} = {v}' for k, v in names.items()) + '\n')
print('landing', LAND1, LAND2, 'rain', RAIN, DRY, 'medals', MEDAL, 'last line', LAST, 'end', END)
