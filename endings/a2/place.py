#!/usr/bin/env python3
"""The picture part of A2: the small dragons (art/family.py) beside a dying star (four sizes of it), the family around it when it burns, other moments of the fire, closed eyes.
The film has the desert ("sand"; "rock", another campfire, was not chosen: commit ff9be90). Its other half is place.s. art/draw.py draws, tools/title.js makes C64 pictures of it, this puts them into gen/rock or gen/sand (320 x 128 dots, rows 9-24 of the
screen, multicolour, "empty" is the sky).
    place.py rock|sand [quick]         draws what is not there yet; quick: small pictures, for a look"""
import sys, os, subprocess; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, '..', 'common'), HERE + '/art']
from c64art import *
import draw, family
KIND = next((a for a in sys.argv[1:] if a in ('rock', 'sand')), 'sand'); SAND = int(KIND == 'sand'); quick = 'quick' in sys.argv; GEN = f'{HERE}/gen/{KIND}'; ART = draw.W + ('/quick' if quick else '/art')
# ---- what story2.py and a2.s ask for ----
STAR = (160, 128)                       # the middle of the star in the picture
LAST_ROW = 23                           # this row and the next have a list of their own, see sand_cells
OPTIONS = (['avoid=3,4,6,14', 'black=0.003'], ['avoid=3,6', 'black=0.003'])[SAND]
STAGE_BOX = (13, 10, 13, 13)            # column, row, width, height in cells: what changes when the star grows
FIRE_BOX = (14, 9, 12, 10)              # what moves when it burns
FACES = [(8, 11, 5, 4), (28, 11, 5, 4), (13, 16, 5, 4), (22, 16, 5, 4)]    # where to look for eyes: both big ones, both small ones
SKY = [(1, 4, 0), (0, 13, 1), (3, 24, 1), (2, 35, 0), (4, 1, 1), (7, 9, 0), (7, 30, 1), (0, 29, 1), (7, 19, 1)]        # stars in the rows of letters: row, column, kind
lin = linear(PAL)
def picture(stage, phase=0, shut=0):    # -> dots (25, 40, 8), screen, colour (25, 40), the drawing
    os.makedirs(ART, exist_ok=True); f = f'{ART}/{SAND}-{stage}{phase}{shut}'
    if not os.path.exists(f + '.png'): draw.render(stage, SAND, phase, shut, f + '.png', *((480, 1) if quick else (640, 1)))
    if not os.path.exists(f + '/colour.bin') or os.path.getmtime(f + '/colour.bin') < os.path.getmtime(f + '.png'): os.makedirs(f, exist_ok=True); subprocess.run(['node', ROOT + '/tools/title.js', f + '.png', f, *OPTIONS], check=True, stdout=subprocess.DEVNULL)
    b = lambda n: np.fromfile(f'{f}/{n}.bin', np.uint8); im = Image.open(f + '.png').convert('RGB').resize((160, 200), Image.BOX); return [b('bitmap').reshape(25, 40, 8).copy(), b('screen').reshape(25, 40).copy(), b('colour').reshape(25, 40).copy() & 15, linear(np.asarray(im))]
THERE, LOSSES = {}, set()                          # where the dragons are, 25 x 40 cells: the small ones alone, all of them (True)
def with_dragons(p, shut, soft):                 # they keep all their dots; what is behind them makes do with the colours that are left in a cell (black and three)
    d, c = split(p); full = np.take_along_axis(np.concatenate([np.zeros((25, 40, 1), int), c], -1)[:, :, None, :].repeat(8, 2), d, -1); flat = lambda q: q.transpose(0, 2, 1, 3).reshape(200, 160); full[np.isin(full, (5, 13))] = 8; new, there = family.over(flat(full), soft, bool(shut))
    cells = lambda q: q.reshape(25, 8, 40, 4).transpose(0, 2, 1, 3); new, there = cells(new), cells(there); THERE[soft] = there.any((2, 3)); d, c = d.copy(), c.copy(); far = ((lin[:, None] ** .45 - lin[None] ** .45) ** 2).sum(-1)
    for y, x in np.argwhere(THERE[soft]):
        edge = new[y, x] >= family.SOFT; new[y, x][edge] -= family.SOFT; n = np.bincount(new[y, x].reshape(-1), np.where(there[y, x] & ~edge, 6, 1).reshape(-1), 16); have = [v for v in range(1, 16) if n[v]]
        keep = min(__import__('itertools').combinations(have, min(3, len(have))), key=lambda k: sum(n[v] * min(far[v, q] for q in (0, *k)) for v in have)); near = [min((0, *keep), key=lambda q: far[v, q]) for v in range(16)]
        LOSSES.update((int(y), int(x), v, near[v]) for v in have if near[v] != v and (new[y, x][there[y, x] & ~edge] == v).any())
        if edge.any() and new[y, x][edge][0] not in keep: new[y, x][edge] = 0
        k = (0, *keep, 0, 0, 0)[:4]; c[y, x] = [v or 0 for v in k[1:]]; d[y, x] = np.vectorize(lambda v: k.index(near[v]))(new[y, x])
    return join(d, c)
def split(p):                           # cells as numbers 0-3 and three colours
    d = np.stack([(p[0] >> s) & 3 for s in (6, 4, 2, 0)], -1); return d, np.stack([p[1] >> 4, p[1] & 15, p[2]], -1)
def join(d, c): return [(d * [64, 16, 4, 1]).sum(-1).astype(np.uint8), (c[..., 0] << 4 | c[..., 1]).astype(np.uint8), c[..., 2].astype(np.uint8)]
def tidy(d, c):                         # a colour keeps the number that it has in the cell before: packs better
    d = d.copy(); c = c.copy()
    for y in range(25):
        before = [0, 0, 0]
        for x in range(40):
            have = [int(c[y, x, i]) if (d[y, x] == i + 1).any() else None for i in range(3)]; new = [None] * 3; way = {0: 0}
            for i in range(3):
                if have[i] is not None and have[i] in before and new[before.index(have[i])] is None: new[before.index(have[i])] = have[i]; way[i + 1] = before.index(have[i]) + 1
            for i in range(3):
                if have[i] is not None and i + 1 not in way: j = new.index(None); new[j] = have[i]; way[i + 1] = j + 1
            if have == [None] * 3: c[y, x] = 0; continue
            new = [b if n is None else n for n, b in zip(new, before)]; d[y, x] = np.vectorize(lambda v: way.get(v, 0))(d[y, x]); c[y, x] = new; before = new
    return d, c
def like(base, p):                      # a picture that takes the place of another one: colours keep the numbers they have there, so nothing flashes while it is copied
    (e, old), (d, c) = split(base), split(p); d = d.copy(); c = c.copy(); perms = [q for q in __import__('itertools').permutations(range(3))]
    for y in range(25):
        for x in range(40):
            used = [i for i in range(3) if (d[y, x] == i + 1).any()]; q = max(perms, key=lambda q: sum((c[y, x, i] == old[y, x, q[i]]) * (d[y, x] == i + 1).sum() for i in used)); new = old[y, x].copy(); way = [0, 0, 0, 0]
            for i in used: new[q[i]] = c[y, x, i]; way[i + 1] = q[i] + 1
            d[y, x] = np.array(way)[d[y, x]]; c[y, x] = new
    return join(d, c)
# ---- the sand glows: in every cell of it some dots, short dashes on its lighter colour, have number 3, and nobody else has; the program changes their colour. ----
TOP, RINGS = 17, 12                     # the first of the eight rows; light runs outwards in rings around the fire
NOT = [(14, 25, 18)]                    # nor at the fire: columns from, to, down to row
GREEN, NOBODY = {5, 13, 12, 15, 1, 7}, {0}
def sandy(d, c, y, x, most): full = np.array([0, *c[y, x]])[d[y, x]]; return sum(np.isin(full, list(GREEN)).reshape(-1)) <= most and (full == 0).sum() <= 6
def ring(y, x): return min(RINGS - 1, int(np.hypot(x + .5 - 20, (y + .5 - 19) * 2.6) / 1.75))
def sand_cells(first, camp):            # -> cells for both pictures, and those that are sand only before the family comes: row, column
    a, b = split(first), split(camp); out = []
    for y in range(TOP, 25):
        for x in range(40):
            if THERE[False][y, x] or y >= LAST_ROW and THERE[True][y, x] or 14 <= x <= 25 and y <= 18 or not sandy(*a, y, x, 3): continue
            both = y >= LAST_ROW or not THERE[True][y, x] and sandy(*b, y, x, 2) and not any(l <= x <= r and y <= low for l, r, low in NOT); out.append((y, x, both))
    return [q[:2] for q in out if q[2]], [q[:2] for q in out if not q[2]]
def glints(p, cells, before):           # two colours stay, the third is the dashes'; before: the first pictures, there the dashes are the violet specks
    d, c = split(p); d, c = d.copy(), c.copy(); near = lambda v, k: min(k, key=lambda i: ((lin[i] - lin[v]) ** 2).sum()); hot = set()
    for y, x in cells:
        full = np.array([0, *c[y, x]])[d[y, x]]; n = {int(v): int((full == v).sum()) for v in set(full.reshape(-1).tolist()) - {0}}; specks = full == 14
        if before: n = {k: v for k, v in n.items() if k != 14} or {4: 1}
        keep = sorted(sorted(n, key=lambda v: -n[v])[:2], key=lambda v: (v not in (4, 10), v)); keep = (keep + keep)[:2]
        full = np.vectorize(lambda v: 0 if v == 0 else near(v, keep))(full); light = max(set(keep), key=lambda v: (lin[v] ** 2).sum()); r = ring(y, x); much = (.10 if before else .17) + .26 * max(0, 1 - r / 6)
        for l in range(8):              # dashes of two dots, sometimes one or three
            for k in range(4):
                gx, gy = x * 4 + k, y * 8 + l; h = lambda a, b: (np.sin(a * 127.1 + b * 311.7) * 43758.5453) % 1
                if full[l, k] == light and h((gx + int(h(gy, 7) * 5)) // 2, gy) < much or before and specks[l, k]: d[y, x, l, k] = 3
                else: d[y, x, l, k] = {0: 0, keep[0]: 1, keep[1]: 2}[int(full[l, k])] if full[l, k] != keep[0] else 1
        c[y, x] = (keep[0], keep[1], light if not before else 14 if r >= 5 else 4)
        if light not in (4, 11): hot.add((y, x))
    return join(d, c), hot
def crop(p, box): c, r, w, h = box; return b''.join(q[r:r + h, c:c + w].tobytes() for q in p)
def show(p): d, c = split(p); full = np.concatenate([np.zeros((25, 40, 1), int), c], -1); col = np.take_along_axis(full[:, :, None, :].repeat(8, 2), d, -1); return PAL[col.transpose(0, 2, 1, 3).reshape(200, 160).repeat(2, 1)]
if __name__ == '__main__':
    os.makedirs(GEN, exist_ok=True); out = lambda n, b: open(f'{GEN}/{n}', 'wb').write(bytes(b)); ready = lambda *a: join(*tidy(*split(with_dragons(picture(*a), len(a) > 2 and a[2], a[0] == 4))))
    small = [ready(k) for k in range(4)]; big = ready(4); fire = [ready(4, k) for k in (1, 2)]; shut = like(big, ready(4, 0, 1)); fire = [like(big, q) for q in fire]; small[1:] = [like(small[0], q) for q in small[1:]]; inc = []; lists = []
    if SAND:
        cells, more = sand_cells(small[0], big); small = [glints(q, cells + more, True)[0] for q in small]; big, hot = glints(big, cells, False); fire = [glints(q, cells, False)[0] for q in fire]; shut = glints(shut, cells, False)[0]
        # up to 256 places each: rows 17-22 first (only before the family comes, then all the time), then the last two rows
        up = [q for q in more if q[0] < LAST_ROW] + [q for q in cells if q[0] < LAST_ROW]; down = [q for q in cells + more if q[0] >= LAST_ROW]; assert not [q for q in more if q[0] >= LAST_ROW]
        for q in (up, down): lists.append(bytes((y - TOP if y < LAST_ROW else y - LAST_ROW) * 40 + x for y, x in q) + bytes(ring(y, x) | (16 if (y, x) in hot else 0) for y, x in q))
        inc += [f'SAND_MORE = {len([q for q in more if q[0] < LAST_ROW])}', f'SAND_UP = {len(up)}', f'SAND_DOWN = {len(down)}', f'SAND_TOP = {TOP}', f'RINGS = {RINGS}']; print('sand', len(up), len(down), 'hot', len(hot)); out('glow-up.bin', lists[0]); out('glow-down.bin', lists[1])
    for x, y, w, h in FACES[2:]:        # the small ones blink from the beginning: whatever is behind them, their eyes are the same bytes in all pictures
        s = np.s_[y:y + h, x:x + w]; colours = lambda p: np.take_along_axis(np.concatenate([np.zeros((25, 40, 1), int), split(p)[1]], -1)[:, :, None, :].repeat(8, 2), split(p)[0], -1)[s]; same = (colours(shut) != colours(big)).any((2, 3))
        for p in small:
            assert (colours(p) == colours(big))[same].all()
            for q, b in zip(p, big): q[s][same] = b[s][same]
    inc += [f'; made by place.py {KIND}', f'STAR_X = {STAR[0]}', f'STAR_Y = {STAR[1]}', f'LAST_ROW = {LAST_ROW}']
    for n, p in (('first', small[0]), ('camp', big)):
        for k, q in zip(('dots', 'screen', 'colour'), p):
            b = bytearray(q[9:].tobytes())
            if k == 'dots':             # tools/film.js leaves out rows of 512 zeros: now and then an empty cell gets dots, black ones
                last = 0
                for i in range(0, len(b), 8):
                    if any(b[i:i + 8]): last = i
                    elif i - last >= 400 and not p[1][9 + i // 320, i % 320 // 8] and not p[2][9 + i // 320, i % 320 // 8]: b[i] = 0x55; last = i
            assert b'\0' * 512 not in b, (n, k); out(f'{n}-{k}.bin', b)
    # pieces: another size of the star, another moment of the fire, closed eyes (only the cells around them)
    pieces = [('stage', q, STAGE_BOX) for q in small[1:]] + [('fire', q, FIRE_BOX) for q in fire]
    for x, y, w, h in FACES:
        diff = np.argwhere(np.any(shut[0][y:y + h, x:x + w] != big[0][y:y + h, x:x + w], -1) | (shut[1] != big[1])[y:y + h, x:x + w] | (shut[2] != big[2])[y:y + h, x:x + w]); a, b = diff.min(0), diff.max(0) + 1; pieces.append(('eyes', shut, (int(x + a[1]), int(y + a[0]), int(b[1] - a[1]), int(b[0] - a[0])))); print('eyes', pieces[-1][2])
    for n in ('stage', 'fire', 'eyes'): out(f'{n}.bin', b''.join(crop(p, b) for k, p, b in pieces if k == n))
    at = {'stage': 0, 'fire': 0, 'eyes': 0}; rows = []
    for k, p, (x, y, w, h) in pieces: rows.append((k, at[k], x, y, w, h)); at[k] += w * h * 10
    inc += ['.macro piece_table', *(f'        piece piece_{k} + {o}, {x}, {y}, {w}, {h}' for k, o, x, y, w, h in rows), '.endmacro', f'PIECES = {len(rows)}', 'STAGES = 0', 'FIRES = 3', 'EYES = 5', '.define SKY_ROWS ' + ', '.join(str(r * 40 + c) for r, c, _ in SKY if r * 40 + c < 256), '.define SKY_FAR ' + ', '.join(str(r * 40 + c - 256) for r, c, _ in SKY if r * 40 + c >= 256)]
    open(GEN + '/place.inc', 'w').write('\n'.join(inc) + '\n')
    print(KIND, {k: v for k, v in at.items()}, 'bytes of pieces')
    im = [show(p) for p in (*small, big, *fire, shut)]; s = Image.new('RGB', (4 * 648 + 8, 2 * 408 + 8), (60, 60, 60)); [s.paste(Image.fromarray(q.astype(np.uint8)).resize((640, 400), 0), (8 + i % 4 * 648, 8 + i // 4 * 408)) for i, q in enumerate(im)]; s.save(f'{ART}/{KIND}.png')
    print('dragons, dots in another colour (row, column, colour, the one it has):', sorted(LOSSES))
