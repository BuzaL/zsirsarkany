#!/usr/bin/env python3
"""The two small dragons beside the star, drawn for the dots of the chip (two pixels wide): the dragon of the game as a child, big head, one big eye seen from
the side, small wing, light belly, and a black line around everything, so that sand, night and firelight behind them do not eat their edges. (Before, they were
the dragon of the opening picture calculated in 25 x 48 dots: too few for a head that is turned towards us.)     kids.py OUT.png shows them"""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', '..', 'common'))
from c64art import *
from PIL import ImageDraw
S, W, H = 8, 56, 50                     # finer grid for the shapes; pixels of the C64
INK = {'k': 0, 'w': 1, 'y': 7, 'o': 8, 'b': 15, 'c': 12, 's': 11}; COAT = {'red': dict(INK, g=10, d=2), 'green': dict(INK, g=5, d=11)}
PLACE = {'red': (88, 136), 'green': (176, 136)}         # upper left corner in the picture, whole cells from the left; the green one looks to the left
def mask(*shapes):
    im = Image.new('L', (W * S, H * S), 0); d = ImageDraw.Draw(im); [f(d) for f in shapes]; return np.asarray(im).reshape(H, S, W // 2, 2 * S).mean((1, 3)) > 127
def egg(x, y, rx, ry): return lambda d: d.ellipse([(x - rx) * S, (y - ry) * S, (x + rx) * S, (y + ry) * S], fill=255)
def poly(*p): return lambda d: d.polygon([(x * S, y * S) for x, y in p], fill=255)
def line(w, *p):
    def f(d): d.line([(x * S, y * S) for x, y in p], fill=255, width=int(w * S), joint='curve'); [d.ellipse([(x - w / 2) * S, (y - w / 2) * S, (x + w / 2) * S, (y + w / 2) * S], fill=255) for x, y in p]
    return f
def around(m): o = np.pad(m, 1); return (o[:-2, 1:-1] | o[2:, 1:-1] | o[1:-1, :-2] | o[1:-1, 2:]) & ~m
def kid(shut=False):
    """50 x 28 letters: '.' what is behind, g coat, d its dark side, w white, b and c belly, y and o wing, k black, s shadow on the sand"""
    a = np.full((H, W // 2), '.')
    def part(c, *shapes): m = mask(*shapes); a[around(m)] = 'k'; a[m] = c; return m
    a[mask(egg(27, 48, 25, 2.2))] = 's'
    part('g', line(5, (22, 45), (14, 46.5), (8, 44), (6, 38)), poly((6, 31), (0, 39), (12, 39)))
    part('y', poly((22, 36), (17, 20), (13, 25), (9, 21), (8, 27), (2, 28), (8, 34), (8, 37), (19, 40)))
    a[mask(line(2, (19, 37), (14, 28)), line(1.8, (18, 38), (10, 33)))] = 'o'
    body = part('g', egg(27, 37, 11.5, 11), egg(25, 42, 12, 7)); a[body & ~mask(egg(30, 36, 12, 12))] = 'd'
    belly = mask(egg(34, 39, 6.5, 9)) & body; a[belly] = 'b'; a[belly & ~mask(egg(35, 37, 6, 9))] = 'c'; part('g', egg(36, 47, 8, 2.6))
    part('w', poly((24, 12), (13, 2), (18, 2), (30, 7))); part('w', poly((31, 8), (28, 0), (32, 1), (39, 7)))
    head = part('g', egg(32, 18, 14, 12), egg(43, 23, 11, 7)); a[head & ~mask(egg(34, 16, 15, 12.5)) & ~mask(egg(44, 20, 14, 8))] = 'd'
    eye = mask(egg(33, 16.5, 5.6, 6)); lid = mask(poly((24, 0), (44, 0), (44, 14.4), (24, 10.4))); a[around(eye) | eye] = 'k'; a[eye & ~lid] = 'w'; a[13:20, 16:19] = 'k'; a[15:17, 17] = 'w'; a[14:22, 19] = 'g'
    brow = mask(line(2, (25.6, 10.8), (39, 13.6))); a[(eye | around(eye)) & lid & ~brow] = 'g'; a[brow] = 'g' if shut else 'k'          # the lid cuts the eye at a slant: up to something
    if shut: a[eye | around(eye)] = 'g'; a[mask(line(1.8, (27, 17), (30, 19.4), (34, 20.4), (38, 19)))] = 'k'
    a[mask(line(1.3, (30, 24), (32.5, 25.4), (37, 26.5), (44, 26.6), (53, 24)))] = 'k'; a[27:29, [20, 22, 24]] = 'w'; a[20, 25] = 'k'; part('g', line(4, (30, 37), (39, 35)))
    for y, x in {(y // 8, x // 4) for y, x in np.argwhere(eye)}: q = a[y * 8:y * 8 + 8, x * 4:x * 4 + 4]; q[q == '.'] = 'k'     # (the cells of the eye are the same whatever is behind it: it blinks)
    return a
EYES = slice(8, 24), slice(12, 20)      # the cells of the eye: always the same bytes, because it blinks
SOFT = 16                               # the outline where it lies on somebody else: + the colour of the coat's dark side, if the cell has it, else black (place.py)
def over(full, soft=False, **how):
    """puts both into a picture (200 x 160 colours) -> the picture, where they are"""
    full = full.copy(); there = np.zeros(full.shape, bool)
    for who, (x, y) in PLACE.items():
        a = kid(**how); a = a if who == 'red' else a[:, ::-1]; m = a != '.'; s = np.s_[y:y + H, x // 2:x // 2 + W // 2]; edge = around(~m) & (a == 'k') & (soft and full[s] > 0); edge[EYES[0], EYES[1] if who == 'red' else slice(W // 2 - EYES[1].stop, W // 2 - EYES[1].start)] = False; full[s] = np.where(edge, SOFT + COAT[who]['d'], np.where(m, np.vectorize(lambda c: COAT[who].get(c, 0))(a), full[s])); there[s] |= m
    return full, there
if __name__ == '__main__':
    f = [over(np.full((200, 160), 4), shut=s)[0][130:190, 40:120] for s in (False, True)]; Image.fromarray(PAL[np.hstack(f).repeat(2, 1)]).resize((160 * 2 * 5, 60 * 5), 0).save(sys.argv[1])
