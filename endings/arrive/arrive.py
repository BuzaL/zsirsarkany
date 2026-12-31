#!/usr/bin/env python3
"""Who does what when in the arrival (pictures from the moment when the sky is ready)   -> gen/"""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + '/../common'); sys.path.insert(0, HERE + '/../a1')
import numpy as np, sky, story, hole
from paths import *
sky.GEN = GEN = HERE + '/gen'; out = lambda n, b: open(f'{GEN}/{n}', 'wb').write(bytes(b)); EV = story.EV
new, pose, star, glints = sky.pictures(); POSES = list(pose); num = {n: i for i, n in enumerate(POSES)}
# ---- the music: the menu's tune, with which the loader and the campfire go on. It begins with the film. When the hole comes, on the first beat of bar 5, it gets
# faster and faster; both gulps are first beats (bars 9 and 10). Then it calms down, G minor to D minor (bars 10 and 11), says
# that once more, softer and slower, and rests on the D with which it begins again behind that. Its speed, beat by beat: the program sets the upper byte (of the player's music_speed) shortly before each one
MENU_SPEED = round(.9 * 160 * 256 / 2.9375); PACE = [1] * 20 + [1 + .85 * i / 15 for i in range(16)] + [1.75, 1.55, 1.35, 1.2] + [1.1, 1.05, 1, 1] + [1, .97, .95, .93] + [.95, .95, .92, .9] + [.85, .8, .75, .7]
beats, tempo = [0], [(0, MENU_SPEED >> 8)]
for v in PACE:
    hi = round((MENU_SPEED >> 8) * v)
    if hi != tempo[-1][1]: tempo.append((round(beats[-1]) - 3, hi))
    beats.append(beats[-1] + 8 * 65536 / 2 / (hi * 256 + (MENU_SPEED & 255)))            # a beat: 8 steps, the player is called twice in a picture
bar = lambda b: round(beats[4 * b]); print('bars of the tune', [bar(b) for b in range(15)], 'beats a minute', *(round(144 * v) for v in (1, max(PACE), PACE[-1])))
SUN, RISE, HOLE = 28, 100, bar(5)       # the sky gets light, the planet comes, the hole comes
SWALLOW = [bar(9), bar(10)]
LEAVES, DARK = HOLE + 400, HOLE + 480   # it takes them away; where it spits them out: ../a2/story2.py
ECHO = bar(12); REST = round(beats[54]); END = (REST + 72) // 4 * 4; E = 4; n = END // E       # REST: the last note, the D, begins
# ---- the planet: 255 to 91 lines, slower and slower ----
tail = [(v, 14) for v in (12, 10, 8, 6, 5, 4, 3)]; way = (255 - 91) * 16; fast = (way - sum(v * k for v, k in tail) + 20) // 14; rises, t = [(RISE, 'rise', 14)], RISE + fast
for v, k in tail: rises.append((t, 'rise', v)); t += k
print('the planet has come', t)
# ---- the hole: it comes from the right, looks around, waits, leaves ----
H = spline([(0, 344, 66), (45, 306, 92), (90, 268, 58), (125, 246, 72), (160, 256, 72), (200, 250, 77), (LEAVES - HOLE, 250, 77), (LEAVES - HOLE + 30, 238, 84), (LEAVES - HOLE + 72, 346, 66)], LEAVES - HOLE + 73)
for s in SWALLOW:                       # a gulp
    k = np.arange(len(H)) - (s - HOLE); H[:, 1] += np.where((k >= 0) & (k < 28), 7 * np.sin(k / 28 * 2 * np.pi) * np.exp(-k / 20), 0)
H[:, 1] += 2.5 * np.sin(np.arange(len(H)) / 11); assert len(H) // 2 < 256
hx, hy = np.clip(np.round(H[::2, 0] / 2), 0, 172), np.round(H[::2, 1]); bad = (hy % 8 == 6) | (hy % 8 == 1); hy += np.where(bad, np.where(H[::2, 1] < hy, -1, 1), 0)   # its rows must not change where the chip fetches a row of the picture
assert hy.min() > 54; out('hole-x.bin', [int(v) for v in hx] + [0]); out('hole-y.bin', [int(v) for v in hy] + [0]); print('hole x', hx.min() * 2, hx.max() * 2, 'y', hy.min(), hy.max(), len(hx))
cx, cy = lambda f: H[int(np.clip(f - HOLE, 0, len(H) - 1)), 0] + 36, lambda f: H[int(np.clip(f - HOLE, 0, len(H) - 1)), 1] + 21
# ---- the dragons: places of their middles ----
A = [(0, -60, 130), (30, -60, 130), (104, 96, 96), (176, 196, 78), (240, 264, 92), (290, 236, 150), (335, 150, 176), (375, 74, 130), (410, 80, 90), (450, 96, 92), (490, 84, 98), (530, 70, 96), (565, 48, 92), (595, 50, 94), (HOLE + 200, 104, 104)]
B = [(0, -60, 160), (56, -60, 160), (134, 64, 128), (210, 164, 108), (285, 262, 128), (330, 252, 77), (375, 176, 75), (415, 130, 124), (450, 142, 130), (490, 128, 128), (530, 112, 124), (565, 66, 128), (600, 52, 130), (640, 60, 130), (HOLE + 258, 110, 132)]
LOOK = [[(462, 'T3'), (468, 'T2'), (474, 'T1'), (480, 'R'), (506, 'O'), (540, 'T1'), (546, 'T2'), (552, 'T3'), (558, 'L')], [(456, 'T3'), (462, 'T2'), (468, 'T1'), (474, 'R'), (498, 'O'), (534, 'T1'), (540, 'T2'), (546, 'T3'), (552, 'L')]]
TUMBLE = ['T3', 'T2', 'T1', 'Ra0', 'Ra1', 'Rb0', 'Rb1', 'Rc0', 'Rc1', 'Rd0', 'Rd0', 'Re0']
places, names = [], []
for d, keys in enumerate((A, B)):
    p = spline(keys, END + 40); s = SWALLOW[d]; a0 = s - 42
    r0 = np.hypot(p[a0, 0] - cx(a0), p[a0, 1] - cy(a0)); w0 = np.arctan2(p[a0, 1] - cy(a0), p[a0, 0] - cx(a0)); turn = 1.9 * np.pi       # drawn in, once around it
    for f in range(a0, len(p)):
        u = min(1, (f - a0) / 42); r = r0 * (1 - u) ** 1.25; w = w0 - turn * u ** 1.6; p[f] = cx(f) + r * np.cos(w), cy(f) + r * .72 * np.sin(w) + r * .28 * np.sin(w0) * (1 - u)
    v = np.gradient(p[:, 0]); side, w, wait = 'R', [], []
    for i in range(n):
        f = i * E; g = [q for t, q in LOOK[d] if t <= f]; flap = [0, 1, 2, 1]; k = i + d
        if f >= s: w.append(0); continue
        if f >= a0 - 6: w.append(num[TUMBLE[min(len(TUMBLE) - 1, int((f - a0 + 6) / 48 * len(TUMBLE)))]]); continue
        if g: q = g[-1]; w.append(num['R1o'] if q == 'O' else num[q] if q[0] == 'T' else num[f'{q}{flap[(k * (2 if q == "L" else 1)) % 4 if q != "L" else (k * 2 + (i // 2)) % 4]}']); continue
        if wait: w.append(num[wait.pop(0)]); continue
        ahead = v[f + 8]
        if side == 'R' and ahead < -.3: side = 'L'; wait = ['T2', 'T3']; w.append(num['T1']); continue
        if side == 'L' and ahead > .3: side = 'R'; wait = ['T2', 'T1']; w.append(num['T3']); continue
        w.append(num[f'{side}{flap[k % 4]}'])
    q = p.copy()
    for i in range(n + 1):              # the place of the first sprite; a small dragon has only one
        one = i < n and w[i] and pose[POSES[w[i]]][1] == 0; q[i * E:(i + 1) * E, 0] -= 12 if one else 24
    q[:, 1] -= 10; seen = q[SUN:n * E]; seen = seen[(seen[:, 0] > -48) & (seen[:, 0] < 344)]; assert seen[:, 1].min() >= 56, (d, seen[:, 1].min())      # (the chip begins a sprite above line 52 once more 256 lines further down, in the upper border)
    places.append(q); names.append(w)
data = flight([q[SUN:n * E] for q in places], [w[SUN // E:] for w in names], E); out('arrive-flight.bin', data);
ev = [(0, 'colour0', 5), (0, 'colour1', 10), (SUN, 'reveal', 0)] + rises + [(t, 'speed', v) for t, v in tempo[1:]] + [(ECHO - 40, 'part', 1), (ECHO + 20, 'part', 2), (ECHO, 'words', 0x1b), (HOLE, 'logo', 0), (498, 'sound', 7)]
for i, s in enumerate(SWALLOW): ev += [(s, 'boom', 4 + 4 * i), (s, 'sea', 1), (s + 5, 'sea', 7), (s + 16, 'sea', 0), (s + 8, 'sound', 10)]
ev += [(DARK, 'dusk', 0), (REST + 8, 'fade', 47), (END, 'over', 0)]
out('arrive-events.bin', events([(a, EV[b], v) for a, b, v in ev])); print('end', END)
# ---- what the next film needs of all this and does not bring along: the hole and the dragons on their way out of it. It lies behind the chips, at
# HANDOVER, where the loader does not come (a1.s: leave; ../a2/stray.s takes it). As a file: for the campfire without the arrival
SMALL = []
for q in ('Re0', 'Rd0', 'Rc1', 'Rc0', 'Rb1', 'Rb0', 'Ra1', 'Ra0'): SMALL += [k for k in pose[q] if k and k not in SMALL]
old = sky.sprites.tunnel()[0]; first = sky.OLD + 26; picture = lambda k: old[k - sky.OLD] if k >= sky.OLD else new[k - sky.NEW]
out('handover.bin', open(GEN + '/hole.bin', 'rb').read() + b''.join(picture(k) for k in SMALL)); print('handover', 19 + len(SMALL), 'sprites')
places = {q: tuple(19 + SMALL.index(k) if k else None for k in pose[q]) for q in ('Re0', 'Rd0', 'Rc1', 'Rc0', 'Rb1', 'Rb0', 'Ra1', 'Ra0')}; open(GEN + '/handover.txt', 'w').write(repr(places) + '\n')
open(GEN + '/arrive.inc', 'w').write(f'; made by arrive.py\nHOLE = {sky.OLD + 26}                      ; its first sprite\nSTEP = {E}\nHANDOVER = $d000\n.macro handover_list                    ; its sprites\n        .byte {', '.join(str(first + i) for i in range(19))}\n        .byte {', '.join(map(str, SMALL))}\n.endmacro\n')
