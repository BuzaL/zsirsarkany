#!/usr/bin/env python3
"""The sheet of the dragons, ../sarkany-tervek.png.   lap.py PLAY       (PLAY: the pictures of jatekban.py)"""
import sys, os; import numpy as np; from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE + '/../../..'); PLAY = sys.argv[1]; sys.path.insert(0, HERE); import rajzol
HEX = [0x000000, 0xffffff, 0x813338, 0x75cec8, 0x8e3c97, 0x56ac4d, 0x2e2c9b, 0xedf171, 0x8e5029, 0x553800, 0xc46c71, 0x4a4a4a, 0x7b7b7b, 0xa9ff9f, 0x706deb, 0xb2b2b2]; RGB = np.array([[p >> 16, p >> 8 & 255, p & 255] for p in HEX], np.uint8)
font = lambda s, b=True: ImageFont.truetype('DejaVuSans-Bold.ttf' if b else 'DejaVuSans.ttf', s); W = 1400; im = Image.new('RGB', (W, 6000), (30, 32, 44)); d = ImageDraw.Draw(im); y = 16
def blocks(f):
    o = {}; cur = None
    for l in open(f):
        l = l.strip()
        if l[:1] == '@': cur = o[l[1:]] = []
        elif l and l[0] != '#': cur.append(['.kgw'.index(c) for c in l])
    return {k: np.array(v) for k, v in o.items()}
def show(a, c=5, s=8, pad=2): a = np.pad(np.repeat(np.array([0, 11, c, 1], np.uint8)[a], 2, 1), pad); i = Image.fromarray(RGB[a]); return i.resize((i.width * s, i.height * s), 0)
def text(t, x, size, colour, bold=False, right=False): d.text((x, y), t, colour, font(size, bold)); assert x + d.textlength(t, font(size, bold)) < W - 8, t
def row(l, x=20, gap=12):
    global y
    for i in l: im.paste(i, (x, y)); x += i.width + gap
    y += max(i.height for i in l) + 10
text('A kis sárkány oldalról: négy terv', 20, 46, (240, 240, 240), True); y += 64
text('Oldalról egy szeme van. Szembe és félig felénk fordulva marad a már jóváhagyott rajz.', 20, 29, (200, 205, 220)); y += 40
text('Minden sorban: csukott száj, nyitott száj (lő), szárny lent; alatta hat színben és játék közben.', 20, 27, (200, 205, 220)); y += 48
old = blocks(ROOT + '/gfx/ship.txt'); now = lambda w, o: np.hstack([old[f'TAIL{w}'], old[f'HEAD{o}']])
LIST = [('A', 'nagy gömbszem, hátracsapott szarv, vigyor', rajzol.A), ('B', 'hosszú orr, szemöldök, agyar, tüskés nyak', rajzol.B), ('C', 'nagy denevérszárny fehér csontokkal, kis fej', rajzol.C), ('D', 'pocakos, kicsi szárnyú, egy foga kilóg', rajzol.D), ('MOST', 'ahogy most van', now)]
for n, what, f in LIST:
    c = (255, 170, 120) if n == 'MOST' else (150, 240, 150); text(n, 20, 44, c, True); d.text((20 + d.textlength(n, font(44)) + 24, y + 11), what, (240, 240, 240), font(31, False)); y += 60
    row([show(f(0, 0)), show(f(1, 1)), show(f(2, 0))]); keep = y; row([show(f(1, 0), k, 4, 1) for k in (1, 7, 10)], gap=6); row([show(f(0, 0), k, 4, 1) for k in (6, 14, 15)], gap=6)
    a = np.load(f'{PLAY}/c0_{"now" if n == "MOST" else n}_3.npy')[122:164, 24:150]; i = Image.fromarray(RGB[a]); w = W - 20 - 648; i = i.resize((i.width * 5, i.height * 5), 0).resize((w, i.height * w // i.width), Image.BOX); im.paste(i, (640, keep)); y = max(y, keep + i.height) + 16
text('Ezek mind a négyhez ugyanazok: félig felénk, szembe, szomorúan', 20, 31, (240, 240, 240), True); y += 46
t = Image.open(HERE + '/A/dragon-turn.png').convert('RGB'); s = t.resize((t.width * 8, t.height * 8), 0); cut = [s.crop(((1 + k * 49) * 8, 8, (1 + k * 49 + 48) * 8, 22 * 8)) for k in (1, 2)]; m = blocks(HERE + '/../uj/sad.txt')
fix = lambda i: Image.fromarray(np.where(np.asarray(i).astype(int)[:, :, 1:2] * 0 + (np.abs(np.asarray(i).astype(int) - [65, 185, 54]).sum(2, keepdims=True) < 12), RGB[5], np.where(np.abs(np.asarray(i).astype(int) - [71, 71, 71]).sum(2, keepdims=True) < 12, RGB[11], np.asarray(i))).astype(np.uint8))
row([fix(i) for i in cut] + [show(m['SAD0'], pad=0)], gap=30); y += 6
im = im.crop((0, 0, W, y)); im.quantize(64, dither=Image.Dither.NONE).save(HERE + '/../sarkany-tervek.png', optimize=True); print(im.size)
