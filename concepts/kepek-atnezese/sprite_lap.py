"""All sprites of the game on one sheet: sheet(BUILD) -> colour numbers"""
import re, numpy as np
def sheet(build):
    C = {k: int(v) for k, v in re.findall(r'^(\w+) = (\d+)', open(build + '/gfx.inc').read(), re.M)}; n = C['DRAGON_FRAMES']; dr = np.fromfile(build + '/dragons.bin', np.uint8)[:n * 63].reshape(3, n, 21).transpose(1, 2, 0).reshape(n, 63)
    f = np.fromfile(build + '/sprites.bin', np.uint8); first = C['SPR_FLAME']; big = C['SPR_BIG'] - first; q = 2 * C['BIG_FRAMES']; sp = np.zeros((big + 2 * q, 63), np.uint8); sp[:big] = f[:big * 63].reshape(3, big, 21).transpose(1, 2, 0).reshape(big, 63); p = big * 63
    for s in (0, 1): sp[big + s:big + 2 * q:2] = f[p:p + q * 63].reshape(3, q, 21).transpose(1, 2, 0).reshape(q, 63); p += q * 63
    def dec(b, c, mc=True): q = np.unpackbits(b).reshape(21, 24); return np.array([0, 11, c, 1])[np.repeat(q[:, ::2] * 2 + q[:, 1::2], 2, 1)] if mc else q * c
    T, H, TL, HL, TU, SW, SAD = [C['DR_' + k] for k in ('TAIL_R', 'HEAD_R', 'TAIL_L', 'HEAD_L', 'TURN', 'SWALLOW', 'SAD')]; two = lambda i, j, c=5: np.hstack([dec(dr[i], c), dec(dr[j], c)]); S = lambda n, c, k=1, mc=True: [dec(sp[C['SPR_' + n] - first + i], c, mc) for i in range(k)]
    r = [[two(T + i, H) for i in range(3)] + [two(T + 1, H + 1)] + [two(HL, TL + i) for i in range(3)], [two(TU + 2 * i, TU + 2 * i + 1) for i in range(3)] + [two(SAD + 2 * i, SAD + 2 * i + 1) for i in range(3)], [dec(dr[SW + i], 5) for i in range(10)], S('FLAME', 8, 4, False) + S('GREASE', 7) + S('SHIELD', 3) + S('BOMB', 10) + S('EXPLOSION', 7, 5)]
    r += [S(n, c, C[n + '_FRAMES']) for n, c in (('SMALL', 8), ('MEDIUM1', 12), ('MEDIUM2', 14))]; g = [np.vstack([np.hstack([dec(sp[big + 4 * i + k], 15) for k in (0, 1)]), np.hstack([dec(sp[big + 4 * i + k], 15) for k in (2, 3)])]) for i in range(12)]; r += [g[:6], g[6:]]
    r = [np.hstack([np.pad(x, ((1, 1), (2, 2)), constant_values=6) for x in q]) for q in r]; w = max(x.shape[1] for x in r); return np.vstack([np.pad(x, ((0, 0), (0, w - x.shape[1]))) for x in r]).astype(np.uint8)
