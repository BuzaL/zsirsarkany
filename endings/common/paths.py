"""Turns drawn movements into the byte streams of common/engine.inc."""
import numpy as np
def spline(keys, n):
    """keys: (picture, value, value ...); smooth movement through them (Catmull-Rom with real times); n x values"""
    k = np.array(keys, float); t = k[:, 0]; v = k[:, 1:]; m = np.zeros_like(v)
    m[1:-1] = (v[2:] - v[:-2]) / (t[2:] - t[:-2])[:, None]; out = np.zeros((n, v.shape[1]))
    for f in range(n):
        i = int(np.clip(np.searchsorted(t, f, 'right') - 1, 0, len(t) - 2)); d = t[i + 1] - t[i]; u = min(1, max(0, (f - t[i]) / d)); u2, u3 = u * u, u * u * u
        out[f] = (2 * u3 - 3 * u2 + 1) * v[i] + (u3 - 2 * u2 + u) * d * m[i] + (3 * u2 - 2 * u3) * v[i + 1] + (u3 - u2) * d * m[i + 1]
    return out
def steps(p, every=4):
    """places per picture -> start (in quarters), signed steps in quarters per picture, one for every four pictures; errors do not add up"""
    p = np.asarray(p, float); n = len(p) // every; at = int(round(p[0])) * 4; start = at; out = []
    for i in range(n):
        goal = p[min(len(p) - 1, (i + 1) * every)] * 4; d = int(np.clip(round((goal - at) / every), -127, 127)); out.append(d); at += d * every
    return start, out
def flight(places, poses, every=4):
    """places: for both dragons an array n x (x, y); poses: for both a list of n // 4 numbers -> bytes for take_flight"""
    s = [[steps(q[:, k], every) for k in (0, 1)] for q in places]; word = lambda k: [s[d][k][0] // 4 & 0xffff for d in (0, 1)]
    xs, ys = word(0), word(1); out = [xs[0] & 255, xs[1] & 255, xs[0] >> 8, xs[1] >> 8, ys[0] & 255, ys[1] & 255, ys[0] >> 8, ys[1] >> 8]
    for i in range(len(s[0][0][1])):
        for d in (0, 1): out += [s[d][0][1][i] & 255, s[d][1][1][i] & 255, poses[d][i]]
    return bytes(out)
def events(list_):
    """(picture, what, parameter) -> bytes: what, parameter, pictures until the next one"""
    l = sorted(list_, key=lambda e: e[0]); out = [l[0][0]]
    for i, (t, a, b) in enumerate(l):
        gap = l[i + 1][0] - t if i + 1 < len(l) else 1; out += [a, b & 255, min(gap, 255)]; gap -= 255
        while gap > 0: out += [0, 0, min(gap, 255)]; gap -= 255
    return bytes(out + [0, 1, 255])         # event 0 with 1: stay here
