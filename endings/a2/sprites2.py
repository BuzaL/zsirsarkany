#!/usr/bin/env python3
"""The sprites of A2: dragons in all sizes, the small dragon, grease, medals, stars. sprites2.py out.png shows them."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'common')); sys.path.insert(0, os.path.join(HERE, '..', 'a1'))
from c64art import *
import sprites
GEN = HERE + '/gen'; full = sprites.full
def draw(s): return np.array([[MC[c] for c in r] for r in s.split()])
MEDAL = """
.ww......ww.
.ggw....wgg.
.gggw..wggg.
..gggwwggg..
...gggggg...
....gkkg....
...kkkkkk...
..kwwggggk..
.kwwggggggk.
.kwggggggkk.
kwgg____ggkk
kwgg____ggkk
kggg____ggkk
kggg____ggkk
kggg____ggkk
.kggggggkkk.
.kkggggggkk.
..kkggggkk..
...kkkkkk...
............
............"""
# what is on them: a broken rock, a small winged dragon, a drop of grease
SIGN = ['kwkw kkwk wkkk kwkk kkkw', 'kkkk wkkw wwww kwwk kkkk', 'kkwk kwwk wwwk wwwk kwwk']
def medal(n):
    rows = MEDAL.split(); sign = SIGN[n].split(); i = 0; out = []
    for r in rows:
        if '____' in r: r = r.replace('____', sign[i]); i += 1
        out.append(r)
    return draw(' '.join(out))
# the small dragon, drawn for this ending: a big head, short legs, tiny wings
KID = {'KID_FRONT': """
...k....k...
...gk..kg...
...gggggg...
..gggggggg..
..gwwggwwg..
..gwkggwkg..
..gggggggg..
..gkwkkwkg..
...gggggg...
k...gwwg...k
gk.gwwwwg.kg
.gggwwwwggg.
...gwwwwg...
...gg..gg...
..kgg..ggk..""", 'KID_UP': """
...k....k...
...gk..kg...
k..gggggg..k
gkggggggggkg
gggwwggwwggg
.ggwkggwkgg.
..gggggggg..
..gkkkkkkg..
..ggkwwkgg..
...gggggg...
...gwwwwg...
...gwwwwg...
...gwwwwg...
..ggg..ggg..
..kk....kk..""", 'KID_RUN0': """
...k.k......
..gk.gk.....
..ggggggg...
.ggggggggg..
gwwggggggg..
gwkggggggg.k
gggggggggggg
wkwkkgggggg.
.gggggggg...
...wggggk.kk
..wwwgggggk.
..wwwggggg..
...wggggg...
..ggg..gggk.
.kk......kk.""", 'KID_RUN1': """
...k.k......
..gk.gk.....
..ggggggg...
.ggggggggg..
gwwggggggg..
gwkggggggg..
gggggggggg.k
wkkkkgggggkg
.wwwkgggggg.
...wggggg...
..wwwggggk..
..wwwgggggkk
...wgggggg..
....gggg....
....kkkk....""", 'KID_RUN2': """
............
...k.k......
..gk.gk.....
..ggggggg...
.ggggggggg..
gwwggggggg..
gwkggggggg..
ggggggggggkk
wkwkkgggggg.
.gggggggg...
...wggggk...
..wwwggggg..
..wwwgggggk.
...ggg.ggg..
..kkk...kkk."""}
def put(small, box_h=21, bottom=20):            # a small picture standing on row "bottom"
    b = np.zeros((21, 12), int); h, w = small.shape; x = (12 - w) // 2; b[bottom - h + 1:bottom + 1, x:x + w] = small; return b
def star(n):
    r = np.random.default_rng(70 + n); p = np.zeros((21, 24), int)
    for i in range(2 + (n < 2)): y, x = [(2, 4), (10, 17), (17, 9)][i][0] + r.integers(0, 3), [(2, 4), (10, 17), (17, 9)][i][1] + r.integers(-3, 4); p[y, x:x + 1 + (n > 1) + (n > 2)] = 1
    return hires(p)
def pictures():
    pics, pose = [bytes(64)], {'none': (0, 0)}
    def one(b):
        if b not in pics: pics.append(b)
        return pics.index(b)
    def two(name, p): q = (p[:, :12], p[:, 12:]) if p.shape[1] > 12 else (p,); n = [one(sprite(k)) for k in q]; pose[name] = tuple((n + [0])[:2])
    kinds = lambda q: np.vectorize(lambda c: {0: 0, 11: 1, 1: 3}.get(c, 2))(q[:, ::2]); turn = [kinds(q) for q in sheet('dragon-turn', 48, 21, 5)]; boom = [kinds(q) for q in sheet('explosion', 24, 21, 6)]
    for t in range(3): two(f'R{t}', full(t, 0)); two(f'R{t}o', full(t, 1)); two(f'L{t}', full(t, 0)[:, ::-1])
    for n in (1, 2, 3): two(f'T{n}', turn[n])
    for n, (w, h) in enumerate([(19, 15), (15, 12), (12, 9), (9, 7), (6, 5)]):
        for wing in (0, 1): two(f'R{"abcde"[n]}{wing}', scaled(full(2 * wing, 0)[:19], w, h, 24 if w > 12 else 12, 21))
    two('puff0', boom[1]); two('puff1', boom[3])
    front = turn[2][:20]; names = {}
    for k, d in KID.items(): d = draw(d); names[k] = one(sprite(np.vstack([np.zeros((21 - len(d), 12), int), d])))
    drop = drawings('small.txt')['GREASE']; names['DROP'] = one(sprite(drop))
    names['SPLASH0'] = one(sprite(draw('............ ' * 15 + '.....g...... ..g..g...... ...ggg.g.... ..gggggg.... .gwggggggg.. ..gggggggg..'))); names['SPLASH1'] = one(sprite(draw('............ ' * 13 + '..g......... .........g.. g....g...... ........g... ..g......... ............ .g..gg...g.. gggggggggg..')))
    for n in range(3): names[f'MEDAL{n}'] = one(sprite(medal(n)))
    for n in range(4): names[f'STAR{n}'] = one(star(n))
    return pics, pose, names
if __name__ == '__main__':
    p, pose, names = pictures(); print(len(p), 'sprites', names); b = b''.join(p); z = pack(b); open(GEN + '/sprites.lz', 'wb').write(z); print(len(b), '->', len(z))
    if len(sys.argv) > 1:
        im = np.zeros((((len(p) + 15) // 16) * 22, 16 * 25), int)
        for i, s in enumerate(p):
            q = np.unpackbits(np.frombuffer(s[:63], np.uint8)).reshape(21, 24); v = np.repeat(q[:, ::2] * 2 + q[:, 1::2], 2, 1); im[i // 16 * 22:i // 16 * 22 + 21, i % 16 * 25:i % 16 * 25 + 24] = np.array([0, 11, 5 if i < names['DROP'] else 7, 1])[v]
        Image.fromarray(PAL[im]).resize((im.shape[1] * 4, im.shape[0] * 4), 0).save(sys.argv[1])
