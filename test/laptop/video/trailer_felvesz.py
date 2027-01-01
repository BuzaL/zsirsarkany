"""One part of the trailer, recorded from the cartridge, in English: trailer_felvesz.py PACK OUT PART
OUT/PART.idx: 384 x 272 bytes a frame, colour numbers; OUT/paletta.json; OUT/PART.raw: the SID, one s16le sample a cycle; OUT/PART.json: marks"""
import os, sys, json, math
os.environ['ZS_PACK'] = sys.argv[1]; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.dirname(HERE)]
from jatek import *
OUT, RESZ = os.path.abspath(sys.argv[2]), sys.argv[3]; os.makedirs(OUT, exist_ok=True)
A.clear(); A.update(cimkek('game-cart'))
def _elso():                                       # ha egy nev tobbszor van a cimkefajlban, a jatek valtozoja (nulllap, 1-3. lap, $c0xx-$cfff) kell, nem egy eljaras belso cimkeje
    o = {}
    for l in open(BUILD + '/game-cart.lbl'):
        if l.startswith('al '): _, a, n = l.split()[:3]; o.setdefault(n[1:], []).append(int(a, 16))
    for n, a in o.items():
        if len(a) > 1: jo = [x for x in a if x < 0x400 or 0xc000 <= x < 0xd000]; A[n] = min(jo or a)
_elso(); BOOT = cimkek('cart'); GC = cimkek('globe-cart')
RW = [0, 6, 10, 10, 12, 12, 12, 12, 12, 0, 10, 10, 10]; RH = [0, 11, 19, 19, 21, 21, 21, 21, 21, 0, 14, 13, 14]     # a kovek merete: 2 keppontos egyseg, sor
class Film:
    def __init__(self, hang=False):
        c = OUT + '/%s.crt' % RESZ; shutil.copyfile(MAPPA + '/jatek.crt', c); x = ['-soundwarpmode', '1', '-residsamp', '1', '-residrawoutput', '-sound', '-sounddev', 'dump', '-soundarg', 'sid.dump'] if hang else []
        self.v = v = Jatek('video-' + RESZ, ['-cartcrt', c, '+easyflashcrtwrite', *x], console=True, ports=(37, 37)); self.hang, self.n, self.jel, self.first = hang, 0, [], None
        self.f = open(OUT + '/%s.idx' % RESZ, 'wb')
        if hang: self.c0 = self.clock(); v.poke(0xd418, 15, 'io')
        if not os.path.exists(OUT + '/paletta.json'): v.shot(v.dir + '/p.png'); json.dump([list(p) for p in v.pal], open(OUT + '/paletta.json', 'w'))
    def clock(self):
        f = self.v.dir + '/c.vsf'; self.v.dump(f); d = open(f, 'rb').read(); i = d.index(b'MAINCPU\0'); return struct.unpack('<Q', d[i + 22:i + 30])[0]
    def rec(self, n=1, kep=True):
        if self.first is None: self.first = self.clock() if self.hang else 0
        for _ in range(n):
            self.v.run(1); self.n += 1
            if kep: w, h, px = self.v.pixels(); self.f.write(px)
    def close(self):
        self.f.close(); d = self.v.dir
        if self.hang:
            self.v.run(3); self.v.close(); a = (self.first - self.c0) * 2
            with open(d + '/resid.raw', 'rb') as r, open(OUT + '/%s.raw' % RESZ, 'wb') as o:
                r.seek(a); left = self.n * CPF * 2
                while left > 0: b = r.read(min(left, 1 << 22)); assert b, 'rovid a hang'; o.write(b); left -= len(b)
        else: self.v.close()
        json.dump({'kepkocka': self.n, 'jel': self.jel}, open(OUT + '/%s.json' % RESZ, 'w')); print(RESZ, self.n, self.jel, flush=True)
def nyelv(v, l, menu=True):                        # bekapcsolas utan a nyelv, a bevezeto nelkul; a nyitokep kezdeteig vagy a menuig
    v.until(v.globe, 400); v.run(25); pat = bytes(LANGS.index(i[3]) for i in items()); m = v.mem(0, 0x10000); at = m.find(pat); v.poke(at, bytes([LANGS.index(l)]) * len(pat)); v.poke(BOOT['intro_seen'], b'\x80')
    v.nyom(FIRE, lambda: v.g('leaving'), 60)
    if not v.until(v.game, 900): raise ViceError('nincs jatek')
    if menu and not v.menube(): raise ViceError('nincs menu')
def palya(f, stage, lap=0, colour=0, level=1, players=1, second=5, var=0):     # a menubol egy palya
    v = f.v; nyelv(v, 'en'); v.run(20 + var); v.poke(A['set_players'], bytes([players - 1, colour, second, level, 1, stage, lap, 1])); v.joy(FIRE); v.run(5); v.joy(0)
    if not v.until(lambda: v.b('state') == 1, 400): raise ViceError('nem indul a palya')
    v.run(10)
class Pilota:
    """Sima mozgas: celpontot valaszt, odamegy, es csak akkor valaszt masikat, ha az lenyegesen jobb"""
    def __init__(self, v, x=(28, 46), y=(70, 174), vad=1.0, i=0, otthon=None):
        self.v, self.x, self.y, self.vad, self.i = v, x, y, vad, i; self.home = otthon or (sum(x) / 2, sum(y) / 2); self.t = self.home; self.old = {}; self.k = 0; self.d = 0; self.hits = 0; self.moves = 0; self.last = None
    def lat(self):
        v = self.v; m = v.mem(A['r_kind'], 180 + 30); z = v.mem(0, 256); self.z = z; self.sx, self.sy = z[A['ship_xh'] + self.i], z[A['ship_y'] + self.i]; o = []; now = {}
        for i in range(30):
            k = m[i]
            if not k or k == 9: continue
            x = m[60 + i] + m[30 + i] / 256; y = m[180 + i]; p = self.old.get(i); vx, vy = -(((m[120 + i] ^ 128) - 128) + m[90 + i] / 256), 0
            if p and p[0] == k and self.k - p[3] <= 12 and abs(y - p[2]) < 30 and abs(x - p[1]) < 30 and self.k > p[3]: vx, vy = (x - p[1]) / (self.k - p[3]), (y - p[2]) / (self.k - p[3])
            now[i] = (k, x, y, self.k); o.append((k, x, y, vx, vy))
        self.old = now; return o
    def ar(self, t, kovek, lyuk):
        sx, sy = self.sx, self.sy; c = 0
        for n in range(2, 50, 4):
            x = sx + max(-1.25 * n, min(1.25 * n, t[0] - sx)); y = sy + max(-2.1 * n, min(2.1 * n, t[1] - sy))
            for k, rx, ry, vx, vy in kovek:
                X, Y = rx + vx * n, ry + vy * n; gx = max(X - (x + 21), x + 2 - (X + RW[k])); gy = max(Y - (y + 18), y + 3 - (Y + RH[k]))
                if k >= 10: c -= 7 if gx < 0 and gy < 0 else 0
                elif gx < 3 and gy < 5: c += (70 if gx < 1 and gy < 2 else 18) * (1 - n / 70)
            if lyuk: d = math.hypot((x + 12 - lyuk[0]) * 2, y + 10 - lyuk[1]); c += max(0, 125 - d) * 1.1 + (200 if d < 62 else 0)
        for k, rx, ry, vx, vy in kovek:            # valami, amire lohet
            if k < 9 and 55 < rx < 150 and abs(ry + RH[k] / 2 - t[1] - 11) < 9: c -= 5 * self.vad; break
        return c + abs(t[0] - self.home[0]) * .12 + abs(t[1] - self.home[1]) * .03
    def lep(self, lyuk=None):
        v = self.v; self.k += 1
        if self.k % 4 == 1:
            kovek = self.lat()
            if self.k % 8 == 1:
                xs = [self.x[0]] if self.x[0] == self.x[1] else [self.x[0], sum(self.x) / 2, self.x[1]]; best = min(((self.ar((x, y), kovek, lyuk), x, y) for x in xs for y in range(self.y[0], self.y[1] + 1, 13)), key=lambda q: q[0]); now = self.ar(self.t, kovek, lyuk)
                if best[0] < now - 9: self.t = best[1:]
        z = self.z = v.mem(0, 256); sx, sy = z[A['ship_xh'] + self.i], z[A['ship_y'] + self.i]; dx, dy = self.t[0] - sx, self.t[1] - sy; d = self.d
        # elindul, ha messze van, es megall, ha odaert (hogy ne remegjen)
        ver = d & 3; hor = d & 12
        if ver == UP and dy > -5 or ver == DOWN and dy < 5: ver = 0
        elif not ver and abs(dy) > 9: ver = UP if dy < 0 else DOWN
        if hor == LEFT and dx > -3 or hor == RIGHT and dx < 3: hor = 0
        elif not hor and abs(dx) > 6: hor = LEFT if dx < 0 else RIGHT
        nd = ver | hor
        if (nd & 3) and (self.d & 3) != (nd & 3): self.moves += 1
        self.d = nd; return nd
PAJZS = [False]
def eleterot(v, f=None, players=1):                # tele zsir, es vedett: a 4-es bit nelkul nem villog kozben. -> hany sarkanyt nyelt el a lyuk
    n = players; v.poke(A['hp'], b'\x28' * n); v.poke(A['safe'], b'\x43' * n)
    if not PAJZS[0]: v.poke(A['shield'], b'\0' * n); v.poke(A['m_shield'], b'\0')
    return sum(1 for m in v.mem(A['ship_mode'], n) if m)
def huto(v, i=0):
    if v.byte(A['heat'] + i) > 22: v.poke(A['heat'] + i, bytes([14]))
def nincs_fordulas(v): v.poke(A['flick_time'], b'\0\0'); v.poke(A['flicked'], b'\0\0')
bar = lambda v: v.byte(A['music_bar'])
def odaig(v, ps, ut, players=1, fogy=None):        # felvetel nelkul az 'ut' utemig
    while bar(v) < ut:
        for p in ps: v.joy(p.lep() | (FIRE if (p.k + 20 * p.i) % 50 < 20 else 0), 2 - p.i)
        v.run(1); eleterot(v, players=players); nincs_fordulas(v); [huto(v, i) for i in range(players)]
        if fogy: fogy()
def eloz(v, colour, i=0):                          # masik sarkany jatek kozben
    c = v.byte(A['dragon_colours'] + colour); w = v.byte(A['colour_weapon'] + colour); v.poke(A['set_colour'] + i, bytes([colour])); v.poke(A['ship_colour'] + i, bytes([c])); v.poke(A['weapon'] + i, bytes([w])); v.poke(A['heat'], b'\0'); v.poke(A['hot'], b'\0'); v.poke(A['charge'], b'\0'); v.poke(A['ob_on'], bytes(1 if b else 0 for b in v.mem(A['ob_on'], 6))); v.poke(A['ob_wait'], b'\1' * 6); v.poke(A['beam_pause'], b'\0')
    h = v.mem(A['hud_colour'], 6); v.poke(A['hud_colour'], bytes([h[0], h[1], c, c, c, c])); return w

# ---- a reszek ----
def r_eleje():                                     # nyitokep, menu, a harom sarkany
    f = Film(True); v = f.v; nyelv(v, 'en', False); v.until(lambda: v.b('state') == 4 and v.b('fade'), 900); f.rec(118); v.joy(FIRE); f.rec(8); v.joy(0)
    while not (v.b('state') == 0 and not v.b('fade') and v.byte(A['idle'])): f.rec(1)
    f.jel.append(f.n); f.rec(6)
    def le(b, n): v.joy(b); f.rec(5); v.joy(0); f.rec(n)
    while v.b('menu_line') != 3: le(DOWN, 3)
    le(LEFT, 58); f.jel.append(f.n); le(RIGHT, 58); f.jel.append(f.n); le(RIGHT, 62); f.jel.append(f.n); f.close()
def r_fegyverek():
    f = Film(True); v = f.v; palya(f, 1, colour=0); p = Pilota(v, (30, 30)); odaig(v, [p], 13); p.hits = 0; hits = []
    for c in range(12):
        w = eloz(v, c); f.jel.append([f.n, c, w]); hold = 0
        for k in range(100):
            if w == 10: hold = (hold + 1) % 42; fire = hold < 38
            else: fire = True
            v.joy(p.lep() | (FIRE if fire else 0)); f.rec(1); h = eleterot(v); hits += [f.n] * h; nincs_fordulas(v); huto(v)
    print('elnyelt', hits, 'mozdulatok', p.moves, 'utem', bar(v)); f.close()
def sima(stage, ut, n, colour, lap=0, level=1, var=0, x=(28, 44), jelek=None, tuz=(44, 16), hang=False, fogy=None):
    f = Film(hang); v = f.v; palya(f, stage, lap, colour, level, var=var); p = Pilota(v, x); odaig(v, [p], ut, fogy=fogy); hits = []
    for k in range(n):
        v.joy(p.lep() | (FIRE if k % sum(tuz) < tuz[0] else 0)); f.rec(1); hits += [f.n] * eleterot(v); nincs_fordulas(v); huto(v)
        if fogy: fogy()
    print('elnyelt', hits, 'mozdulatok', p.moves, 'utem', bar(v)); f.close()
def r_p1(): sima(0, 22, 170, 0)
def r_p3(): sima(2, 22, 260, 4)
def fordul(v, f=None):                             # valodi fordulas: jobb, bal, tuz
    for b, n in ((RIGHT, 5), (LEFT, 5), (LEFT | FIRE, 5)): v.joy(b); f.rec(n) if f else v.run(n)
    v.joy(0)
def r_p2():                                        # a voros zona: hatrafele nezve, a lyuktol elfele
    f = Film(); v = f.v; palya(f, 1, colour=6); p = Pilota(v, (28, 40)); odaig(v, [p], 40); hits = []
    while not v.b('face'): fordul(v); v.run(12); eleterot(v)
    p.t = (40, 130); p.x = (26, 60)
    while bar(v) < 47: v.joy(p.lep()); v.run(1); eleterot(v); huto(v)
    for k in range(330): v.joy(p.lep() | (FIRE if k % 50 < 30 else 0)); f.rec(1); hits += [f.n] * eleterot(v); huto(v); f.jel.append(['vege', f.n]) if not f.jel and (v.b('state') != 1 or v.byte(A['ship_mode'])) else None
    print('elnyelt', hits, 'mozdulatok', p.moves, 'utem', bar(v), 'allapot', v.b('state')); f.close()
def r_p4():                                        # az atrepulo lyuk folott el, kozben megfordul
    f = Film(); v = f.v; palya(f, 3, colour=5); p = Pilota(v, (30, 44)); odaig(v, [p], 41); turned = 0; hits = []; c = 0
    for k in range(520):
        z = v.mem(0, 256); y, x, fall, face = z[A['ship_y']], z[A['ship_xh']], z[A['fall_way']], z[A['face']]; c += 1
        if fall and v.b('hole_wait') and face + 1 == fall and (fall == 2 or v.b('hole_x') < 190):
            q = c % 24; j = ((LEFT if q < 6 else RIGHT if q < 12 else 0) if face == 0 else (RIGHT if q < 6 else LEFT if q < 12 else 0)) | (FIRE if q >= 6 else 0); f.jel.append(['fordul', f.n]) if q == 6 else None
        else:
            tx = 62 if fall < 2 else 84; p.d = (p.d & UP and y > 64 and UP) or (y > 72 and UP) or (y < 54 and DOWN) or 0; j = p.d | (LEFT if x > tx + 6 else RIGHT if x < tx - 6 else 0) | (FIRE if c % 60 < 26 else 0)
        v.joy(j); f.rec(1); hits += [f.n] * eleterot(v); huto(v)
    print('elnyelt', hits, 'utem', bar(v), 'allapot', v.b('state')); f.close()
def r_p5():
    f = Film(); v = f.v; palya(f, 4, colour=2); v.run(120); p = Pilota(v, (28, 110), (64, 204), otthon=(48, 134)); hits = []
    def egy(rec, k):
        hx, hy = v.b('hole_x'), v.b('hole_y') + 50; v.joy(p.lep((hx, hy)) | (FIRE if k % 50 < 34 else 0)); f.rec(1) if rec else v.run(1); h = eleterot(v); nincs_fordulas(v); huto(v); return h
    for k in range(900): egy(False, k)
    for k in range(420): hits += [f.n] * egy(True, k)
    print('elnyelt', hits, 'mozdulatok', p.moves, 'utem', bar(v), 'allapot', v.b('state')); f.close()
def r_duo():
    f = Film(); v = f.v; egyenes = lambda: v.byte(A['face'] + 1) and (v.poke(A['face'], b'\0\0'), v.poke(A['turning'], b'\0\0')); palya(f, 1, colour=8, players=2, second=9); ps = [Pilota(v, (26, 40), (66, 104), i=0), Pilota(v, (26, 40), (130, 174), i=1)]; odaig(v, ps, 26, 2, egyenes); hits = []
    for k in range(260):
        for p in ps: v.joy(p.lep() | (FIRE if (k + 25 * p.i) % 56 < 40 else 0), 2 - p.i)
        f.rec(1); hits += [f.n] * eleterot(v, players=2); nincs_fordulas(v); huto(v, 0); huto(v, 1); egyenes()
    print('elnyelt', hits, 'mozdulatok', [p.moves for p in ps]); f.close()
def r_bomba():
    f = Film(); v = f.v; palya(f, 1, colour=3); p = Pilota(v, (34, 60)); odaig(v, [p], 31); hits = []
    for k in range(200):
        j = p.lep()
        if k == 40: v.poke(A['bombs'], b'\1'); cp = v.checkpoint(A['bomb_keys'], A['bomb_keys']); v.cond(v.cp, 'RL == $fff'); v.resume(); v.cmd(0x13, cp.to_bytes(4, 'little')); v.poke(A['bomb_hit'], b'\1'); v.adv(288, 311)
        v.joy(j | (FIRE if k < 30 else 0)); f.rec(1); hits += [f.n] * eleterot(v); nincs_fordulas(v)
    print('elnyelt', hits, 'mozdulatok', p.moves); f.close()
def r_targyak():                                   # zsircseppek, aztan pajzs: minden kobol az esik, ami epp kell
    f = Film(); v = f.v; palya(f, 1, colour=4); p = Pilota(v, (30, 56), vad=1.6); PAJZS[0] = True; q = [0]; kezd = [None]; zsir = lambda: kezd[0] is None or f.n < kezd[0] + 260   # elobb a zsir, a pajzs csak utana
    def fogy(): v.poke(A['m_drop'], b'\xc0' if zsir() else b'\0'); v.poke(A['m_shield'], b'\0' if zsir() else b'\xff'); v.poke(A['m_bomb'], b'\0')
    odaig(v, [p], 18, fogy=fogy); v.poke(A['shield'], b'\0'); kapta = None; elso = None; lat = []
    while f.n < 900 and not (kapta and f.n > kapta + 130):
        q[0] += 1; v.joy(p.lep() | (FIRE if q[0] % 50 < 42 else 0)); f.rec(1); eleterot(v); nincs_fordulas(v); huto(v); fogy(); m = v.mem(A['r_kind'], 30); sh = v.b('shield')
        lat.append(sum(1 for i in range(30) if m[i] == 10 and 26 < v.byte(A['r_kind'] + 60 + i) < 150) if 10 in m else 0)
        if elso is None and 10 in m: elso = kezd[0] = f.n
        if zsir() and sh: v.poke(A['shield'], b'\0')
        if not zsir() and kapta is None and sh: kapta = f.n; f.jel.append(['pajzs', f.n])
    ab = max(range(max(1, min(len(lat), kezd[0] + 255) - 105)), key=lambda a: sum(1 for x in lat[a:a + 105] if x) + .2 * sum(lat[a:a + 105])); f.jel.insert(0, ['zsir', ab + 3]); print('csepp latszik a vagasban: %d / 105 kockan' % sum(1 for x in lat[ab:ab + 105] if x), 'mozdulatok', p.moves); f.close()
def r_kor2(): sima(2, 24, 200, 7, lap=1, level=1)
def r_kor3(): sima(2, 34, 260, 9, lap=2, level=2)
def r_zene3():                                     # csak hang: a 3. palya zeneje, loves es utkozes nelkul
    f = Film(True); v = f.v; palya(f, 2)
    while bar(v) < 9: v.poke(A['safe'], b'\x40'); v.run(1)
    for _ in range(2300): v.poke(A['safe'], b'\x40'); v.poke(A['hp'], b'\x28'); f.rec(1, False)
    f.jel.append(bar(v)); f.close()
def r_zenemenu():
    f = Film(True); v = f.v; nyelv(v, 'en'); f.rec(1000, False); f.close()
def r_nyelvek(resz=0, reszek=1):                   # minden nyelv menuje, csak ami all: a csillagok es a kovek nelkul
    f = Film(); v = f.v; o = {}
    for l in LANGS[resz::reszek]:
        v.cmd(0xcc, b'\1'); v.run(20); nyelv(v, l); v.run(20); s = []
        for _ in range(5): v.until(lambda: v.byte(A['music_tick']) & 15 in (4, 5), 200); s.append(v.pixels()[2]); v.run(27)
        px = bytes(max(set(q), key=q.count) if q.count(max(set(q), key=q.count)) > 2 else 0 for q in zip(*s)); f.f.write(px); f.n += 1; f.jel.append(l)
    f.close()
if RESZ.startswith('nyelvek'): a, b = RESZ[7:].split('-'); r_nyelvek(int(a), int(b))
else: globals()['r_' + RESZ]()
