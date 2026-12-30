#!/usr/bin/env python3
"""Ideas for the three awards of ending A2 (rocks smashed, falls survived, grease eaten), each in its place in the real picture of the film.   draw.py [CONCEPT ...]
Everything goes through what the C64 can show: the awards are a multicolour bitmap of their own in rows 0-5 of the screen (tools/title.js: black and three free colours
in every cell of 4 x 8 double dots), below them characters: the number twice as big in rows 6-7, the name in row 8, one colour for each cell. The rest is the film's own
picture, out of VICE (make end-a2). Writes N-*.png (three times as big) and mind.png (the strips one below the other)."""
import sys, os, subprocess, re, json; HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE + '/../../../..'); W = os.environ.get('WORK', '/tmp/wk-end12') + '/medals'; os.makedirs(W, exist_ok=True)
sys.path[:0] = [HERE, ROOT + '/endings/common', ROOT + '/test/vicetools', HERE + '/..']
import numpy as np; from PIL import Image, ImageDraw, ImageFont; from c64art import PAL
import flat
S = flat.S; CENTRE = (56, 160, 264); NAMES = {1: 'targyak', 2: 'fejek', 3: 'jelvenyek', 4: 'szobrok', 5: 'szamok', 6: 'sarkanyok'}; TEXTS = [('1284', 'KŐTÖRŐ'), ('3', 'TÚLÉLŐ'), ('92', 'ZSÍRMESTER')]
only = lambda *c: ['only=%s@%d,0,%d,47' % (a, m - 52, m + 51) for a, m in zip(c, CENTRE)]                      # which colours each of the three may use: the others would only be specks
OPTIONS = {1: only('0,1,15,12,11,8,7,9', '0,1,2,10,15,7', '0,1,15,12,14,7,8'), 2: only('0,1,15,5,13,8,9,7,11', '0,1,15,10,2,4,9,11', '0,1,15,5,13,7,8,14,11'), 3: only('0,1,15,12,6,7', '0,1,15,10,2,7', '0,1,7,8,9'),
           4: only('0,7,8,9,1,15,12', '0,7,8,9,10,2', '0,7,8,9,1,15,14'), 5: only('0,1,15,12,11,8,7', '0,1,7,8,10,2,5,13,15', '0,1,7,8,9'), 6: only('0,1,15,5,13,8,9,12,7', '0,1,15,10,2,7,8', '0,1,15,5,13,7,8,14')}
enc = lambda v: (np.where(v <= .0031308, v * 12.92, 1.055 * np.clip(v, 0, 1) ** (1 / 2.4) - .055) * 255 + .5).astype(np.uint8); dec = lambda b: (lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4))(b / 255.)
def build():
    import render; base = os.path.dirname(W); src = base + '/title3d_.c'
    if not os.path.exists(src): render.build()
    s = open(src).read(); a = 'static Hit scene(V p) { return dragon(p); }'; assert s.count(a) == 1; open(W + '/title.c', 'w').write(s.replace(a, 'static Hit world(V p); static Hit scene(V p) { return world(p); }'))
    subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-fopenmp', '-w', f'-DTITLE="{W}/title.c"', HERE + '/awards.c', '-o', W + '/awards', '-lm'], check=True)
def solid(c, k): f = f'{W}/{c}{k}.ppm'; subprocess.run([W + '/awards', f, str(c), str(k), str(S), '2'], check=True); return dec(np.asarray(Image.open(f)).astype(float))
def awards(c):
    if c == 3: return [flat.badge(k) for k in range(3)]
    if c == 5: t = {'rise': solid(5, 1), 'drop': solid(5, 2)}; return [flat.numbers(k, t) for k in range(3)]
    return [solid(c, k) for k in range(3)]
def letters():                          # the game's own letters: pictures of 8 x 8 dots
    js = "const {compose}=require('./tools/letters.js');console.log(JSON.stringify(%s.map(([a,b])=>[compose('hu','n',a),compose('hu','n',b)].map(l=>l.map(p=>p.split(',').map(Number))))))" % json.dumps(TEXTS)
    return [[np.unpackbits(np.array(w, np.uint8), axis=1).reshape(-1, 8, 8) for w in t] for t in json.loads(subprocess.run(['node', '-e', js], cwd=ROOT, check=True, capture_output=True).stdout)]
def twice(g):                           # 16 x 16 dots with rounded corners
    p = np.pad(g, 1); o = np.repeat(np.repeat(g, 2, 0), 2, 1); u, d, l, r = p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
    for y, x, a, b, c, e in ((0, 0, l, u, d, r), (0, 1, u, r, l, d), (1, 0, d, l, r, u), (1, 1, r, d, u, l)): o[y::2, x::2] = np.where((a == b) & (a != c) & (b != e), a, g)
    return o
def convert(c):                         # -> 48 x 320 numbers of colours, the cells that are used, colours in the worst cell
    big = np.zeros((200 * S, 320 * S, 3))
    for m, p in zip(CENTRE, awards(c)): x = (m - 52) * S; big[:48 * S, x:x + 104 * S] = p
    small = big.reshape(200 * 2, S // 2, 320 * 2, S // 2, 3).mean((1, 3)); f = f'{W}/s{c}'; Image.fromarray(enc(small)).save(f + '.png'); os.makedirs(f, exist_ok=True)
    subprocess.run(['node', ROOT + '/tools/title.js', f + '.png', f, 'black=0.004', 'keep=4', *OPTIONS[c]], check=True, stdout=subprocess.DEVNULL)
    im = np.asarray(Image.open(f + '/title-c64.png').convert('RGB')).astype(int)[:48]; q = abs(im[:, :, None] - PAL[None, None].astype(int)).sum(3).argmin(2); cells = q.reshape(6, 8, 40, 8).transpose(0, 2, 1, 3).reshape(6, 40, 64); many = max(len(set(k.tolist()) - {0}) for r in cells for k in r); assert many <= 3 and (q[:, ::2] == q[:, 1::2]).all(); return q, cells.any(2)
def base():                             # the film's picture before the first medal: 272 x 384 numbers of colours
    f = W + '/base.png'
    if not os.path.exists(f):
        from play import Vice; v = Vice(ROOT + '/build/end-a2-raw.prg', sound=False, palette='colodore'); v.run_to(1110); w, h, r = v.rgb(); v.close(); Image.frombytes('RGB', (w, h), r).save(f)
    im = np.asarray(Image.open(f)).astype(int); return abs(im[:, :, None] - PAL[None, None].astype(int)).sum(3).argmin(2)
OX, OY = 32, 35                         # where the screen begins in VICE's picture
SPARKLE = {1: [(292, 6), (20, 9)], 2: [], 3: [(70, 9), (174, 9), (278, 9)], 4: [(52, 14), (164, 12), (258, 14)], 5: [(240, 9)], 6: []}
def frame(c):
    q, used = convert(c); p = base().copy(); a = p[OY:OY + 48, OX:OX + 320]; cell = np.repeat(np.repeat(used, 8, 0), 8, 1); 
    for m in CENTRE: p[OY:OY + 72, OX + m - 52:OX + m + 52] = 0         # (the stars get other places)
    a[cell] = q[cell]; a[:, :7] = 0; a[:, 311:] = 0      # 38 columns
    for m, (number, name) in zip(CENTRE, letters()):
        up = 8 * (c == 5)               # (there the picture is the number)
        n = np.hstack([twice(g) for g in number]); x = m // 8 * 8 - n.shape[1] // 2; x -= x % 8; b = p[OY + 48:OY + 64, OX + x:OX + x + n.shape[1]]; n = n * (c != 5); b[:8][n[:8] > 0] = 1; b[8:][n[8:] > 0] = 15
        n = np.hstack(list(name)); x = (m // 8 - len(name) // 2) * 8; b = p[OY + 64 - up:OY + 72 - up, OX + x:OX + x + n.shape[1]]; b[n > 0] = 7
    for x, y in SPARKLE[c]:             # one sprite each, one colour, single dots
        for d in range(-3, 4): p[OY + y + d, OX + x] = p[OY + y, OX + x + d] = 1
    return PAL[p].astype(np.uint8), int(used.sum())
if __name__ == '__main__':
    build(); want = [int(a) for a in sys.argv[1:]] or list(NAMES); strips = []; font = ImageFont.truetype(flat.FONT, 40)
    for c in want:
        p, cells = frame(c); im = Image.fromarray(p); im.resize((im.width * 3, im.height * 3), 0).save(f'{HERE}/{c}-{NAMES[c]}.png'); print(c, NAMES[c], cells, 'cells with dots'); strips.append(np.repeat(np.repeat(p[OY - 3:OY + 75, OX - 4:OX + 324], 3, 0), 3, 1))
    if len(want) == len(NAMES):
        h, w = strips[0].shape[:2]; s = Image.new('RGB', (w + 70, len(want) * (h + 10) + 10), (48, 48, 56)); d = ImageDraw.Draw(s)
        for i, (c, q) in enumerate(zip(want, strips)): y = 10 + i * (h + 10); s.paste(Image.fromarray(q), (62, y)); d.text((18, y + h // 2 - 26), str(c), font=font, fill=(255, 255, 255))
        s.save(HERE + '/mind.png')
