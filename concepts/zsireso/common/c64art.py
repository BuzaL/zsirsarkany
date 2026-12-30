"""Things both endings' picture programs use: colours, dithering, joining similar characters, packing."""
import os, numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HEX = ['000000', 'ffffff', '96282e', '5bd6ce', '9f2dad', '41b936', '2724c4', 'eff347', '9f4815', '5e3500', 'da5f66', '474747', '787878', '91ff84', '6864ff', 'aeaeae']
PAL = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in HEX], np.uint8)
LUMA = np.array([0, 32, 10, 20, 12, 16, 8, 24, 12, 8, 16, 10, 15, 24, 15, 20]) / 32.   # the chip's own nine levels of brightness
BAYER4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + .5) / 16
DITHER = np.tile(BAYER4, (2, 2))
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def linear(rgb): return (np.asarray(rgb) / 255.) ** 2.2

def group(V, k, rounds=40, seed=1, weight=None, fair=0):
    """k-means: joins similar rows of V. Returns (group of every row, middle of every group, average error)."""
    rng = np.random.default_rng(seed); w = np.ones(len(V)) if weight is None else weight
    u = np.unique(V.round(4), axis=0)
    if len(u) <= k: c = np.vstack([u, np.repeat(u[:1], k - len(u), 0)]).astype(float); rounds = 1
    else: c = u[rng.choice(len(u), k, replace=False)].astype(float)
    dist = lambda: (V ** 2).sum(1)[:, None] - 2 * V @ c.T + (c ** 2).sum(1)[None]
    for _ in range(rounds):
        D = dist(); a = D.argmin(1); far = np.argsort(-(D[np.arange(len(V)), a] * w)); n = 0
        for j in range(k):
            m = a == j
            if m.any(): c[j] = np.average(V[m], axis=0, weights=w[m])
            elif len(u) > k: c[j] = V[far[n]]; n += 1
        if fair and _ % 4 == 3 and _ < rounds - 6:                  # what fits badly counts more in the next rounds
            D = dist(); e = np.sqrt(np.maximum(D.min(1), 0)); w = np.clip(w * (1 + fair * (e / e.mean() - 1)), .05, 20)
    D = dist(); a = D.argmin(1); return a, c, float(np.sqrt(np.maximum(D[np.arange(len(V)), a], 0).mean() / V.shape[1]))

def bits(b):
    """rows of 8 booleans -> bytes"""
    return np.packbits(np.asarray(b).astype(np.uint8).reshape(-1, 8), axis=1).reshape(-1)

def pack(data):
    """The byte format of common/unlz.inc, packed as short as it allows (shortest path from the end):
       0 = end; 1-$7f = that many plain bytes; $80-$bf d = 3-66 bytes from d back (1-256); $c0-$ff lo hi = 4-67 bytes from hi:lo back"""
    d = bytes(data); n = len(d); best = [0] * (n + 1); step = [None] * n; best[n] = 1; near = {}
    pos = {}; cand = [()] * n
    for i in range(n - 3):
        k = d[i:i + 4]; l = pos.setdefault(k, []); cand[i] = tuple(l[-48:][::-1]); l.append(i)
    pos3 = {}; cand3 = [()] * n
    for i in range(n - 2):
        k = d[i:i + 3]; l = pos3.setdefault(k, []); cand3[i] = tuple(l[-12:][::-1]); l.append(i)
    for i in range(n - 1, -1, -1):
        b = 10 ** 9; s = None
        for r in range(1, min(127, n - i) + 1):
            c = 1 + r + best[i + r]
            if c < b: b = c; s = ('raw', r)
        for j in cand3[i] + cand[i]:
            o = i - j; l = 3; m = min(67, n - i)
            while l < m and d[j + l] == d[i + l]: l += 1
            if o <= 256:
                for q in range(3, min(l, 66) + 1):
                    c = 2 + best[i + q]
                    if c < b: b = c; s = ('near', q, o)
            else:
                for q in range(4, l + 1):
                    c = 3 + best[i + q]
                    if c < b: b = c; s = ('far', q, o)
        best[i] = b; step[i] = s
    out = bytearray(); i = 0
    while i < n:
        s = step[i]
        if s[0] == 'raw': out += bytes([s[1]]) + d[i:i + s[1]]
        elif s[0] == 'near': out += bytes([0x80 + s[1] - 3, s[2] & 255])
        else: out += bytes([0xc0 + s[1] - 4]) + int(s[2]).to_bytes(2, 'little')
        i += s[1]
    out.append(0); assert unpack(out) == d; return bytes(out)
def unpack(b):
    o = bytearray(); p = 0
    while b[p]:
        t = b[p]; p += 1
        if t < 0x80: o += b[p:p + t]; p += t; continue
        if t < 0xc0: l = t - 0x7d; back = b[p] or 256; p += 1
        else: l = t - 0xbc; back = b[p] | b[p + 1] << 8; p += 2
        for _ in range(l): o.append(o[-back])
    return bytes(o)

# ---- the game's own drawings -------------------------------------------------------------------
MC = {'.': 0, 'k': 1, 'g': 2, 'w': 3}
def drawings(name):
    out = {}; cur = None
    for l in open(f'{ROOT}/gfx/{name}'):
        l = l.rstrip()
        if l.startswith('#'): continue
        if l.startswith('@'): cur = out[l[1:].strip()] = []
        elif l: cur.append([MC[c] for c in l])
    return {k: np.array(v) for k, v in out.items()}
def sheet(name, w, h, n):
    """n pictures of w x h dots out of gfx/sheets, as numbers of the C64's colours"""
    im = np.asarray(Image.open(f'{ROOT}/gfx/sheets/{name}.png').convert('RGB')).astype(int); out = []
    across = (im.shape[1] - 1) // (w + 1)
    for i in range(n):
        x, y = 1 + i % across * (w + 1), 1 + i // across * (h + 1); p = im[y:y + h, x:x + w]
        out.append(np.abs(p[:, :, None] - PAL[None, None].astype(int)).sum(3).argmin(2))
    return out
def sprite(p):
    """21 rows of 12 double dots (0-3) -> 64 bytes"""
    q = np.zeros((21, 12), int); p = np.asarray(p)[:21, :12]; q[:p.shape[0], :p.shape[1]] = p
    return bytes((q.reshape(21, 3, 4) * [64, 16, 4, 1]).sum(2).astype(np.uint8).reshape(-1)) + b'\0'
def hires(p):
    q = np.zeros((21, 24), int); p = np.asarray(p)[:21, :24]; q[:p.shape[0], :p.shape[1]] = p; return bytes(np.packbits(q.astype(np.uint8), axis=1).reshape(-1)) + b'\0'
def scaled(p, w, h, box_w=None, box_h=None):
    """a multicolour drawing in another size: every dot takes what covers most of it"""
    p = np.asarray(p); H, W = p.shape; Q = 6; out = np.zeros((h, w), int)
    for y in range(h):
        for x in range(w):
            v = p[((y + (np.arange(Q) + .5) / Q) * H / h).astype(int)][:, ((x + (np.arange(Q) + .5) / Q) * W / w).astype(int)]
            n = np.bincount(v.reshape(-1), minlength=4) * np.array([1, 1.15, 1, 1.3]); out[y, x] = n.argmax()
    if box_w: b = np.zeros((box_h, box_w), int); oy, ox = (box_h - h) // 2, (box_w - w) // 2; b[oy:oy + h, ox:ox + w] = out; return b
    return out
def font():
    """gfx/font.txt -> letter: 8 bytes; and twice as big with rounded corners: 16 x 16 dots"""
    f = {' ': np.zeros((8, 8), int)}; names = []; rows = []
    def flush():
        for i, c in enumerate(names): f[c] = np.array([[ch == '#' for ch in r[i]] for r in rows], int)
    for l in open(f'{ROOT}/gfx/font.txt', encoding='utf8'):
        l = l.rstrip('\n')
        if l.startswith('# ') or not l.strip(): continue
        if l.startswith('@'): flush() if names else None; names = list(l[1:]); rows = []
        else: rows.append(l.split())
    flush(); return f
def big(g):
    p = np.pad(g, 1); r = np.zeros((16, 16), int)
    for y in range(8):
        for x in range(8):
            e, a, b, c, d = p[y + 1, x + 1], p[y, x + 1], p[y + 1, x + 2], p[y + 1, x], p[y + 2, x + 1]
            q = [e] * 4
            if a != d and b != c: q = [a if c == a else e, b if a == b else e, c if c == d else e, b if d == b else e]
            r[y * 2:y * 2 + 2, x * 2:x * 2 + 2] = [[q[0], q[1]], [q[2], q[3]]]
    return r
