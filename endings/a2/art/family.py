#!/usr/bin/env python3
"""The family beside the star, drawn for the dots of the chip (two pixels wide): the dragon of the game, the children with a big head, one big eye seen from
the side, small wing, light belly, and a black line around everything, so that sand, night and firelight behind them do not eat their edges. (Before, they were
the dragon of the opening picture calculated in 25 x 48 dots: too few for a head that is turned towards us.)     family.py OUT.png shows them"""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', '..', 'common'))
from c64art import *
from PIL import ImageDraw
S, W, H = 8, 56, 50                     # finer grid for the shapes; pixels of the C64: a small one
BW, BH = 120, 112                       # a big one
INK = {'k': 0, 'w': 1, 'y': 7, 'o': 8, 'b': 15, 'c': 12, 's': 11}; COAT = {'red': dict(INK, g=10, d=2, h=7), 'green': dict(INK, g=5, d=11, h=7)}
PLACE = {'red': (88, 136), 'green': (176, 136)}         # upper left corner in the picture, whole cells from the left; the green one looks to the left
def mask(*shapes, size=(W, H)):
    w, h = size; im = Image.new('L', (w * S, h * S), 0); d = ImageDraw.Draw(im); [f(d) for f in shapes]; return np.asarray(im).reshape(h, S, w // 2, 2 * S).mean((1, 3)) > 127
def egg(x, y, rx, ry): return lambda d: d.ellipse([(x - rx) * S, (y - ry) * S, (x + rx) * S, (y + ry) * S], fill=255)
def poly(*p): return lambda d: d.polygon([(x * S, y * S) for x, y in p], fill=255)
def line(w, *p):
    def f(d): d.line([(x * S, y * S) for x, y in p], fill=255, width=int(w * S), joint='curve'); [d.ellipse([(x - w / 2) * S, (y - w / 2) * S, (x + w / 2) * S, (y + w / 2) * S], fill=255) for x, y in p]
    return f
def around(m): o = np.pad(m, 1); return (o[:-2, 1:-1] | o[2:, 1:-1] | o[1:-1, :-2] | o[1:-1, 2:]) & ~m
def kid(shut=False):
    """50 x 28 letters: '.' what is behind, g coat, d its dark side, w white, b and c belly, y and o wing, h the light of the fire, k black, s shadow on the sand"""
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
def big(shut=False, low=False):
    """a parent, 112 x 60 letters, as the small one; its wing has bones, its belly plates; low: held low, so that the black hole behind it can be seen"""
    a = np.full((BH, BW // 2), '.'); m_ = lambda *q: mask(*q, size=(BW, BH))
    def part(c, *shapes): m = m_(*shapes); a[around(m)] = 'k'; a[m] = c; return m
    a[m_(egg(46, 107, 42, 2.4))] = 's'
    part('g', line(8, (34, 100), (20, 102), (11, 97), (8, 88), (8, 82)), poly((9, 62), (0, 82), (18, 82)))
    tips = [(32, 38), (19, 36), (6, 44), (5, 57), (12, 66)] if low else [(32, 14), (17, 16), (4, 28), (4, 44), (10, 56)]; root = (46, 64); q = lambda t, k: (root[0] + (t[0] - root[0]) * k, root[1] + (t[1] - root[1]) * k)
    part('y', poly(root, *[p for i, t in enumerate(tips) for p in ([t, q(((t[0] + tips[i + 1][0]) / 2, (t[1] + tips[i + 1][1]) / 2), .84)] if i < 4 else [t])], (40, 72)))
    a[m_(*[line(2.2, q(t, .1), q(t, .94)) for t in tips]) & (a == 'y')] = 'o'
    body = part('g', egg(48, 82, 27, 24), egg(44, 94, 26, 13), poly((40, 66), (52, 58), (62, 40), (88, 46), (84, 58), (80, 78))); a[body & ~m_(egg(55, 78, 28, 26), poly((40, 66), (55, 58), (66, 40), (90, 46), (86, 60), (80, 80)))] = 'd'
    belly = m_(egg(66, 82, 15, 23), poly((70, 62), (76, 50), (90, 50), (90, 64), (80, 74))) & body; a[belly] = 'b'; a[belly & ~m_(egg(70, 80, 14, 23), poly((74, 62), (79, 50), (90, 50), (90, 64), (80, 74)))] = 'c'
    for y in (58, 66, 74, 82, 90, 98): a[m_(line(1.2, (48, y), (62, y + 2), (82, y))) & belly] = 'c'
    part('g', egg(62, 104, 17, 5.4)); a[105:108, [31, 34]] = 'w'; a[104:107, 37] = 'w'
    part('w', poly((66, 24), (49, 8), (56, 8), (76, 17))); part('w', poly((78, 18), (72, 4), (78, 5), (90, 17)))
    head = part('g', egg(78, 34, 20, 17), egg(93, 42, 15, 10.5)); a[head & ~m_(egg(81, 31, 21, 17.5)) & ~m_(egg(95, 38, 17, 11))] = 'd'
    eye = m_(egg(79, 32.5, 7.6, 8.6)); eye[:, :36] = False; lid = m_(poly((60, 0), (100, 0), (100, 28.4), (60, 24))); a[eye | around(eye)] = 'k'; a[eye & ~lid] = 'w'; a[27:39, 40:43] = 'k'; a[29:32, 41] = 'w'; front = (eye | around(eye)) & (np.arange(BW // 2) >= 43); a[front] = 'g'
    brow = m_(line(2.2, (68, 25), (90, 27.6))); a[(eye | around(eye)) & lid & ~brow] = 'g'; a[brow] = 'k'
    if shut: a[eye | around(eye) | brow] = 'g'; a[m_(line(2, (71, 33), (75, 36), (81, 37.4), (87, 35)))] = 'k'
    jaw = m_(poly((72, 44), (78, 48), (92, 48.5), (107, 45), (104, 51), (92, 53), (80, 52))) & head; a[jaw] = 'w'; a[m_(line(1.6, (70, 42), (75, 46), (82, 48), (94, 48.4), (107, 45)))] = 'k'
    a[49:53, [41, 44, 47, 50]] = 'k'; a[36:38, 50] = 'k'; a[35, 51] = 'k'
    part('g', line(8, (60, 70), (78, 76), (100, 72)))
    lit = lambda m: m & (a == 'g') & ~np.pad(m, ((0, 0), (0, 1)))[:, 1:]; a[lit(head) & (np.arange(BH)[:, None] < 43)] = 'h'; a[belly & (a == 'b') & ~np.pad(belly, ((0, 0), (0, 1)))[:, 1:] & (np.arange(BH)[:, None] > 56)] = 'w'; return a      # the side of the fire
EYES = slice(8, 24), slice(12, 20)      # the cells of the eye: always the same bytes, because it blinks
SOFT = 16                               # the outline where it lies on somebody else: + the colour of the coat's dark side, if the cell has it, else black (place.py)
def lay(full, a, who, x, y, soft=False, keep=None):
    a = a if (who == 'red') == (a.shape[0] == H) else a[:, ::-1]; h, w = a.shape; m = a != '.'; s = np.s_[y:y + h, x // 2:x // 2 + w]; edge = around(~m) & (a == 'k') & (soft and full[s] > 0)
    if keep: edge[keep[0], keep[1] if who == 'red' else slice(w - keep[1].stop, w - keep[1].start)] = False
    full[s] = np.where(edge, SOFT + COAT[who]['d'], np.where(m, np.vectorize(lambda c: COAT[who].get(c, 0))(a), full[s])); there = np.zeros(full.shape, bool); there[s] = m; return there
def over(full, parents=False, shut=False):
    """puts them into a picture (200 x 160 colours) -> the picture, where they are"""
    full = full.copy(); there = np.zeros(full.shape, bool)
    if parents: there |= lay(full, big(shut), 'green', 4, 72) | lay(full, big(shut, low=True), 'red', 196, 72)
    for who, (x, y) in PLACE.items(): there |= lay(full, kid(shut), who, x, y, parents, EYES)
    return full, there
if __name__ == '__main__':
    f = [over(np.full((200, 160), 4), parents=True, shut=s)[0][64:194] for s in (False, True)]; Image.fromarray(PAL[np.hstack(f).repeat(2, 1) % SOFT]).resize((320 * 2 * 3, 130 * 3), 0).save(sys.argv[1])
