#!/usr/bin/env python3
"""The picture part of A2: the first picture (seen from space), the second one (where they land), the sky between them, and what the story must know
about the place. Its other half is place.s. For another place write these two files anew; a2.s, story2.py and sprites2.py stay as they are. Both pictures are
320 x 128 dots, rows 9-24 of the screen, multicolour, "empty" is the sky's colour. In the two rows of the last line (LAST_ROW, LAST_ROW + 1) the dots
have the numbers 0-2 only: 1 is the letters' shadow, 3 the letters themselves; the colours of 3 are LETTERS.
place.py out.png shows them."""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'common'))
from planet import *
GEN = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen'); out = lambda n, b: open(f'{GEN}/{n}', 'wb').write(bytes(b))
ROWS, FIRST = 16, 123                   # rows of the picture, raster line of its first one when it is in place
W, H = 320, ROWS * 8; lin = linear(PAL)
# ---- what story2.py and a2.s ask for ----
PLANET = (238, 187)                     # where they fly to in the first picture (sprite coordinates)
GROUND = 192                            # a sprite's line for somebody who stands
LANDS = (104, 46)                       # where the two dragons stand, from the left
KID_WAY = (266, 178, 56)                # the small one comes running from there to there; for so many pictures its way goes down, a line in eight
RAIN_GROUND = (193, 196, 191)           # where drops of grease hit the ground: a line for each of the three columns ...
RAIN_LEFT = (30, 150, 0)                # ... which are 80 dots wide and begin here (the third one at 256)
LAST_ROW, LETTERS = 22, (7, 10)
SKY_END = 4                             # so many lines below the horizon the sky's colours end
def mix(stops):
    xs = [s[0] for s in stops]; cs = np.array([lin[s[1]] if np.isscalar(s[1]) else s[1] for s in stops]); return lambda k: np.stack([np.interp(k, xs, cs[:, i]) for i in range(3)], -1)
# ---- the home planet: yellow with a purple cap and a pink and yellow ring, as in the game ----
def home():
    belts = mix([(-1, 4), (-.75, 4), (-.55, 10), (-.3, 8), (-.1, 7), (.05, 1), (.2, 7), (.4, 7), (.58, 10), (.72, 4), (1, 4)]); rg = mix([(0, 2), (.15, 10), (.35, 10), (.5, 7), (.62, 7), (.8, 10), (1, 2)])
    img, cov = planet(W, H, 214, 64, 49, 1.36, 2.35, .30, .32, (-.75, .35, .55), lambda h, n: belts(h), rg, lin[0], lin[0], seed=8)
    return img, cov
# ---- the sky: one colour per line, from the dark of space down to the horizon; the last lines are those of the finished picture ----
HORIZON = 178
def sky():
    stops = [(0, 0), (292, 6), (336, 4), (376, 2), (410, 8), (436, 7)]; n = 456; top = n - HORIZON - 4   # top: table index of raster line 0 in the finished picture
    order = [.8, .8, .8, .36, .5, .06, .64, .2]        # when each line of a row takes the next colour; the line of fetching and the two after it are alike
    c = np.zeros(n, int)
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        l = 40 if cb == 6 else 28; s = b - l // 2; c[s:] = cb
        for i in range(l): c[s + i] = cb if order[(s + i - top - 51) % 8] < (i + .5) / l else ca
    for l in range(51 - 280 // 8 * 8, HORIZON, 8):
        if top + l >= 0: c[top + l + 1] = c[top + l + 2] = c[top + l]
    return c, top
# ---- the landing place ----
def place():
    y, x = np.mgrid[0:H * 2, 0:W * 2]; x = (x + .5) / 2; y = (y + .5) / 2; im = np.zeros((H * 2, W * 2, 3)); cov = np.zeros((H * 2, W * 2), bool)
    hz = HORIZON - FIRST
    def put(m, c): im[m] = (c[m] if np.ndim(c) == 3 else c); cov[m] = True
    rnd = np.random.default_rng(3)
    # the planet's own ring, high over the horizon
    dx, dy = x - 250, (y - 118) / .60; q = np.hypot(dx, dy); a = np.arctan2(-dy, -dx); lit = np.clip(.35 + .65 * (x / 320), 0, 1)
    for r0, r1, c in ((150, 158, 10), (161, 164, 15), (167, 177, 1), (180, 183, 10)):
        m = (q > r0) & (q < r1) & (y < hz + 4); f = (np.floor(x) + np.floor(y)) % 2 == 0
        put(m & ((x > 110) | f), lin[c] * (.55 + .45 * lit)[..., None])
    # sun: half below the horizon
    sx, sr = 126, 27; d = np.hypot(x - sx, y - hz - 3); k = np.clip(d / sr, 0, 1)
    put(d < sr, mix([(0, 1), (.62, 1), (.86, 7), (1, 7)])(k))
    # far hills
    h1 = hz + 2 - 9 * np.exp(-((x - 30) / 34) ** 2) - 6 * np.exp(-((x - 200) / 30) ** 2) - 14 * np.exp(-((x - 300) / 46) ** 2) + 1.2 * np.sin(x / 9)
    glow = np.exp(-((x - sx) / 60) ** 2); m = y > h1
    put(m, (lin[4] * .55 + lin[2] * .3) * (1 - glow[..., None] * .5) + lin[8] * glow[..., None] * .7 * np.exp(-(y - h1) / 5)[..., None])
    # a lake that mirrors the sun
    h2 = hz + 13 + 2 * np.sin(x / 40 + 1); shore = hz + 7 + .8 * np.sin(x / 17); m = (y > shore) & (y < h2 + 14)
    wave = noise(x / 14, y * .9, x * 0 + 1, 4); path = np.exp(-((x - sx - wave * 7) / (13 + (y - shore) * 1.6)) ** 2)
    put(m, lin[6] * .55 + lin[4] * .25 + lin[8] * (.30 * np.exp(-((x - sx) / 80) ** 2))[..., None] + (lin[7] * 1.0) * (path * (.55 + .8 * (wave > -.05)))[..., None])
    # the meadow we stand on
    g = hz + 27 - 9 * np.exp(-((x - 262) / 60) ** 2) + 3 * np.sin(x / 47 + 2.2) + 1.0 * np.sin(x / 11); m = y > g; dep = np.clip((y - g) / 48, 0, 1)
    tuft = noise(x / 3.2, y / 5., x * 0 + 3, 9) * .5 + noise(x / 9., y / 3., x * 0 + 5, 2) * .5
    base = mix([(0, 8), (.05, 5), (.22, 5), (.50, 9), (.82, 0), (1, 0)])(np.clip(dep + tuft * .16, 0, 1)); rim = np.exp(-(y - g) / 1.6)[..., None]
    put(m, base * (.62 + .38 * np.exp(-((x - sx) / 150) ** 2))[..., None] + lin[7] * rim * .8)
    # ... with a path to the door
    px = 252 - 128 * np.clip((y - g - 3) / 46, 0, 1) ** .8 + 5 * np.sin(y / 7); wd = 5 + 13 * dep; m = (y > g + 3) & (np.abs(x - px) < wd); put(m, mix([(0, 8), (.5, 8), (.75, 9), (1, 0)])(np.clip(dep + tuft * .12, 0, 1)))
    # the hut: clay wall, thatched dome, chimney, lamp light
    cx, by = 262, hz + 27; wall = (np.abs(x - cx) < 23 - (by + 2 - y) * .10) & (y > by - 17) & (y < by + 2); sh = np.clip(.95 - (x - cx + 24) / 60, .15, 1)[..., None]; put(wall, mix([(0, 9), (1, 8)])(np.clip(sh[..., 0] + tuft * .15, 0, 1)) + lin[10] * .25 * sh)
    ch = (x > cx + 9) & (x < cx + 17) & (y > by - 53) & (y < by - 30); put(ch, lin[11] * .9 + lin[8] * .5 * sh); put((x > cx + 7) & (x < cx + 19) & (y > by - 55) & (y < by - 51), lin[12] * (.4 + sh))
    u = (x - cx) / 33; v = (by - 13 - y) / 32; dome = (v > 0) & (u * u + v ** 1.5 < 1); straw = noise(u * 16 + v * 3 * np.sign(u), v * 3 + 2, u * 0 + 2, 6); edge = u * u + np.maximum(v, 0) ** 1.5
    put(dome, mix([(0, 0), (.25, 9), (.55, 8), (.85, 7), (1, 7)])(np.clip(.62 - u * .55 + straw * .30 - (v < .10) * .35, 0, 1)))
    door = (np.abs(x - cx + 8) < 7) & (y > by - 14) & (y < by + 2) & ~((y < by - 9) & (np.abs(x - cx + 8) > 7 - (by - 9 - y) * -.0 - np.maximum(0, (by - 9 - y)) * .9)); put(door, mix([(0, 1), (.5, 7), (1, 8)])(np.clip(np.hypot(x - cx + 8, (y - by + 6) * .8) / 9, 0, 1)))
    win = (np.abs(x - cx - 11) < 4.2) & (np.abs(y - by + 8) < 3.6); put(win, lin[7] * 1.0); put(win & ((np.abs(x - cx - 11) < .9) | (np.abs(y - by + 8) < .6)), lin[9] * .6)
    # a barrel of grease beside it
    bx, bb = 216, hz + 37; m = (np.abs(x - bx) < 9 - ((y - bb + 9) / 9) ** 2 * 2) & (np.abs(y - bb + 9) < 10); put(m, mix([(0, 9), (.4, 8), (1, 8)])(np.clip(1 - (x - bx + 9) / 20, 0, 1))); put(m & (np.abs(np.abs(y - bb + 9) - 6) < 1), lin[11] * 1.0); put((((x - bx) / 7.5) ** 2 + ((y - bb + 18.5) / 2.6) ** 2 < 1), lin[7] * 1.0); put((((x - bx + 2) / 3) ** 2 + ((y - bb + 18.8) / 1) ** 2 < 1), lin[1] * 1.0)
    s = lambda a: a.reshape(H, 2, W, 2, -1).mean((1, 3)); return s(im) / np.maximum(s(cov[..., None].astype(float)), .01), s(cov[..., None].astype(float))[..., 0]
def show(d, c, sky_of):
    full = np.zeros(d.shape, int)
    for y in range(H):
        for x in range(W // 2): full[y, x] = sky_of(y) if d[y, x] == 0 else c[y // 8, x // 4, d[y, x] - 1]
    return PAL[np.repeat(full, 2, 1)]
def tidy(d, c, start):                  # a colour stays at the place where the field before had it: packs better
    d = d.copy(); c = c.copy(); before = list(start)
    for y in range(ROWS):
        for x in range(40):
            s = np.s_[y * 8:y * 8 + 8, x * 4:x * 4 + 4]; have = [int(c[y, x, i]) if (d[s] == i + 1).any() else None for i in range(3)]; new = [None] * 3; way = {0: 0}
            for i in range(3):
                if have[i] is not None and have[i] in before and new[before.index(have[i])] is None: new[before.index(have[i])] = have[i]; way[i + 1] = before.index(have[i]) + 1
            for i in range(3):
                if have[i] is not None and i + 1 not in way: j = new.index(None); new[j] = have[i]; way[i + 1] = j + 1
            new = [b if n is None else n for n, b in zip(new, before)]; d[s] = np.vectorize(lambda v: way.get(v, 0))(d[s]); c[y, x] = new; before = new
    return d, c
def for_letters(d, c, im):              # the rows of the last line: colours 0 and 9 only, dithered
    a = (LAST_ROW - 9) * 8; ground = im[a:a + 16].reshape(16, 160, 2, 3).mean(2); lum = ground.sum(-1) / lin[9].sum(); y, x = np.mgrid[0:16, 0:160]
    d[a:a + 16] = np.where(np.clip(lum, 0, 1) > (np.array([[0, 2], [3, 1]]) / 4 + .125)[y % 2, x % 2], 2, 1)
    for i in (0, 1): c[LAST_ROW - 9 + i] = (0, 9, LETTERS[i])
    return d, c
def files(name, d, c):
    b = (d.reshape(H, 40, 4) * [64, 16, 4, 1]).sum(2).astype(np.uint8).reshape(ROWS, 8, 40).transpose(0, 2, 1).tobytes(); parts = {'dots': b, 'screen': (c[..., 0] << 4 | c[..., 1]).astype(np.uint8).tobytes(), 'colour': c[..., 2].astype(np.uint8).tobytes()}
    empty = len(b) - len(b.lstrip(b'\0')); open(f'{GEN}/place.inc', 'a').write(f'{name.upper()}_EMPTY = {empty}\n')
    for k, v in parts.items():          # (tools/film.js leaves out rows of 512 zeros: place_first clears those at the beginning of the first picture's dots, others there must not be)
        out(f'{name}-{k}.bin', v); assert not (b'\0' * 512 in (v[empty:] if name == 'home' and k == 'dots' else v)), (name, k)
if __name__ == '__main__':
    line, top = sky(); out('sky.bin', line.astype(np.uint8)); open(f'{GEN}/place.inc', 'w').write(f'; made by place.py\nSKY_LINES = {len(line)}\nSKY_HOME = {top}\nHORIZON = {HORIZON}\nPICTURE_LINE = {FIRST}\nGROUND = {GROUND}\nKID_FROM = {KID_WAY[0]}\nKID_TO = {KID_WAY[1]}\nKID_DOWN = {KID_WAY[2]}\nLAST_ROW = {LAST_ROW}\nSKY_END = {SKY_END}\nLETTERS_UP = {LETTERS[0]}\nLETTERS_DOWN = {LETTERS[1]}\n.define RAIN_GROUND {', '.join(map(str, RAIN_GROUND))}\n.define RAIN_LEFT {', '.join(map(str, RAIN_LEFT))}\n'); print('sky', len(line), 'raster line 0 is entry', top)
    p, cov = home(); a = tidy(*multi_cells(p, None, cov, 0, colours=[0, 1, 2, 4, 6, 7, 8, 9, 10, 11, 12, 15]), (0, 0, 0)); files('home', *a)
    p2, cov2 = place(); b = tidy(*multi_cells(p2, None, cov2, 0, colours=[0, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 15], spread=.8), (0, 0, 0)); b = for_letters(*b, p2); files('place', *b)
    if len(sys.argv) > 1:
        up = np.repeat(PAL[line[top + 51:top + FIRST]][:, None], W, 1); A = np.vstack([up * 0, show(*a, lambda y: 0)]); B = np.vstack([up, show(*b, lambda y: line[min(len(line) - 1, top + FIRST + y)])]); f = np.vstack([up, (np.clip(np.where(cov2[..., None] > .5, p2, lin[line[np.minimum(len(line) - 1, top + FIRST + np.arange(H))]][:, None]), 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)])
        Image.fromarray(np.vstack([np.hstack([A, B]), np.hstack([f, f])])[:400].astype(np.uint8)).resize((1920, 1200), 0).save(sys.argv[1])
