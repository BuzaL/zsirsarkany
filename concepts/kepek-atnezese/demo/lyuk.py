#!/usr/bin/env python3
"""The stray black hole of the arrival in three new versions, out of the same light as the holes of the levels (tools/render/render.c: "hole").
versions(FOLDER) -> {name: {'pics': phases x [rows of 64-byte sprites], ...}}; FOLDER has h6.f and h9.f, see render
  K  coarse: 3 x 2 sprites in many colours, as many as the present one uses in a line; every sprite has its own colour
  F  fine: 3 x 2 sprites with single dots over an enlarged black one: one sprite more in a line
  A  fine and small: 2 x 2 sprites with single dots over the black one: 3 in a line, as now"""
import sys, os, subprocess; import numpy as np; HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'endings', 'common')); from c64art import PAL
B8 = np.array([[0]]); 
for _ in range(3): B8 = np.block([[4 * B8, 4 * B8 + 2], [4 * B8 + 3, 4 * B8 + 1]])
B8 = (B8 + .5) / 64; LIN = (PAL / 255.) ** 2.2; Y = np.array([.2126, .7152, .0722]); EYE = np.array([Y, [.35, -.35, 0], [.12, .12, -.24]])
def render(folder):                                                # the renderer with sizes in fractions, for the light that just fits; -> folder
    r = open(HERE + '/../../../tools/render/render.c').read()
    for a, b in (('int N = atoi(a[2]), F', 'double Z = atof(a[2]); int N = (int)ceil(Z), F'), ('shadow = N * 4 / 2.55', 'shadow = Z * 4 / 2.55'), ('rout = N * 4 / M', 'rout = Z * 4 / M'), ('(N * 4 / M)) * 9', '(Z * 4 / M)) * 9'), ('line = N < 8 ?', 'line = N < 6 ?')): r = r.replace(a, b)          # (tools/render/render.c can do that by itself meanwhile)
    open(folder + '/render.c', 'w').write(r); subprocess.run(['cc', '-O3', '-ffast-math', '-o', folder + '/render', folder + '/render.c', '-lm'], check=True)
    for n in ('8.45', '6'): subprocess.run([folder + '/render', 'hole', n, '4', f'{folder}/h{9 if n[0] == "8" else 6}.f'], check=True)
    return folder
def load(f, n): return np.fromfile(f, np.float32).reshape(4, n * 8, n * 8, 3)
def cut(P, w, h):                                                  # the part with the light in it, in the middle of w x h
    l = P.max((0, 3)) > .03; ys, xs = np.where(l); cx, cy = (xs.min() + xs.max() + 1) // 2, (ys.min() + ys.max() + 1) // 2; Q = np.pad(P, ((0, 0), (h, h), (w, w), (0, 0))); x, y = cx + w - w // 2, cy + h - h // 2
    print('light', xs.max() - xs.min() + 1, 'x', ys.max() - ys.min() + 1, 'in', w, 'x', h); return Q[:, y:y + h, x:x + w]
def ink(T, colours, noise=.2):                                     # the colour of one sprite, in all pictures: as reduce.py chooses that of a cell
    best = None
    for c in colours:
        C = LIN[c]; d = np.clip(T @ C / (C @ C), 0, 1); e = (((T - d[..., None] * C) @ EYE.T) ** 2).sum() + noise * (d * (1 - d)).sum() * (C @ Y) ** 2
        if best is None or e < best[0]: best = (e, c, d)
    return best[1:]
def spr1(b): return np.packbits(b.astype(np.uint8).reshape(21, 24), axis=1).tobytes() + b'\0'
def spr2(b): return bytes((b.reshape(21, 3, 4) * [64, 16, 4, 1]).sum(2).astype(np.uint8).reshape(-1)) + b'\0'
def fine(P, nx, crisp=1.2, ny=2):
    F, H, W, _ = P.shape; on = np.zeros((F, H, W), int); inks = []; g = np.tile(B8, (H // 8 + 1, W // 8 + 1))[:H, :W]
    for r in range(ny):
        for c in range(nx):
            s = np.s_[:, r * 21:r * 21 + 21, c * 24:c * 24 + 24]; k, d = ink(np.clip(P[s], 0, 1.2), (7, 8, 10, 9, 1)); inks.append(k); d = np.clip((d - .5) * crisp + .5, 0, 1); on[s] = (d > g[s[1:]]) & (d > .07)
    return on, inks
def inside(l):                                                     # what the light goes round: nearer to the middle than the outermost light in that direction
    H, W = l.shape; y, x = np.mgrid[0:H, 0:W]; cy, cx = H / 2 - .5, W / 2 - .5; r, t = np.hypot(x - cx, y - cy), np.arctan2(y - cy, x - cx); n = 72; k = ((t / 2 / np.pi + .5) * n).astype(int) % n
    m = np.array([r[l & (k == i)].max() if (l & (k == i)).any() else 0 for i in range(n)]); m = np.array([np.median([m[(i + j) % n] for j in (-1, 0, 1)]) for i in range(n)]); return r <= m[k] + .3
def ball(P, x0):                                                   # 48 x 42 as 24 x 21
    return np.pad(inside(P.max((0, 3)) > .22), ((0, 0), (48, 48)))[:, x0 + 48:x0 + 96].reshape(21, 2, 24, 2).mean((1, 3)) > .6
def show(kind, o, sky=6):                                          # a picture of phase p, 72 x 42 or 48 x 42
    out = []
    for p in range(o['phases']):
        nx = o['nx']; a = np.full((42, nx * 24), sky)
        if 'black' in o: b = np.kron(np.unpackbits(np.frombuffer(o['black'][:63], np.uint8)).reshape(21, 24), np.ones((2, 2), int)).astype(bool); a[:, o['bx']:o['bx'] + 48][b] = 0
        for i in range(2 * nx):
            d = np.frombuffer(o['pics'][p * 2 * nx + i][:63], np.uint8); r, c = divmod(i, nx); v = a[r * 21:r * 21 + 21, c * 24:c * 24 + 24]; k = o['inks'][i]
            if kind == 'K': m = np.repeat((np.unpackbits(d).reshape(21, 12, 2) * [2, 1]).sum(2), 2, 1); v[m == 1] = 0; v[m == 2] = k; v[m == 3] = 1
            else: v[np.unpackbits(d).reshape(21, 24) > 0] = k
        out.append(a)
    return out
def coarse(P, phases):
    F, H, W, _ = P.shape; Q = P.reshape(F, H, W // 2, 2, 3).mean(3); g = np.tile((np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + .5) / 16, (H // 4 + 1, W // 8 + 1))[:H, :W // 2]
    lum = Q @ Y; full = inside(P.max((0, 3)) > .16).reshape(H, W // 2, 2).all(2)
    out = np.where(full[None], 1, 0).repeat(F, 0); inks = []
    for r in range(2):
        for c in range(3):
            s = np.s_[:, r * 21:r * 21 + 21, c * 12:c * 12 + 12]; k, d = ink(np.clip(Q[s], 0, 1.2), (7, 8, 10)); inks.append(k); C = LIN[k] @ Y; over = np.clip((lum[s] - C * .9) / (1.1 - C), 0, 1)
            o = out[s]; o[(np.clip((d - .5) * 1.5 + .62, 0, 1) > g[s[1:]]) & (d > .10)] = 2; o[over > .25 + .5 * g[s[1:]]] = 3
    return out[:phases], inks
def versions(folder):
    o = {}; P = cut(load(folder + '/h9.f', 9), 72, 42); m, inks = coarse(P, 3)
    o['K'] = dict(nx=3, phases=3, inks=inks, pics=[spr2(m[p][r * 21:r * 21 + 21, c * 12:c * 12 + 12]) for p in range(3) for r in range(2) for c in range(3)])
    on, inks = fine(P, 3); o['F'] = dict(nx=3, phases=4, inks=inks, bx=12, black=spr1(ball(P, 12)), pics=[spr1(on[p][r * 21:r * 21 + 21, c * 24:c * 24 + 24]) for p in range(4) for r in range(2) for c in range(3)])
    P = cut(load(folder + '/h6.f', 6), 48, 42); on, inks = fine(P, 2); o['A'] = dict(nx=2, phases=4, inks=inks, bx=0, black=spr1(ball(P, 0)), pics=[spr1(on[p][r * 21:r * 21 + 21, c * 24:c * 24 + 24]) for p in range(4) for r in range(2) for c in range(2)])
    return o
if __name__ == '__main__':
    from PIL import Image
    o = versions(render(sys.argv[1])); S = 5; im = Image.new('RGB', (1500, 660), tuple(int(v) for v in PAL[6])); y = 5
    for k in 'KFA':
        print(k, o[k]['inks']); x = 5
        for a in show(k, o[k]): t = Image.fromarray(PAL[a]).resize((a.shape[1] * S, 42 * S), 0); im.paste(t, (x, y)); x += t.width + 5
        y += 215
    im.save(sys.argv[2])
