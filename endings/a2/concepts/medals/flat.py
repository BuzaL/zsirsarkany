"""The two ideas that are drawn flat, with numpy: badges (3) and numbers made of the thing they count (5). Each award: 104 x 48 dots of the C64, times S, linear light."""
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
S = 6; W, H = 104 * S, 48 * S; Y, X = (np.mgrid[0:H, 0:W] + .5) / S; X = X - 52; Y = Y - 24; sat = lambda v: np.clip(v, 0, 1)
smooth = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(sat((v - a) / (b - a)))
FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def noise(scale, seed=1, octaves=4):        # -1..1; scale: dots
    r = np.random.default_rng(seed); out = np.zeros((H, W)); a = 1
    for o in range(octaves): n = nd.zoom(r.standard_normal((int(48 / scale) + 4, int(104 / scale) + 4)), scale * S, order=3)[S:S + H, S:S + W]; out += a * n; a *= .5; scale = max(scale / 2, .8)
    return out / 1.9
def poly(pts, soft=0):                      # distance to a polygon, negative inside; dots
    im = Image.new('L', (W, H)); ImageDraw.Draw(im).polygon([((x + 52) * S, (y + 24) * S) for x, y in pts], fill=255); m = np.asarray(im) > 0; return (nd.distance_transform_edt(~m) - nd.distance_transform_edt(m)) / S
def over(pic, colour, alpha): a = alpha[..., None]; return pic * (1 - a) + np.asarray(colour, float) * a if np.ndim(colour) == 1 else pic * (1 - a) + colour * a
mask = lambda d, w=.35: sat(.5 - d / w)
def bevel(d, wide):                         # light from the upper left on an edge that rises over "wide" dots
    h = smooth(0, wide, -d) * wide; gy, gx = np.gradient(nd.gaussian_filter(h, S * .35), 1 / S); return (-gx * .55 - gy * .83) * -1, h
# ---- 3: badges ----
def star(cx, cy, r, turn=0): return poly([(cx + (r if i % 2 == 0 else r * .45) * np.sin(i * np.pi / 5 + turn), cy - (r if i % 2 == 0 else r * .45) * np.cos(i * np.pi / 5 + turn)) for i in range(10)])
def heart(cx, cy, s): t = np.linspace(0, 2 * np.pi, 90); return poly([(cx + s * np.sin(a) ** 3 * 1.0, cy - s * (.8125 * np.cos(a) - .3125 * np.cos(2 * a) - .125 * np.cos(3 * a) - .0625 * np.cos(4 * a))) for a in t])
def strip(cx, cy, turn, l, w): x = (X - cx) * np.cos(turn) + (Y - cy) * np.sin(turn); y = -(X - cx) * np.sin(turn) + (Y - cy) * np.cos(turn); return np.hypot(np.maximum(abs(x) - l + w, 0), y) - w, x, y
def badge(kind):
    edge = [((.72, .80, .92), (.16, .20, .34)), ((1, .40, .34), (.26, .012, .012)), ((1, .80, .12), (.30, .09, .008))][kind]; field = [((.035, .06, .62), (.012, .016, .22)), ((.80, .035, .03), (.11, .004, .004)), ((.75, .24, .02), (.09, .025, .002))][kind]
    a = [(np.pi / 3 * i) for i in range(6)]; d = poly([(23.5 * np.sin(v), -23.5 * np.cos(v)) for v in a]); d = nd.gaussian_filter(d, S * 1.1); pic = np.zeros((H, W, 3)); l, _ = bevel(d, 4.2); t = sat(.5 + .75 * l)[..., None]
    pic = over(pic, np.array(edge[1]) * (1 - t) + np.array(edge[0]) * t, mask(d)); inner = d + 4.4; g = sat(1.15 - np.hypot(X, Y + 1) / 21)[..., None] ** (1.1 if kind else 2); pic = over(pic, np.array(field[1]) * (1 - g) + np.array(field[0]) * g, mask(inner)); pic = over(pic, (0, 0, 0), mask(abs(inner) - .35))
    if kind == 0:                           # a boulder with a crack from top to bottom, splinters
        r = poly([(-6, -14.5), (5, -15), (13, -9), (15.5, -1), (12, 8), (4, 12), (-6, 11.5), (-13.5, 7), (-15.5, -2), (-12.5, -9)]); r = nd.gaussian_filter(r, S * .4); l, _ = bevel(r, 6); c = np.array((1, 1, 1)) * sat(.50 + .62 * l + .10 * noise(4, 5))[..., None]; pic = over(pic, (.004, .004, .02), mask(r - 1.4)); pic = over(pic, c, mask(r))
        k = poly([(1.5, -17), (6.5, -17), (3.2, -7.5), (7.2, -5), (1.6, 2), (4.6, 4.5), (-1.2, 14), (.2, 5.4), (-3.4, 3), (1, -3.4), (-3, -6.4)]); pic = over(pic, (.004, .004, .02), mask(k))
    if kind == 1:
        r = heart(0, -1.2, 14.2); l, _ = bevel(r, 4); pic = over(pic, (.03, 0, 0), mask(r - 1.2)); pic = over(pic, np.array((1.0, .96, .94)) * sat(.80 + .45 * l)[..., None], mask(r))
        pic = over(pic, (.85, .04, .03), mask(np.minimum(np.maximum(abs(X) - 2.6, abs(Y + 1.4) - 7), np.maximum(abs(X) - 7, abs(Y + 1.4) - 2.6))))
    if kind == 2:
        t = np.linspace(0, np.pi, 40); r = poly([(0, -16.5)] + [(10.2 * np.sin(a) * (np.sin(a / 2) ** 1.35), 3.4 - 9.6 * np.cos(a) if a > np.pi / 2 else 3.4 - 9.6 * np.cos(a) * 1.9) for a in t[4:]] + [(-10.2 * np.sin(a) * (np.sin(a / 2) ** 1.35), 3.4 - 9.6 * np.cos(a) if a > np.pi / 2 else 3.4 - 9.6 * np.cos(a) * 1.9) for a in t[4:][::-1]])
        r = nd.gaussian_filter(r, S * .5); l, _ = bevel(r, 7); pic = over(pic, (.02, .006, 0), mask(r - 1.3)); c = sat(.60 + .42 * l)[..., None]; pic = over(pic, np.array((.62, .20, .01)) * (1 - c) + np.array((1, .86, .10)) * c, mask(r)); pic = over(pic, (1, 1, .9), mask(np.hypot((X + 4.2) * 1.5, Y - 2.2) - 3.2)); pic = over(pic, (1, 1, .9), mask(np.hypot(X + 4.4, Y - 8) - 1.2))
    for i in (-1, 0, 1): q = star(i * 11.5, 17.6 + 2.2 * (i == 0), 5.2 + .9 * (i == 0)); pic = over(pic, (.02, .008, 0), mask(q - 1.0)); pic = over(pic, (1, .82, .10) if i else (1, .97, .75), mask(q))
    return pic
# ---- 5: numbers ----
def digits(text, size, dx=0, dy=0, gap=1.0):
    f = ImageFont.truetype(FONT, int(size * S)); im = Image.new('L', (W, H)); d = ImageDraw.Draw(im); w = [d.textlength(c, font=f) for c in text]; x = W / 2 + dx * S - (sum(w) + gap * S * (len(text) - 1)) / 2; b = d.textbbox((0, 0), text, font=f); y = H / 2 + dy * S - (b[1] + b[3]) / 2
    for c, k in zip(text, w): d.text((x, y), c, font=f, fill=255); x += k + gap * S
    m = np.asarray(im) > 127; return (nd.distance_transform_edt(~m) - nd.distance_transform_edt(m)) / S
def numbers(kind, things):                  # things: pictures of the others (a small rock, the dragon that rises), from awards.c
    pic = np.zeros((H, W, 3))
    if kind == 0:
        d = digits('1284', 41, 0, 1, 1.0) - .7; d = d + .5 * noise(3.2, 3); l, h = bevel(d, 4.5); r = np.random.default_rng(8); p = np.c_[r.uniform(-54, 54, 20), r.uniform(-26, 26, 20)]; q = np.sort(np.stack([np.hypot(X - a, Y - b) for a, b in p]), 0); crack = q[1] - q[0] + .35 * noise(2, 9)
        c = np.array((.95, .93, .92)) * sat(.40 + .55 * l + .10 * noise(6, 4))[..., None]; pic = over(pic, c, mask(d)); pic = over(pic, (.02, .012, .01), mask(d + .3) * smooth(2.0, 1.0, crack)); hot = smooth(1.0, .5, crack) * mask(d + .8) * sat(.8 + noise(14, 21) * 1.2); pic = over(pic, (1.0, .42, .04), hot)
    if kind == 1:
        d = digits('3', 46, -21, 0); n = noise(5, 12); up = np.zeros((H, W)); m = mask(d)
        for k in range(1, 15): a = nd.shift(m, (-k * S * .85, np.sin(k * .9) * S * .5), order=1); up = np.maximum(up, a * sat(1.12 - k / 14 + .55 * n))
        t = up[..., None]; fire = np.where(t < .5, np.array((.45, .03, .003)) * t * 2, np.array((.45, .03, .003)) + (np.array((1, .42, .02)) - np.array((.45, .03, .003))) * (t - .5) * 2); pic = np.maximum(pic, fire * (up > .16)[..., None]); l, h = bevel(d, 5); v = sat((h / 5) * 1.1 + .12 * n + .10 * l - .012 * (Y + 6))[..., None]
        pic = over(pic, np.array((1, .30, .02)) * (1 - v) + np.array((1, .95, .35)) * v, m); pic = np.where(things['rise'].max(-1, keepdims=True) > .012, things['rise'], pic)
    if kind == 2:
        d = digits('92', 44, -10, -3)
        for x, y, l, r in ((-29, 6, 15, 2.1), (-22, 12, 8, 1.7), (-14.5, 2, 13, 1.6), (-1, 13, 8, 2.0), (7, 13, 9.4, 1.7), (13.5, 13, 5, 1.6)): e = np.minimum(np.hypot(X - x, np.maximum(abs(Y - y - l / 2) - l / 2, 0)) - r * .72, np.hypot(X - x, Y - y - l) - r); k = 2.2; h = np.maximum(k - abs(d - e), 0) / k; d = np.minimum(d, e) - h * h * k * .25
        l, h = bevel(d, 5); c = sat(.52 + .55 * l)[..., None]; pic = over(pic, np.array((.42, .12, .006)) * (1 - c) + np.array((1, .80, .07)) * c, mask(d)); gl = smooth(.55, .80, nd.gaussian_filter(l, S * .5)) * smooth(1.2, 2.2, h); pic = over(pic, (1, 1, .85), gl); pic = np.where(things['drop'].max(-1, keepdims=True) > .012, things['drop'], pic)
    return pic
