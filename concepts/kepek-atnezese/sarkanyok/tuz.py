#!/usr/bin/env python3
"""../sarkany-tuze.png: the fire behind the three dragons, before and after, to both sides, wing up, level, down, both pictures of the fire in the colours it goes through.   tuz.py"""
import os, sys, re, subprocess, json, math; import numpy as np; from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE + '/../../..'); sys.path.insert(0, HERE); import fordulas
from harom_pal import PAL
new = np.array(json.loads(subprocess.check_output(['node', '-p', "const f=require('./tools/flame.js');JSON.stringify([0,1].map(k=>Array.from({length:21},(_,y)=>Array.from({length:24},(_,x)=>+f(k)(x,y)))))"], cwd=ROOT)))
old = np.array([[[int((lambda ln, d, wy: d <= 1 and wy < 3.6 * (1 - d) ** .7 and (d < .35 or (x + y + f) % 3 > 0))(9 + [3, 11][f], (23 - x) / (9 + [3, 11][f]), abs(y - 12.5 + math.sin(x * .7 + f * 2) * (23 - x) / (9 + [3, 11][f]) * 1.4))) for x in range(24)] for y in range(21)] for f in (0, 1)])
s = open(ROOT + '/src/game/ship.s').read(); nums = lambda n: [eval(v) for v in re.search(n + r'\s*\.byte ([^;\n]*)', s)[1].replace('<', '').split(',')]; BACK = [-v for v in nums('flame_x:')[:3]]; DOWN = nums('flame_down:')
K = 5; F = lambda n, b=False: ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans' + ('-Bold' if b else '') + '.ttf', n)
def scene(o, wing, mouth, ph, left, back, down, fire, ink):
    a = np.zeros((27, 78), int); d = np.repeat(np.array([0, 11, 5, 1])[np.hstack([o[f'TAIL{wing}'], o[f'HEAD{mouth}']])], 2, 1); d = d[:, ::-1] if left else d; x0 = 2 if left else 28; a[2:23, x0:x0 + 48] = d; f = fire[ph][:, ::-1] if left else fire[ph]; x = x0 + (24 + back * 2 if left else -back * 2)
    for y in range(21):
        for i in range(24):
            if f[y, i] and 0 <= x + i < 78 and y + 2 + down < 27: a[y + 2 + down, x + i] = ink
    return Image.fromarray(PAL[a]).resize((78 * K, 27 * K), 0)
W = 1240; im = Image.new('RGB', (W, 2100), (28, 30, 40)); d = ImageDraw.Draw(im); d.text((20, 12), 'A sárkányok faroktüze', (240, 240, 240), F(46, True)); y = 80
MOMENTS = [(0, 0, 0, 7), (1, 0, 1, 8), (2, 1, 1, 10)]
for k, (n, name) in enumerate((('A', 'KÖNNYŰ'), ('C', 'KÖZEPES'), ('B', 'NEHÉZ'))):
    o = fordulas.all_of(n); d.text((20, y), f'{n}  {name}', (143, 235, 143), F(38, True)); y += 52
    for lab, back, down, fire, sides in (('előtte', 10, 0, old, (0,)), ('utána', BACK[k], DOWN[k], new, (0, 1))):
        for left in sides:
            for i, m in enumerate(MOMENTS): im.paste(scene(o, *m[:3], left, back, down, fire, m[3]), (20 + i * 405, y))
            d.text((404 if left else 26, y + 4), lab, (240, 240, 240) if lab == 'utána' else (170, 170, 180), F(26, True), anchor='ra' if left else 'la'); y += 27 * K + 8
    y += 14
im = im.crop((0, 0, W, y)); im.save(HERE + '/../sarkany-tuze.png'); print(im.size)
