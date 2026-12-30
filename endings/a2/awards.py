#!/usr/bin/env python3
"""The three awards of A2 for awards.s: awards.py 1|3 (1: things, 3: badges; first ideas in concepts/medals) -> gen/awards1 or gen/awards3.
Only the cells with dots, one award after the other, then some stars that stand still; all of it in rows 0-5 of the screen, columns 1-38. With a second name: a picture of it."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE + '/concepts/medals', HERE + '/../common', HERE]
import numpy as np
C = int(sys.argv[1]); GEN = f'{HERE}/gen/awards{C}'; os.makedirs(GEN, exist_ok=True); out = lambda n, b: open(f'{GEN}/{n}', 'wb').write(bytes(b)); CENTRE = (56, 160, 264)
if C == 3:
    import badges; q = np.zeros((48, 320), int)
    for k, m in enumerate(CENTRE): q[:, m - 52:m + 52] = badges.badge(k)
else:
    import draw                             # (what is grease or glowing hot keeps its yellow; the plaster has no specks of it)
    draw.OPTIONS[1] = draw.only('0,1,15,12,8,7', '0,1,2,10,15', '0,1,15,12,14,7,8') + ['dither=line']; draw.build(); q = draw.convert(C)[0].copy(); q[:, 212:237] = 0; q[:, 291:] = 0; from scipy import ndimage as nd; m, n = nd.label(q[:, :112] > 0); [q[:, :112].__setitem__(m == i, 0) for i in range(1, n + 1) if (m == i).sum() < 30]   # no specks; one drop falls: a sprite; those of the idea hung in the air

if C == 1:                                  # a broad dark edge around the heart: when that gets as bright as the heart, it looks bigger for a moment, it beats
    h = q[:, 108:212:2]; body = nd.binary_fill_holes(np.pad(h > 0, 1))[1:-1, 1:-1]; near = nd.binary_dilation(body, np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]]) > 0) | np.roll(body, 1, 0) | np.roll(body, -1, 0) | np.roll(body, -2, 0) & ~np.roll(body, 0, 0); near[:2] &= body[:2]; h[near & ~body] = 2; q[:, 108:212] = np.repeat(h, 2, 1)
    for y in range(0, 48, 8):
        for x in range(108, 212, 8): c = q[y:y + 8, x - 4:x + 4]; len(set(c.ravel().tolist()) - {0}) > 3 and c.__setitem__(c == 1, 15)      # (cells begin at multiples of 8: 108 is one half of a cell)
q[:, :8] = 0; q[:, 312:] = 0; cells = q.reshape(6, 8, 40, 8).transpose(0, 2, 1, 3); used = cells.any((2, 3))
groups = [[(y, x) for y in range(6) for x in range(40) if used[y, x] and a <= x < b] for a, b in ((0, 14), (14, 27), (27, 40))]
free = [(y, x) for y, x in ((2, 13), (4, 1), (1, 26), (0, 14), (4, 26), (5, 13), (0, 1), (3, 38), (0, 38), (1, 1)) if not used[max(0, y - 1):y + 2, max(0, x - 1):x + 2].any()][:5]; print('awards', C, [len(g) for g in groups], 'stars', free)
dots, screen, colour, slot = [], [], [], [0, 0, 0]      # slot: the three colours of a cell; they stay what and where they were in the cell before, if they can: that packs better
for c in sum(groups, []):
    v = cells[c][:, ::2]; n = np.bincount(v.ravel(), minlength=16); n[0] = 0; have = [int(i) for i in np.nonzero(n)[0]]; assert len(have) <= 3 and (cells[c][:, ::2] == cells[c][:, 1::2]).all(), (c, have)
    for i in have:
        if i not in slot: slot[max((j for j in range(3) if slot[j] not in have), key=lambda j: j)] = i
    code = {0: 0} | {k: i + 1 for i, k in reversed(list(enumerate(slot))) if k}; dots.append(bytes(sum(code[int(a)] << 6 - 2 * i for i, a in enumerate(r)) for r in v)); screen.append(slot[0] << 4 | slot[1]); colour.append(slot[2])
star = [bytes([0, 0, 0, 0x10, 0, 0, 0, 0]), bytes([0, 0, 0x08, 0, 0, 0, 0, 0])]; a, b = len(groups[0]), len(groups[0]) + len(groups[1])
place = [y * 40 + x for y, x in sum(groups, []) + free]; out('cells.bin', [(p - q) & 255 for p, q in zip(place, [0] + place)]); out('dots-a.bin', b''.join(dots[:b])); out('dots-b.bin', b''.join(dots[b:]) + b''.join(star[i % 2] for i in range(len(free)))); out('screen.bin', screen); out('colour.bin', colour)
# a sparkle comes nearer until the award is there (HIT pictures), then it flies away; dots from the middle of the award. Two more do the same, turned by a third (awards.s)
HIT = 22; way = []
for t in range(HIT + 20): r, w = (50 * (1 - (t / HIT) ** 2), 2.6 * (1 - t / HIT) + .5) if t < HIT else (54 * (1 - (1 - (t - HIT + 1) / 20) ** 2), .5); way.append((r * np.sin(w), -r * np.cos(w)))
row = lambda v: ', '.join(str(int(round(i)) & 255) for i in v); text = [f'; made by awards.py {C}', f'AWARD_CELLS = {len(dots)}', f'AWARD_STARS = {len(free)}', f'CELLS_A = {b}', '.define FIRST_CELLS ' + row((0, a, b, len(dots))), f'WAY_LEN = {HIT + 20}']
for n, i in (('X', 0), ('Y', 1)): text += [f'way_{n.lower()}: .byte ' + row(p[i] for p in way)]
# how the colours get brighter: for a moment when the award arrives, and later ...
bright = [{8: 7, 7: 1, 9: 8}, {2: 10, 15: 1}, {15: 1, 14: 3, 8: 7, 12: 15}] if C == 1 else [{6: 14, 12: 15, 15: 1}, {2: 10, 10: 1, 15: 1}, {9: 8, 8: 7, 7: 1}]
text += ['brighter: .byte ' + ', '.join(str(k.get(i, i)) for k in bright for i in range(16))]
if C == 3: from badges import RIM; e = [np.array(p) * (.93, .92) + (0, -.1) for p in RIM + RIM[:1]]; rim = [e[i] + (e[i + 1] - e[i]) * t / 8 for i in range(6) for t in range(8)]; text += ['RIM_LEN = 48', 'rim_x: .byte ' + row(p[0] for p in rim), 'rim_y: .byte ' + row(p[1] for p in rim)]
open(GEN + '/awards.inc', 'w').write('\n'.join(text) + '\n')
if len(sys.argv) > 2: from PIL import Image; from c64art import PAL; Image.fromarray(PAL[q].astype(np.uint8)).resize((1600, 240), 0).save(sys.argv[2])
