"""A ringed planet by formulas, and hires character pictures from any float picture."""
from c64art import *
def noise(x, y, z, seed):
    """smooth value noise in three dimensions, -1 to 1"""
    r = np.random.default_rng(seed).random((16, 16, 16)) * 2 - 1; i, j, k = [np.floor(v).astype(int) for v in (x, y, z)]; f, g, h = x - i, y - j, z - k
    f, g, h = [v * v * (3 - 2 * v) for v in (f, g, h)]; o = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): o = o + r[(i + a) & 15, (j + b) & 15, (k + c) & 15] * (f if a else 1 - f) * (g if b else 1 - g) * (h if c else 1 - h)
    return o
def planet(w, h, cx, cy, radius, inner, outer, open_, roll, light, body, ring, sky, night, bands=9., wobble=.9, seed=5, gaps=((.52, .60),), sub=3):
    """light: direction to the sun (x right, y up, z to us). body, ring: colour of a height -1..1 / of a place 0..1 -> linear rgb.
    open_: sine of the angle we look at the ring from. Returns h x w x 3 (linear) and how much of a dot is covered."""
    L = np.array(light, float); L /= np.linalg.norm(L); H, W = h * sub, w * sub; y, x = np.mgrid[0:H, 0:W]; x = (x + .5) / sub - cx; y = cy - (y + .5) / sub
    c, s = np.cos(roll), np.sin(roll); u, v = (x * c + y * s) / radius, (-x * s + y * c) / radius       # in the planet's own frame: v along its axis (almost)
    lx, ly = L[0] * c + L[1] * s, -L[0] * s + L[1] * c; lz = L[2]
    out = np.zeros((H, W, 3)); out[:] = sky; cover = np.zeros((H, W))
    ax = np.array([0, np.sqrt(1 - open_ ** 2), open_])                                                    # the axis leans towards us
    lamp = np.array([lx, ly, lz])
    # --- the ring: a plane through the middle, at right angles to the axis
    # a point of the picture (u, v, z) lies in it when v * ax1 + z * ax2 = 0
    z = -v * ax[1] / ax[2]; q = np.sqrt(u * u + v * v + z * z); k = (q - inner) / (outer - inner); on = (k > 0) & (k < 1)
    for a, b in gaps: on &= ~((k > a) & (k < b))
    # does the planet stand between it and the sun?
    p = np.stack([u, v, z], -1); d = (p * lamp).sum(-1); near = np.sqrt(np.maximum(0, (p * p).sum(-1) - d * d)); shade = (d < 0) & (near < 1)
    r2 = u * u + v * v; disc = r2 < 1; zz = np.sqrt(np.maximum(0, 1 - r2))
    front = on & (~disc | (z > zz))
    # --- the ball
    P = np.stack([u, v, zz], -1); lit = (P * lamp).sum(-1); height = v * ax[1] + zz * ax[2]
    e1 = u; e2 = zz * ax[1] - v * ax[2]
    n = noise(e1 * 2.2 + 5, height * 7 + 5, e2 * 2.2 + 5, seed) * .6 + noise(e1 * 5 + 3, height * 16 + 3, e2 * 5 + 3, seed + 1) * .3
    col = body(np.clip(height + n * .10 * wobble, -1, 1), n)
    # shadow of the ring on the ball: towards the sun, where is the plane?
    axis = (P * ax).sum(-1); t = -axis / ((lamp * ax).sum() + 1e-9); hit = P + t[..., None] * lamp; hq = np.sqrt((hit * hit).sum(-1)); hk = (hq - inner) / (outer - inner); dark = (t > 0) & (hk > 0) & (hk < 1)
    for a, b in gaps: dark &= ~((hk > a) & (hk < b))
    diff = np.clip(lit * 1.12 + .04, 0, 1) ** .8 * np.where(dark, .30, 1); rim = np.clip(1 - zz, 0, 1) ** 3 * np.clip(lit + .25, 0, 1) * .5
    ball = np.array(night) * (1 - np.clip(diff, 0, 1))[..., None] + col * diff[..., None] + np.array([.55, .95, 1.]) * rim[..., None]
    out[disc] = ball[disc]; cover[disc] = 1
    rc = ring(np.clip(k, 0, 1)) * np.where(shade, .10, 1.)[..., None]; out[front] = rc[front]; cover[front] = 1
    small = lambda a: a.reshape(h, sub, w, sub, -1).mean((1, 3)); return small(out), small(cover)[..., 0]

LAB = np.array([[.4122214708, .5363325363, .0514459929], [.2119034982, .6806995451, .1073969566], [.0883024619, .2817188376, .6299787005]])
LAB2 = np.array([[.2104542553, .7936177850, -.0040720468], [1.9779984951, -2.4285922050, .4505937099], [.0259040371, .4072456426, -.8086757660]])
def oklab(rgb): return np.cbrt(np.maximum(0, np.asarray(rgb) @ LAB.T)) @ LAB2.T   # Bjorn Ottosson, public domain
def hires_cells(img, bg, colours=range(16), dither=DITHER, grain=.02):
    """float picture (linear) -> for every 8 x 8 field its colour and the density of its dots on the background colour bg"""
    h, w = img.shape[0] // 8, img.shape[1] // 8; lin = linear(PAL); B = lin[bg]; col = np.full((h, w), bg); dens = np.zeros((h, w, 8, 8))
    for cy in range(h):
        for cx in range(w):
            p = img[cy * 8:cy * 8 + 8, cx * 8:cx * 8 + 8]; best = 1e9; lab = oklab(p)
            for c in colours:
                if c == bg: d = np.zeros((8, 8)); e = ((oklab(np.broadcast_to(B, p.shape)) - lab) ** 2).sum(-1).mean()
                else:
                    a = lin[c] - B; d = np.clip(((p - B) @ a) / (a @ a), 0, 1); mix = B + d[..., None] * a
                    e = ((oklab(mix) - lab) ** 2).sum(-1).mean() + grain * (d * (1 - d)).mean() * ((oklab(lin[c]) - oklab(B)) ** 2).sum()
                if e < best - 1e-9: best = e; col[cy, cx] = c; dens[cy, cx] = d
    return col, dens

def multi_cells(img, sky, cover, bg, colours=range(16), rounds=3, spread=1.0, keep=.6):
    """float picture (linear) -> multicolour bitmap: numbers 0-3 for 160 dots across, three free colours per field; 0 = the sky (cover < .5).
    Ordered dithering between the two best of a field's colours, in OKLab. Returns dots (h x w/2) and colours (fields x 3)."""
    from itertools import combinations
    H, W = img.shape[:2]; lin = linear(PAL); im = img.reshape(H, W // 2, 2, 3).mean(2); cv = cover.reshape(H, W // 2, 2).mean(2); lab = oklab(im); plab = oklab(lin)
    th = np.array([[0, 12, 3, 15], [8, 4, 11, 7], [2, 14, 1, 13], [10, 6, 9, 5]]); th = (np.tile(th, (H // 4 + 1, W // 8 + 1))[:H, :W // 2] + .5) / 16
    dots = np.zeros((H, W // 2), int); cols = np.zeros((H // 8, W // 8, 3), int); pairs = list(combinations(range(16), 2)); A = plab[[a for a, _ in pairs]]; B = plab[[b for _, b in pairs]]; D = B - A; DD = (D ** 2).sum(1)
    for cy in range(H // 8):
        for cx in range(W // 8):
            s = np.s_[cy * 8:cy * 8 + 8, cx * 4:cx * 4 + 4]; p = lab[s].reshape(-1, 3); c = cv[s].reshape(-1) >= .5; t = th[s].reshape(-1)
            if not c.any(): continue
            k = np.clip(((p[:, None] - A) * D).sum(-1) / DD, 0, 1); e = ((A + k[..., None] * D - p[:, None]) ** 2).sum(-1) + .10 * spread * k * (1 - k) * DD   # dots x pairs
            e[~c] = 0; table = np.full((16, 16), -1); 
            for i, (a, b) in enumerate(pairs): table[a, b] = table[b, a] = i
            best = (1e9, None)
            use = [a for a in colours]
            score = {}
            for tri in combinations(use, 3):
                i = [table[tri[0], tri[1]], table[tri[0], tri[2]], table[tri[1], tri[2]]]; v = e[:, i].min(1).sum()
                if v < best[0]: best = (v, tri)
            tri = list(best[1]); i = np.array([table[tri[0], tri[1]], table[tri[0], tri[2]], table[tri[1], tri[2]]]); w = e[:, i].argmin(1); q = np.zeros(32, int)
            for n in range(32):
                if not c[n]: continue
                a, b = pairs[i[w[n]]]; q[n] = 1 + tri.index(b if k[n, i[w[n]]] > t[n] else a)
            dots[s] = q.reshape(8, 4); cols[cy, cx] = tri
    return dots, cols
