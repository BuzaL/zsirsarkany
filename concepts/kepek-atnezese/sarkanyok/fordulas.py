#!/usr/bin/env python3
"""The three dragons all round: side (rajzol.py), half-turned, front, half-turned to the other side, sad (three steps of the wings), each with its own head.
all_of('A') -> {'TAIL0' ... 'HEAD1', 'HALF', 'FRONT', 'BACKHALF', 'SAD0' ... 'SAD2'}: rows of dots, 24 wide (tails and heads 12).
    fordulas.py       writes A/ B/ C/: ship.txt, dragon-turn.png, sad.txt, as gfx/ wants them"""
import os; import numpy as np; from PIL import Image
import rajzol as z
from rajzol import Art, bones, put, HERE
def half(rows): a = np.zeros((21, 24), int); return put(a, 0, 0, rows)
def both(a): a = np.asarray(a)[:, :12]; return np.hstack([a, a[:, ::-1]])
def front(w, rows, dy=0, tear=None):                                          # the left half: the wing (behind), the head; '_' = nothing there
    a = w.copy(); r = rows.strip('\n').split('\n')
    for y, l in enumerate(r):
        for x, c in enumerate(l):
            if c != '.' and y + dy < 21: a[y + dy, x] = 0 if c == '_' else z.N[c]
    a = both(a)
    if tear: a[tear, 6] = a[tear, 17] = 3
    return a
def w_bone(root, tips): a = Art(); bones(a, root, tips); return a.dots()
# ---- A: big round eyes with a dark rim, horns that sweep back, a wide grin -----------------------------------------------
A_HALF = """
.........ww......w......
..........www...ww......
...........www..www.....
..........kwwggkwwg.....
.k...k....ggggggggggg...
.gkkggk...ggkwwkggwwg...
g.ggkkgk..gkwwwwggwwwg..
gggggkggk.gkwwkkggwkkg..
ggggggkkkggkwwkkggwkkgg.
.ggggggkkggkwwwwggwwwgg.
.ggkkkkkkgggkwwkgggwwggg
.g..ggggggggggggggggkgkg
.g..gggggggkkkkkkkkkkkkk
.ggggggggg.gwkwkwkwkwkwk
..gggggggg.gggggggggggg.
..gggggggww.kgwwwwwwwg..
...ggggwwkww.kkkkkkkk...
.....ggwwkwww...........
...ggg.wwkww............
...gg...wkw.............
"""
A_FACE = """
.....w......
.....ww.....
.....www....
......kwwggg
.....ggggggg
.....gkwwkgg
.....kwwwwgg
.....kwkkwgg
.....kwkkwgg
.....kwwwwgg
.....gkwwkgg
....ggggggkg
....gkkkkkkk
....ggwkwkwk
....gggggggg
.....gwwwwww
......kkkkkk
.......gwwkw
.......gwwkw
.......gwwkw
"""
A_SAD = """
.....w......
.....ww.....
.....www....
......kwwggg
.....ggggkgg
.....ggkkggg
.....gkkkkgg
.....kwwwwgg
.....kwkkwgg
.....kwkkwgg
.....ggwwggg
....gggggggg
....ggggggkg
....gggggkkk
....gggkkggg
.....gkggggg
.....gkwwwww
......kwwwww
.......kkkkk
"""
# ---- C: small head, sleepy lid, thin horns, wings with white bones --------------------------------------------------------
C_HALF = """
........................
........................
.....w.....ww...w.......
....gw......www.ww......
.w..ggw......wwggww.....
.gw.ggw....kgggggggg....
.ggwgggw...ggkkkkgkkk...
.gggwggg..kggkwwkggwwg..
gggggwggw.ggggwwkggwwkg.
ggggggwwg.ggggggggggggg.
.ggggggwww.ggggggggggkgk
.gggggggwgkggkkkkkkkkkkk
..g.gggggkkggwkwkwkwkwkw
..ggggggkkggggggggggggg.
...gggkkggwggkgwwwwwwg..
...gggggggggg.kkkkkkk...
....ggggggggw...........
.....gggggwww...........
......gggwww............
.....ggg.w..............
......g.................
"""
C_FACE = """
............
............
......w.....
......ww....
......kww...
.......kwwgg
......gggggg
......gkkkkg
......gkwwkg
......ggwwkg
......gggggg
......ggggkg
......kkkkkk
......gwkwkw
......gggggg
.......gwwww
.......kkkkk
........ggww
........gwww
.........gww
"""
C_SAD = """
............
............
......w.....
......ww....
......kww...
.......kwwgg
......ggggkg
......ggkkgg
......kkkkkk
......gkwwkg
......ggwwkg
......gggggg
......ggggkg
......ggggkk
......ggkkgg
......gkgggg
.......kwwww
.......kgwww
........kkkk
"""
# ---- B: brows, small eyes, a long snout that comes towards us, two fangs, spikes ------------------------------------------
B_HALF = """
........................
.........ww......w......
..........www...ww......
.....k.....wwwggwwg.....
.....gg....kwwggkwwg....
.k...ggk..ggkkgggkkkg...
..gkgggk.wgggkkkggkkkg..
..ggkkgg.gggkwwkggwwkg..
..ggggkgkwgggwwkggwwkgg.
..gggggkkgggggggggggggg.
..ggggggkkgggggggggggkgk
.kkkkkkkkkgkkkkkkkkkkkkk
.....ggggggkgwkkwkkkwkkw
....ggggggg.ggwggggggwgg
...gggggggg.ggggggggggg.
...ggggggggw.kgwwwwwwg..
.gggggwwwwww..kkkkkkk...
.ggg..wwwww.............
.gg.....................
"""
B_FACE = """
............
....w.......
....ww......
....kww..g..
.....kwwgggw
.....gkkgggg
.....ggkkkgg
.....gkwwkgg
.....ggwwkgg
.....ggggggg
......ggggkg
.....kkkkkkk
.....gkwkkwk
.....ggwgggg
......gggggg
......gwwwww
.......kkkkk
........gwww
........gwww
.........ggw
"""
B_SAD = """
............
....w.......
....ww......
....kww..g..
.....kwwggkw
.....ggggkgg
.....ggkkggg
.....gkkkkkg
.....gkwwkgg
.....ggwwkgg
.....ggggggg
......ggggkg
......gggkkk
.....ggkkggg
.....gkwgggg
.....kgwgggg
......kwwwww
.......kkkkk
"""
def w_hand(top, rows): return put(np.zeros((21, 12), int), 0, top, rows)
WINGS = {'A': (w_hand, (3, """
.gg...
gggg..
ggkggg
gggkgg
gkggkg
g.gkgg
..g.gg
....g.
"""), [(0, """
..g...
.gg...
.ggg..
ggkgg.
ggkggg
gggkgg
g.gkgg
..ggkg
...ggg
....gg
"""), (3, """
.gg...
gggg..
ggkggg
gggkgg
gkggkg
g.gkgg
..g.gg
....g.
"""), (8, """
...ggg
.ggggg
ggkggg
ggkggg
gkggkg
gkg.gg
g.g..g
g.g...
g.....
""")]),
         'C': (w_bone, [((11, 14), (13, 10)), [(2.5, 1.5), (0, 7), (2, 15)]], [[((11, 14), (13, 10)), [(6, .2), (0, 3), (1, 12)]], [((11, 14), (13, 10)), [(2.5, 1.5), (0, 7), (2, 15)]], [((11, 15), (13, 11)), [(1, 7), (0, 14), (4, 20)]]]),
         'B': (w_hand, (2, """
k.....
gk....
ggk...
gggkk.
gkgggk
ggkggg
g.gkgg
g..gkg
....gg
....g.
"""), [(0, """
.k....
.gk...
.ggk..
gggk..
gkggk.
ggkggk
g.gkgg
..ggkg
...ggg
....gg
"""), (2, """
k.....
gk....
ggk...
gggkk.
gkgggk
ggkggg
g.gkgg
g..gkg
....gg
....g.
"""), (8, """
...kkk
.kkggg
kggggg
ggkggg
gkggkg
gkg.gg
g.g..g
k.g...
..k...
""")])}
HALF = {'A': A_HALF, 'B': B_HALF, 'C': C_HALF}; FACE = {'A': A_FACE, 'B': B_FACE, 'C': C_FACE}; SAD = {'A': A_SAD, 'B': B_SAD, 'C': C_SAD}; TEARS = {'A': (11, 13, 16), 'B': (10, 12, 15), 'C': (11, 13, 16)}
SMALL = {'B': [('HEAD0', 11, 2, 'g'), ('HALF', 17, 11, 'w'), ('HEAD0', 16, 0, '.'), ('HEAD0', 11, 11, 'k'), ('HEAD1', 9, 7, 'g')], 'C': [('HALF', 2, 11, '.'), ('TAIL2', 6, 1, '.'), ('HALF', 14, 10, 'g'), ('SAD1', 13, 6, 'g')]}
def all_of(n):
    f = getattr(z, n); s = [f(w, 0) for w in range(3)]; o = {f'TAIL{w}': s[w][:, :12] for w in range(3)}; o['HEAD0'] = s[0][:, 12:]; o['HEAD1'] = f(1, 1)[:, 12:]
    make, level, sad = WINGS[n]; h = half(HALF[n]); h[:, :8] = s[1][:, :8]; o['HALF'] = h                    # the body stays as it is, only the head turns (and it packs better)
    o['FRONT'] = front(make(*level), FACE[n]); o['BACKHALF'] = o['HALF'][:, ::-1]
    for k in range(3): o[f'SAD{k}'] = front(make(*sad[k]), SAD[n], k == 2, TEARS[n][k])
    for k, y, x, c in SMALL.get(n, ()): o[k][y, x] = z.N[c]                      # single dots that nobody misses and that cost two bytes and more each
    o['BACKHALF'] = o['HALF'][:, ::-1]
    for k in range(3): o[f'SAD{k}'][:, 12:] = o[f'SAD{k}'][:, 11::-1]
    return o
def write(n):
    o = all_of(n); d = f'{HERE}/{n}'; os.makedirs(d, exist_ok=True); line = lambda r: ''.join('.kgw'[v] for v in r); head = lambda f: open(f'{HERE}/../../../gfx/{f}').read().split('@')[0]
    open(d + '/ship.txt', 'w').write(head('ship.txt') + ''.join('@' + k + '\n' + '\n'.join(map(line, o[k])) + '\n' for k in ('TAIL0', 'TAIL1', 'TAIL2', 'HEAD0', 'HEAD1')))
    open(d + '/sad.txt', 'w').write(head('sad.txt') + ''.join('@' + k + '\n' + '\n'.join(map(line, o[k])) + '\n' for k in ('SAD0', 'SAD1', 'SAD2')))
    im = Image.open(HERE + '/../uj/dragon-turn.png').convert('RGB'); col = [(0, 0, 0), (71, 71, 71), (65, 185, 54), (255, 255, 255)]; side = np.hstack([o['TAIL1'], o['HEAD0']])
    for i, a in enumerate((side, o['HALF'], o['FRONT'], o['BACKHALF'], side[:, ::-1])):
        for y in range(21):
            for x in range(48): im.putpixel((1 + i * 49 + x, 1 + y), col[a[y, x // 2]])
    im.save(d + '/dragon-turn.png')
if __name__ == '__main__':
    for n in 'ABC': write(n)
