#!/usr/bin/env python3
"""Two sheets: ../sarkany-harom.png (the three dragons, all phases of the turn) and ../lyuk-harom.png (the black hole of the levels, of END1, the present stray one, three new ones).   harom.py [FOLDER of make.py]"""
import os, sys; import numpy as np; from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = HERE + '/../../..'; sys.path[:0] = [HERE, HERE + '/../demo']; import fordulas, lyuk
HEX = [0x000000, 0xffffff, 0x813338, 0x75cec8, 0x8e3c97, 0x56ac4d, 0x2e2c9b, 0xedf171, 0x8e5029, 0x553800, 0xc46c71, 0x4a4a4a, 0x7b7b7b, 0xa9ff9f, 0x706deb, 0xb2b2b2]; PAL = np.array([[p >> 16, p >> 8 & 255, p & 255] for p in HEX], np.uint8)
FD = '/usr/share/fonts/truetype/dejavu/DejaVuSans'; F = lambda s, b=False: ImageFont.truetype(FD + ('-Bold' if b else '') + '.ttf', s); BACK, INK, SOFT, HOT = (28, 30, 40), (240, 240, 240), (190, 194, 205), (143, 235, 143)
def big(a, k): return Image.fromarray(PAL[a]).resize((a.shape[1] * k, a.shape[0] * k), 0)
def dragon(a, col=5): return np.repeat(np.array([0, 11, col, 1])[np.asarray(a)], 2, 1)
# ---- the dragons
W = 1400; im = Image.new('RGB', (W, 2010), BACK); d = ImageDraw.Draw(im); d.text((20, 14), 'A három sárkány körben', INK, F(48, True)); d.text((20, 76), 'Fordulás közben is mindegyiknek a saját feje, szeme, szarva és szárnya marad.', SOFT, F(28)); y = 130; k = 5; step = 276
for n, name, what in (('A', 'KÖNNYŰ', 'nagy gömbszem, vigyor'), ('C', 'KÖZEPES', 'denevérszárny fehér csontokkal'), ('B', 'NEHÉZ', 'szemöldök, két agyar, tüskés nyak')):
    o = fordulas.all_of(n); side = lambda t, h: np.hstack([o[t], o[h]]); d.text((20, y), n, HOT, F(52, True)); d.text((76, y + 10), f'{name}:  {what}', INK, F(36)); y += 72
    for lab, row in (('oldalról      félig felénk      szemből      félig vissza      a másik oldal', [side('TAIL1', 'HEAD0'), o['HALF'], o['FRONT'], o['BACKHALF'], side('TAIL1', 'HEAD0')[:, ::-1]]), ('', [side('TAIL0', 'HEAD1'), side('TAIL2', 'HEAD0'), o['SAD0'], o['SAD1'], o['SAD2']])):
        for i, a in enumerate(row): im.paste(big(dragon(a), k), (20 + i * step, y))
        names = ('oldalról', 'félig felénk', 'szemből', 'félig vissza', 'másik oldal') if lab else ('lő', 'szárny lent', 'szomorú 1', 'szomorú 2', 'szomorú 3')
        for i, t in enumerate(names): d.text((20 + i * step + 120, y + 108), t, SOFT, F(27), anchor='ma')
        y += 152
    for i, c in enumerate((10, 14, 7, 13, 15)): im.paste(big(dragon([side('TAIL0', 'HEAD0'), o['HALF'], o['FRONT'], o['BACKHALF'], side('TAIL1', 'HEAD1')[:, ::-1]][i], c), 5), (20 + i * step, y))
    d.text((20 + 2 * step + 120, y + 108), 'más színekben', SOFT, F(27), anchor='ma'); y += 170
im = im.crop((0, 0, W, y)); im.save(HERE + '/../sarkany-harom.png'); print(im.size)
# ---- the holes
V = lyuk.versions(lyuk.render(sys.argv[1] if len(sys.argv) > 1 else '/tmp/kepek-demo')); near = lambda p: int(np.abs(lyuk.PAL.astype(int) - p).sum(1).argmin())
def sheet(n): s = np.asarray(Image.open(f'{ROOT}/gfx/sheets/hole-{n}.png').convert('RGB')).astype(int); return np.array([[near(s[1 + y, 1 + x]) for x in range(n * 8)] for y in range(n * 8)])
def end1():
    b = np.fromfile(ROOT + '/endings/a3/gfx/hole.bin', np.uint8); used, col, dots = b[:280], b[280:560], b[560:]; a = np.zeros((112, 160), int); n = 0
    for f in range(280):
        r, c = divmod(f, 20); m = np.zeros((8, 8), int)
        if used[f]: m = np.unpackbits(dots[n * 8:n * 8 + 8]).reshape(8, 8); n += 1
        a[r * 8:r * 8 + 8, c * 8:c * 8 + 8] = np.where(m, col[f] >> 4, col[f] & 15)
    return a
def old():
    b = open(ROOT + '/endings/arrive/gen/hole.bin', 'rb').read(); a = np.full((63, 72), 6)
    for i in range(9): r, c = divmod(i, 3); m = np.repeat((np.unpackbits(np.frombuffer(b[i * 64:i * 64 + 63], np.uint8)).reshape(21, 12, 2) * [2, 1]).sum(2), 2, 1); a[r * 21:r * 21 + 21, c * 24:c * 24 + 24] = np.choose(m, [6, 0, 8, 1])
    return a
im = Image.new('RGB', (W, 1900), BACK); d = ImageDraw.Draw(im); d.text((20, 14), 'Az eltévedt fekete lyuk', INK, F(48, True)); d.text((20, 76), 'Minden kép ugyanakkora nagyításban: így viszonyulnak egymáshoz a képernyőn.', SOFT, F(28)); k = 5
def put(a, x, y, name, what, paper): 
    im.paste(big(a, k), (x, y)); d.text((x, y + a.shape[0] * k + 8), name, HOT if name[0] in '123' else INK, F(32, True)); d.text((x, y + a.shape[0] * k + 48), what, SOFT, F(26))
g = sheet(11)[14:76, 4:]; put(g, 20, 130, 'A pályák lyuka', 'a fogyó sorozat egyik mérete', 0); put(end1()[4:104, 4:160], 20 + 84 * 5 + 40, 130, 'END1', 'amit megeszik az első film végén', 0)
def frame(a, h=56, w=88): f = np.full((h, w), 6); y, x = (h - a.shape[0]) // 2, (w - a.shape[1]) // 2; f[y:y + a.shape[0], x:x + a.shape[1]] = a; return f
S = {n: lyuk.show(n, V[n]) for n in 'KFA'}; top = 130 + 100 * 5 + 100
put(frame(old(), 66, 88), 20, top, 'Most', 'a filmben, ahogy van', 6); put(frame(S['K'][1], 66), 480, top, '1  durvább, fehéren izzik', '72 x 42 képpont, 3 kép', 6); y = top + 66 * 5 + 100
put(frame(S['F'][0], 66), 20, y, '2  finom, nagy', '72 x 42 képpont, 4 kép', 6); put(frame(S['A'][1], 66), 480, y, '3  finom, kicsi', '48 x 42 képpont, 4 kép', 6)
d.text((960, top), 'Mindhárom új', INK, F(34, True))
for i, t in enumerate(('ugyanabból a számított', 'fényből készült, mint a', 'pályák lyuka: balra fényes', 'ív, vékony fénykarika,', 'ferde szalag, jobbra', 'elhalványul.', '', 'Eggyel több sprite kell', 'a 2-eshez egy sorban;', 'az 1-es és a 3-as annyit', 'kér, mint a mostani.')): d.text((960, top + 52 + i * 38), t, SOFT, F(28))
im = im.crop((0, 0, W, y + 66 * 5 + 100)); im.save(HERE + '/../lyuk-harom.png'); print(im.size)
