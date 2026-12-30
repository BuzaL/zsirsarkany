#!/usr/bin/env python3
"""Three ideas for another A2 (the homecoming), each as true C64 pictures: a multicolour bitmap from tools/title.js (background 0, three free
colours in a field), sprites as the game has them (24 x 21, at most eight on a line), hires letters where the picture is black (rows 0-6 are a text screen).
    koncepciok.py            draws barlang.png, tabortuz.png, lampasok.png       koncepciok.py barlang quick   for a look"""
import sys, os, subprocess; HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE + '/../../..'); sys.path[:0] = [HERE, HERE + '/..', HERE + '/../../common', HERE + '/../../a1']
import render, sprites2
from planet import *
W = render.W; quick = 'quick' in sys.argv; pics, pose, names = sprites2.pictures(); F = font(); CHECK = {}
def c64(name, img, opts=()):
    """PNG of any size -> 200 x 320 colour numbers, and how many bytes it takes (rows 7-24, packed)"""
    d = f'{W}/{name}'; os.makedirs(d, exist_ok=True); subprocess.run(['node', ROOT + '/tools/title.js', img, d, *opts], check=True, stdout=subprocess.DEVNULL)
    im = np.asarray(Image.open(d + '/title-c64.png').convert('RGB')).astype(int); idx = np.abs(im[:, :, None] - PAL[None, None].astype(int)).sum(3).argmin(2)
    top = 7 if not idx[:56].any() else 0; parts = [open(f'{d}/{f}.bin', 'rb').read()[top * n:] for f, n in (('bitmap', 320), ('screen', 40), ('colour', 40))]; CHECK[name] = (25 - top, sum(len(pack(q)) for q in parts)); return idx
def scene(name, opts=()):
    f = f'{W}/{name}.png'
    if not os.path.exists(f) or os.path.getmtime(f) < os.path.getmtime(HERE + '/scenes.c'): render.render(name, f, 480 if quick else 640, 1 if quick else 2)
    return c64(name, f, opts)
class Frame:
    def __init__(self, idx): self.a = np.zeros((272, 384), int); self.a[36:236, 32:352] = idx; self.lines = np.zeros(312, int)
    def sprite(self, pic, x, y, colour, double=1):
        q = np.unpackbits(np.frombuffer(pics[pic][:63], np.uint8)).reshape(21, 24)
        if names['STAR0'] <= pic <= names['STAR3']: v = q; col = {1: colour}
        else: v = np.repeat(q[:, ::2] * 2 + q[:, 1::2], 2, 1); col = {1: 11, 2: colour, 3: 1}
        v = np.repeat(np.repeat(v, double, 0), double, 1); self.lines[y:y + v.shape[0]] += 1
        for r, c in np.argwhere(v):
            if 0 <= y + r < 272 and 32 <= x + c < 352 and 36 <= y + r < 236: self.a[y + r, x + c] = col[v[r, c]]
    def dragon(self, name, x, y, colour):
        l, r = pose[name]; self.sprite(l, x, y, colour)
        if r: self.sprite(r, x + 24, y, colour)
    def text(self, s, col, row, colour):                    # hires letters: only where nothing else is
        x0, y0 = 32 + col * 8, 36 + row * 8; cell = self.a[y0:y0 + 8, x0:x0 + 8 * len(s)]; assert not (set(np.unique(cell)) - {0}), 'letters on a picture'
        for i, c in enumerate(s): self.a[y0:y0 + 8, x0 + i * 8:x0 + i * 8 + 8][F[c].astype(bool)] = colour
    def medals(self):
        for i, (n, k) in enumerate((('KŐTÖRŐ', '1284 KŐ'), ('TÚLÉLŐ', '3 HALÁL'), ('ZSÍRMESTER', '92 CSEPP'))):
            c = (7, 20, 33)[i]; self.sprite(names['MEDAL0'] + i, 32 + c * 8 - 24, 37, 7, 2); self.text(n, c - len(n) // 2, 5, 7); self.text(k, c - len(k) // 2, 6, 1)
    def image(self): assert self.lines.max() <= 8, self.lines.max(); return Image.fromarray(PAL[self.a].astype(np.uint8)).resize((768, 544), 0)
def sheet(name, frames):
    s = Image.new('RGB', (len(frames) * 784 + 16, 576), (32, 32, 32))
    for i, f in enumerate(frames): s.paste(f.image(), (16 + i * 784, 16))
    s.quantize(32, dither=Image.Dither.NONE).save(f'{HERE}/{name}.png'); print(name, {k: v for k, v in CHECK.items()}); CHECK.clear()
D = names['DROP']; KID = names['KID_FRONT']; UP = names['KID_UP']
def barlang():
    a = Frame(scene('mouth', ['avoid=3,4,6'])); a.dragon('R0', 52, 96, 5); a.dragon('Ra1', 104, 132, 10); a.sprite(D, 40, 126, 7); a.sprite(D, 84, 158, 7)
    c = scene('cave', ['avoid=3,4,6']); b = Frame(c); b2 = Frame(c); b2.medals()
    for f, k in ((b, 0), (b2, 7)):
        for x, y in ((128, 104), (52, 146), (316, 108)): f.sprite(D, x, y + k * 3, 7)
    sheet('barlang', [a, b, b2])
def tabortuz():
    o = ['avoid=3,4,6', 'black=0.003']; a = Frame(scene('cold', o)); a.dragon('R1', 60, 74, 5); a.dragon('L0', 262, 60, 10); a.sprite(D, 122, 92, 7); a.sprite(D, 146, 112, 7); a.sprite(D, 236, 90, 7); a.sprite(D, 212, 108, 7)
    c = scene('camp', o); c2 = c.copy(); c2[:56] = 0; b = Frame(c); b2 = Frame(c2); b2.medals()
    sheet('tabortuz', [a, b, b2])
# ---- the ringed planet at night; every light is a lamp that burns grease
def night(cx, cy, R, roll, light, lamps, density, seed, word=None):
    lin = linear(PAL); mix = lambda st: (lambda k: np.stack([np.interp(k, [s[0] for s in st], [lin[s[1]][i] * s[2] for s in st]) for i in range(3)], -1))
    body = mix([(-1, 9, 1), (-.5, 8, 1), (-.2, 7, 1), (0, 8, 1), (.25, 7, 1), (.5, 10, 1), (1, 8, 1)]); ring = mix([(0, 9, .8), (.12, 8, 1), (.35, 7, 1), (.5, 8, 1), (.62, 15, 1), (.85, 8, 1), (1, 9, .8)])
    img, cov = planet(320, 200, cx, cy, R, 1.30, 2.05, .20, roll, light, lambda h, n: body(h), ring, lin[0], lin[11] * .10 + lin[9] * .10, seed=seed)
    y, x = np.mgrid[0:200, 0:320]; q = np.hypot(x - cx, y - cy) / R; rim = np.exp(-((q - 1.0) / .012) ** 2) * (q > .97); img += rim[..., None] * (lin[8] * .55 + lin[7] * .25) * (.35 + .65 * np.clip((cx + R * .4 - x) / R + .3, 0, 1))[..., None]
    rnd = np.random.default_rng(seed); Y, X = np.mgrid[0:200, 0:160]; glow = np.zeros((200, 320))
    if lamps:
        n = noise(X * 2 / 21., Y / 11., X * 0 + 2, seed) + .5 * noise(X * 2 / 8., Y / 5., X * 0 + 7, seed + 1); on = (rnd.random((200, 160)) < density * np.clip(n * 1.6, 0, 1)); mu = np.sqrt(np.clip(1 - ((X * 2 + 1 - cx) / R) ** 2 - ((Y - cy) / R) ** 2, 0, 1)); L = np.array(light) / np.linalg.norm(light)
        dark = (((X * 2 + 1 - cx) / R * L[0] + (cy - Y) / R * L[1] + mu * L[2]) < -.02) & (mu > .06) & (img[:, ::2].sum(-1) < .12); pts = [(a, b, 1.) for a, b in np.argwhere(on & dark)]
        if word: pts = [p for p in pts if not (word[1] - 7 < p[0] < word[1] + 48)]; w = word[0]; pts += [(word[1] + r * 4 + int(13 * ((c * 4 + 36 - cx) / 106.) ** 2), (36 + c * 4) // 2, 2.) for i, ch in enumerate(w) for r in range(8) for k in range(8) for c in [i * 9 + k] if F[ch][r, k]]
        for a, b, s in pts:
            if 0 <= a < 200 and 0 <= b < 160: img[a, b * 2:b * 2 + 2] = lin[1] if s > 1 and rnd.random() < .5 or rnd.random() < .25 else lin[7] if rnd.random() < .7 else lin[8]; glow[a, b * 2] += s
    g = np.zeros_like(glow)
    for dy in range(-3, 4):
        for dx in range(-5, 6): g += np.roll(glow, (dy, dx), (0, 1)) * np.exp(-(dy * dy * 1.6 + dx * dx * .5) / 3)
    img += np.clip(g, 0, 1.4)[..., None] * (lin[8] * .8 + lin[7] * .25 if word else lin[8] * .42 + lin[9] * .3); img[:48] = 0
    r = np.random.default_rng(seed + 9)
    for i in range(40):
        a, b = r.integers(0, 200), r.integers(0, 160)
        if img[a, b * 2].sum() < .001: img[a, b * 2:b * 2 + 2] = lin[[1, 15, 11, 11][i % 4]]
    return (np.clip(img, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)
def lampasok():
    o = ['avoid=3,4,6,5,13,14', 'keep=5', 'sharpen=0.2']
    def pic(n, im): Image.fromarray(im).save(f'{W}/{n}.png'); return c64(n, f'{W}/{n}.png', o)
    a = Frame(pic('far', night(212, 112, 50, .30, (-.75, .35, -.30), 1, .10, 4))); a.dragon('R1', 58, 70, 5); a.dragon('R0', 48, 120, 10)
    L = (-.80, .62, -.95); near = dict(cx=140, cy=278, R=170, roll=.62, light=L, seed=6)
    b = Frame(pic('near', night(lamps=1, density=.22, **near))); b.dragon('R0', 50, 60, 5); b.dragon('L1', 250, 66, 10)
    for i, (x, y, c) in enumerate(((100, 128, 13), (150, 104, 10), (204, 112, 5), (244, 134, 13))): b.sprite(UP if i % 2 else KID, x, y, c); b.sprite(D, x, y - 24, 7)
    w = pic('word', night(lamps=1, density=.10, word=('OTTHON', 140), **near)); w[:56] = 0; c = Frame(w); c.medals(); c.dragon('T2', 98, 118, 5); c.dragon('T2', 186, 118, 10); c.sprite(KID, 154, 112, 13)
    sheet('lampasok', [a, b, c])
if __name__ == '__main__':
    todo = [f for f in (barlang, tabortuz, lampasok) if len([x for x in sys.argv[1:] if x != 'quick']) == 0 or f.__name__ in sys.argv]
    for f in todo: f()
