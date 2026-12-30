"""The badges of awards 3: flat areas in the C64's colours, drawn in fine dots, every double dot takes the colour that covers most of it. badge(k) -> 48 x 104 numbers of colours, the middle of the badge in the middle.
What the ideas in concepts/medals had as shades is an area with an edge here: that can be read on a phone, too."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)) + '/concepts/medals')
import numpy as np
from flat import S, X, Y, poly, heart, strip, nd
RIM = [(25.4 * np.sin(np.pi / 3 * i), -22.4 * np.cos(np.pi / 3 * i) - 2) for i in range(6)]      # the hexagon's corners, a little wider than high
# rim: light, middle, dark; what is in it
LOOK = [((15, 15, 12), 6), ((14, 14, 6), 0), ((7, 7, 8), 9)]
STAR = ['..X..', '..X..', '.XXX.', 'XXXXX', 'XXXXX', '.XXX.', '.XXX.', 'XX.XX', 'X...X']
def badge(k):
    p = np.zeros(X.shape, int); y = Y + 2; (light, middle, dark), up = LOOK[k]; d = nd.gaussian_filter(poly(RIM), S * .5); gy, gx = np.gradient(nd.gaussian_filter(d, S * .3)); sun = -(gx * .5 + gy * .87) * S
    put = lambda where, c: p.__setitem__(where, c)
    put(d < 0, middle); put((d < 0) & (sun > .35), light); put((d < 0) & (sun < -.2), dark); put(d < -4.2, 0); put(d < -5.6, up)
    if k == 0:                              # a boulder in two halves, they lean away from each other
        body = poly([(-4, -11), (4, -11), (9, -7), (10.5, -1), (9, 6), (4, 10), (-4, 10), (-9, 6), (-10.5, -1), (-9, -7)])
        for s in (-1, 1):
            a = s * .12; mx, my = X - s * 2.4, y; u, v = mx * np.cos(a) + my * np.sin(a), -mx * np.sin(a) + my * np.cos(a)
            i = np.clip(np.round((v + 24) * S).astype(int), 0, p.shape[0] - 1), np.clip(np.round((u + 52) * S).astype(int), 0, p.shape[1] - 1); b = body[i]; crack = 2.4 * (abs((v / 7 + 9.4) % 2 - 1) * 2 - 1); r = np.maximum(b, -s * (u - crack))
            put((r < 1.2) & (p == up), 0); put((abs(X) < 6) & (abs(y) < 12) & (p == up), 0); put(r < 0, 15); put((r < 0) & (u * .5 + v > 5), 12); put((r < 0) & (u * .6 + v < -5.5), 1)
    if k == 1:                              # a heart with a sticking plaster; one only: two would be a cross, and that is a protected sign
        h = heart(0, -1.6, 16.6); put(h < 1.6, 0); put(h < 0, 10); put((h < 0) & (X * .75 + y > 7.5), 2); put(np.hypot((X + 7) * .8, y + 8.2) < 1.9, 1)
        d, u, v = strip(0, -1.2, -.52, 10.2, 2.9); put(d < 1.0, 0); put(d < 0, 1); put((d < 0) & (abs(u) < 3.2), 15)
    if k == 2:                              # a drop of grease
        r = np.minimum(np.hypot(X, y - 3.6) - 10, poly([(0, -15.5), (3.4, -9), (9.2, .2), (0, 6), (-9.2, .2), (-3.4, -9)])); r = nd.gaussian_filter(r, S * .5)
        put(r < 1.6, 0); put(r < 0, 7); put((r < 0) & (np.hypot(X + 2.6, y - 1.2) > 10.4) & (X + y > 3), 8); put(np.hypot((X + 4.6) * 1.0, (y - 3) * .62) < 2.5, 1)
    q = p.reshape(48, S, 52, 2 * S).transpose(0, 2, 1, 3).reshape(48, 52, -1); small = np.array([[np.bincount(c, minlength=16).argmax() for c in r] for r in q])
    for x, top, c in ((-9, 37, 7), (-3, 39, 1), (3, 37, 7)):        # three stars over the lower corner, black around them
        for grow in (1, 0):
            for j, r in enumerate(STAR):
                for i, a in enumerate(r):
                    if a == 'X':
                        for dy in range(-grow, grow + 1):
                            for dx in range(-grow, grow + 1): 0 <= top + j + dy < 48 and small.__setitem__((top + j + dy, 26 + x + i + dx), 0 if grow else c)
    for cy in range(0, 48, 8):              # three colours beside black in a cell; what is too much takes a relative's
        for cx in range(0, 52, 4):          # (52 double dots: cell edges are at multiples of 4 from the middle, 26 - 24 = 2)
            c = small[cy:cy + 8, max(0, cx - 2):cx + 2]; many = np.bincount(c.ravel(), minlength=16); many[0] = 0; use = np.argsort(-many)[:3]
            for o in np.nonzero(many)[0]:
                if o not in use: near = {12: (15, 6, 11), 15: (12, 1), 1: (15, 10, 7), 8: (9, 7), 9: (8, 0), 6: (0,), 14: (6,), 10: (2, 1), 2: (10,), 7: (8, 1)}[int(o)]; print('badge', k, 'cell', cy // 8, cx // 4, 'loses', int(o), many[o]); c[c == o] = next((n for n in near if n == 0 or n in use), int(use[0]))
    return np.repeat(small, 2, 1)
