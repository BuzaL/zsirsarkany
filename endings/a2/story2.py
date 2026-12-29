#!/usr/bin/env python3
"""Who does what when in A2: the way home, the descent, the landing, rain of grease, medals. 50 pictures are a second."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'common')); sys.path.insert(0, HERE)
from c64art import *
from paths import *
import sprites2
GEN = HERE + '/gen'; out = lambda n, b: open(f'{GEN}/{n}', 'wb').write(bytes(b))
EV = {n: i for i, n in enumerate('nothing part boom sound colour0 colour1 cue drop stars streak kid rain medal line loop hop'.split())}
pics, pose, names = sprites2.pictures(); POSES = list(pose); num = {n: i for i, n in enumerate(POSES)}; E = 4
DARK, DESCENT, DOWN = 470, 500, 880             # the picture goes dark, the descent begins and ends
LAND1, LAND2 = 890, 930
KID, RAIN, DRY = 960, 1070, 1430
MEDAL = [1470, 1560, 1650]; LAST = 1760; LOOP = 1840; LOOP_LEN = 192; END = LOOP + LOOP_LEN
def wing(i, shift, side='R', o=False): b = [0, 1, 2, 1][(i // 2 + shift) % 4]; return num[f'{side}{b}' + ('o' if o and side == 'R' else '')]
n = END // E; N = END + 1
# ---- in space, then into the picture's planet (its middle: x 238, y 187)
A = [(0, -60, 88), (70, 60, 96), (140, 96, 74), (210, 78, 104), (280, 104, 86), (330, 118, 92), (455, 222, 158), (DARK, 226, 160)]
B = [(0, -60, 150), (50, -58, 150), (120, 34, 138), (190, 62, 118), (260, 34, 142), (320, 62, 132), (360, 76, 128), (470, 236, 170), (DARK + 14, 238, 172)]
# ---- down through the sky, a round over the lake, landing
G = 192                                         # a sprite's line for somebody who stands in the meadow
A2 = [(DESCENT, 60, -40), (550, 120, 60), (600, 220, 100), (650, 270, 84), (700, 190, 64), (750, 90, 90), (800, 40, 124), (850, 66, 164), (LAND1, 104, G), (END, 104, G)]
B2 = [(DESCENT, 250, -40), (570, 250, 30), (620, 170, 66), (670, 70, 90), (720, 60, 130), (770, 150, 122), (820, 150, 96), (870, 40, 140), (LAND2, 46, G), (END, 46, G)]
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
    # on the ground: they look at the hut, hop for the small one, catch grease, are proud of the medals; whole dots, so that the end can go round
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
f = flight(places, seq, E); out('flight.bin', f); loop_at = 8 + LOOP // E * 6; print('flight', len(f), 'loop', loop_at, 'x', [round(float(v)) for p in places for v in (p[:, 0].min(), p[:, 0].max())])
back = [sum((b ^ 128) - 128 for b in f[loop_at + k:8 + END // E * 6:6]) for k in (0, 1, 3, 4)]; assert back == [0] * 4, back
# ---- how far down: entry of the sky's table, soft at both ends
def way(dots, frames):                  # steps of 1/128 dot per picture, slow at the end; the program stops exactly at 0
    u = np.arange(frames + 1) / frames; k = np.where(u < .3, u * u / .6, u - .15); k = k / k[-1]; m = u > .55; e = (u - .55) / .45; k2 = k.copy(); a = np.interp(.55, u, k); sl = 1.0; k2[m] = a + (1 - a) * (1 - (1 - e[m]) ** 1.8); k = np.maximum.accumulate(k2)
    s = np.diff(np.round(k * dots * 128)).astype(int); assert s.max() < 255, s.max(); return bytes(int(v) for v in s) + bytes([255])
SKY_HOME = int(open(GEN + '/sky.inc').read().split('SKY_HOME = ')[1].split()[0])
a, b = way(178, 300), way(SKY_HOME, DOWN - DESCENT); out('drop.bin', a + b)
ev = [(0, 'part', 4), (0, 'colour0', 5), (0, 'colour1', 10), (0, 'stars', 1), (40, 'drop', 1), (DARK - 18, 'cue', 0), (DESCENT, 'drop', 2), (DESCENT + 105, 'stars', 2), (DESCENT + 125, 'stars', 3), (DESCENT + 145, 'stars', 0),
      (LAND1, 'sound', 12), (LAND2, 'sound', 12), (KID, 'kid', 1), (KID, 'sound', 5), (KID + 22, 'sound', 5), (KID + 44, 'sound', 5), (RAIN, 'rain', 1), (DRY - 70, 'rain', 0), (LAST, 'line', 1), (END - 1, 'loop', 0)]
ev += [(t, 'sound', 10) for t in range(RAIN + 60, DRY, 88)] + [(m, 'medal', i) for i, m in enumerate(MEDAL)] + [(m + 22, 'sound', 13) for m in MEDAL]
out('events.bin', events([(a, EV[b], c) for a, b, c in ev]))
# ---- a medal falls and bounces, 22 pictures until it arrives; the numbers count up, slower and slower; the small dragon's hops
fall = [round(4 + 48 * (i / 21) ** 2) for i in range(22)]
for h, l in ((14, 16), (5, 10), (2, 6)): fall += [round(52 - 4 * h * (i / l) * (1 - i / l)) for i in range(1, l + 1)]
count = []; COUNT = 40
for v in (1284, 3, 92): count += [''.join(c for c in str(round(v * (1 - (1 - (i + 1) / COUNT) ** 2.2)))).rjust(4) for i in range(COUNT)]
run_hop = [round(4 * 7 * (i / 11) * (1 - i / 11)) for i in range(12)]; up_hop = [round(4 * 12 * (i / 16) * (1 - i / 16)) for i in range(16)] + [0] * 24
# ---- the last line: letters of double size on the meadow's two dark rows; for every column of cells 16 bytes picture, 2 screen, 2 colour
def last_line(text, first_row, name):
    import pictures; F = font(); im, cov = pictures.place(); a, b = first_row * 8, first_row * 8 + 16
    w = [4 if c in ' ,!' else 8 for c in text]; glyph = [F[c].astype(bool) for c in text]; wide = sum(w); left = (160 - wide) // 2 // 4 * 4; m = np.zeros((16, 160), bool); x = left
    for c, g, k in zip(text, glyph, w):
        g = np.repeat(g, 2, 0); cols = np.flatnonzero(g.any(0)); s = 1 if k == 4 and len(cols) else 0
        if k == 4: g = np.roll(g, s - (cols[0] if len(cols) else 0), 1)[:, :4]
        m[:, x:x + k] = g; x += k
    shadow = np.roll(m, (1, 1), (0, 1)); shadow[0] = False; shadow[:, 0] = False
    ground = im[a:b].reshape(16, 160, 2, 3).mean(2); lin = pictures.lin; cand = {0: lin[0], 9: lin[9]}; dith = np.array([[0, 2], [3, 1]]) / 4 + .125
    lum = ground.sum(-1) / lin[9].sum(); y, xx = np.mgrid[0:16, 0:160]; d = np.where(np.clip(lum, 0, 1) > dith[y % 2, xx % 2], 2, 1); d[shadow] = 1; d[m] = 3; out_ = bytearray()
    for c in range(left // 4, (left + wide) // 4):
        k = d[:, c * 4:c * 4 + 4]; out_ += bytes(int((r * [64, 16, 4, 1]).sum()) for r in k) + bytes([0x09, 0x09, 7, 10])
    out(name, out_); print('last line: columns', left // 4, 'to', (left + wide) // 4); return left // 4, wide // 4
last_at, last_wide = last_line('OTTHON, ÉDES OTTHON!', 13, 'last.bin')
# ---- the lines of the script on which the stars get their new places, for every height of the bands
LANE, KERNEL = 47, 45; free = lambda l: l + 1 if l % 5 == LANE % 5 else l; lines = np.zeros((36, 48), np.uint8)
for v in range(48):
    for b in range(4):
        n = b * 9; l = 0
        for first, many in ((8 + v + b * 48 + 18, 4), (8 + v + b * 48 + 37, 5)):
            l = free(max(first, KERNEL + 2, l))
            for i in range(many): lines[n, v] = min(l, 255); n += 1; l = free(l + 1)
    assert len(set(lines[:, v])) == 36, v
out('starlines.bin', lines.tobytes())
# ---- letters: 8 x 8, only what is needed; character 0 is empty
F = font(); TEXTS = {'NAME0': 'KŐTÖRŐ', 'NAME1': 'TÚLÉLŐ', 'NAME2': 'ZSÍRMESTER', 'UNIT0': 'KŐ', 'UNIT1': 'HALÁL', 'UNIT2': 'CSEPP'}
order = [' '] + list('0123456789') + sorted(set(''.join(TEXTS.values())) - {' '}); chars = b''.join(bytes(np.packbits(F[c].astype(np.uint8), axis=1)[:, 0]) for c in order); out('chars.bin', chars)
text = '\n'.join(f'{k}: .byte ' + ', '.join(str(order.index(c)) for c in v) + ', $ff' for k, v in TEXTS.items())
t = lambda k: ', '.join(str(pose[p][k]) for p in POSES)
open(GEN + '/story.inc', 'w').write(f'; made by story2.py\n.segment "DATA"\nPOSE_LEFT: .byte {t(0)}\nPOSE_RIGHT: .byte {t(1)}\n{text}\nMEDAL_FALL: .byte {', '.join(map(str, fall))}\nCOUNTS: .byte {', '.join(str(order.index(c)) for c in ''.join(count))}\nRUN_HOP: .byte {', '.join(map(str, run_hop))}\nUP_HOP: .byte {', '.join(map(str, up_hop))}\nFALL_LEN = {len(fall)}\nCOUNT_LEN = {COUNT}\nUP_LEN = {len(up_hop)}\nPOSES = {len(POSES)}\nLAST_AT = {last_at}\nLAST_WIDE = {last_wide}\nFLIGHT_LOOP = {loop_at}\nLOOP_LEN = {LOOP_LEN}\nDROP2 = {len(a)}\nRISE_DOTS = 178\nCHAR_BYTES = {len(chars)}\n' + '\n'.join(f'{k} = {v}' for k, v in names.items()) + '\n')
print('end', END, len(chars) // 8, 'characters')
