#!/usr/bin/env python3
"""The other side (A1): characters and rows of the credits, the planet, the sprites of this part."""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'common')); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from planet import *
import sprites
GEN = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen'); out = lambda n, b: open(f'{GEN}/{n}', 'wb').write(bytes(b))
BLANK = 128                             # the empty character: its place is free in the planet's picture, too
F = font(); pack8 = lambda g: bytes(np.packbits(np.asarray(g).astype(np.uint8), axis=1)[:, 0])
# ---- the name of the game, from the opening picture, without the stars and the hole ----
def logo():
    im = np.asarray(Image.open(ROOT + '/gfx/title/title-c64.png').convert('RGB')).astype(int)[:56]; p = np.abs(im[:, :, None] - PAL[None, None].astype(int)).sum(3).argmin(2)[:, ::2]
    kind = np.zeros(p.shape, int); kind[p == 5] = 3; kind[(p == 13) | (p == 1)] = 1; kind[p == 11] = 2; kind[:, :6] = 0; kind[:, 155:] = 0
    for y in range(36, 56):                                                      # the hole's edge: brown becomes shadow where it touches green
        for x in range(1, 159):
            if p[y, x] in (8, 9) and (kind[y, x - 1] == 3 or kind[max(0, y - 1), x] in (2, 3)) and x < 128: kind[y, x] = 2
    kind[52:, 120:134][kind[52:, 120:134] == 2] = 0
    return kind
def small(s): return [[('s', c) for c in s]]
BASE = dict(zip('ÁÉÍÓÖŐÚÜŰ', 'AEIOOOUUU'))
def large(s):                           # letters of 16 x 16 dots, their accents in a row of their own above
    return [[(('a', c, x) if c in BASE else ' ') for c in s for x in (0, 1)]] + [[(('b', BASE.get(c, c), y * 2 + x) if c != ' ' else ' ') for c in s for x in (0, 1)] for y in (0, 1)]
def accent(c):
    g = np.zeros((8, 16), int)
    if c in 'ÁÉÍÓÚ': bars = [(8, 0)]
    elif c in 'ŐŰ': bars = [(4, 0), (9, 0)]
    else: g[3:6, 3:6] = 1; g[3:6, 8:11] = 1; return g
    for x, _ in bars:
        for y in range(5): g[1 + y, x - y // 1 + 1:x - y // 1 + 4] = 1
    return g
def glyph(k):
    if k[0] == 's': return pack8(F[k[1]])
    if k[0] == 'a': return pack8(accent(k[1])[:, k[2] * 8:k[2] * 8 + 8])
    b = big(F[k[1]]); y, x = k[2] >> 1, k[2] & 1; return pack8(b[y * 8:y * 8 + 8, x * 8:x * 8 + 8])
class Chars:
    def __init__(self, free): self.free = list(free); self.of = {bytes(8): BLANK}
    def put(self, g):
        if g not in self.of: self.of[g] = self.free.pop(0)
        return self.of[g]
    def table(self): t = bytearray(2048); [t.__setitem__(slice(n * 8, n * 8 + 8), g) for g, n in self.of.items()]; return bytes(t)
def credits():
    ch = Chars([n for n in range(256) if n not in (BLANK, 127)]); rows = []                  # (first column, characters, colour)
    k = logo(); cells = (k.reshape(7, 8, 40, 4).transpose(0, 2, 1, 3) * [64, 16, 4, 1]).sum(3).astype(np.uint8).reshape(280, 8); used = np.unique(cells, axis=0); print('logo', len(used), 'characters')
    for y in range(7): rows.append((0, [ch.put(bytes(cells[y * 40 + x])) for x in range(40)], 13))
    def gap(n): rows.extend([(0, [], 1)] * n)
    def text(l, colour):
        for r in l: rows.append(((40 - len(r)) // 2, [BLANK if c == ' ' or c[1] == ' ' else ch.put(glyph(c)) for c in r], colour))
    gap(6)
    for head, name in (('ÍRTA', 'BLZ ÉS CLAUDE'), ('TÖRTÉNET ÉS ÖTLETEK', 'BLZ'), ('PROGRAM, RAJZ, HANG', 'CLAUDE')): text(small(head), 3); text(large(name), 1); gap(5)
    text(small('KÖSZÖNJÜK,'), 3); gap(1); text(small('HOGY VELÜNK REPÜLTÉL!'), 7); print('credits', len(ch.of), 'characters', len(rows), 'rows')
    data = bytearray()
    for x, r, c in rows:
        while r and r[-1] == BLANK: r = r[:-1]
        while r and r[0] == BLANK: r = r[1:]; x += 1
        data += bytes([len(r)] + ([c, x] + r if r else []))
    out('credits.bin', data); out('sky-chars.bin', ch.table()); return len(rows)
# ---- the planet: rows 5 to 21 of a multicolour picture ----
ROWS = 17
def mix(stops):
    lin = linear(PAL); xs = [s[0] for s in stops]; cs = np.array([lin[s[1]] for s in stops]); return lambda k: np.stack([np.interp(k, xs, cs[:, i]) for i in range(3)], -1)
def world():
    lin = linear(PAL); belts = mix([(-1, 3), (-.62, 14), (-.40, 3), (-.18, 13), (.02, 1), (.16, 13), (.34, 3), (.52, 14), (.7, 3), (.86, 13), (1, 1)]); rg = mix([(0, 8), (.12, 8), (.3, 7), (.5, 1), (.64, 7), (.8, 8), (1, 9)])
    img, cover = planet(320, ROWS * 8, 160, ROWS * 4, 52, 1.33, 2.62, .25, -.27, (-.62, .45, .62), lambda h, n: belts(h), rg, lin[6], lin[0] * .8 + lin[6] * .06)
    return multi_cells(img, None, cover, 6, colours=[0, 1, 3, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15])
def show(d, c, sky=6):
    full = np.zeros(d.shape, int)
    for y in range(d.shape[0]):
        for x in range(d.shape[1]): full[y, x] = sky if d[y, x] == 0 else c[y // 8, x // 4, d[y, x] - 1]
    return PAL[np.repeat(full, 2, 1)]
def planet_files():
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
            new = [b if n is None else n for n, b in zip(new, before)]; q = d[s].copy(); d[s] = np.vectorize(lambda v: way.get(v, 0))(q); c[y, x] = new; before = new
    b = (d.reshape(ROWS * 8, 40, 4) * [64, 16, 4, 1]).sum(2).astype(np.uint8).reshape(ROWS, 8, 40).transpose(0, 2, 1).reshape(-1)
    scr = (c[..., 0] << 4 | c[..., 1]).astype(np.uint8); return d, c, b.tobytes(), scr.tobytes(), c[..., 2].astype(np.uint8).tobytes()
# ---- sprites: 18 that stay while the planet's picture takes the place of the rest, and the others ----
STAY, REST = 238, 192
def stars(n):
    r = np.random.default_rng(n + 40); p = np.zeros((21, 24), int)
    for i in range(4): y, x = [(1, 3), (6, 18), (11, 8), (16, 19)][i][0] + r.integers(0, 4), [(1, 3), (6, 18), (11, 8), (16, 19)][i][1] + r.integers(-3, 4); p[y, x] = 1
    if n == 1: p[y - 1:y + 2, x] = 1; p[y, x - 1:x + 2] = 1
    return hires(p)
def glint(n):
    y, x = np.mgrid[0:21, 0:24]; dx, dy = np.abs(x - 11), np.abs(y - 10); r = [1, 3, 6][n]; return hires(((dx == 0) & (dy <= r)) | ((dy == 0) & (dx <= r)) | (dx + dy <= r // 3))
def pictures():
    stay, rest, pose = [], [], {'none': (0, 0)}
    def add(l, first, b):
        for m, f in ((stay, STAY), (rest, REST)):
            if b in m: return f + m.index(b)
        l.append(b); return first + len(l) - 1
    def two(l, first, name, p):
        q = (p[:, :12], p[:, 12:]) if p.shape[1] > 12 else (p,); n = [add(l, first, sprite(k)) for k in q]; pose[name] = tuple((n + [0])[:2])
    full = sprites.full; boom = [np.vectorize(lambda c: {0: 0, 11: 1, 1: 3}.get(c, 2))(q[:, ::2]) for q in sheet('explosion', 24, 21, 6)]; turn = [np.vectorize(lambda c: {0: 0, 11: 1, 1: 3}.get(c, 2))(q[:, ::2]) for q in sheet('dragon-turn', 48, 21, 5)]
    star = [add(stay, STAY, stars(n)) for n in (0, 1)]
    for t in range(3): two(stay, STAY, f'R{t}', full(t, 0))
    def size(l, first, n, wing):
        w, h = [(19, 15), (15, 12), (12, 9), (9, 7), (6, 5)][n]; q = scaled(full(2 * wing, 0)[:19], w, h, 24 if w > 12 else 12, 21); two(l, first, f'R{"abcde"[n]}{wing}', q)
    size(stay, STAY, 0, 0); size(stay, STAY, 1, 0)
    for n in (2, 3, 4): size(stay, STAY, n, 0); size(stay, STAY, n, 1) if n < 3 else None
    for n, k in enumerate((1, 3)): two(stay, STAY, f'puff{n}', boom[k])
    glints = [add(stay, STAY, glint(n)) for n in (1, 2)]; print('sprites that stay', len(stay))
    for t in range(3): two(rest, REST, f'L{t}', full(t, 0)[:, ::-1])
    two(rest, REST, 'R1o', full(1, 1)); two(rest, REST, 'L1o', full(1, 1)[:, ::-1])
    for n in (1, 2, 3): two(rest, REST, f'T{n}', turn[n])
    size(rest, REST, 0, 1); size(rest, REST, 1, 1); print('other sprites', len(rest)); return stay, rest, pose, star, glints
if __name__ == '__main__':
    n = credits(); d, c, bitmap, screen, colour = planet_files()
    ch = Chars(range(129, 200)); s = 'ODAÁT IS VAN ZSÍR!'; final = [[BLANK if q == ' ' else ch.put(glyph(q)) for q in r] for r in large(s)]; print('last line', len(ch.of), 'characters')
    out('last-line.bin', bytes(final[0] + final[1] + final[2])); assert len(ch.of) <= 40; chars = ch.table()[1024:1024 + 40 * 8]
    out('planet.bin', bitmap); parts = {'chars': open(GEN + '/sky-chars.bin', 'rb').read(), 'bitmap': bitmap, 'screen': screen, 'colour': colour, 'last': chars}
    stay, rest, pose, star, glints = pictures(); assert len(stay) <= 18 and len(rest) <= 46; parts['sprites'] = b''.join(rest); old, _, _ = sprites.tunnel(); new = [q for q in stay if q not in old]; parts['stay'] = b''.join(new); from_old = [old.index(q) if q in old else 128 + new.index(q) for q in stay]; out('stay-from.bin', bytes(from_old).ljust(18, b'\xff'))
    for k, v in parts.items(): z = pack(v); out(f'sky-{k}.lz', z); print(k, len(v), '->', len(z))
    out('credits.lz', pack(open(GEN + '/credits.bin', 'rb').read())); print('credits', os.path.getsize(GEN + '/credits.bin'), os.path.getsize(GEN + '/credits.lz'))
    if len(sys.argv) > 1:
        k = logo(); l = PAL[np.array([6, 13, 0, 5])[np.repeat(k, 2, 1)]]; Image.fromarray(np.vstack([l, show(d, c)])).resize((1280, (56 + ROWS * 8) * 4), 0).save(sys.argv[1])
