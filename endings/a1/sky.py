#!/usr/bin/env python3
"""The other side (A1): characters and rows of the credits, the planet, the sprites of this part."""
import sys, os, subprocess; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'common')); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from planet import *
import sprites
GEN = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen'); out = lambda n, b: open(f'{GEN}/{n}', 'wb').write(bytes(b))
LOGO_MAX = 152
BLANK = 128                             # the empty character: its place is free in the planet's picture, too
F = font(); pack8 = lambda g: bytes(np.packbits(np.asarray(g).astype(np.uint8), axis=1)[:, 0])
# ---- the name of the game, from the opening picture (an earlier one, logo.png), without the stars and the hole ----
def logo():
    im = np.asarray(Image.open(os.path.dirname(os.path.abspath(__file__)) + '/logo.png').convert('RGB')).astype(int)[:56]; p = np.abs(im[:, :, None] - PAL[None, None].astype(int)).sum(3).argmin(2)[:, ::2]
    kind = np.zeros(p.shape, int); kind[p == 5] = 3; kind[(p == 13) | (p == 1)] = 1; kind[p == 11] = 2; kind[:, :6] = 0; kind[:, 155:] = 0
    for y in range(36, 56):                                                      # the hole's edge: brown becomes shadow where it touches green
        for x in range(1, 159):
            if p[y, x] in (8, 9) and (kind[y, x - 1] == 3 or kind[max(0, y - 1), x] in (2, 3)) and x < 128: kind[y, x] = 2
    kind[52:, 120:134][kind[52:, 120:134] == 2] = 0
    return kind
LOOK = []
class Chars:
    def __init__(self): self.free = [n for n in range(1, 256) if n not in (BLANK, 127)]; self.of = {bytes(8): BLANK}
    def put(self, g):
        if g not in self.of: self.of[g] = self.free.pop(0)
        return self.of[g]
def credits():                          # the logo's characters and rows; the letters come from the text block when the program runs
    ch = Chars(); data = []; k = logo(); cells = (k.reshape(7, 8, 40, 4).transpose(0, 2, 1, 3) * [64, 16, 4, 1]).sum(3).astype(np.uint8).reshape(280, 8); rows = []
    # the letters of the texts need characters, too: join those that differ least, until there are LOGO_MAX
    two = lambda c: np.unpackbits(c, axis=1).reshape(-1, 8, 4, 2) @ [2, 1]; u, name, count = np.unique(cells, axis=0, return_inverse=True, return_counts=True); name = name.reshape(-1); Z = PAL[[6, 13, 11, 5]].astype(float) / 255
    alive = [i for i in range(len(u)) if u[i].any()]; pic = Z[two(u)]; soft = lambda q: q + np.pad(q, ((0, 0), (0, 0), (1, 1), (0, 0)))[:, :, 2:] * .5 + np.pad(q, ((0, 0), (1, 1), (0, 0), (0, 0)))[:, 2:] * .5; view = soft(pic); lost = 0
    while len(alive) > LOGO_MAX:
        d = ((view[alive][:, None] - view[alive][None]) ** 2).sum((2, 3, 4)) * np.minimum(count[alive][:, None], count[alive][None]) + np.eye(len(alive)) * 1e9; a, b = np.unravel_index(d.argmin(), d.shape); a, b = alive[a], alive[b]
        if count[a] < count[b]: a, b = b, a
        lost += int((two(u[[a]]) != two(u[[b]])).sum() * count[b]); name[name == b] = a; count[a] += count[b]; alive.remove(b)
    cells = u[name]; print('logo: other double dots', lost)
    for y in range(7):                  # every row has characters of its own: they fade away one row after the other
        ch.of = {bytes(8): BLANK}; r = [ch.put(bytes(cells[y * 40 + x])) for x in range(40)]; x = 0; data += list(ch.of)[1:]; assert len(ch.of) <= 33
        while r[-1] == BLANK: r.pop()
        while r[0] == BLANK: r.pop(0); x += 1
        rows += [len(r), x] + r
    n = len(data); print('logo', n, 'characters', len(rows)); LOOK.append(cells); out('logo-rows.bin', bytes(rows)); out('logo-chars.bin', bytes(8) + b''.join(data)); return n
# ---- the planet: rows 5 to 21 of a multicolour picture ----
ROWS = 17; OPEN, ROLL = .30, .32         # how far the ring is open, how the planet leans
def mix(stops):
    lin = linear(PAL); xs = [s[0] for s in stops]; cs = np.array([lin[s[1]] for s in stops]); return lambda k: np.stack([np.interp(k, xs, cs[:, i]) for i in range(3)], -1)
def world():
    lin = linear(PAL); belts = mix([(-1, 4), (-.75, 4), (-.55, 10), (-.3, 8), (-.1, 7), (.05, 1), (.2, 7), (.4, 7), (.58, 10), (.72, 4), (1, 4)]); rg = mix([(0, 2), (.15, 10), (.35, 10), (.5, 7), (.62, 7), (.8, 10), (1, 2)])     # the home planet: yellow with a purple cap and a pink and yellow ring, as in the game and in ../a2
    img, cover = planet(320, ROWS * 8, 160, ROWS * 4, 49, 1.36, 2.35, OPEN, ROLL, (-.75, .35, .55), lambda h, n: belts(h), rg, lin[6], lin[0] * .8 + lin[6] * .06, seed=8)
    return multi_cells(img, None, cover, 6, colours=[0, 1, 2, 4, 6, 7, 8, 9, 10, 11, 12, 15])
def show(d, c, sky=6):
    full = np.zeros(d.shape, int)
    for y in range(d.shape[0]):
        for x in range(d.shape[1]): full[y, x] = sky if d[y, x] == 0 else c[y // 8, x // 4, d[y, x] - 1]
    return PAL[np.repeat(full, 2, 1)]
def planet_files():
    from itertools import permutations, product
    d, c = world(); d = d.copy(); flat = np.bincount(c.reshape(-1), minlength=16)
    # equal colours at the same place in neighbouring fields pack better: keep what the field before had
    before = [6, 6, 6]
    for y in range(ROWS):
        for x in range(40):
            s = np.s_[y * 8:y * 8 + 8, x * 4:x * 4 + 4]; have = [int(c[y, x, i]) if (d[s] == i + 1).any() else None for i in range(3)]; new = [None] * 3; way = {0: 0}
            for i in range(3):
                if have[i] is not None and have[i] in before and new[before.index(have[i])] is None: new[before.index(have[i])] = have[i]; way[i + 1] = before.index(have[i]) + 1
            for i in range(3):
                if have[i] is not None and i + 1 not in way: j = new.index(None); new[j] = have[i]; way[i + 1] = j + 1
            # The arrival has the screen with these colours at $4000, and while the picture comes up from below the chip shows its last row as letters from there (do_open): a field
            # whose number is 0-$18, $70-$7e or $80-$ff has nothing but zeros there
            fits = lambda n: not (0x19 <= (n[0] << 4 | n[1]) < 0x70 or (n[0] << 4 | n[1]) == 0x7f)
            if not fits([b if n is None else n for n, b in zip(new, before)]):
                ways = []
                for p in permutations(range(3)):           # slot i goes to p[i]; a slot that is not needed may have any colour
                    q = [None] * 3
                    for i in range(3): q[p[i]] = new[i]
                    for free in product(*[[q[i]] if q[i] is not None else [before[i], 0, 7] for i in range(3)]):
                        if fits(free): ways.append((sum(u != v for u, v in zip(free, before)), p, free))
                _, p, new = min(ways); new = list(new); way = {k: p[v - 1] + 1 if v else 0 for k, v in way.items()}
            new = [b if n is None else n for n, b in zip(new, before)]; q = d[s].copy(); d[s] = np.vectorize(lambda v: way.get(v, 0))(q); c[y, x] = new; before = new
    b = (d.reshape(ROWS * 8, 40, 4) * [64, 16, 4, 1]).sum(2).astype(np.uint8).reshape(ROWS, 8, 40).transpose(0, 2, 1).reshape(-1)
    scr = (c[..., 0] << 4 | c[..., 1]).astype(np.uint8); return d, c, b.tobytes(), scr.tobytes(), c[..., 2].astype(np.uint8).tobytes()
# ---- sprites: those of the tunnel again (OLD), and new ones ----
OLD, NEW = 80, 32
def stars(n):
    r = np.random.default_rng(n + 40); p = np.zeros((21, 24), int)
    for i in range(4): y, x = [(1, 3), (6, 18), (11, 8), (16, 19)][i][0] + r.integers(0, 4), [(1, 3), (6, 18), (11, 8), (16, 19)][i][1] + r.integers(-3, 4); p[y, x] = 1
    if n == 1: p[y - 1:y + 2, x] = 1; p[y, x - 1:x + 2] = 1
    return hires(p)
def glint(n):
    y, x = np.mgrid[0:21, 0:24]; dx, dy = np.abs(x - 11), np.abs(y - 10); r = [1, 3, 6][n]; return hires(((dx == 0) & (dy <= r)) | ((dy == 0) & (dx <= r)) | (dx + dy <= r // 3))
def pictures():
    old, new, pose = sprites.tunnel()[0], [], {'none': (0, 0)}
    def add(b):
        if b in old: return OLD + old.index(b)
        if b not in new: new.append(b)
        return NEW + new.index(b)
    def two(name, p): q = (p[:, :12], p[:, 12:]) if p.shape[1] > 12 else (p,); n = [add(sprite(k)) for k in q]; pose[name] = tuple((n + [0])[:2])
    full = sprites.full; boom = [np.vectorize(lambda c: {0: 0, 11: 1, 1: 3}.get(c, 2))(q[:, ::2]) for q in sheet('explosion', 24, 21, 6)]; turn = [np.vectorize(lambda c: {0: 0, 11: 1, 1: 3}.get(c, 2))(q[:, ::2]) for q in sheet('dragon-turn', 48, 21, 5)]
    star = [add(stars(n)) for n in (0, 1)]
    for t in range(3): two(f'R{t}', full(t, 0))
    def size(n, wing): w, h = [(19, 15), (15, 12), (12, 9), (9, 7), (6, 5)][n]; two(f'R{"abcde"[n]}{wing}', scaled(full(2 * wing if w > 12 else 0, 0)[:19], w, h, 24 if w > 12 else 12, 21))
    for n in range(5): size(n, 0); size(n, 1) if n < 3 else None
    for n, k in enumerate((1, 3)): two(f'puff{n}', boom[k])
    glints = [add(glint(n)) for n in (1, 2)]
    for t in range(3): two(f'L{t}', full(t, 0)[:, ::-1])
    two('R1o', full(1, 1)); two('L1o', full(1, 1)[:, ::-1])
    for n in (1, 2, 3): two(f'T{n}', turn[n])
    print('new sprites', len(new)); assert glints[1] == glints[0] + 1; return new, pose, star, glints
def strong(name, data):                 # for the unpacker in sky.s
    raw = f'{GEN}/{name}.raw'; open(raw, 'wb').write(data); subprocess.run(['node', ROOT + '/endings/common/strong.js', raw, f'{GEN}/{name}.pak'], check=True); os.remove(raw); print(name, len(data), '->', os.path.getsize(f'{GEN}/{name}.pak'))
if __name__ == '__main__':
    n = credits(); d, c, bitmap, screen, colour = planet_files(); open(GEN + '/logo.inc', 'w').write(f'; made by sky.py\nLOGO_CHARS = {n + 1}\n'); logo_chars = open(GEN + '/logo-chars.bin', 'rb').read()
    out('sky-colours.bin', screen + colour); strong('sky-3', bitmap)            # (what can lie in its place from the beginning is packed with the film, once is enough)
    if len(sys.argv) > 1:
        k = np.vstack([logo(), (np.unpackbits(LOOK[0], axis=1).reshape(7, 40, 8, 4, 2) @ [2, 1]).transpose(0, 2, 1, 3).reshape(56, 160)]); l = PAL[np.array([6, 13, 0, 5])[np.repeat(k, 2, 1)]]; Image.fromarray(np.vstack([l, show(d, c)])).resize((1280, (112 + ROWS * 8) * 4), 0).save(sys.argv[1])
