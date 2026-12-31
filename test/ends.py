#!/usr/bin/env python3
"""The films between the laps, looked at in every picture (50 a second), for garbage that nobody has to know beforehand.
    python3 test/ends.py [FILM ...] [LANGUAGE ...]     the films in the browser version's core, from their first picture to the last: tunnel (END2), arrival,
                                                farewell (END3), camp (END4), hole (END1). Default: all of them, in Hungarian
    python3 test/ends.py times [LANGUAGE ...]   how much of the 312 lines each scene needs, and how much is left to the next deadline; "all": every language
    python3 test/ends.py texts [LANGUAGE ...]   only the scrolling credits of the farewell; default: the languages of LONG below; "all": every language
    python3 test/ends.py starts [FILM ...]      the same pictures wherever the beam stands when a film begins?
    python3 test/ends.py disk | cart | browser [lap1 lap2 lap3]   the films as the game plays them, with their loader, from a true 1541 (VICE), the cartridge
                                                (VICE) or in the browser's core: every picture must be the one the first way shows
    MUSIC="333 1000": the camp and the farewell once more, with the loader's music at these steps (it goes on under them)
    RAW=folder: the films' programs (film-last-raw.prg ...) from another folder; SHOW=folder: pictures of what is wrong
What must be true, whatever the film shows:
    torn    a line of the sky has one colour from edge to edge, border and all            lines   and it is the one that belongs to the sky's zones
    roll    the credits are one long roll: every picture shows the same dots of it, the edges fade (fewer dots, never others), and they are
            the dots of the texts and the font                                          colours a line of the roll changes its colour as a whole
    planet  it rises as it is: the same dots in every picture; the ground of the camp, too     sprites the dragons are whole, nothing is left behind
    stars   none goes out for a single picture
    blank   no wholly black (or white) picture between two others
    flash   nothing covers a dozen cells for a few pictures and is gone again           round   the tunnel turned by half a circle is the same tunnel
    music   the player is called twice in every picture, evenly, and never inside itself; no tune stands still, none begins twice; whatever goes to the SID
            is what the plain player writes when it is called in the same way
    late    no interrupt that sets the sky's colours comes after its line, no picture is left out"""
import ctypes, collections, json, os, re, shutil, subprocess, sys, tempfile, zlib
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); B = ROOT + '/build/'; RAW = (os.environ.get('RAW') or B).rstrip('/') + '/'; SHOW = os.environ.get('SHOW')
W, H, TOP = 384, 272, 16; PAPER, BORDER = 16, 20                 # (sources of colours: webc64/core/vic.c)
LANGS = re.search(r'^LANGS = (.*)', open(ROOT + '/Makefile').read(), re.M)[1].split(); MUSIC = [int(x) for x in os.environ.get('MUSIC', '333 1000 1777').split()]; LONG = 'hu en de fr ar he fa ja zh zh-tw ko hi bn am so vi th mt'.split()
PALETTE = np.array([(0,0,0),(255,255,255),(136,57,50),(103,182,189),(139,63,150),(85,160,73),(64,49,141),(191,206,114),(139,84,41),(87,66,0),(184,105,98),(80,80,80),(120,120,120),(148,224,137),(120,105,196),(159,159,159)], np.uint8)
FILMS = {                           # program, labels, texts and where they go, film_skip at the beginning
    'tunnel':   ('film-a1-raw.prg', 'film-a1-raw.lbl', 'endings/a1/texts', 0x3d00, 0),
    'arrival':  ('film-last-raw.prg', 'film-arrive-raw.lbl', None, 0, 0),
    'farewell': ('film-last-raw.prg', 'film-bye-raw.lbl', 'endings/bye/texts', 0x3d00, 3),
    'camp':     ('film-a2-raw.prg', 'film-a2-raw.lbl', 'endings/a2/texts', 0x5900, 3),
    'hole':     ('end-a3-raw.prg', 'end-a3-raw.lbl', 'endings/a3/texts', 0x4000, 0)}

def library():
    so = B + 'ends.so'; src = [HERE + '/ends.c'] + [ROOT + '/webc64/core/' + f for f in os.listdir(ROOT + '/webc64/core')]
    if not os.path.exists(so) or os.path.getmtime(so) < max(map(os.path.getmtime, src)): subprocess.check_call('clang -O2 -march=native -shared -fPIC -fvisibility=hidden -Wall -Wno-dangling-else'.split() + ['-o', so, HERE + '/ends.c'])
    f = tempfile.NamedTemporaryFile(suffix='.so', delete=False); f.close(); shutil.copy(so, f.name); L = ctypes.CDLL(f.name); os.unlink(f.name)       # (a fresh copy each time: its state is static)
    for n in ('image_buffer', 'index_picture', 'memory', 'bare_', 'bare_from_', 'watch_', 'idle_at_', 'vic_registers', 'colours_', 'events_', 'sid_log_'): getattr(L, n).restype = ctypes.c_void_p
    L.clock_.restype = ctypes.c_uint64; L.audio_rate.argtypes = [ctypes.c_float]; L.sid_log_.argtypes = [ctypes.c_void_p]; return L
class Event(ctypes.Structure): _fields_ = [(n, ctypes.c_uint32) for n in ('what', 'line', 'cycle', 'x', 'y', 'frame', 'a')]
class Labels(dict):
    def __init__(self, f):
        for l in open(f): _, a, n = l.split(); self.setdefault(n[1:], []).append(int(a, 16))
    def zp(self, n): return next(a for a in self[n] if a < 256)
    def at(self, n): return next(a for a in self[n] if a >= 256)
_texts = {}
def text_block(folder, lang):
    k = folder, lang
    if k not in _texts: _texts[k] = bytes(json.loads(subprocess.check_output(['node', '-p', 'JSON.stringify(require("./tools/filmtext.js").block("%s","%s"))' % k], cwd=ROOT)))
    return _texts[k]
class Film:
    """one film, without the loader: its memory as the loader leaves it"""
    def __init__(self, name, lang='hu', skip=None, music=0):
        raw, lbl, folder, where, s = FILMS[name]; self.name, self.lang, self.L = name, lang, library(); L = self.L; d = open(RAW + raw, 'rb').read(); ctypes.memmove(L.image_buffer(), d, len(d)); assert L.boot(len(d)) == 0
        view = lambda p, shape: np.ctypeslib.as_array(ctypes.cast(p, ctypes.POINTER(ctypes.c_uint8)), shape)
        self.ram, self.pix, self.bare, self.src, self.vic, self.col, self.watch, self.idle = view(L.memory(), (65536,)), view(L.index_picture(), (H, W)), view(L.bare_(), (H, W)), view(L.bare_from_(), (H, W)), view(L.vic_registers(), (64,)), view(L.colours_(), (1024,)), view(L.watch_(), (65536,)), view(L.idle_at_(), (65536,))
        self.ram[0x200:0x203] = [0x4c, 0, 2]; self.ram[0x1e0:0x1ee] = [3, 2, 7, 8, 0x50, 0x34, 0x12, 0x34, 1, 7, 0x21, 0, LANGS.index(lang), s if skip is None else skip]
        if name == 'camp': t = open(ROOT + '/endings/arrive/gen/handover.bin', 'rb').read(); self.ram[0xd000:0xd000 + len(t)] = list(t)      # (what the arrival leaves there for it)
        if folder: t = text_block(folder, lang); self.ram[where:where + len(t)] = list(t)
        self.labels = Labels(RAW + lbl); self.n = 0; L.joy_raw(1, 0xe0); L.joy_raw(2, 0); start = 0x80d
        if music:                   # behind another film the loader's music goes on (film_skip = 2), so many steps after its beginning
            tune = int(re.search(r'^MUSIC_MENU *= *(\d+)', open(B + 'song.inc').read(), re.M)[1]); part, play = self.labels.at('music_part'), self.labels.at('music_play'); self.ram[0x1ed] = 2; start = 0x210
            code = [0xa9, tune, 0x20, part & 255, part >> 8, 0x20, play & 255, play >> 8, 0xce, 0x30, 2, 0xd0, 0xf8, 0xce, 0x31, 2, 0xd0, 0xf3, 0x4c, 0x0d, 8]; self.ram[0x210:0x210 + len(code)] = code; self.ram[0x230:0x232] = [music & 255, (music >> 8) + 1]
        L.go(start)
        while start != 0x80d and L.cpu_pc() != 0x80d: L.step()
        L.events_take(); L.idle_take(); self.n = 0; self.events_ = ctypes.cast(L.events_(), ctypes.POINTER(Event))
    def step(self): self.L.watched_frame(); self.n += 1; return self.L.cpu_pc() != 0x200
    def zp(self, n): return int(self.ram[self.labels.zp(n)])
    def events(self): return self.events_[:self.L.events_take()]

wrong = 0
def say(ok, text): global wrong; wrong += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True); return ok
def runs(l):                        # [3, 4, 5, 9] -> '3-5 9'
    out = []
    for n in sorted(set(l)):
        if out and n - out[-1][1] <= 1: out[-1][1] = n
        else: out.append([n, n])
    return ' '.join('%d-%d' % tuple(r) if r[0] != r[1] else str(r[0]) for r in out[:6]) + (' ...' if len(out) > 6 else '')
def show(name, p):
    if SHOW:
        from PIL import Image
        os.makedirs(SHOW, exist_ok=True); Image.fromarray(PALETTE[p & 15]).save(f'{SHOW}/{name}.png')

# ---- one check each: look() gets every picture (and the state shortly before it, taken at line 310), result() says what was wrong ----
class Torn:
    """sky films: background and border of a line"""
    def __init__(self, f): self.f, self.bad = f, {}
    def look(self):
        f = self.f; paper = (f.src == PAPER) | (f.src == BORDER); b = f.bare & 15; hi, lo = np.where(paper, b, 0).max(1), np.where(paper, b, 15).min(1); y = np.nonzero((hi != lo) & paper.any(1))[0]
        if len(y): self.bad[f.n] = [int(v) + TOP for v in y]; show('torn-%s-%d' % (f.name, f.n), f.pix)
    def result(self): return not self.bad, 'every line of the sky has one colour from edge to edge' + (': not so in %d pictures (%s), %d lines, e.g. %s' % (len(self.bad), runs(self.bad), sum(map(len, self.bad.values())), next(iter(self.bad.values()))[:6]) if self.bad else '')
class Lines:
    """sky films: the lines' colours are those of the zones (the program's own tables); a line that is wrong for a few pictures flickers"""
    def __init__(self, f): self.f, self.plan, self.bad, self.run, self.n = f, None, {}, collections.Counter(), 0
    def before(self):
        f, l = self.f, self.f.labels; self.plan = None
        if f.zp('scene') != 2: return
        z = l.at('zone_lo'); q = [l.at('iq_' + n) for n in ('lo', 'hi', 'do', 'arg')]; self.plan = f.zp('top_ink'), [(int(f.ram[z + int(f.ram[q[3] + i])]), int(f.ram[q[3] + i]), int(f.ram[q[1] + i]) * 256 + int(f.ram[q[0] + i])) for i in range(f.zp('iq_first'), f.zp('iq_end')) if f.ram[q[2] + i] == 3], f.ram[l.at('zone_col'):l.at('zone_col') + 128].copy(), f.zp('ridge')
    def look(self):
        if not self.plan: return
        f = self.f; top, zones, col, ridge = self.plan; want = np.full(330, top); self.n += 1
        for lo, arg, at in zones: y = lo + 256 if at >= 240 and lo < 60 else lo; want[y:y + 16] = col[arg * 16:arg * 16 + 16][:len(want[y:y + 16])] & 15; want[y + 16:] = col[arg * 16 + 15] & 15
        paper = (f.src == PAPER) | (f.src == BORDER); any_ = paper.any(1); got = np.array([np.bincount(f.bare[y][paper[y]] & 15, minlength=16).argmax() if any_[y] else 99 for y in range(H)]); w = want[TOP:TOP + H]
        y = np.nonzero((got != w) & any_)[0] + TOP; bad = [int(v) for v in y if not 249 <= v <= 262]        # (the horizon's own lines: see do_open in engine.inc)
        if bad: self.bad[f.n] = bad; show('line-%s-%d' % (f.name, f.n), f.pix)
    def result(self): return len(self.bad) * 200 <= self.n and sum(map(len, self.bad.values())) <= 2 * len(self.bad), 'the sky\'s edges: %s' % ('every line as it should be' if not self.bad else 'a line is left out in %d of %d pictures (%s), e.g. line %s' % (len(self.bad), self.n, runs(self.bad), next(iter(self.bad.values()))[:4]))
def cells(p):                       # the colour that most of a cell has, 34 x 48
    a = p.reshape(34, 8, 48, 8).transpose(0, 2, 1, 3).reshape(34 * 48, 64); return np.stack([(a == i).sum(1) for i in range(16)]).argmax(0).reshape(34, 48)
class Flash:
    """something that covers many cells and is gone after at most LONG pictures (without the sprites; whole lines belong to the sky)"""
    LONG = 4
    def __init__(self, f, least=24): self.f, self.q, self.bad, self.least = f, collections.deque(maxlen=self.LONG + 2), {}, least
    def look(self):
        self.q.append((self.f.n, cells(self.f.bare & 15), self.f.pix.copy()))
        if len(self.q) < self.LONG + 2: return
        a, t = self.q[0][1], self.q[1][1]; ch = t != a; ch &= ch.sum(1, keepdims=True) < 46
        if ch.sum() < self.least: return
        back = np.zeros_like(ch)
        for k in range(2, self.LONG + 2): back |= ch & (self.q[k][1] == a)
        if back.sum() >= self.least: ys, xs = np.nonzero(back); self.bad[self.q[1][0]] = int(back.sum()), (int(xs.min()) * 8, int(ys.min()) * 8 + TOP, int(xs.max()) * 8 + 7, int(ys.max()) * 8 + TOP + 7); show('flash-%s-%d' % (self.f.name, self.q[1][0]), self.q[1][2])
    def result(self): return not self.bad, 'nothing flashes up and is gone again' + (': %s, e.g. %s cells in %s' % ((runs(self.bad),) + next(iter(self.bad.values()))) if self.bad else '')
class Blank:
    """no picture that is wholly of one colour (up to three of them) between two others that are not of that colour: a cut must not go through the dark"""
    def __init__(self, f): self.f, self.q, self.bad = f, collections.deque(maxlen=5), {}
    def look(self):
        c = np.bincount((self.f.pix & 15).ravel(), minlength=16); self.q.append((self.f.n, int(c.argmax()), c.max() / c.sum(), c / c.sum()))
        if len(self.q) < 5: return
        _, _, _, a = self.q[0]
        if self.q[1][2] > .995:
            k = self.q[1][1]; e = next((q for q in list(self.q)[2:] if q[1] != k or q[2] < .995), None)
            if e and a[k] < .75 and e[3][k] < .75: self.bad[self.q[1][0]] = k
    def result(self): return not self.bad, 'no empty picture between two others' + (': %s, colour %d' % (runs(self.bad), next(iter(self.bad.values()))) if self.bad else '')
class Sprites:
    """the dragons (sprites 0-3): all their dots at their place, and no more dots anywhere than the stars and sparks have"""
    def __init__(self, f, most=150): self.f, self.bad, self.stray, self.most, self.plan = f, {}, 0, most, None
    def before(self):
        f, l = self.f, self.f.labels; self.plan = None
        if f.zp('scene') != 2: return
        r = f.vic; m = (int(r[0x18]) >> 4) * 1024 + 0x4000; self.plan = [(i, int(r[2 * i]) + 256 * (int(r[0x10]) >> i & 1), int(r[2 * i + 1]), int(f.ram[m + 1016 + i]), int(r[0x27 + i]) & 15) for i in range(4) if r[0x15] >> i & 1], int(r[0x25]) & 15, int(r[0x26]) & 15, int(r[0x1b]), int(r[0x1c])
    def look(self):
        if not self.plan: return
        f = self.f; sprites, c1, c3, behind, multi = self.plan; want = np.full((H + 64, W + 64), 255, np.uint8); pri = np.zeros_like(want)
        for i, x, y, ptr, c in reversed(sprites):
            d = np.unpackbits(f.ram[0x4000 + ptr * 64:0x4000 + ptr * 64 + 63].reshape(21, 3), axis=1); v = d[:, ::2] * 2 + d[:, 1::2] if multi >> i & 1 else None
            q = np.repeat(np.choose(v, [255, c1, c, c3]), 2, axis=1).astype(np.uint8) if multi >> i & 1 else np.where(d, c, 255).astype(np.uint8); X, Y = x + 8, y + 1 - TOP
            if 0 <= Y < H and X < W: s = want[Y:Y + 21, X:X + 24]; p = pri[Y:Y + 21, X:X + 24]; p[q != 255] = behind >> i & 1; s[q != 255] = q[q != 255]
        want, pri = want[:H, :W], pri[:H, :W]; ink = (f.src != PAPER) & (f.src != BORDER) & (f.src != PAPER + 1); on = (want != 255) & (f.src != BORDER) & ~(ink & (pri > 0))
        k = np.count_nonzero(on & ((f.pix & 15) != want)); star = np.count_nonzero((f.pix != f.bare) & (want == 255)); self.stray = max(self.stray, star)
        if k > 12 or star > self.most: self.bad[f.n] = k, star; show('sprites-%s-%d' % (f.name, f.n), f.pix)
    def result(self): return not self.bad, 'the dragons are whole; other dots of sprites: at most %d' % self.stray + (': wrong in %s, e.g. (dots, others) %s' % (runs(self.bad), next(iter(self.bad.values()))) if self.bad else '')

class Stars:
    """the stars: whoever is there before and after a picture (at the same place or a line further up) is there in it, too"""
    def __init__(self, f): self.f, self.q, self.boxes, self.bad, self.n = f, collections.deque(maxlen=3), [], {}, 0
    def before(self): r = self.f.vic; self.boxes = [(int(r[2 * i]) + 256 * (int(r[0x10]) >> i & 1) + 8, int(r[2 * i + 1]) + 1 - TOP) for i in range(self.f.name != 'camp' and 5 or 4) if r[0x15] >> i & 1]
    def look(self):
        f = self.f; m = f.pix != f.bare; hide = (f.src != PAPER) & (f.src != BORDER)
        for x, y in self.boxes: m[max(0, y - 2):max(0, y + 23), max(0, x - 4):max(0, x + 28)] = False; hide[max(0, y - 2):max(0, y + 23), max(0, x - 4):max(0, x + 28)] = True
        if f.name == 'camp' and f.zp('cue'): m[:] = False
        self.q.append((f.n, m, hide, (f.bare & 15).copy()))
        if len(self.q) < 3: return
        (_, a, ha, _), (n, b, h, col), (_, c, hc, _) = self.q; near = lambda z: z | np.pad(z, ((0, 1), (0, 0)))[1:] | np.pad(z, ((1, 0), (0, 0)))[:-1]
        self.n += bool(a.any()); gone = a & near(c) & ~near(b) & ~h & ~ha & ~hc & ~np.isin(col, (1, 3, 12, 14, 15)); gone[:4] = gone[-4:] = False       # (nobody sees them where the sky has one of their own colours; the picture's first and last lines)
        if np.count_nonzero(gone) > 6: self.bad[n] = sorted({int(v) + TOP for v in np.nonzero(gone)[0]}); show('stars-%s-%d' % (f.name, n), f.pix)
    def result(self): return not self.bad, 'stars: in %d pictures, none goes out for a moment' % self.n + (': not so in %d pictures (%s), e.g. lines %s' % (len(self.bad), runs(self.bad), next(iter(self.bad.values()))[:5]) if self.bad else '')

def picture_of(lines_of, glyphs, big):       # a line of the texts as dots, as the film should show it; big: twice as large with rounded corners
    rows = np.zeros((16 if big else 8, 320), bool); w = 16 if big else 8; x = (40 - len(lines_of) * (2 if big else 1)) // 2 * 8
    for g in lines_of:
        if g != 255:
            d = np.unpackbits(np.frombuffer(glyphs[(g - 1) * 8:g * 8], np.uint8)).reshape(8, 8).astype(bool)
            if big:
                e = np.pad(d, 1); e[1:-1, 0], e[1:-1, -1] = 0, 0; out = np.zeros((16, 16), bool)
                for y in range(8):
                    for q in range(8):
                        c, up, dn, lf, rt = e[y + 1, q + 1], e[y, q + 1], e[y + 2, q + 1], e[y + 1, q], e[y + 1, q + 2]; corner = up != dn and lf != rt
                        for a, v in ((0, up), (1, dn)):
                            for b, h in ((0, lf), (1, rt)): out[2 * y + a, 2 * q + b] = v if corner and v == h else c
                d = out
            rows[:, x:x + w] = d
        x += w
    return rows
class Roll:
    """the credits: a roll of paper that moves up. F1-F2: the lines where everything is seen"""
    F1, F2, FIRST = 71, 223, 84
    def __init__(self, f): self.f, self.pos, self.ys, self.was, self.pics, self.colour, self.steps = f, 0, None, None, [], collections.defaultdict(list), []; self.flown = f.labels.zp('cue')
    def before(self): self.ys = int(self.f.vic[0x11]) & 7
    def look(self):
        f = self.f
        if f.n < self.FIRST or f.ram[self.flown] >= 2: return
        if self.was is not None: self.pos += (self.was - self.ys) & 7; self.steps.append((self.was - self.ys) & 7)
        self.was = self.ys; ink = ((f.src != PAPER) & (f.src != BORDER))[:, 32:352]; self.pics.append((f.n, self.pos, np.packbits(ink, axis=1)))
        b = f.bare[:, 32:352] & 15
        for y in np.nonzero(ink.any(1))[0]:
            c = sum(1 << int(v) for v in np.unique(b[y][ink[y]])); l = self.colour[int(y) + TOP + self.pos]
            if not l or l[-1][1] != c: l.append((f.n, c, int(y) + TOP))
    def result(self):
        size = self.pics[-1][1] + 300; roll, have, bad, wrong_, late = np.zeros((size, 40), np.uint8), np.zeros(size, bool), {}, {}, {}; self.roll, self.have = roll, have
        for n, p, a in self.pics:
            for y in range(self.F1, self.F2):
                if not have[y + p]: roll[y + p] = a[y - TOP]; have[y + p] = True
                elif (roll[y + p] != a[y - TOP]).any(): bad.setdefault(n, []).append(y)
        for n, p, a in self.pics:           # the edges
            if n < 170: continue
            for y in (*range(TOP, self.F1), *range(self.F2, TOP + H)):
                r = a[y - TOP]
                if r.any() and (not have[y + p] or (r & ~roll[y + p]).any()): wrong_.setdefault(n, []).append(y)
        t = text_block('endings/bye/texts', self.f.lang); g, rest = t[1:1 + 8 * t[0]], t[1 + 8 * t[0]:].split(b'\0'); missing = []
        order = [(13, 0, 0), (15, 1, 1), (22, 2, 0), (24, 3, 1), (31, 4, 0), (33, 5, 1), (40, 6, 0), (42, 7, 0)]      # row, line, big (sky.s: credit_rows; the roll begins two rows higher)
        dots = np.unpackbits(roll, axis=1).astype(bool)
        for row, line, big in order:
            want = picture_of(rest[line], g, big); y = 55 + (row + 2) * 8
            if not (dots[y:y + len(want)] == want).all(): missing.append(line)
        flick = {}                          # a line's colours: never one that it has had before, and none for less than four pictures
        for k, l in self.colour.items():
            for (n0, c0, _), (n1, c1, y1), (n2, c2, _) in zip(l, l[1:], l[2:]):
                if (c0 == c2 and n2 - n1 < 8 or n2 - n1 < 4) and n1 > self.FIRST + 1 and self.F1 <= y1 < self.F2: flick.setdefault(n1, []).append(y1)
        s = collections.Counter(self.steps[self.steps.index(1):len(self.steps) - self.steps[::-1].index(1)] if 1 in self.steps else []); self.moved = s
        ok = not bad and not wrong_ and not missing and not flick and set(s) <= {0, 1} and s[0] - s[1] in (0, -1)
        return ok, 'the credits: %d pictures of one roll, %d dots, one in every second picture' % (len(self.pics), self.pics[-1][1]) + (''.join((bad and ': other dots in %s, lines %s' % (runs(bad), runs(next(iter(bad.values())))) or '', wrong_ and ': wrong dots where it fades in %s, lines %s' % (runs(wrong_), runs(next(iter(wrong_.values())))) or '', missing and ': not like the texts: lines %s' % missing or '', flick and ': colours flicker in %s, lines %s' % (runs(flick), runs(next(iter(flick.values())))) or '', '' if set(s) <= {0, 1} else ': it jumps %s' % dict(s))) if not ok else '')
class Rises:
    """a picture that rises without being copied: the planet. Its first line is where the program says; the dots are always the same"""
    END = 248                       # the last lines before the opened border are no picture any more (do_open in engine.inc)
    def __init__(self, f, last): self.f, self.line, self.last, self.pics, self.first = f, None, last, [], None
    def before(self): f = self.f; self.line = f.zp('fld_s') if f.zp('fld_on') and f.zp('scene') == 2 else None
    def look(self):
        if self.line and self.line < self.END: self.pics.append((self.f.n, self.line, (self.f.bare[:self.END - TOP, 32:352] & 15).copy(), (self.f.src[:self.END - TOP, 32:352] == PAPER))); self.below = getattr(self, 'below', 0) + bool(self.f.n > self.pics[0][0] + 9 and (self.f.src[self.END - TOP:250 - TOP, 32:352] != PAPER).any())
    def result(self):
        if not self.pics: return False, 'the planet never comes'
        n, y, p, e = self.pics[-1] if self.pics[-1][1] >= self.last else self.pics[-1]; ref, none = p[y - TOP:], e[y - TOP:]; bad = {}
        for n, y, p, e in self.pics:
            h = self.END - y; q, z = p[y - TOP:], e[y - TOP:]; m = min(h, len(ref)); d = ((q[:m] != ref[:m]) & ~(z[:m] & none[:m])).sum(1); over = (~e[91 - TOP + 4:y - TOP]).any(1)
            if (d > 0).any() or over.any(): bad[n] = [int(v) + y for v in np.nonzero(d)[0]][:3] + [int(v) + 95 for v in np.nonzero(over)[0]][:3]; show('planet-%s-%d' % (self.f.name, n), self.f.pix)
        few = len(bad) + self.below <= len(self.pics) / 40 and all(set(v) == {self.END - 1} for v in bad.values())       # (a part of the lowest line, for one picture: the cut comes some cycles too early or too late)
        return few, 'the planet rises from line %d to %d, %d pictures' % (self.pics[0][1], self.pics[-1][1], len(self.pics)) + (': wrong in %s, lines %s' % (runs(bad), next(iter(bad.values()))) if bad else ': always the same') + (', and in %d pictures there is something below its last line' % self.below if self.below else '')
class Ground:
    """the camp's first picture comes up from below: at every height it is the one that stands there in the end"""
    def __init__(self, f): self.f, self.pics, self.ref = f, [], None
    def look(self):
        f = self.f
        if f.zp('still') and self.ref is None and f.n > 200: self.wait = getattr(self, 'wait', 0) + 1; self.ref = (f.bare[51 - TOP:, 40:342] & 15).copy() if self.wait == 3 else None
        if self.ref is None and f.n > 100: self.pics.append((f.n, (f.bare[:, 40:342] & 15).copy()))
    def result(self):
        if self.ref is None: return False, 'the ground does not come to rest'
        bad, last, ys = {}, 51, []
        for n, p in reversed(self.pics):
            best = min((np.count_nonzero(p[y - TOP:235 - TOP] != self.ref[:235 - y]) / (235 - y) ** .5, y) for y in range(max(51, last - 3), min(233, last + 11))); last = best[1]; ys.append(last)
            if best[0] > 4: bad[n] = last
        jump = [n for n, a, b in zip([p[0] for p in reversed(self.pics)], ys, ys[1:]) if not 0 <= b - a <= 3 and a < 230]
        return not bad and not jump, 'the ground comes up from line %d to %d' % (ys[-1], ys[0]) + (': wrong dots in %s' % runs(bad) if bad else '') + (': it jumps in %s' % runs(jump) if jump else ', always the same')
class Round:
    """the tunnel is the same when it is turned by 180 degrees"""
    def __init__(self, f): self.f, self.bad, self.most, self.n, self.d = f, {}, 0, 0, (0, 0)
    def look(self):
        f = self.f; b = f.bare & 15
        if f.zp('scene') or not b[55 - TOP:230 - TOP, 39:343].any(): return
        self.n += 1; mx, my = int(f.zp('mid_x')) * 2 + 20, f.zp('mid_y') - 5; best = (9,)
        for dy in range(self.d[1] - 9, self.d[1] + 10):
            for dx in range(-4, 5):
                cx, cy = mx + dx, my + dy; ys, xs = np.arange(36, 235, 3), np.arange(39, 343, 2); Y, X = 2 * cy + 1 - ys, 2 * cx + 1 - xs; a, c = (Y >= 36) & (Y < 235), (X >= 39) & (X < 343)
                if a.sum() > 9 and c.sum() > 9: best = min(best, ((b[np.ix_(ys[a], xs[c])] != b[np.ix_(Y[a], X[c])]).mean(), dx, dy))
        self.most = max(self.most, best[0])
        if best[0] > .06: self.bad[f.n] = best[0]; show('round-%d' % f.n, f.pix)
    def result(self): return not self.bad, 'the tunnel is round in %d pictures (%.1f %% of the dots are not, at most)' % (self.n, self.most * 100) + (': wrong in ' + runs(self.bad) if self.bad else '')
class Late:
    """the program's own count of pictures that were not ready"""
    def __init__(self, f, after=None, most=0): self.most = most; self.f, self.after = f, after and f.labels.at(after); self.at = f.labels.zp('late') if any(a < 256 for a in f.labels.get('late', [])) else (f.labels.get('picture_late') or [None])[0]; self.values = {}
    def look(self):
        if not self.after or self.f.ram[self.after]: v = int(self.f.ram[self.at]) if self.at else 0; self.values.setdefault(v, self.f.n)
    def result(self):
        v = [n for k, n in self.values.items() if n > 60][bool(self.after):]; return len(v) <= self.most, 'no picture was left out' + (': late in %s' % runs(v) if v else '')

class Music:
    """the tune: the player is called twice in every picture, never late, and no tune begins twice"""
    # places where the program sends notes to the SID, the longest and the shortest time between two of them in lines, how often a tune begins (film 1 has two changes of scene where a picture is lost, one of them before its last tune; in the farewell, where everything moves at once, the player may do two calls in a row)
    PLAN = {'tunnel': ('music_play', 240, 60, 2), 'arrival': ('music_play', 240, 100, 1), 'farewell': ('music_play', 270, 45, 1), 'camp': ('music_play', 260, 50, 2), 'hole': ('sid_out', 500, 100, 3)}
    def __init__(self, f, music):
        self.f = f; self.at, self.most, self.least, self.tunes = self.PLAN[f.name]; self.tunes -= bool(music); self.at, self.part = f.labels.at(self.at), f.labels.at('music_part'); f.watch[self.at] = f.watch[self.part] = 1; self.last, self.bad, self.gaps, self.begun = None, {}, [], []
        f.L.player_at(f.labels.at('music_play')); self.inside, self.regs = [], None
        if f.name != 'hole':        # (its player writes into memory)
            at = f.labels.at; self.calls = {at(n): n for n in ('music_play', 'music_part', 'sfx_play', 'music_boom')}; self.calls.update({at('ev_speed'): 'speed', at('again'): 'loop'} if f.name == 'arrival' else {}); f.watch[list(self.calls)] = 1
            self.regs, self.done, self.want, self.wrong = bool(music), [], [], None; self.other = Film(f.name, f.lang, music=music); self.log(f); self.log(self.other)
    def log(self, f):               # what has been written to the SID since the last time: register, value
        if not hasattr(f, 'sid'): f.sid = (ctypes.c_uint32 * 65536)(); f.L.sid_log_(ctypes.addressof(f.sid)); return []
        n = (f.L.sid_log_(ctypes.addressof(f.sid)) - ctypes.addressof(f.sid)) // 4; return [v for v in f.sid[1:n:2] if v >> 8 < 24]
    def replay(self, events):       # the plain player, with nothing around it, does the same: every register, every note must be the same
        for n, e in enumerate(events):
            what = self.calls.get(e.what); p = events[n - 1] if n else None
            if not self.regs and what == 'music_part': self.regs = True; new = self.log(self.f); self.done = new[next(i for i in range(len(new)) if [v >> 8 for v in new[i:i + 24]] == [*range(23, -1, -1)]):]        # from the beginning of the first tune on
            if not self.regs or what is None or what == 'music_boom' and p and self.calls.get(p.what) == 'sfx_play' and (e.line - p.line) % 312 < 2: continue           # (sfx_play goes on there)
            if what == 'speed': self.other.ram[self.other.labels.at('music_speed') + 1] = e.a; continue
            if what == 'loop': k = self.f.labels.at('loop_end'); self.other.ram[k:k + 2] = self.f.ram[k:k + 2]; continue
            self.other.L.call_(e.what, e.a); self.want += self.log(self.other)
        self.done += self.log(self.f) if self.regs else []; k = min(len(self.done), len(self.want))
        if self.wrong is None and self.done[:k] != self.want[:k]: i = next(i for i in range(k) if self.done[i] != self.want[i]); self.wrong = self.f.n, self.done[i], self.want[i]
        del self.done[:k], self.want[:k]
    def look(self):
        events = [Event.from_buffer_copy(e) for e in self.f.events()]
        if self.regs is not None: self.replay(events)
        if self.f.L.nested_() != len(self.inside): self.inside += [self.f.n] * (self.f.L.nested_() - len(self.inside))
        for e in events:
            t = self.f.n * 312 + (e.line - 288) % 312
            if e.what == self.part: self.begun.append(self.f.n)
            if e.what != self.at: continue
            if self.last is not None and self.f.n > 14:
                self.gaps.append(t - self.last)
                if not self.least <= t - self.last <= self.most: self.bad[self.f.n] = t - self.last
            self.last = t
    def result(self): return not self.bad and len(self.begun) == self.tunes and not self.inside and (self.regs is None or not self.wrong), 'music: from one call of the player to the next %d to %d lines, a tune begins in %s' % (min(self.gaps), max(self.gaps), self.begun) + (', WRONG (%d expected)' % self.tunes if len(self.begun) != self.tunes else '') + (': it stands still or stumbles in %s, e.g. %d lines' % (runs(self.bad), next(iter(self.bad.values()))) if self.bad else '') + (': the player begins inside itself in %s' % runs(self.inside) if self.inside else '') + ('' if self.regs is None else '; every note is what the plain player plays' if not self.wrong else '; WRONG notes from picture %d on: register and value %04x, it should be %04x' % self.wrong)

CHECKS = {'tunnel': lambda f: [Round(f), Torn(f), Lines(f), Flash(f, 10 ** 6), Sprites(f), Stars(f), Blank(f), Late(f)], 'arrival': lambda f: [Torn(f), Lines(f), Rises(f, 91), Flash(f), Stars(f), Blank(f), Late(f)],
          'farewell': lambda f: [Torn(f), Lines(f), Roll(f), Rises(f, 112), Flash(f, 30), Sprites(f), Stars(f), Blank(f), Late(f)], 'camp': lambda f: [Ground(f), Flash(f, 60), Stars(f), Blank(f), Late(f)], 'hole': lambda f: [Flash(f, 200), Blank(f), Late(f, 'open', 1)]}        # (before it is open the iris only takes a picture longer)
def check(name, lang='hu', only=None, music=0):
    f = Film(name, lang, music=music); c = [q for q in CHECKS[name](f) + [Music(f, music)] if only is None or type(q).__name__ in only]; print('-- %s, %s%s' % (name, lang, ', %d steps of music before it' % music if music else '')); hashes = []
    while f.n < 9000:
        f.L.up_to(310)
        for q in c: hasattr(q, 'before') and q.before()
        if not f.step(): break
        for q in c: q.look()
        if only == ['Roll'] and f.ram[f.labels.zp('cue')] >= 2: break
        hashes.append(zlib.crc32(f.pix.tobytes()))
    for q in c: say(*q.result())
    return hashes
# ---- the films as the game plays them ----
def played(what, lap, lang):
    """from the button behind the table of a lap to the game, the menu or the high scores: every picture, packed. The game comes there as in test/film.py"""
    argv = sys.argv; sys.argv = ['film.py', what, 'lap%d' % lap, lang]; src = open(HERE + '/film.py').read(); g = {'__file__': HERE + '/film.py', '__name__': 'film'}
    exec(compile(src[:src.index('# ---- the film ----')], 'film.py', 'exec'), g); sys.argv = argv; m = g['m']; pics = []; over = 0; most = {1: 7500, 2: 3500, 3: 8000}[lap]
    while len(pics) < most and over < 60:
        m.run(1); pics.append(zlib.compress((m.v.pixels()[2] if what != 'browser' else m.g.pix.tobytes()), 1))
        if len(pics) > 700 and m.mem(0xfffe, 2) == g['G']['irq'].to_bytes(2, 'little') and m.mem(0x80d, 3) == g['RAW'][14:17]: over += 1
    if what != 'browser': m.v.close()
    say(over > 0, '%s, lap %d: %d pictures from the button to the game' % (what, lap, len(pics))); return pics
def compare(what, lap, lang):
    """the same pictures in the same order as in Film? (Then everything that has been found out there is true here, too.) What lies between the films is the loader's"""
    pics = played(what, lap, lang); at = 0; sums = [zlib.crc32(zlib.decompress(p)) for p in pics]; where = collections.defaultdict(list); between = []
    for i, c in enumerate(sums): where[c].append(i)
    for name in {1: ['hole'], 2: ['tunnel'], 3: ['arrival', 'camp', 'farewell']}[lap]:
        f = Film(name, lang); own = []
        while f.n < 9000:
            ok = f.step(); own.append((zlib.crc32(f.pix.tobytes()), zlib.compress(f.pix.tobytes(), 1)))
            if not ok: break
        shift = collections.Counter(i - k for k, (c, _) in enumerate(own) for i in where.get(c, ()) if i >= at and len(where[c]) < 9).most_common(4)
        if not shift: say(False, '%s: not one picture is the same' % name); continue
        d = shift[0][0]; same = few = 0; bad = []; cur = 0; P = lambda z: np.frombuffer(zlib.decompress(z), np.uint8).reshape(H, W) & 15
        SOME = 900 if name == 'hole' else 400       # (a new colour goes through the belch's cloud as quickly as there is time: two columns more or less)
        for k, (c, z) in enumerate(own[:-1]):       # (the camp waits for the music's next half bar and lights its sparks as it likes)
            here = 0 <= k + d + cur < len(pics)
            if here and sums[k + d + cur] == c: same += 1; continue
            if here: p, q = P(pics[k + d + cur]), P(z); n = int((p != q).sum())
            if here and n <= SOME: few += 1; continue        # (a piece of work that comes a picture sooner or later; the same picture may well come again soon, that is no shift)
            e = next((e for e in sorted(range(-20, 21), key=lambda e: abs(e - cur)) if 0 <= k + d + e < len(pics) and sums[k + d + e] == c), None)
            if e is not None: same += 1; cur = e; continue
            if here: bad.append((n, k + 1)); show('%s-%s-%d' % (what, name, k + 1), np.hstack([p, q]))
        say(same + few > .97 * len(own) or name == 'camp', '%s: from picture %d on, %d of %d are the same to the last dot, %d more but for a line or a few stars, %d others%s' % (name, d + 1, same, len(own) - 1, few, len(bad), ' (e.g. %s)' % runs([b[1] for b in bad]) if bad else ''))
        q = type('Played', (), {})(); q.name, q.n = '%s-%s' % (what, name), 0; c = [Blank(q), Flash(q, {'camp': 200, 'hole': 260}.get(name, 90))]       # and what can be found out without knowing more than the picture
        for i in range(max(0, d + 60), min(d + len(own) - 5, len(pics))): q.n = i - d + 1; q.bare = q.pix = P(pics[i]); [x.look() for x in c]
        if name != 'tunnel':
            for x in c: say(x.result()[0], '%s: %s' % (name, x.result()[1]))
        between.append((at, d)); at = d + len(own)
    between.append((at, len(pics))); most = 0; f = collections.namedtuple('F', 'name n bare pix')
    for a, b in between:                # the loader: a bar, stars, the dragon at the end of the bar, or dark
        q = type('Loader', (), {})(); q.name, q.n = 'loader', 0; c = Flash(q, 40)
        for i in range(max(0, a), min(b, len(pics))): q.n = i; q.bare = q.pix = np.frombuffer(zlib.decompress(pics[i]), np.uint8).reshape(H, W); c.look()
        say(c.result()[0], 'the loader, pictures %d-%d: ' % (a, b) + c.result()[1])

def scene_of(f):
    n = f.name; z = lambda k: f.zp(k) if any(a < 256 for a in f.labels.get(k, [])) else 0
    if n == 'hole': return 'END1 the hole is eaten' if f.n < 2310 else 'END1 the big picture'
    if n == 'camp': return 'END4 the ground comes' if not z('still') else 'END4 star and drops' if not z('cue') else 'END4 family and fire'
    if n == 'tunnel': return 'END2 tunnel' if z('scene') == 0 else 'END2 the other side'
    if n == 'arrival': return 'END3 arrival: light' if not z('fld_on') and not z('landed') else 'END3 arrival: planet rises' if not z('landed') else 'END3 arrival: hole'
    return 'END3 farewell: light sinks' if z('cue') < 2 and not z('scrolling') else 'END3 farewell: credits' if z('cue') < 2 else 'END3 farewell: planet rises' if z('planet_s') is not None and f.ram[f.labels.zp('planet_s') + 1] > 112 else 'END3 farewell: home'
def times(lang, films, music=0):
    """lines of the 312 that the interrupts need (they play the music, move everything and set the colours), and how long after the picture's end its own work (places, stars, scrolling) is done: at 312 one would be lost"""
    out = collections.OrderedDict(); spare = []
    for name in films:
        f = Film(name, lang, music=music if name in ('camp', 'farewell') else 0); r = shown = None; have = None
        for _ in range(60 if name != 'hole' else 20): f.step()
        f.L.depth_reset(); point = None
        if 'busy' in f.labels and 'n_ready' in f.labels:    # the skies make their list whenever there is time, also over the picture's end. What must be ready with the picture is everything in front of that
            code = f.ram.tobytes(); point = next((a for a in range(f.labels.at('do_sky_frame'), 0xc000) if code[a] == 0xa5 and code[a + 1] == f.labels.zp('busy') and code[a + 2:a + 4] == bytes([5, f.labels.zp('n_ready')])), None); f.watch[point] = 1; f.events()
        while f.n < 9000 and f.step():
            b, l = f.L.busy_take() / 63, f.L.longest_take() / 63; l = max([(e.line - 272) % 312 + e.cycle / 63 for e in f.events()], default=0) if point and f.zp('scene') == 2 else l; out.setdefault(scene_of(f), []).append((b, l, f.n))
            if name == 'farewell' and f.zp('cue') < 2:      # the credits: how long is the next screen ready before it is needed?
                k = f.zp('ready')
                if k and not r: have = f.n
                if shown and f.zp('show') != shown and have and f.zp('scrolling'): spare.append(f.n - have)
                r, shown = k, f.zp('show')
    return out, min(spare, default=None)
def starts(name):
    """the beam stands somewhere else each time when a film begins: that must not change a dot (the timer must run in step with it to the cycle)"""
    first = None; bad = []
    for k in (0, 6, 13, 20, 27, 41, 55):
        f = Film(name)
        if k: f.L.position(100 + k, k); f.L.go(0x80d)
        own = []
        while f.n < {'hole': 3600, 'camp': 800}.get(name, 9000) and f.step(): own.append(zlib.crc32(f.pix.tobytes()))
        if first is None: first = set(own); continue
        other = sum(c not in first for c in own)
        if other > 3: bad.append((k, other))
    say(not bad, '%s: the same pictures from seven positions of the beam%s' % (name, ': not so (cycle, other pictures) %s' % bad if bad else ''))
if __name__ == '__main__':
    a = sys.argv[1:]; langs = [l for l in a if l in LANGS]; films = [n for n in a if n in FILMS]
    if 'all' in a: langs = LANGS
    laps = [int(x[3:]) for x in a if re.fullmatch('lap[1-3]', x)] or [1, 2, 3]
    if a and a[0] in ('disk', 'cart', 'browser'):
        for l in langs or ['hu']:
            for n in laps: print('-- %s, lap %d, %s' % (a[0], n, l)); compare(a[0], n, l)
    elif 'times' in a:
        if len(langs) < 2:
            t, spare = times((langs or ['hu'])[0], films or FILMS, 100)
            for k, v in t.items(): b = [x[0] for x in v]; w = max(v, key=lambda x: x[1]); print('%-32s %5d pictures   interrupts: %3.0f lines on the average, %3.0f at most   the picture\'s own work takes %3.0f at most (picture %d), %3.0f to spare' % (k, len(v), sum(b) / len(b), max(b), w[1], w[2], 312 - w[1]))
            if spare is not None: print('the next row of the credits is ready %d of 16 pictures before it is needed, at least' % spare)
        else:
            r = []
            for l in langs: t, spare = times(l, films or ['farewell'], 100); w = max(x[1] for v in t.values() for x in v); r.append((312 - w, spare, l))
            say(min(x[0] for x in r) > 20 and min(x[1] for x in r if x[1] is not None) >= 3, '%d languages: %.0f lines to spare at least (%s); the next row of the credits is ready %d of 16 pictures early at least (%s)' % ((len(r),) + min(r)[::2] + min((x[1], x[2]) for x in r)))
    elif 'starts' in a: [starts(n) for n in films or FILMS]
    elif 'texts' in a:
        for l in langs or LONG: check('farewell', l, ['Roll'])
    else:
        for l in langs or ['hu']:
            for n in films or FILMS:
                check(n, l)
                for k in MUSIC if n in ('camp', 'farewell') and l == (langs or ['hu'])[0] else (): check(n, l, music=k)     # (on the disk the tune is somewhere else each time)
    print(wrong, 'wrong'); sys.exit(wrong > 0)
