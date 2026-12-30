#!/usr/bin/env python3
"""kepek-demo-2: everything that demo.s shows.   make.py [prg]        (in the project's folder: build/ has to be there, and a build with the proposals in NEW=folder/build)
Writes $WORK (/tmp/kepek-demo): demo.inc, tables.inc, *.bin, demo.prg, and ../kepek-demo-2.d64"""
import os, shutil, sys, re, subprocess, random, math; import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); UP = os.path.dirname(HERE); ROOT = os.path.abspath(UP + '/../..'); W = os.environ.get('WORK', '/tmp/kepek-demo'); os.makedirs(W, exist_ok=True); sys.path[:0] = [UP + '/sarkanyok', ROOT + '/endings/common']
import fordulas, lyuk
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
def side(t, h): return [pack(p) for p in t] + [pack(p) for p in h] + [pack(p[:, ::-1]) for p in t] + [pack(p[:, ::-1]) for p in h]           # tails, heads to the right; to the left
pics, at = [], {}
def add(n, l): at[n] = len(pics); pics.extend(l)
small = blocks(ROOT + '/gfx/small.txt'); new = blocks(UP + '/uj/small.txt'); halves = lambda a: [pack(a[:, :12]), pack(a[:, 12:])]
for n in 'ACB':                                                    # to both sides, turning, sad
    d = fordulas.all_of(n); add(n, side([d[f'TAIL{i}'] for i in range(3)], [d['HEAD0'], d['HEAD1']])); add('T' + n, sum((halves(d[k]) for k in ('HALF', 'FRONT', 'BACKHALF', 'SAD0', 'SAD1', 'SAD2')), []))
n = C['SPR_BIG'] - C['SPR_FLAME']; q = 2 * C['BIG_FRAMES']; f = np.fromfile(ROOT + '/build/sprites.bin', np.uint8); game = np.zeros((n + 2 * q, 63), np.uint8); game[:n] = f[:n * 63].reshape(3, n, 21).transpose(1, 2, 0).reshape(n, 63); p = n * 63
for s in (0, 1): game[n + s::2] = f[p:p + q * 63].reshape(3, q, 21).transpose(1, 2, 0).reshape(q, 63); p += q * 63
G = lambda name, k=1: [bytes(game[C['SPR_' + name] - C['SPR_FLAME'] + i]) + b'\0' for i in range(k)]
add('FLAME', G('FLAME', 4))
for k in ('SMALL', 'MEDIUM1', 'MEDIUM2'): add(k, G(k, C[k + '_FRAMES']))
add('BOOM', G('EXPLOSION', 5))
from grease import GLINT                                  # drawings of the drop
drop = new['GREASE']; add('GREASE', [pack(drop)] + [pack(g) for g in GLINT]); NORMAL = len(pics)
hole = lambda f: [open(f, 'rb').read()[i * 64:i * 64 + 64] for i in range(18)]
work = os.environ.get('NEW', '/tmp/look/n/build') + '/..'           # (the font with the new accents)
add('HOLEOLD', hole(ROOT + '/endings/arrive/gen/hole.bin')); HO = lyuk.versions(lyuk.render(W)); [add('HOLE' + k, HO[k]['pics'] + [HO[k].get('black')] * ('black' in HO[k])) for k in 'KFA']
def spun():
    s = fordulas.all_of('A'); whole = np.hstack([s['TAIL1'], s['HEAD0']]); o = []
    for f in range(10):                                                                             # as tools/gfx.js
        a, k = f * .7, 1 / (.62 * (1 - f / 11)); px = np.zeros((21, 12), int)
        for y in range(21):
            for i in range(12):
                x, yy = (i * 2 + 1 - 12) * k, (y - 10) * k; X, Y = x * math.cos(a) + yy * math.sin(a), -x * math.sin(a) + yy * math.cos(a); c, r = math.floor(X / 2 + 12), math.floor(Y + 11)
                if 0 <= c < 24 and 0 <= r < 21: px[y, i] = whole[r, c]
        o.append(pack(px))
    return o
add('SPUN', spun()); open(W + '/sprites.bin', 'wb').write(b''.join(pics)); print(len(pics), 'sprites,', NORMAL, 'for the rounds'); assert NORMAL <= 208
film = [*[at['A'] + i for i in (0, 3, 1, 3, 2, 3)], *range(at['SPUN'], at['SPUN'] + 10)]; FILM = {p: 48 + i for i, p in reversed(list(enumerate(film)))}; FILM_HOLE = 48 + 16; films = [film + list(range(at['HOLE' + k], at['HOLE' + k] + n)) for k, n in (('OLD', 18), ('K', 18), ('F', 25), ('A', 17))]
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
def fresh(X, y, ph):
    Y = y - 1; a = -ph * math.pi / 12; dx, dy = X - 2.5, Y - 2.5; return 0 <= X < 6 and 0 <= Y < 6 and math.hypot(dx, dy) <= 2.95 + .4 * math.sin((math.atan2(dy, dx) - a) * 3 + .5)
PEB_NEW, STAR = movers(fresh), movers(lambda X, y, ph: X == 0 and y == 3); MOVER_CHARS = len(chars)
gc = np.fromfile(ROOT + '/build/chars.bin', np.uint8).reshape(-1, 8); CH_BEAM = len(chars); [put(gc[C['CH_BEAM'] + i]) for i in range(16)]; CH_BEAM_LOW = len(chars); [put(gc[C['CH_BEAM_LOW'] + i]) for i in range(6)]; BLOCK = put([255] * 8)
sheet = np.asarray(Image.open(ROOT + '/gfx/sheets/hole-11.png').convert('RGB')).astype(int); from c64art import PAL
near = lambda p: int(np.abs(PAL.astype(int) - p).sum(1).argmin()); hp = np.array([[[near(sheet[1 + y, 1 + f * 89 + x]) for x in range(88)] for y in range(88)] for f in range(4)]); CELLS = [(y, x) for y in range(11) for x in range(11) if hp[:, y * 8:y * 8 + 8, x * 8:x * 8 + 8].any()]
CH_HOLE = len(chars); hbits = [[[int(sum(128 >> i for i in range(8) if hp[f, y * 8 + j, x * 8 + i])) for j in range(8)] for y, x in CELLS] for f in range(4)]; [put(b) for b in hbits[0]]; HINK = [int(max(set(hp[:, y * 8:y * 8 + 8, x * 8:x * 8 + 8].ravel().tolist()) - {0}, key=lambda c: (hp[:, y * 8:y * 8 + 8, x * 8:x * 8 + 8] == c).sum())) for y, x in CELLS]
open(W + '/holecells.bin', 'wb').write(bytes(v for f in hbits for c in f for v in c)); print('hole of the levels:', len(CELLS), 'characters')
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
                q = [int(''.join(map(str, b[cy + y, cx:cx + 8])), 2) for y in range(8)]; big[c].append(next((i for i in range(MOVER_CHARS, len(chars)) if chars[i] == q and not CH_HOLE <= i < CH_HOLE + len(CELLS)), None) or (put(q) if any(q) else 0))
    return big[c]
# ---- lists of pictures: (picture, colour or 0, frames), at the end where it goes on or $ff -------------------------------------------
lists, lp, li, lt = {}, [], [], []
def seq(n, items, loop=True):
    lists[n] = len(lp)
    for p, c, t in items: lp.append(p); li.append(c); lt.append(t)
    lp.append(lists[n] if loop else 255); li.append(0); lt.append(0)
lp.append(0); li.append(0); lt.append(1)
for k, t in (('SMALL', 4), ('MEDIUM1', 6), ('MEDIUM2', 6)): seq(k, [(at[k] + i, 0, t) for i in range(C[k + '_FRAMES'])])
seq('BOOM', [(at['BOOM'] + i, 7, 3) for i in range(5)], False)
Gr = at['GREASE']; n = len(GLINT); seq('G_GLINT', [(Gr, 7, 40)] + [(Gr + 1 + i, 7, 3) for i in range(n)]); seq('G_INK', [(Gr, 7, 22), (Gr, 1, 4), (Gr, 7, 5), (Gr, 1, 4)])      # (as in the patch: white twice in 32 pictures)
# ---- scenes -----------------------------------------------------------------------------------------------------------------------------
S = [round(63 * math.sin(i * math.pi / 128)) for i in range(256)]; KINDS = 'end actor seq kill fire colour turn text dragon shield mover speed big hole char film wait clear ink sad slow cells'.split()
ALL = [5, 10, 14, 13, 7, 3, 4, 8, 15, 1, 2, 6]; lo, hi = lambda v: v & 255, lambda v: v >> 8 & 255
class Scene:
    def __init__(self, title, frames, film=0): self.e = []; self.film = film; self.frames = frames; self.title = title; SCENES.append(self)
    def at(self, t, kind, *a): self.e.append((t, len(self.e), [KINDS.index(kind), *[x if isinstance(x, str) else int(x) & 255 for x in a]])); return self
    def text(self, row, col, colour, s, t=0): return self.at(t, 'text', row, col, colour, *letters(s), 0)
    def mid(self, row, colour, s, t=0): return self.text(row, (40 - len(s)) // 2, colour, s, t)
    def dragon(self, n, kind, on, col, face, cx, ax, px, sx, cy, ay, py, sy, t=0): return self.at(t, 'dragon', n, on, at[kind], at['T' + kind], col, face, cx, ax, px, lo(sx), hi(sx), cy, ay, py, lo(sy), hi(sy))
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
# 1: the three doubled: they fly and shoot, turn slowly, turn as fast as in the game, change their colours, are sad
s = Scene('nagy', 830, 0x80); foot(s, 1)
WHO = (('A', 'A KÖNNYŰ'), ('C', 'C KÖZEPES'), ('B', 'B NEHÉZ')); BIG = [(5, 5, 5), (10, 14, 13), (7, 3, 15), (14, 8, 4), (5, 5, 5)]
for i, (k, name) in enumerate(WHO):
    y = 50 + 66 * i + 13; s.text((y - 50 + 42 >> 3) + 1 if i < 2 else 22, 1, 7, name); s.dragon(i, k, 20 + 2 * i, 5, 0, 66, 2, 200 + i * 20, 0x90, y, 5, i * 50, 0x280)
    for t in range(30 + i * 7, 130, 24): s.at(t, 'fire', i)
def note(t, a, col=1): s.text(0, 0, col, a.center(40), t)
note(0, 'A HÁROM SÁRKÁNY, KÉTSZERES MÉRETBEN'); note(150, 'LASSÚ FORDULÁS'); note(430, 'FORDULÁS, MINT A JÁTÉKBAN'); note(610, 'MÁS SZÍNEKBEN'); note(720, 'HA VÉGE A KÖRNEK')
s.at(150, 'slow', 8)
for i in range(3): s.at(160, 'turn', i); s.at(296, 'turn', i)
s.at(430, 'slow', 1)
for t in (445, 485, 525, 565):
    for i in range(3): s.at(t + i * 4, 'turn', i)
for t in (468, 508, 548, 590, 640, 690):
    for i in range(3): s.at(t + i * 5, 'fire', i)
for j in range(5):
    for i in range(3): s.at(610 + j * 22, 'colour', i, BIG[j][i])
for i in range(3): s.at(715, 'turn', i); s.at(724, 'sad', i, 1)
# 2-4: one at a time, among rocks; some of the rocks that burst hold grease: above it glints, below it pulses
def play(kind, name, colour):
    s = Scene('jatek ' + kind, 330); s.mid(0, 7, name); s.mid(24, 15, 'A ZSÍR: FENT CSILLAN, LENT LÜKTET'); s.stars(list(range(3, 21)), n=6); rnd = random.Random(12); cx, ax, px, sx, cy, ay, py, sy = 44, 2, 0, 0x120, 128, 0, 200, 0x130
    s.dragon(0, kind, 1, colour, 0, cx, ax, px, sx, cy, ay, py, sy)
    xs, ys = [], []; a, b = px << 8, py << 8
    for t in range(700): a = a + sx & 65535; b = b + sy & 65535; xs.append(cx + (S[a >> 8] >> ax)); ys.append(cy + (S[b >> 8] >> ay))
    rocks = []; busy = {}; H_ = {'SMALL': 11, 'MEDIUM1': 19, 'MEDIUM2': 19}
    G_ = [(8, 0, 126, -0x58, 'G_GLINT'), (3 * 5 + 4, 0, 150, -0x68, 'G_INK'), (1 * 5 + 4, 0, 168, -0x70, 'G_GLINT'), (4 * 5 + 4, 70, 175, -0x70, 'G_INK'), (0 * 5 + 4, 90, 175, -0x78, 'G_GLINT'), (3 * 5 + 3, 150, 175, -0x78, 'G_INK')]   # slot, when, x, speed
    for slot, t, x, v, l in G_:
        end = t + int((x - 2) * 256 / -v); 
        for u in range(t, min(end, 330)):                           # it has been eaten
            X = x + v * (u - t) / 256; y = 50 + 33 * (slot // 5) + 6
            if xs[u] - 4 < X < xs[u] + 22 and ys[u] - 14 < y < ys[u] + 18: end = u; break
        busy[slot] = 999; s.at(t, 'actor', slot, x, lo(v), hi(v), 50 + 33 * (slot // 5) + 6, 3 * slot, lists[l], 7)
        if end < 330: s.at(end, 'kill', slot)
    def spawn(t, x=176):
        k = rnd.choice(('SMALL', 'SMALL', 'MEDIUM1', 'MEDIUM2')); band = rnd.randrange(6); v = -(0xb0 + rnd.randrange(0x90)); c = rnd.choice((12, 8, 15, 14, 12, 10, 4, 13)); slot = next((band * 5 + i for i in range(5) if busy.get(band * 5 + i, -1) < t), None)
        if slot is None: return
        y = 50 + 33 * band + 6; end = t + int((x - 2) * 256 / -v) + 2
        for u in range(max(t, 0), end):                             # not one that would hit the dragon
            X = x + v * (u - t) / 256
            if u < 700 and xs[u] - 8 < X < xs[u] + 25 and ys[u] - H_[k] - 4 < y < ys[u] + 21 and u < 330 and X < xs[u] + 14: return
        busy[slot] = end; rocks.append([t, slot, k, x, v, y, c, end])
    for i in range(6): spawn(0, rnd.randrange(80, 175))
    for t in range(6, 330, 15): spawn(t)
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
    for i in range(12): s.at(0, 'mover', i, PEB_NEW, rnd.randrange(3, 21), rnd.randrange(40), 0x40 + rnd.randrange(0x80), rnd.choice((15, 12, 8, 10)))
    s.at(180, 'turn', 0); s.at(222, 'turn', 0)
for k, n, c in (('A', 'A JÁTÉK KÖZBEN', 5), ('C', 'C JÁTÉK KÖZBEN', 5), ('B', 'B JÁTÉK KÖZBEN', 5)): play(k, n, c)
# 5: the hole of the levels
s = Scene('igazi', 170); s.mid(0, 1, 'A FEKETE LYUK: AMILYEN A PÁLYÁKON'); foot(s, 0); s.stars(range(2, 22), n=10)
for i, ((y, x), c) in enumerate(zip(CELLS, HINK)): s.at(0, 'char', 7 + y, 14 + x, c, CH_HOLE + i)
for t in range(8, 170, 8): p = t // 8 % 4; s.at(t, 'cells', f'<(HOLECELLS + {p * len(CELLS) * 8})', f'>(HOLECELLS + {p * len(CELLS) * 8})', len(CELLS))
# 6-9: the stray one
hx, hy = open(ROOT + '/endings/arrive/gen/hole-x.bin', 'rb').read()[:-1], open(ROOT + '/endings/arrive/gen/hole-y.bin', 'rb').read()[:-1]; hx, hy = [[int(round(v)) for v in np.interp(np.arange(0, len(h) - 1, .72), np.arange(len(h)), list(h))] for h in (hx, hy)]      # (faster than in the film)
FALL = 158
def way(dx, dy):                                                  # an entry for two numbers; its rows must not change where the chip fetches a row of the picture
    o = []
    for a, b in zip(hx, hy):
        b += dy
        while b % 8 in (6, 5): b += 1
        o += [min(175, a + dx), b]
    return o + [0, 0]
WAYS = [[v for a, b in zip(hx, hy) for v in (a, b)] + [0, 0], way(0, 10), way(0, 10), way(6, 10)]
def victim():                                                     # it flies there, looks, and falls in: as in the film
    o = []; n = len(hx)
    for f in range(0, n, 2):
        cx, cy = hx[f] + 18, hy[f] + 31; f0 = FALL - 60
        if f < f0: x = 40 + 12 * math.sin(f / 60); y = 96 + 8 * math.sin(f / 23); flap = [0, 1, 2, 1][f // 7 % 4]; o += [int(x), int(y), FILM[at['A'] + flap], 1]
        elif f < f0 + 60:
            u = (f - f0) / 60; x0, y0 = 40 + 12 * math.sin(f0 / 60), 96 + 8 * math.sin(f0 / 23); d = math.hypot(x0 - cx, y0 - cy) * (1 - u) ** 1.25; w = math.atan2(y0 - cy, x0 - cx) - 1.9 * math.pi * u ** 1.6; x, y = cx + d * math.cos(w), cy + d * .72 * math.sin(w)
            o += [max(1, min(175, int(x))), max(40, min(210, int(y) - 10)), FILM[at['SPUN'] + min(9, int(u * 10))], 0]
        else: o += [1, 1, 0, 0]
    return o + [0, 0, 0, 0]
vic = victim()
for k, n, c in ((1, 'AZ ELTÉVEDT LYUK: MOST', 15), (2, '1: DURVÁBB, FEHÉREN IZZIK', 7), (3, '2: FINOM, NAGY', 7), (4, '3: FINOM, KICSI', 7)):
    s = Scene('lyuk', len(hx) + 6, k); s.mid(23, c, n); s.at(0, 'hole', 0, f'<way{k}', f'>way{k}'); s.at(0, 'film', '<victim', '>victim'); s.at(0, 'ink', 8)
    if k == 1: s.at(FALL, 'ink', 7); s.at(FALL + 6, 'ink', 8)
# 10: the show, one dragon after the other
s = Scene('musor', 420, 0x40); foot(s, 0); TWO = ((7, 8), (1, 15), (10, 8), (13, 5), (5, 5)); r = ['1 BLZ    100000', '2 CLAUDE 080000', '3 LILLA  060000', '4 PETI   050000', '5 VILI   040000']
def line(row, text, two_, t0, dx=3, dt=5):
    for i, c in enumerate(text):
        if c != ' ': s.at(t0 + int(i * dt), 'big', row, dx + i * 2, *two_, *doubled(c))
line(1, 'AZ 5 LEGJOBB', (7, 8), 0, 8, 2)
for i in range(5):
    t0 = 24 + i * 46; line(4 + i * 4, r[i], TWO[i], t0 + 12); s.dragon(i, 'A', 2 + i + 1, (5, 10, 14, 7, 3)[i], 0, 6, 128, 0, 0x1a0, 50 + (4 + i * 4) * 8 - 2, 6, 0, 0x300, t0); s.at(t0 + 106, 'dragon', i, *[0] * 15)
# ---- out ----------------------------------------------------------------------------------------------------------------------------------
B = lambda a: '        .byte ' + ', '.join((x if isinstance(x, str) else str(int(x) & 255)) for x in a) + '\n'; blk = lambda a: ''.join(B(a[i:i + 24]) for i in range(0, len(a), 24)); t = ''; size = 0
for i, s in enumerate(SCENES):
    d = s.data(); size += len(d); t += f'scene{i}:\n'; 
    t += blk(d)
wob = [int(v) for v in re.search(r'wobble:\n((?:\s+\.byte .*\n)+)', open(ROOT + '/build/pictures.s').read())[1].replace('.byte', '').replace('\n', ',').replace(' ', '').strip(',').split(',')] if os.path.exists(ROOT + '/build/pictures.s') else []
wob = wob[32:64] if len(wob) >= 64 else [round(4 + 4 * math.sin(i * math.pi / 16)) for i in range(32)]
open(W + '/tables.inc', 'w').write(t + ''.join(f'way{i + 1}:\n' + blk(w) for i, w in enumerate(WAYS)) + 'victim:\n' + blk(vic) + 'scene_lo: .lobytes ' + ', '.join(f'scene{i}' for i in range(len(SCENES))) + '\nscene_hi: .hibytes ' + ', '.join(f'scene{i}' for i in range(len(SCENES))) + '\nscene_film:\n' + B([s.film for s in SCENES])
    + 'sinus:\n' + blk(S) + 'wobble_small:\n' + blk(wob) + 'cell_left:\n' + blk(left) + 'cell_right:\n' + blk(right) + 'list_pic:\n' + blk(lp) + 'list_ink:\n' + blk(li) + 'list_time:\n' + blk(lt) + ''.join(f'film{i}:\n' + blk(f + [255]) for i, f in enumerate(films)) + 'film_lo: .lobytes film0, film1, film2, film3\nfilm_hi: .hibytes film0, film1, film2, film3\nftab: .byte FILM_HOLE\n'
    + 'hole_black:\n' + B([0, FILM_HOLE + 24, FILM_HOLE + 16]) + 'hole_bx:\n' + B([0, HO['F']['bx'] // 2, HO['A']['bx'] // 2]) + 'hole_colours:\n' + B([*HO['K']['inks'], *HO['F']['inks'], *HO['A']['inks'][:2], 0, *HO['A']['inks'][2:], 0]))
open(W + '/demo.inc', 'w').write(f'SCENES = {len(SCENES)}\nNORMAL_SPRITES = {NORMAL}\nP_FLAME = {at["FLAME"]}\nFLAME_BACK = {re.search(r"FLAME_BACK *= *(\d+)", "".join(open(ROOT + "/src/game/" + f).read() for f in ("settings.inc", "vars.s", "ship.s", "game.s")))[1]}\nCH_BEAM = {CH_BEAM}\nCH_HOLE = {CH_HOLE}\nFILM_HOLE = {FILM_HOLE}\nCH_BEAM_LOW = {CH_BEAM_LOW}\nMOVER_CHARS = {MOVER_CHARS}\nPLANET_ROW = {T}\nPLANET_ROWS = {R}\n')
assert len(chars) <= 256, len(chars); open(W + '/chars.bin', 'wb').write(bytes(int(v) for c in chars for v in c).ljust(2048, b'\0'))
open(W + '/demo.inc', 'a').write(f'')
print(len(chars), 'characters,', len(lp), 'entries of pictures, events', size, 'bytes,', sum(s.frames for s in SCENES) / 50, 'seconds')
run = lambda *a: subprocess.run([str(x) for x in a], check=True, cwd=ROOT)
run('ca65', '-g', '-I', 'src', '-I', 'build', '-I', W, '--bin-include-dir', W, '-o', W + '/demo.o', HERE + '/demo.s')
run('ld65', '-C', HERE + '/demo.cfg', '-o', W + '/demo-raw.prg', '-m', W + '/demo.map', '-Ln', W + '/game.lbl', W + '/demo.o', *(f'build/{m}.o' for m in ('player', 'instruments', 'data')))
run('node', 'tools/pack.js', W + '/demo-raw.prg', W + '/kepek-demo-2.prg', '080d'); run('c1541', '-format', 'kepek demo 2,26', 'd64', W + '/kepek-demo-2.d64', '-write', W + '/kepek-demo-2.prg', 'kepek-demo-2')
shutil.copy(W + '/kepek-demo-2.d64', UP)
