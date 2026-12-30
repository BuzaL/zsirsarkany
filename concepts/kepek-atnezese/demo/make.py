#!/usr/bin/env python3
"""kepek-demo: everything that demo.s shows.   make.py [prg]        (in the project's folder: build/ has to be there, and a build with the proposals in NEW=folder/build)
Writes $WORK (/tmp/kepek-demo): demo.inc, tables.inc, *.bin, demo.prg, and ../kepek-demo.d64"""
import os, sys, re, subprocess, random, math; import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); UP = os.path.dirname(HERE); ROOT = os.path.abspath(UP + '/../..'); W = os.environ.get('WORK', '/tmp/kepek-demo'); os.makedirs(W, exist_ok=True); sys.path[:0] = [UP + '/sarkanyok', ROOT + '/endings/common']
import rajzol
from PIL import Image
inc = open(ROOT + '/build/gfx.inc').read(); C = {k: int(v) for k, v in re.findall(r'^(\w+) = (\d+)', inc, re.M)}
# ---- pictures ------------------------------------------------------------------------------------
def pack(a): a = np.asarray(a).reshape(21, 12); return bytes((a.reshape(21, 3, 4) * [64, 16, 4, 1]).sum(2).astype(np.uint8).reshape(-1)) + b'\0'
def blocks(f):
    o = {}; cur = None
    for l in open(f):
        l = l.strip()
        if l[:1] == '@': cur = o[l[1:]] = []
        elif l and l[0] != '#': cur.append(['.kgw'.index(c) for c in l])
    return {k: np.array(v) for k, v in o.items()}
def turning(f):
    im = np.asarray(Image.open(f).convert('RGB')).astype(int); kind = lambda p: 0 if p.sum() < 60 else 3 if p.min() > 200 else 1 if p.max() - p.min() < 12 else 2; o = []
    for i in (1, 2, 3):
        a = np.array([[kind(im[1 + y, 1 + i * 49 + x * 2]) for x in range(24)] for y in range(21)]); o += [pack(a[:, :12]), pack(a[:, 12:])]
    return o
def side(t, h): return [pack(p) for p in t] + [pack(p) for p in h] + [pack(p[:, ::-1]) for p in t] + [pack(p[:, ::-1]) for p in h]           # tails, heads to the right; to the left
pics, at = [], {}
def add(n, l): at[n] = len(pics); pics.extend(l)
ship = blocks(ROOT + '/gfx/ship.txt'); small = blocks(ROOT + '/gfx/small.txt'); new = blocks(UP + '/uj/small.txt')
add('OLD', side([ship[f'TAIL{i}'] for i in range(3)], [ship['HEAD0'], ship['HEAD1']])); add('OLDTURN', turning(ROOT + '/gfx/sheets/dragon-turn.png'))
for n, f in zip('ABCD', rajzol.C4): s = blocks(f'{UP}/sarkanyok/{n}/ship.txt'); add(n, side([s[f'TAIL{i}'] for i in range(3)], [s['HEAD0'], s['HEAD1']]))
add('TURN', turning(UP + '/uj/dragon-turn.png'))
n = C['SPR_BIG'] - C['SPR_FLAME']; q = 2 * C['BIG_FRAMES']; f = np.fromfile(ROOT + '/build/sprites.bin', np.uint8); game = np.zeros((n + 2 * q, 63), np.uint8); game[:n] = f[:n * 63].reshape(3, n, 21).transpose(1, 2, 0).reshape(n, 63); p = n * 63
for s in (0, 1): game[n + s::2] = f[p:p + q * 63].reshape(3, q, 21).transpose(1, 2, 0).reshape(q, 63); p += q * 63
G = lambda name, k=1: [bytes(game[C['SPR_' + name] - C['SPR_FLAME'] + i]) + b'\0' for i in range(k)]
add('FLAME', G('FLAME', 4))
for k in ('SMALL', 'MEDIUM1', 'MEDIUM2'): add(k, G(k, C[k + '_FRAMES']))
add('BIG', G('BIG', 4 * C['BIG_FRAMES'])); add('BOOM', G('EXPLOSION', 5)); add('OLDGREASE', G('GREASE')); add('OLDSHIELD', G('SHIELD')); add('OLDBOMB', G('BOMB'))
from grease import BIGGER, SMALLER, GLINT                                  # drawings of the drop
drop = new['GREASE']; add('GREASE', [pack(drop)] + [pack(g) for g in GLINT] + [pack(SMALLER), pack(BIGGER)]); add('SHIELD', [pack(new['SHIELD'])])
def bomb(k): b = new['BOMB'].copy(); b[:3, 7:] = np.array([[[0,0,3,0,0],[0,3,3,3,0],[3,0,3,0,0]], [[0,3,0,3,0],[0,0,3,0,0],[3,3,0,3,0]]][k]); return pack(b)
add('BOMB', [bomb(0), bomb(1)]); NORMAL = len(pics)
hole = lambda f: [open(f, 'rb').read()[i * 64:i * 64 + 64] for i in range(18)]
work = os.environ.get('NEW', '/tmp/look/w/build') + '/..'
add('HOLEOLD', hole(ROOT + '/endings/arrive/gen/hole.bin')); add('HOLENEW', hole(work + '/endings/arrive/gen/hole.bin'))
def spun():
    s = blocks(UP + '/sarkanyok/A/ship.txt'); whole = np.hstack([s['TAIL1'], s['HEAD0']]); o = []
    for f in range(10):                                                                             # as tools/gfx.js
        a, k = f * .7, 1 / (.62 * (1 - f / 11)); px = np.zeros((21, 12), int)
        for y in range(21):
            for i in range(12):
                x, yy = (i * 2 + 1 - 12) * k, (y - 10) * k; X, Y = x * math.cos(a) + yy * math.sin(a), -x * math.sin(a) + yy * math.cos(a); c, r = math.floor(X / 2 + 12), math.floor(Y + 11)
                if 0 <= c < 24 and 0 <= r < 21: px[y, i] = whole[r, c]
        o.append(pack(px))
    return o
add('SPUN', spun()); open(W + '/sprites.bin', 'wb').write(b''.join(pics)); print(len(pics), 'sprites,', NORMAL, 'for the rounds'); assert NORMAL <= 208
film = [*range(at['HOLEOLD'], at['HOLEOLD'] + 36), *range(at['SPUN'], at['SPUN'] + 10), *[at['A'] + i for i in (0, 3, 1, 3, 2, 3)]]; FILM = {p: 48 + i for i, p in reversed(list(enumerate(film)))}; assert len(film) < 64
# the planet of the film, out of its picture
shot = np.load(HERE + '/bolygo.npy')[35:235, 32:352]; T, R = 6, 16; bits, scr, col = bytearray(), bytearray(), bytearray()
for cy in range(T, T + R):
    for cx in range(40):
        c = shot[cy * 8:cy * 8 + 8, cx * 8 + 1:cx * 8 + 8:2]; u = [int(v) for v in np.unique(c) if v != 6]
        if cx < 5 or cx > 33 or len(u) > 3: u = []; c = np.full((8, 4), 6)
        u += [0] * (3 - len(u)); m = {6: 0, u[2]: 3, u[1]: 2, u[0]: 1}; m[6] = 0; bits += bytes(int(sum(m[int(v)] << (6 - 2 * i) for i, v in enumerate(r))) for r in c); scr.append(u[0] << 4 | u[1]); col.append(u[2])
for n, d in (('bits', bits), ('screen', scr), ('colours', col)): open(f'{W}/planet-{n}.bin', 'wb').write(d)
# ---- characters ------------------------------------------------------------------------------------
font = {}
def readfont(f):
    names = []; rows = []
    for l in open(f, encoding='utf8'):
        l = l.rstrip('\n')
        if l.startswith('# ') or not l.strip(): continue
        if l[0] == '@': names = l[1:]; rows = []
        else:
            rows.append(l.split(' '))
            if len(rows) == 8:
                for i, c in enumerate(names): font.setdefault(c, [int(r[i].replace('.', '0').replace('#', '1'), 2) for r in rows])
readfont(work + '/gfx/font.txt'); chars = [[0] * 8]; put = lambda c: chars.append(list(c)) or len(chars) - 1
left, right = [], []
def movers(f):                                                    # eight places, one pixel apart
    first = len(left)
    for ph in range(8):
        for cx, l in ((0, left), (1, right)): c = [sum(128 >> x for x in range(8) if f(cx * 8 + x - ph, y, ph)) for y in range(8)]; l.append(put(c) if any(c) else 0)
    return first + 1
def old(X, y, ph):
    Y = y - 1; a = -ph * math.pi / 12
    if not (0 <= X < 6 and 0 <= Y < 6): return False
    dx, dy = X - 2.5, Y - 2.5; an = math.atan2(dy, dx) - a
    if math.hypot(dx, dy) > 2.75 + .55 * math.sin(an * 3 + .5): return False
    px, py = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a); return not (abs(px - .9) < .75 and abs(py + .4) < .75) and not (dx + dy > 2.2 and (X + Y) % 2)
def fresh(X, y, ph):
    Y = y - 1; a = -ph * math.pi / 12; dx, dy = X - 2.5, Y - 2.5; return 0 <= X < 6 and 0 <= Y < 6 and math.hypot(dx, dy) <= 2.95 + .4 * math.sin((math.atan2(dy, dx) - a) * 3 + .5)
PEB_OLD, PEB_NEW, STAR = movers(old), movers(fresh), movers(lambda X, y, ph: X == 0 and y == 3); MOVER_CHARS = len(chars)
gc = np.fromfile(ROOT + '/build/chars.bin', np.uint8).reshape(-1, 8); CH_BEAM = len(chars); [put(gc[C['CH_BEAM'] + i]) for i in range(16)]; CH_BEAM_LOW = len(chars); [put(gc[C['CH_BEAM_LOW'] + i]) for i in range(6)]; BLOCK = put([255] * 8)
code = {' ': 255}
def letters(s):
    for c in s:
        if c not in code: code[c] = put(font[c])
    return [code[c] for c in s]
big = {}
def doubled(c):                                                   # as the show writes: twice as big, round corners
    if c == ' ': return [0, 0, 0, 0]
    if c not in big:
        g = np.array([[v >> (7 - x) & 1 for x in range(8)] for v in font[c]]); b = np.kron(g, np.ones((2, 2), int)); at_ = lambda y, x: 0 <= y < 8 and 0 <= x < 8 and g[y, x]
        for y in range(8):
            for x in range(8):
                for dy in (0, 1):
                    for dx in (0, 1):
                        sy, sx = dy * 2 - 1, dx * 2 - 1; v, h, d = at_(y + sy, x), at_(y, x + sx), at_(y + sy, x + sx)
                        if g[y, x] and not v and not h and not d: b[y * 2 + dy, x * 2 + dx] = 0
                        if not g[y, x] and v and h and not d: b[y * 2 + dy, x * 2 + dx] = 1
        big[c] = []
        for cy in (0, 8):
            for cx in (0, 8):
                q = [int(''.join(map(str, b[cy + y, cx:cx + 8])), 2) for y in range(8)]; big[c].append(next((i for i in range(MOVER_CHARS, len(chars)) if chars[i] == q), None) or (put(q) if any(q) else 0))
    return big[c]
# ---- lists of pictures: (picture, colour or 0, frames), at the end where it goes on or $ff -------------------------------------------
lists, lp, li, lt = {}, [], [], []
def seq(n, items, loop=True):
    lists[n] = len(lp)
    for p, c, t in items: lp.append(p); li.append(c); lt.append(t)
    lp.append(lists[n] if loop else 255); li.append(0); lt.append(0)
lp.append(0); li.append(0); lt.append(1)
for k, t in (('SMALL', 4), ('MEDIUM1', 6), ('MEDIUM2', 6)): seq(k, [(at[k] + i, 0, t) for i in range(C[k + '_FRAMES'])])
for part in range(4): seq(f'BIG{part}', [(at['BIG'] + i * 4 + part, 0, 8) for i in range(C['BIG_FRAMES'])])
seq('BOOM', [(at['BOOM'] + i, 7, 3) for i in range(5)], False)
Gr = at['GREASE']; seq('G_OLD', [(at['OLDGREASE'], 7, 200)]); seq('G_STILL', [(Gr, 7, 200)]); n = len(GLINT)
seq('G_GLINT', [(Gr, 7, 60)] + [(Gr + 1 + i, 7, 3) for i in range(n)]); seq('G_SIZE', [(Gr, 7, 8), (Gr + n + 2, 7, 10), (Gr, 7, 8), (Gr + n + 1, 7, 10)]); seq('G_INK', [(Gr, 7, 22), (Gr, 1, 4), (Gr, 7, 5), (Gr, 1, 4)]); 
seq('S_OLD', [(at['OLDSHIELD'], 3, 200)]); seq('S_NEW', [(at['SHIELD'], 3, 200)]); seq('B_OLD', [(at['OLDBOMB'], 10, 200)]); seq('B_NEW', [(at['BOMB'], 10, 5), (at['BOMB'] + 1, 10, 5)])
# ---- scenes -----------------------------------------------------------------------------------------------------------------------------
S = [round(63 * math.sin(i * math.pi / 128)) for i in range(256)]; KINDS = 'end actor seq kill fire colour turn text dragon shield mover speed big hole char film wait clear ink'.split()
ALL = [5, 10, 14, 13, 7, 3, 4, 8, 15, 1, 2, 6]; lo, hi = lambda v: v & 255, lambda v: v >> 8 & 255
class Scene:
    def __init__(self, title, frames, film=0): self.e = []; self.film = film; self.frames = frames; self.title = title; SCENES.append(self)
    def at(self, t, kind, *a): self.e.append((t, len(self.e), [KINDS.index(kind), *[x if isinstance(x, str) else int(x) & 255 for x in a]])); return self
    def text(self, row, col, colour, s, t=0): return self.at(t, 'text', row, col, colour, *letters(s), 0)
    def mid(self, row, colour, s, t=0): return self.text(row, (40 - len(s)) // 2, colour, s, t)
    def dragon(self, n, kind, on, col, face, cx, ax, px, sx, cy, ay, py, sy, t=0): return self.at(t, 'dragon', n, on, at[kind], at['OLDTURN' if kind == 'OLD' else 'TURN'], col, face, cx, ax, px, lo(sx), hi(sx), cy, ay, py, lo(sy), hi(sy))
    def data(self):
        out, now = [], 0
        for t, _, b in sorted((x for x in self.e if x[0] < self.frames), key=lambda x: x[:2]):
            while t - now > 255: out += [255, KINDS.index('wait')]; now += 255
            out += [t - now, *b]; now = t
        while self.frames - now > 255: out += [255, KINDS.index('wait')]; now += 255
        return out[1:] + [self.frames - now, 0]                       # (the first event comes at once)
    def stars(self, rows, first=26, n=10):
        r = random.Random(3)
        for i in range(n): self.at(0, 'mover', first + i, STAR, r.choice(rows), r.randrange(40), r.choice((40, 70, 110, 170)), r.choice((11, 12, 15, 14)))
SCENES = []; foot = lambda s, n: s.mid(24, 12, 'TŰZ: TOVÁBB   BALRA: VISSZA')
# 1: all together
s = Scene('ot', 520); s.mid(0, 1, 'KIS SÁRKÁNY: MOST ÉS NÉGY TERV'); foot(s, 1); s.stars([3, 7, 11, 15, 19, 23, 22])
for i, (k, name) in enumerate((('OLD', 'MOST'), ('A', 'A'), ('B', 'B'), ('C', 'C'), ('D', 'D'))):
    y = 50 + 33 * i + 7 + (0 if i else 3); s.text(((y + 5 - 50) >> 3), 0, 7 if i else 15, name)
    s.dragon(i, k, 2 + i, 5, 0, 66, 1, 192 + i * 9, 0x90, y + 3, 4, i * 50, 0x280); t = 40 + i * 7
    while t < 200: s.at(t, 'fire', i); t += 22
    s.at(212, 'turn', i); t = 236 + i * 7
    while t < 350: s.at(t, 'fire', i); t += 22
    s.at(362, 'turn', i); s.text(((y + 5 - 50) >> 3), 0, 7 if i else 15, name, 384)
    for j, c in enumerate(ALL[1:]): s.at(376 + j * 14, 'colour', i, c)
    for t in (420, 460, 500): s.at(t + i * 5, 'fire', i)
# 2-5: one at a time, among rocks
def play(kind, name, colour):
    s = Scene('jatek ' + kind, 260); s.mid(0, 7, name); foot(s, 0); s.stars(list(range(2, 23)), n=8); rnd = random.Random(12); cx, ax, px, sx, cy, ay, py, sy = 44, 2, 0, 0x120, 128, 0, 200, 0x130
    s.dragon(0, kind, 1, colour, 0, cx, ax, px, sx, cy, ay, py, sy)
    xs, ys = [], []; a, b = px << 8, py << 8
    for t in range(700): a = a + sx & 65535; b = b + sy & 65535; xs.append(cx + (S[a >> 8] >> ax)); ys.append(cy + (S[b >> 8] >> ay))
    rocks = []; busy = {}; W_ = {'SMALL': 6, 'MEDIUM1': 10, 'MEDIUM2': 10}; H_ = {'SMALL': 11, 'MEDIUM1': 19, 'MEDIUM2': 19}
    def spawn(t, x=176):
        k = rnd.choice(('SMALL', 'SMALL', 'MEDIUM1', 'MEDIUM2')); band = rnd.randrange(6); v = -(0xb0 + rnd.randrange(0x90)); c = rnd.choice((12, 8, 15, 14, 12, 10, 4, 13)); slot = next((band * 5 + i for i in range(5) if busy.get(band * 5 + i, -1) < t), None)
        if slot is None: return
        y = 50 + 33 * band + 6; end = t + int((x - 2) * 256 / -v) + 2
        for u in range(max(t, 0), end):                             # not one that would hit the dragon
            X = x + v * (u - t) / 256
            if u < 700 and xs[u] - 8 < X < xs[u] + 25 and ys[u] - H_[k] - 4 < y < ys[u] + 21 and u < 330 and X < xs[u] + 14: return
        busy[slot] = end; rocks.append([t, slot, k, x, v, y, c, end])
    for i in range(9): spawn(0, rnd.randrange(80, 175))
    for t in range(6, 330, 11): spawn(t)
    # a big one: four sprites in two bands
    for t0, band, c in ((46, 3, 15),):                             # both bands hold the same four sprites, as in the game: then the change between them does not show
        own = [b * 5 + i for b in (band, band + 1) for i in range(4)]; rocks = [r for r in rocks if r[1] not in own]; v = -0x100
        for b in (band, band + 1):
            for i in range(4): s.at(t0 + 12 * (i % 2), 'actor', b * 5 + i, 177, lo(v), hi(v), 50 + 33 * band + 12 + (i // 2) * 21, 128, lists[f'BIG{i}'], c)
    pause = 0; gone = {}
    for t in range(12, 170):
        pause -= 1
        if pause > 0: continue
        for r in sorted(rocks, key=lambda r: r[3] + r[4] * (t - r[0]) / 256):
            if id(r) in gone or not r[0] <= t < r[7]: continue
            x = r[3] + r[4] * (t - r[0]) / 256; m = ys[t] + 13
            if xs[t] + 26 < x < 168 and r[5] - 2 < m < r[5] + H_[r[2]] + 4:
                f = t
                while True:                                        # the tip: four columns every second frame
                    f += 1; tip = xs[t] + 12 + (f - t) * 8; X = r[3] + r[4] * (f - r[0]) / 256
                    if tip >= X: break
                gone[id(r)] = f; s.at(t, 'fire', 0); pause = 14; s.at(f, 'seq', r[1], lists['BOOM']); s.at(f, 'speed', r[1], lo(r[4] // 2), hi(r[4] // 2), 0, 0); break
    for r in rocks: s.at(r[0], 'actor', r[1], r[3], lo(r[4]), hi(r[4]), r[5], rnd.randrange(32), lists[r[2]], r[6])
    for i in range(9): s.at(0, 'mover', i, PEB_NEW, rnd.randrange(2, 23), rnd.randrange(40), 0x40 + rnd.randrange(0x80) , rnd.choice((15, 12, 8, 10)))
    s.at(180, 'turn', 0); s.at(212, 'turn', 0)
for k, n, c in (('A', '"A" TERV JÁTÉK KÖZBEN', 5), ('B', '"B" TERV JÁTÉK KÖZBEN', 5), ('C', '"C" TERV JÁTÉK KÖZBEN', 5), ('D', '"D" TERV JÁTÉK KÖZBEN', 5)): play(k, n.replace('"', ''), c)
# 6: pebbles
s = Scene('kavics', 260); s.mid(0, 1, 'KAVICSOK'); foot(s, 0); s.text(2, 1, 15, 'MOST'); s.text(13, 1, 7, 'ÚJ'); r = random.Random(5)
for half, (k, rows) in enumerate(((PEB_OLD, range(3, 11)), (PEB_NEW, range(14, 22)))):
    r = random.Random(5); rr = [*rows, *rows][:13]
    for i in range(13): s.at(0, 'mover', half * 13 + i, k, rr[i], r.randrange(40) if i < 8 else (r.randrange(40)), (0x20 + r.randrange(0x40)) if i % 6 else 0xa0, (15, 12, 8, 10)[r.randrange(4)])
# 7, 8: the hole
hx, hy = open(ROOT + '/endings/arrive/gen/hole-x.bin', 'rb').read()[:-1], open(ROOT + '/endings/arrive/gen/hole-y.bin', 'rb').read()[:-1]; hx, hy = [[int(round(v)) for v in np.interp(np.arange(0, len(h) - 1, .5), np.arange(len(h)), list(h))] for h in (hx, hy)]; way = [v for a, b in zip(hx, hy) for v in (a, b)] + [0, 0]     # (an entry for two pictures)
def victim():                                                     # it flies there, looks, and falls in: as in the film
    o = []; n = len(hx)
    for f in range(0, n, 2):
        cx, cy = hx[f] + 18, hy[f] + 31; f0 = 200
        if f < f0: x = 40 + 12 * math.sin(f / 60); y = 96 + 8 * math.sin(f / 23); flap = [0, 1, 2, 1][f // 7 % 4]; o += [int(x), int(y), FILM[at['A'] + flap], 1]
        elif f < f0 + 60:
            u = (f - f0) / 60; x0, y0 = 40 + 12 * math.sin(f0 / 60), 96 + 8 * math.sin(f0 / 23); d = math.hypot(x0 - cx, y0 - cy) * (1 - u) ** 1.25; w = math.atan2(y0 - cy, x0 - cx) - 1.9 * math.pi * u ** 1.6; x, y = cx + d * math.cos(w), cy + d * .72 * math.sin(w)
            o += [max(1, min(175, int(x))), max(40, min(210, int(y) - 10)), FILM[at['SPUN'] + min(9, int(u * 10))], 0]
        else: o += [1, 1, 0, 0]
    return o + [0, 0, 0, 0]
vic = victim()
for k, n, c in ((0, 'AZ ELTÉVEDT FEKETE LYUK: MOST', 1), (1, 'AZ ELTÉVEDT FEKETE LYUK: ÚJ', 7)):
    s = Scene('lyuk', 345, 1); s.mid(23, c, n); s.at(0, 'hole', k, '<way', '>way'); s.at(0, 'film', '<victim', '>victim')
    s.at(0, 'ink', 8); s.at(258, 'ink', 7); s.at(264, 'ink', 8); s.at(270, 'ink', 7); s.at(276, 'ink', 8)
# 9: the drop
s = Scene('zsir', 270); s.mid(0, 1, 'A ZSÍR'); foot(s, 0); s.stars(range(2, 23))
for b, (k, n) in enumerate((('G_OLD', 'MOST'), ('G_STILL', 'ÚJ'), ('G_GLINT', 'CSILLAN'), ('G_SIZE', 'LÜKTET: MÉRET'), ('G_INK', 'LÜKTET: FÉNY'))):
    y = 50 + 33 * b + 10; s.text((33 * b + 7) >> 3, 1, 7 if b else 15, n)
    for i in range(5): s.at(0, 'actor', b * 5 + i, 88 + i * 21, lo(-0x40), 255, y, i * 7, lists[k], 7)
# 10: name entry
FIVE = (7, 15, 8, 13, 5); NAMES = ('ZSUZSI', 'BLZ', 'CLAUDE', 'LILLA', 'PETI'); POINTS = ('324150', '100000', '080000', '060000', '050000')
s = Scene('nev', 180); s.mid(0, 1, 'NÉVBEÍRÁS'); foot(s, 0); s.text(6, 14, 7, 'AZ 5 LEGJOBB')
for i in range(5): s.text(9 + 2 * i, 10, FIVE[i], f'{i + 1}'); s.text(9 + 2 * i, 24, FIVE[i], POINTS[i]); s.text(9 + 2 * i, 12, FIVE[i], NAMES[i]) if i else None
t = 10
for i, c in enumerate(NAMES[0] + ' '):
    for b in range(2): s.at(t, 'char', 9, 12 + i, 7, BLOCK); s.at(t + 9, 'char', 9, 12 + i, 7, 0); t += 16
    if c != ' ': s.at(t, 'char', 9, 12 + i, 7, *letters(c))
# 11: the show
s = Scene('musor', 420); foot(s, 0); TWO = ((7, 8), (1, 15), (10, 8), (13, 5), (5, 5)); r = ['1 BLZ    100000', '2 CLAUDE 080000', '3 LILLA  060000', '4 PETI   050000', '5 VILI   040000']
def line(row, text, two_, t0, dx=3, dt=5):
    for i, c in enumerate(text):
        if c != ' ': s.at(t0 + i * dt, 'big', row, dx + i * 2, *two_, *doubled(c))
line(1, 'AZ 5 LEGJOBB', (7, 8), 0, 8, 2)
for i in range(5):
    t0 = 34 + i * 74; line(4 + i * 4, r[i], TWO[i], t0 + 12); s.dragon(0, 'A', 1, (5, 10, 14, 13, 3)[i], 0, 12, 128, 0, 0x1a0, 50 + (4 + i * 4) * 8 - 2, 5, 0, 0x300, t0); s.at(t0 + 73, 'dragon', 0, *[0] * 15)
# 12: shield and bomb
s = Scene('targyak', 360); s.mid(0, 1, 'PAJZS ÉS BOMBA'); foot(s, 0); s.stars(range(2, 23)); s.text(3, 27, 15, 'MOST'); s.text(3, 34, 7, 'ÚJ'); s.dragon(0, 'A', 1, 5, 0, 40, 2, 0, 0x100, 136, 3, 0, 0x120)
for i, (a, b) in enumerate((('S_OLD', 'S_NEW'), ('B_OLD', 'B_NEW'), ('G_OLD', 'G_SIZE'))): s.at(0, 'actor', i * 5 + 5, 122, 0, 0, 91 + 33 * i, 0, lists[a], 7); s.at(0, 'actor', i * 5 + 6, 148, 0, 0, 91 + 33 * i, 0, lists[b], 7)
s.e = [x for x in s.e]
s.at(20, 'actor', 22, 176, lo(-0x100), 255, 190, 128, lists['S_NEW'], 3); s.at(92, 'speed', 22, lo(-0x180), 254, lo(-0x180), 254); s.at(120, 'kill', 22); s.at(120, 'shield', 0, 230)
for i in range(6): s.at(130 + i * 26, 'actor', 20 + i % 3, 176, lo(-0x180), hi(-0x180), 189, 5 * i, lists['MEDIUM1'], (12, 8, 15)[i % 3])
s.at(150, 'actor', 25, 176, lo(-0x80), 255, 222, 0, lists['B_NEW'], 10)
# ---- out ----------------------------------------------------------------------------------------------------------------------------------
B = lambda a: '        .byte ' + ', '.join((x if isinstance(x, str) else str(int(x) & 255)) for x in a) + '\n'; blk = lambda a: ''.join(B(a[i:i + 24]) for i in range(0, len(a), 24)); t = ''; size = 0
for i, s in enumerate(SCENES):
    d = s.data(); size += len(d); t += f'scene{i}:\n'; 
    t += blk(d)
wob = [int(v) for v in re.search(r'wobble:\n((?:\s+\.byte .*\n)+)', open(ROOT + '/build/pictures.s').read())[1].replace('.byte', '').replace('\n', ',').replace(' ', '').strip(',').split(',')] if os.path.exists(ROOT + '/build/pictures.s') else []
wob = wob[32:64] if len(wob) >= 64 else [round(4 + 4 * math.sin(i * math.pi / 16)) for i in range(32)]
open(W + '/tables.inc', 'w').write(t + 'way:\n' + blk(way) + 'victim:\n' + blk(vic) + 'scene_lo: .lobytes ' + ', '.join(f'scene{i}' for i in range(len(SCENES))) + '\nscene_hi: .hibytes ' + ', '.join(f'scene{i}' for i in range(len(SCENES))) + '\nscene_film:\n' + B([s.film for s in SCENES])
    + 'sinus:\n' + blk(S) + 'wobble_small:\n' + blk(wob) + 'cell_left:\n' + blk(left) + 'cell_right:\n' + blk(right) + 'list_pic:\n' + blk(lp) + 'list_ink:\n' + blk(li) + 'list_time:\n' + blk(lt) + 'film_list:\n' + blk(film + [255]) + f'ftab: .byte {FILM[at["HOLEOLD"]]}, {FILM[at["HOLENEW"]]}\n')
open(W + '/demo.inc', 'w').write(f'SCENES = {len(SCENES)}\nNORMAL_SPRITES = {NORMAL}\nP_FLAME = {at["FLAME"]}\nFLAME_BACK = {re.search(r"FLAME_BACK *= *(\d+)", "".join(open(ROOT + "/src/game/" + f).read() for f in ("settings.inc", "vars.s", "ship.s", "game.s")))[1]}\nCH_BEAM = {CH_BEAM}\nCH_BEAM_LOW = {CH_BEAM_LOW}\nMOVER_CHARS = {MOVER_CHARS}\nPLANET_ROW = {T}\nPLANET_ROWS = {R}\n')
assert len(chars) <= 256, len(chars); open(W + '/chars.bin', 'wb').write(bytes(int(v) for c in chars for v in c).ljust(2048, b'\0'))
print(len(chars), 'characters,', len(lp), 'entries of pictures, events', size, 'bytes,', sum(s.frames for s in SCENES) / 50, 'seconds')
run = lambda *a: subprocess.run([str(x) for x in a], check=True, cwd=ROOT)
run('ca65', '-g', '-I', 'src', '-I', 'build', '-I', W, '--bin-include-dir', W, '-o', W + '/demo.o', HERE + '/demo.s')
run('ld65', '-C', HERE + '/demo.cfg', '-o', W + '/demo-raw.prg', '-m', W + '/demo.map', '-Ln', W + '/game.lbl', W + '/demo.o', *(f'build/{m}.o' for m in ('player', 'instruments', 'data')))
run('node', 'tools/pack.js', W + '/demo-raw.prg', W + '/kepek-demo.prg', '080d'); run('c1541', '-format', 'kepek demo,26', 'd64', W + '/kepek-demo.d64', '-write', W + '/kepek-demo.prg', 'kepek-demo')
