#!/usr/bin/env python3
"""Every screen in every language, looked at and photographed, in the browser version's emulator core (webc64/core, here without its sound):
    nice -n 15 python3 test/screens.py OUTDIR         LANGS="hu ja": only these; JOBS=2: so many at once (1); PARTS="game films": only these
OUTDIR/<nn>-<languages>.png: the pictures, one language on a sheet; OUTDIR/report.txt: what is wrong. test/screens.js says what should be there.
The game: the language is chosen in the menu of build/zsirsarkany-web.d64, then the introduction, the picture, the menu, the settings, a round to its end, the question,
both tables, a name, the show. Every text is looked for letter by letter, dot by dot: all of its letters in the right order and in one colour, nothing of that
colour beside it, in its row and column; in the menu, the settings and the two pages behind a round nothing may stand that no text explains and that Hungarian
does not have. From right to left: the first letter of the text must be the rightmost one.
The films: played once in Hungarian; where each one begins every language gets its own copy of the machine, with its own block of texts. A copy without any
letters shows what belongs to the texts, and when they are there; these moments are the pictures.
Not here: the bars while something is loaded (they have no texts, and here LOAD takes no time)."""
import ctypes, json, os, pickle, re, subprocess, sys, time, unicodedata
import numpy as np
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); B = ROOT + '/build/'; WORK = os.environ.get('WORK', '/tmp/screens'); os.makedirs(WORK + '/build', exist_ok=True)
sys.path[:0] = [ROOT + '/webc64/test']
import native; from native import Core, W, H
FIRE, UP, DOWN, LEFT, RIGHT = 16, 1, 2, 4, 8; X0, Y0 = 32, 35                                      # the first character of the screen
SPACE, RETURN, F7, KEY_N = (7, 4), (0, 1), (0, 3), (4, 7)
PALETTE = [0x000000, 0xffffff, 0x813338, 0x75cec8, 0x8e3c97, 0x56ac4d, 0x2e2c9b, 0xedf171, 0x8e5029, 0x553800, 0xc46c71, 0x4a4a4a, 0x7b7b7b, 0xa9ff9f, 0x706deb, 0xb2b2b2]
labels = lambda n: {l.split()[2][1:]: int(l.split()[1], 16) for l in open(B + n) if l.startswith('al ')} if os.path.exists(B + n) else {}
G, MENU, INTRO = labels('game.lbl'), labels('globe.lbl'), labels('intro.lbl'); RAW = open(B + 'game-raw.prg', 'rb').read()
def constant(name, file, other):                           # as the program has it
    m = re.search(rf'^{name} *= *(MENU_COLUMN \+ )?(\d+)', open(f'{ROOT}/src/game/{file}.s').read(), re.M); return other if not m else int(m[2]) + (3 if m[1] else 0)
CH_0 = int(re.search(r'^CH_0 = (\d+)', open(B + 'gfx.inc').read(), re.M)[1])
SET_POINTS, SET_COLUMN, SET_VALUE, START_LINE = constant('SET_POINTS', 'settings', 22), constant('SET_COLUMN', 'settings', 6), constant('SET_VALUE', 'settings', 28), constant('START_LINE', 'title', 19)

def silent():                                             # the core without its sound: twice as fast
    src = ROOT + '/webc64/core/'; to = WORK + '/build/core.so'
    if not os.path.exists(to) or os.path.getmtime(to) < max(os.path.getmtime(src + f) for f in os.listdir(src)):
        os.makedirs(WORK + '/core', exist_ok=True)
        for f in os.listdir(src): d = open(src + f).read(); d = d.replace('void sid_sync(void) {', 'void sid_sync(void) { sid_out_n = 0; return;') if f == 'sid.c' else d; open(WORK + '/core/' + f, 'w').write(d)
        subprocess.check_call(['clang', '-O3', '-ffast-math', '-march=native', '-shared', '-fPIC', '-fvisibility=hidden', '-w', '-o', to, WORK + '/core/core.c'])
    native.ROOT = WORK

# ---- letters ------------------------------------------------------------------------------------------------------------------------------
number = lambda p: int.from_bytes(bytes(int(v) for v in p.split(',')), 'big') if p else 0
class Text:
    def __init__(self, d): self.text, self.names, self.pics = d.get('text', ''), d.get('names'), d['pics']; self.g = np.array([number(p) for p in self.pics], np.uint64)
    def part(self, a, b): return Text({'pics': self.pics[a:b]})
    def rest(self):                                       # without blanks at both ends: (how many in front, the text)
        n = [i for i, p in enumerate(self.pics) if p]; return (n[0], self.part(n[0], n[-1] + 1)) if n else (0, self.part(0, 0))
    def dots(self, sx=1, sy=1): b = np.unpackbits(self.g.astype('>u8').view(np.uint8).reshape(-1, 8), axis=1).reshape(len(self.g), 8, 8); return np.kron(np.concatenate(list(b), axis=1), np.ones((sy, sx), np.uint8)).astype(bool)
    def squeezed(self):                                   # the last line of the film A2, twice as big: a blank and a narrow letter take half of the room (endings/a2/a2.s)
        out = []
        for p in self.pics:
            v = [int(x) for x in p.split(',')] if p else [0] * 8; used = int(np.bitwise_or.reduce(v)); first = 8 - used.bit_length()
            if not used: out.append([0] * 8)
            elif not (used << first + 1 & 63): out.append([(x << first & 255) >> 5 for x in v])
            else: out += [[x >> 4 for x in v], [x & 15 for x in v]]
        return np.kron(np.array([[c[y] >> 3 - i & 1 for c in out for i in range(4)] for y in range(8)], np.uint8), np.ones((2, 2), np.uint8)).astype(bool)
    def order(self):                                      # right to left: does the first letter stand at the right end?
        t = self.text.strip(); first = unicodedata.normalize('NFKD', t[:1]); a = [n for n in self.names if n.strip()]
        if not a or unicodedata.bidirectional(t[0]) not in ('R', 'AL'): return True
        return unicodedata.normalize('NFKD', a[-1])[:1] == first[:1]
def cells(pix, dx=0, dy=0, ink=None):                      # colour (None: whatever is not background) -> the characters of the whole picture, 64 bits each
    p = pix[dy:dy + (H - dy) // 8 * 8, dx:dx + (W - dx) // 8 * 8]; h, w = p.shape; out = {}
    for c in ([None] if ink == 'any' else [int(x) for x in np.unique(p) if x]):
        b = np.packbits((p != 0) if c is None else (p == c), axis=1).reshape(h // 8, 8, w // 8); out[c] = b.transpose(0, 2, 1).copy().view('>u8')[..., 0].astype(np.uint64)
    return out
ones = lambda a: int(np.unpackbits(np.atleast_1d(a).view(np.uint8)).sum())
def find(text, planes, spare=6):                          # -> [(row, column, colour, dots too many)] in characters of the picture
    skip, t = text.rest(); n = len(t.g); out = []
    if not n: return out
    for c, p in planes.items():
        if p.shape[1] < n: continue
        ok = np.ones((p.shape[0], p.shape[1] - n + 1), bool)
        for i, g in enumerate(t.g):
            if g: ok &= p[:, i:p.shape[1] - n + 1 + i] & g == g
        for r, x in np.argwhere(ok):
            more = ones(p[r, x:x + n] & ~t.g); side = [p[r, k] for k in (x - 1, x + n) if 0 <= k < p.shape[1]]
            if more <= spare and not (c is not None and any(ones(s) > 4 for s in side)): out.append((int(r), int(x) - skip, c, more))
    return out

# ---- the machine ----------------------------------------------------------------------------------------------------------------------------
class Game(Core):
    reading = True
    def b(self, n, i=0): return int(self.ram[G[n] + i])
    def poke(self, n, *v): a = G[n] if isinstance(n, str) else n; self.ram[a:a + len(v)] = v
    def tap(self, j, n=6): self.L.joy_raw(2, j); self.run_frames(n); self.L.joy_raw(2, 0); self.run_frames(8)
    def key(self, k, n=5): self.L.set_key(*k, 1); self.run_frames(n); self.L.set_key(*k, 0); self.run_frames(3)
    def until(self, f, limit=3000, each=lambda: None):
        n = 0
        while not f() and n < limit: each(); self.run_frames(1); n += 1
        return n < limit
    def entry(self, limit=2000):                          # to the first instruction of a film, then to the end of that picture
        for _ in range(limit * 20000):
            self.L.step()
            if self.L.cpu_pc() == 0x80d: break
        else: return False
        while self.L.line() != 288: self.L.step()
        return True
class Look:
    """What one language shows: pictures with names, and what is wrong with them"""
    def __init__(self, g, lang, exp, centred): self.g, self.lang, self.exp, self.centred = g, lang, exp, centred; self.t = {k: Text(d) for k, d in exp['game'].items()}; self.pics, self.bad, self.left = [], [], {}
    def wrong(self, page, what): self.bad.append(f'{self.lang:6} {page}: {what}')
    def shot(self, page): self.pics.append((page, self.g.pix.astype(np.uint8).copy()))
    def place(self, key, t):                              # column where the game puts a centred line
        return (40 - len(t.g)) // 2
    def page(self, name, lines, limit=200, step=2, picture=True, strict=False, each=lambda: None):
        """lines: (key, row, column or 'c' or None); waits until all of them are there at the same time"""
        g, want = self.g, [(k, self.t[k] if isinstance(k, str) else k, r, c) for k, r, c in lines]; want = [w for w in want if w[1].rest()[1].pics]; best, at = {}, []
        for n in range(0, limit + 1, step):
            planes = cells(g.pix, X0 % 8, Y0 % 8); got = {}
            for i, (k, t, r, c) in enumerate(want):
                f = [(a - Y0 // 8, b - X0 // 8, ink) for a, b, ink, _ in find(t, planes)]
                if f: got[i] = max(f, key=lambda q: (r in (None, q[0])) + (q[1] == (self.place(k, t) if c == 'c' else c)))
            if len(got) > len(best): best = got
            if len(got) == len(want): break
            each(); g.run_frames(step)
        for i, (k, t, r, c) in enumerate(want):
            if i not in got and i not in best: self.wrong(name, f'{k} is not there, or not complete: "{t.text}"'); continue
            row, col, ink = got.get(i) or best[i]; n = len(t.g); at.append((row, col, n)); c = self.place(k, t) if c == 'c' else c
            if i not in got: self.wrong(name, f'{k} is not there together with the others')
            if r is not None and row != r or c is not None and col != c: self.wrong(name, f'{k} stands in row {row}, column {col}, not {r}, {c}')
            if col < 0 or col + n > 40: self.wrong(name, f'{k} reaches over the edge: columns {col} to {col + n - 1}')
        if picture: self.shot(name)
        if strict: s = g.ram[0xc800:0xcbe8].reshape(25, 40).copy(); [s[r].__setitem__(slice(max(0, c), c + n), 0) for r, c, n in at if 0 <= r < 25]; self.left[name] = {(int(r), int(c)) for r, c in np.argwhere((s > 16) & (s != 192) & (s != 193) & ((s < CH_0) | (s > CH_0 + 9)))}         # (not the arrows beside the weapons, not the numbers)
        return at
    def border(self, page, key, top, part=None):          # the lines of sprites in the borders: any place, any colours
        _, t = self.t[key].rest(); t = t.part(0, part) if part else t; p = self.g.pix[:Y0 - 1] if top else self.g.pix[Y0 + 201:]; full = np.zeros((H, W), np.uint8); full[:p.shape[0]] = p != 0
        if not len(t.g): return
        d = t.dots(); h, w = d.shape; hit = [(y, x) for y in range(p.shape[0] - h + 1) if full[y:y + h].any() for x in range(0, W - w + 1) if (full[y:y + h, x:x + w].astype(bool) == d).all()]
        if not hit: self.wrong(page, f'{key} is not in the border, or not complete')
        elif not part and abs((hit[0][1] + w / 2) - W / 2) > 40: self.wrong(page, f'{key} is not in the middle: from {hit[0][1]} to {hit[0][1] + w}')

# ---- the way through the game -------------------------------------------------------------------------------------------------------------------
def to_menu(look):                                        # from the choice of the language to the menu of the game
    g = look.g; r = g.ram; pages = look.exp['intro']; look.shot('choice'); g.L.joy_raw(2, FIRE); g.run_frames(8); g.L.joy_raw(2, 0)
    if INTRO and pages:
        if not g.until(lambda: bytes(r[0xfc09:0xfc0b]) == b'ZI' and g.pix[Y0:Y0 + 170].any(), 600): return look.wrong('introduction', 'it does not come')
        g.run_frames(10)
        for n, page in enumerate(pages):
            if n: g.tap(RIGHT, 4)
            def still(): a = g.pix[Y0:Y0 + 176].copy(); g.run_frames(6); return a.any() and (a == g.pix[Y0:Y0 + 176]).all() and g.ram[INTRO['page']] == n
            if not g.until(still, 60): look.wrong(f'introduction {n + 1}', 'the page does not come to rest')
            planes = cells(g.pix, X0 % 8, Y0 % 8); empty = np.zeros((H // 8, W // 8), np.uint64); lost, more = [], []
            for y, x in [(y, x) for y in range(22) for x in range(40)] + [(y, x) for y in (23, 24) for x in range(16)]:       # not: the bar, the dots, the key
                c = page[y][x]; Y, X = y + Y0 // 8, x + X0 // 8; has = {k: int(p[Y, X]) for k, p in planes.items() if p[Y, X]}
                if c and has != {c[1]: number(c[0])}: lost.append((y, x, bool(c[2])))
                elif not c and has: more.append((y, x))
            if lost or more: look.wrong(f'introduction {n + 1}', f'{sum(q[2] for q in lost)} letters and {sum(not q[2] for q in lost)} other characters are wrong, {len(more)} too many; the first ones: {(lost + more)[:4]}')
            look.shot(f'introduction {n + 1}')
        g.key(RETURN)
    if INTRO and pages: g.until(lambda: bytes(r[0xfc09:0xfc0b]) != b'ZI', 600); g.run_frames(60)      # (the introduction can have the very bytes looked for below)
    if not g.until(lambda: g.b('state') == 4 and not g.b('fade') and r[0x80d] == RAW[14], 3000): return look.wrong('picture', 'the game does not begin')
    g.run_frames(40); look.border('picture', 'name', False); look.shot('picture'); g.tap(FIRE); g.until(lambda: g.b('state') == 0 and g.b('idle') and not g.b('fade'), 1000); g.run_frames(80); return True

longest = lambda look, k, n: max(range(n), key=lambda i: len(look.t[f'{k}{i}'].g))
def menu(look):
    g, b, t = look.g, look.g.b, look.t; weapons = list(g.ram[G['colour_weapon']:G['colour_weapon'] + 12]) if 'colour_weapon' in G else None; bottom = lambda two: [('start', START_LINE, 'c'), ('open', 21, 'c'), ('control2' if two else 'control1', 24, 'c')]
    def fresh():                                          # drawn again: a line down and up
        g.poke('idle', 1, 0); g.tap(DOWN); g.tap(UP)
    def lines(two):
        c = [b('set_colour', i) for i in (0, 1)]; w = [('weapon%d' % weapons[c[i]], 11 + 3 * i, 19) for i in range(1 + two)]
        return [('players', 8, 3), ('dragon1', 10, 3), ('colour%d' % c[0], 10, 19), *w, *([('dragon2', 13, 3), ('colour%d' % c[1], 13, 19)] if two else [('go_on', 13, 3), ('go_on%d' % b('set_go_on'), 13, 19)]), ('mode', 16, 3), ('mode%d' % b('set_level'), 16, 19)]
    g.until(lambda: b('menu_line') == 0, 400, lambda: g.tap(UP)); look.border('menu', 'toptitle', True); look.border('menu', 'lowtitle', False); level = b('set_level'); colours = [b('set_colour', i) for i in (0, 1)]
    long = max(range(12), key=lambda i: (len(t[f'colour{i}'].g), len(t['weapon%d' % weapons[i]].g))); wide = sorted(range(12), key=lambda i: -len(t['weapon%d' % weapons[i]].g))[:2]
    g.poke('set_players', 0); g.poke('set_colour', long, (long + 1) % 12); g.poke('set_level', longest(look, 'mode', 4)); g.poke('set_go_on', 1); fresh(); look.page('menu', lines(0) + bottom(0), strict=True); g.poke('set_go_on', 0); fresh(); look.page('menu, asked', lines(0) + bottom(0), picture=False, strict=True)
    g.poke('set_players', 1); g.poke('set_colour', *wide); fresh(); look.page('menu for two', lines(1) + bottom(1), strict=True)
    for i in range(12):                                   # and all other values, without pictures
        g.poke('set_colour', i, (i + 5) % 12); g.poke('set_level', i % 4); fresh(); look.page(f'menu, colour {i}', lines(1), picture=False, limit=240)
    g.poke('set_players', 0); g.poke('set_level', level); g.poke('set_colour', *colours); fresh()
def settings(look):
    g, b = look.g, look.g.b; page = lambda state: (g.key(SPACE), g.until(lambda: b('state') == state and b('page_slide'), 100), g.until(lambda: not b('page_slide'), 200))
    before = lambda: (g.run_frames(40), g.until(lambda: b('last_tick') & 15 == 13, 200), g.ram[0xc800:0xcbe8].copy())[2]
    was = before(); page(5); rows = list(g.ram[G['set_rows']:G['set_rows'] + 12]) if 'set_rows' in G else [None] * 12; lines = lambda: [('stage', 2, 4), ('stage%d' % b('set_stage'), 2, 15), ('round', 3, 4), ('shot', 4, 4), ('shot%d' % b('set_shot'), 4, SET_VALUE), *[(f'set{i}', rows[i], SET_COLUMN) for i in range(12)], ('set_points', SET_POINTS, SET_COLUMN)]
    old = b('set_stage'); long = longest(look, 'stage', 5)
    def fresh(): g.tap(DOWN); g.tap(UP)
    g.poke('set_stage', long); fresh(); look.page('settings', lines() + [('start', 24, 'c')], strict=True); look.page('settings, below', [('set_back', 24, 'c')])
    for i in range(5):
        if i != long: g.poke('set_stage', i); fresh(); look.page(f'settings, stage {i + 1}', lines(), picture=False, limit=240)
    g.poke('set_stage', old); fresh(); g.poke('unsaved', 1); g.L.set_key(*SPACE, 1); saving(look); g.L.set_key(*SPACE, 0); g.until(lambda: b('state') == 0 and not b('page_slide'), 300); now = before()
    if not (np.where(was < 17, 0, was) == np.where(now < 17, 0, now)).all(): look.wrong('settings', 'something is left behind in the menu')
def saving(look):                                         # it stands there only as long as the KERNAL is busy, less than a picture: so in memory
    g = look.g; m = g.ram; row = 0x6000 + 24 * 40; t = look.t['saving']
    for _ in range(600):
        for _ in range(500): g.L.step()
        if m[0xcc00 + 24 * 40 + 20] & 15 == 1 and (m[row:row + 40] > 16).sum() >= 3:
            for _ in range(400): g.L.step()               # (perhaps only its first letters stood there)
            p = np.array([[number(','.join(str(v) for v in m[0x4000 + int(c) * 8:0x4008 + int(c) * 8])) for c in m[row:row + 40]]], np.uint64); f = find(t, {None: p})
            if not f or f[0][1] != look.place('saving', t): look.wrong('saving', f'"{t.text}" is not there, or in the wrong place: {f}')
            break
    else: look.wrong('saving', 'the word does not come')
    while g.L.line() != 288: g.L.step()

def play(look, stage):
    g, b = look.g, look.g.b; g.poke('set_stage', stage); g.poke('set_players', 0); g.poke('set_go_on', 0); g.poke('set_level', 1); g.tap(FIRE, 4); g.until(lambda: b('state') == 1 and not b('fade'), 900); g.run_frames(8)
    look.border('beginning', 'lowline', False, 3); return look.page(f'stage {stage + 1}', [('round', 7, (40 - len(look.exp['game']['round']['pics'])) // 2), (f'stage{stage}', 9, 13), ('ready', 11, 16)], picture=stage != 0, limit=60)
def whole(look):                                          # the first stage to its end, then the question and the table; -> the machine in the round (for the film)
    g, b = look.g, look.g.b; play(look, 0); look.shot('stage 1')
    def alive(): g.poke('safe', 9); g.poke('hp', 40); g.poke('ship_xh', 20)
    g.until(lambda: b('bar') >= 40, 6000, alive); look.page('black hole', [('hole', 4, 14)], limit=400, each=alive); g.until(lambda: b('bar') >= 43, 500, alive); look.page('turn round', [('turn', 24, 'c')], limit=500, each=alive)
def lost(look):
    g, b = look.g, look.g.b; g.poke('score', 0x50, 0x34, 0x32); g.until(lambda: b('state') == 3, 600, lambda: (g.poke('safe', 0), g.poke('hp', 1), g.poke('ship_xh', min(b('ship_xh') + 1, b('hole_x'))), g.poke('ship_y', 141)) if b('flying') else None)     # (into the hole: a stone may not come in time)
    g.until(lambda: b('scene') == 1, 900); g.run_frames(60)
    look.page('the question', [('continue', 5, 'c'), ('yes', 17, 9), ('no', 17, 25)], strict=True); g.key(KEY_N); g.until(lambda: b('scene') == 2, 900); g.run_frames(130)
    look.page('table of the round', [('over', 24, 'c')], limit=300, strict=True)
    g.poke('saved_count', 1); look.page('survived', [('survived', 24, 'c')], limit=300); look.page('survived, button', [('start', 24, 'c')], limit=300, picture=False); g.poke('saved_count', 0)
    g.until(lambda: b('naming') == 1, 300, lambda: g.frame % 40 or g.tap(FIRE, 4)); g.run_frames(20); names(look, 'a name')
    for k in ((1, 2), (3, 4)): g.key(k)
    g.key(RETURN); show(look)
def names(look, page): t = look.t['best']; look.page(page, [('best', 5, 8)], limit=60) if t.pics.count('') == 0 and len(t.g) == 24 else look.page(page, [('best', 5, 8 + (24 - len(t.g)) // 2)], limit=60)
def show(look):
    g = look.g; _, t = look.t['best'].rest(); d = t.dots(2, 2); h, w = d.shape
    if not g.until(lambda: g.ram[0xffff] == 0xc8, 1500): return look.wrong('the show', 'it does not come')
    best, whole = 0, np.zeros(len(t.g))
    for n in range(150):                                  # the letters fall into their places, then they nod now and then
        g.run_frames(4)
        if n < 25: continue
        p = g.pix[40:72] != 0; lit = np.lib.stride_tricks.sliding_window_view(p, (h, w)); s = max((float((q & d).sum()) / d.sum() - float((q & ~d).sum()) / d.size, y, x) for y, row in enumerate(lit) if y < 17 for x, q in enumerate(row))
        if s[0] > best: best, at, keep = s[0], s[2], g.pix.astype(np.uint8).copy()
        q = lit[s[1], s[2]] & d; whole = np.maximum(whole, [q[:, i * 16:i * 16 + 16].sum() / max(1, d[:, i * 16:i * 16 + 16].sum()) if g_ else 1 for i, g_ in enumerate(t.g)])
        if whole.min() > .92: break                       # (the show rounds the corners of its letters, and so do the cards of the first film)
    look.pics.append(('the show', keep))
    if whole.min() < .8 or best < .8: look.wrong('the show', f'the heading is not complete: {best:.2f}, its letters {whole.round(2).tolist()}')
    if abs(at + w / 2 - W / 2) > 12: look.wrong('the show', f'the heading is not in the middle: {at} to {at + w}')

# ---- the films ------------------------------------------------------------------------------------------------------------------------------------
PLACES = [(int(a, 16), d) for a, d in re.findall(r'text=(\w+),endings/(\w+)/texts', open(ROOT + '/Makefile').read())]
def block(texts):                                         # as tools/filmtext.js makes it
    pics, out = [], []
    for d in texts.values():
        for p in d['pics']:
            if not p: out.append(255); continue
            if p not in pics: pics.append(p)
            out.append(pics.index(p) + 1)
        out.append(0)
    return bytes([len(pics)] + [int(v) for p in pics for v in p.split(',')] + out)
def film_state(g, lap):                                   # in a round: its end, as if it were the last one of a lap; the button; -> does a film begin?
    b = g.b; d = open(B + 'vort.prg', 'rb').read(); a = d[0] | d[1] << 8; g.ram[a:a + len(d) - 2] = list(d[2:]); g.poke('disk_have', 4)      # (the last stage is a file of its own)
    for n in ('scene', 'dim_row', 'dim_step', 'calm_time', 'no_fire', 'won'): g.poke(n, 0)
    g.poke('lap', lap - 1); g.poke('stage', 4); g.poke('round', lap * 5 - 1); g.poke('lap_rocks', 0x34, 1, 7, 0x21, 0); g.poke('score', 0x50, 0x34, 0x12); g.poke('saved_count', 1); g.poke('scene_next', 2); g.poke('ship_mode', 6, 6); g.poke('state', 3)
    g.until(lambda: b('scene') == 2, 900); g.run_frames(200); g.tap(FIRE, 4); return g.until(lambda: bytes(g.ram[0x80d:0x810]) != RAW[14:17], 1500) and g.entry()
class Film:
    """one of them from its beginning: which texts, when are they there, what does it look like without them"""
    def __init__(self, g, name, exp):
        self.g, self.name = g, name; m = g.ram; self.at, self.folder = next(((a, d) for a, d in PLACES if bytes(m[a:a + len(block(exp['films'][d]))]) == block(exp['films'][d])), (None, None))
    def start(self, texts):                               # texts 0, 1, 2: every letter is a single dot, in another place each time (none at all would be too few for the third film)
        m, a = self.g.ram, self.at
        if isinstance(texts, int): m[a + 1:a + 1 + 8 * int(m[a])] = [[128, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 16, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 1]][texts] * int(m[a])
        else: b = block(texts); m[a:a + len(b)] = list(b)
    def beginning(self, first): g, out = self.g, []; g.run_frames(first); [(out.append(g.pix.astype(np.uint8).copy()), g.run_frames(1)) for _ in range(60)]; return np.array(out)
    def record(self, first=0, limit=4500, step=16):       # pictures until it is over or the next one begins
        g, out, head = self.g, [], bytes(self.g.ram[0x80d:0x81d]); g.run_frames(step + first)
        for n in range(0, limit, step):
            if bytes(g.ram[0x80d:0x81d]) != head: break
            out.append(g.pix.astype(np.uint8).copy()); g.run_frames(step)
        return np.array(out), step
def later(a, b):                                          # the preparation of a longer text may take a picture more: so many later is b
    return min(range(-5, 6), key=lambda d: (int((a[5:-5] != b[5 + d:len(b) - 5 + d]).sum()), abs(d)))
def shape(t, s): return t.squeezed() if s == 'squeezed' else t.dots(*s)
def where(text, seen, ys=None, sizes=((1, 1), (2, 2), 'squeezed')):   # the best place of a text among the dots that belong to texts: (part of it that is there, dots too many, x, y, size)
    best = (0, 0, 0, 0, (1, 1)); _, t = text.rest(); full = seen.sum(1)
    if not len(t.g): return None
    for s in sizes:
        d = shape(t, s); h, w = d.shape; total = d.sum()
        if h > H or w > W: continue
        need = d.sum(1); fits = [y for y in (range(H - h + 1) if ys is None else ys) if 0 <= y <= H - h and np.minimum(full[y:y + h], need).sum() >= total * .8]
        for y in fits:
            band = seen[y:y + h].astype(np.float32); hit = np.array([np.correlate(band[i], d[i].astype(np.float32), 'valid') for i in range(h)]).sum(0); x = int(np.argmax(hit)); beside = 14 * (s[0] if s != 'squeezed' else 1); dirt = seen[y:y + h, max(0, x - beside):x].sum() > 3 or seen[y:y + h, x + w:x + w + beside].sum() > 3; q = (float(hit[x] / total) - .2 * bool(dirt and ys is None) - .1 * (s == 'squeezed' and ys is None), float((seen[y:y + h, x:x + w] & ~d).sum() / total), x, int(y), s)
            if (q[0] - q[1], str(s)) > (best[0] - best[1], str(best[4])): best = q
    return best
def learn(film, exp):                                     # when and where the texts are to be seen: {'moments': [(frame, picture without texts)], 'lines': {key: ...}}
    texts = exp['hu']['films'][film.folder]; moves = lambda b: int((b[1:] != b[:-1]).sum()) > 60 * 100; sync = next((k for k in range(30, 1200, 70) if moves(film.in_copy(texts, 'beginning', k))), 30)
    begin = film.in_copy(texts, 'beginning', sync); full, step = film.in_copy(texts, 'record'); dots = [film.in_copy(i, 'record', later(begin, film.in_copy(i, 'beginning', sync)))[0] for i in range(3)]; n = min(map(len, [full, *dots])); a, b, c = [x[:n] for x in dots]; empty = np.where(a == b, a, c); found = {}
    for i in range(n):
        seen = full[i] != empty[i]
        if seen.sum() < 10: continue
        for key, d in texts.items():
            t = Text(d)
            if key != 'digits' and t.rest()[1].pics: found.setdefault(key, {})[i] = where(t, seen)
    lines, use, missing = {}, {}, [k for k, d in texts.items() if k != 'digits' and Text(d).rest()[1].pics]
    for key, f in found.items():
        top = max(q[0] - q[1] for q in f.values())
        if top > .5: use[key] = {i for i, q in f.items() if q[0] - q[1] >= top - .02}; missing.remove(key)
    picks, todo = [], dict(use)
    while todo: k = max({i for v in todo.values() for i in v}, key=lambda i: (sum(i in v for v in todo.values()), sum(i + j in v for v in todo.values() for j in (-1, 1)))); picks.append(k); [lines.__setitem__(key, {'at': (k + 1) * step, 'y': found[key][k][3], 'size': found[key][k][4], 'good': found[key][k][0] > (.95 if found[key][k][4] != 'squeezed' else .85) and found[key][k][1] < .1}) for key, v in todo.items() if k in v]; todo = {key: v for key, v in todo.items() if k not in v}
    return {'moments': [((k + 1) * step, empty[k]) for k in sorted(picks)], 'lines': lines, 'begin': begin, 'sync': sync}, missing
def one_film(film, lang, exp, plan):                      # in a copy of the machine: -> (pictures, places of the lines)
    d = exp['films'][film.folder]; out, places, at = [], {}, later(plan['begin'], film.in_copy(d, 'beginning', plan['sync'])); at = -at; film.start(d)
    for k, blank in plan['moments']:
        film.g.run_frames(k - at); at = k; pix = film.g.pix.astype(np.uint8).copy(); out.append((f'{film.name}, {at}', pix)); seen = pix != blank
        for key, line in plan['lines'].items():
            if line['at'] != k: continue
            t = Text(d[key]); y = line['y']
            if t.rest()[1].pics: places[key] = where(t, seen, range(y - 3, y + 4), [line['size']]) + (shape(t.rest()[1], line['size']).shape[1], line['good'], bool(t.order()))
    return out, places

# ---- all of it ----------------------------------------------------------------------------------------------------------------------------------------
def child(work, file):                                    # in a copy of this process; its result comes through a file
    p = os.fork()
    if p: return p
    try: r = work()
    except BaseException as e:
        import traceback; r = traceback.format_exc()
    pickle.dump(r, open(file, 'wb')); os._exit(0)
def every(jobs, work, tell):                              # work(job) for all jobs, JOBS at once
    running, todo = {}, list(jobs); most = int(os.environ.get('JOBS', 1))
    while todo or running:
        while todo and len(running) < most: j = todo.pop(0); f = f'{WORK}/{os.getpid()}-{j}.pickle'; running[child(lambda: work(j), f)] = (j, f)
        pid, _ = os.wait()
        if pid in running: j, f = running.pop(pid); r = pickle.load(open(f, 'rb')); os.remove(f); tell(j, r)
def branch(work):                                         # one copy, wait for it; its pictures and faults are wanted
    f = f'{WORK}/{os.getpid()}-b.pickle'; p = child(work, f); os.waitpid(p, 0); r = pickle.load(open(f, 'rb')); os.remove(f); return r
def language(g, lang, exp, data):                         # the whole way
    m = g.ram; item = list(m[MENU['item_language']:MENU['item_language'] + 83]).index(data['langs'].index(lang)); look = Look(g, lang, exp, data['centred'])
    calm = lambda: m[MENU['shown_view']] == m[MENU['goal_view']]; at = lambda: int(m[MENU['first']]) + int(m[MENU['item']])                                      # as a player does it: the continent, then the line
    for d, near in ((RIGHT, lambda: item >= m[MENU['first']] and item - m[MENU['first']] < m[MENU['number']]), (DOWN, lambda: at() == item)):
        for _ in range(40):
            if near(): break
            g.tap(d, 4); g.until(calm, 400); g.run_frames(4)
        else: look.wrong('choice', f'line {item} cannot be reached: {at()}')
    g.run_frames(20)
    for k, t in look.t.items():
        if t.names and not re.search('(line|title)$', k) and t.text.strip() and not t.order(): look.wrong('texts', f'{k}: the first letter does not stand on the right: {t.names}')
    def part(f):
        def go(): n = len(look.pics); k = len(look.bad); f(look); return look.pics[n:], look.bad[k:], look.left
        r = branch(go)
        if isinstance(r, str): look.wrong('test', r); return
        look.pics += r[0]; look.bad += r[1]; look.left.update(r[2])
    if not to_menu(look): return look.pics, look.bad, look.left
    part(menu); part(settings); long = longest(look, 'stage', 5)
    if long: part(lambda l: play(l, long))
    def rounds(l):
        whole(l)
        if 'disk_have' in G and 'films' in PARTS:         # does the loader bring the right texts?
            def film(l):
                if not film_state(l.g, 1): return l.wrong('film', 'it does not begin')
                a, d = PLACES[0]; w = block(l.exp['films'][d]); [None for a, d in PLACES if bytes(l.g.ram[a:a + len(block(l.exp['films'][d]))]) == block(l.exp['films'][d])] or l.wrong('film', 'its texts are not those of the language')
            n = len(l.bad); r = branch(lambda: (film(l), l.bad[n:])[1]); l.bad += r if isinstance(r, list) else [r]
        lost(l)
    part(rounds); return look.pics, look.bad, look.left
VARIES = {'menu for two': [(8, 23 + i) for i in range(3)], 'the question': [(y, x) for y in range(7, 12) for x in range(17, 23)]}     # CPU, if one of them has the rocket; the big digit
def main():
    global PARTS
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); PARTS = os.environ.get('PARTS', 'game films').split(); t0 = time.time(); silent(); some = os.environ.get('LANGS', '').split(); need = [*dict.fromkeys(['hu', *some])] if some else []
    f = WORK + '/screens.json'; subprocess.check_call(['node', HERE + '/screens.js', f, *need]); data = json.load(open(f)); X = data['texts']; langs = some or data['langs']; data['langs'] = [l for l in data['langs']]
    pics, bad, left = {l: [] for l in langs}, [], {}
    g = Game(B + 'zsirsarkany-web.d64'); g.until(lambda: g.ram[MENU['frame']] > 60 and g.ram[MENU['shown_view']] == g.ram[MENU['goal_view']], 2000)
    def tell(l, r):
        if isinstance(r, str): bad.append(f'{l:6} test: {r}')
        else: pics.setdefault(l, []).extend(r[0]); bad.extend(r[1]); left[l] = r[2]
        print(f'{l}: {len(pics[l])} pictures, {sum(x.startswith(l + " ") for x in bad)} wrong, {time.time() - t0:.0f} s', flush=True)
    if 'game' in PARTS: every(langs, lambda l: language(g, l, X[l], data), tell)
    base = left.get('hu') or next(iter(left.values()), {})
    for l, pages in left.items():
        for p, s in pages.items():
            d = sorted(c for c in s - base.get(p, s) if c not in VARIES.get(p, ())); bad.extend([f'{l:6} {p}: {len(d)} characters that no text explains, the first at row, column {d[0]}'] if d else [])
    if 'films' in PARTS and 'disk_have' in G: films(g, langs, X, pics, bad, data, t0)
    sheets(out, langs, pics); bad.sort(key=lambda x: (langs + ['hu']).index(x.split()[0]) if x.split()[0] in langs + ['hu'] else -1); open(out + '/report.txt', 'w').write('\n'.join(bad) + '\n'); print('\n'.join(bad)); print(f'{len(langs)} languages, {sum(map(len, pics.values()))} pictures, {len(bad)} wrong, {time.time() - t0:.0f} s'); sys.exit(bool(bad))
def films(g, langs, X, pics, bad, data, t0):
    hu = X['hu']; look = Look(g, 'hu', hu, data['centred']); m = g.ram; m[MENU['item']] = (list(m[MENU['item_language']:MENU['item_language'] + 83]).index(0) - int(m[MENU['first']])) & 255; to_menu(look); play(look, 0); g.run_frames(60); places = {}; pids = []
    def lap(n):                                           # all films behind this lap, one behind the other
        found, faults, shown, k = {}, [], {l: [] for l in langs}, 0
        if not film_state(g, n): return {}, [f'hu     film {n}: it does not begin'], shown
        while True:
            film = Film(g, f'film {n}' + (chr(97 + k) if k else ''), hu)
            if film.at is None: faults.append(f'hu     {film.name}: no block of texts that belongs to a film')
            else:
                plan, missing = learn(film, X); missing = missing if film.folder != 'bye' or k else []     # (the arrival has the farewell's texts in its file, but shows none)
                faults += [f'hu     {film.name}: {key} has not been found in its pictures: "{hu["films"][film.folder][key]["text"]}"' for key in missing if not key.startswith('marks')]
                def tell(l, r):
                    if isinstance(r, str): faults.append(f'{l:6} {film.name}: {r}')
                    else: shown[l] += r[0]; found[(film.name, l)] = r[1]
                every(langs, lambda l: one_film(film, l, X[l], plan), tell); print(f'{film.name} ({film.folder}): moments {[k for k, _ in plan["moments"]]}, {time.time() - t0:.0f} s', flush=True)
            head = bytes(g.ram[0x80d:0x81d]); g.until(lambda: bytes(g.ram[0x80d:0x81d]) != head, 5000)
            if k > 4 or not g.entry(300) or bytes(g.ram[0x80d:0x810]) == RAW[14:17]: return found, faults, shown
            k += 1
    for n in (1, 2, 3):
        r = branch(lambda: lap(n))
        if isinstance(r, str): bad.append(f'hu     film {n}: {r}'); continue
        places.update(r[0]); bad.extend(r[1]); [pics[l].extend(p) for l, p in r[2].items()]
    for film in sorted({f for f, _ in places}):           # is a line everywhere at the same left edge, or everywhere in the same middle?
        for key in {k for (f, l), p in places.items() if f == film for k in p}:
            p = {l: q[key] for (f, l), q in places.items() if f == film and key in q}; lefts, mids, rights = ([v[2] for v in p.values()], [v[2] + v[5] / 2 for v in p.values()], [v[2] + v[5] for v in p.values()]); mid = float(np.median(mids)); fixed = len(set(lefts)) == 1 or len(set(rights)) == 1
            for l, v in p.items():
                size = 8 if v[4] == 'squeezed' else v[4][0] * 8
                if v[6] and (v[0] < .88 or v[1] > .16): bad.append(f'{l:6} {film}: {key} is not complete: {v[0]:.2f} of its dots, {v[1]:.2f} too many')
                if not fixed and abs(v[2] + v[5] / 2 - mid) > size: bad.append(f'{l:6} {film}: {key} is not in the middle: {v[2] + v[5] / 2:.0f}, elsewhere {mid:.0f}')
                if v[2] < X0 or v[2] + v[5] > X0 + 320: bad.append(f'{l:6} {film}: {key} reaches over the edge: {v[2]} to {v[2] + v[5]}')
                if not v[7]: bad.append(f'{l:6} {film}: {key}: the first letter does not stand on the right')
def in_copy(film, texts, what, *more):
    def go(): film.start(texts); return getattr(film, what)(*more)
    r = branch(go)
    if isinstance(r, str): raise RuntimeError(r)
    return r
Film.in_copy = in_copy
def sheets(out, langs, pics, per=1, across=6):
    rgb = np.array([[p >> 16, p >> 8 & 255, p & 255] for p in PALETTE], np.uint8); w, h = 336, 248                                   # (the borders are cut a little)
    for k in range(0, len(langs), per):
        rows = []
        for l in langs[k:k + per]:
            p = pics.get(l) or []
            for i in range(0, len(p), across): rows.append((l if not i else '', p[i:i + across]))
        if not rows: continue
        s = Image.new('RGB', (w * across, (h + 12) * len(rows)), (40, 40, 60)); d = ImageDraw.Draw(s)
        for y, (l, r) in enumerate(rows):
            for x, (name, a) in enumerate(r): s.paste(Image.fromarray(rgb[a[14:14 + h, 24:24 + w]]), (x * w, y * (h + 12) + 12)); d.text((x * w + 4, y * (h + 12)), (l + '  ' if l else '') + name, fill=(255, 255, 160))
        s.save(f'{out}/{k // per + 1:02}-{"-".join(langs[k:k + per])}.png')
if __name__ == '__main__': main()
