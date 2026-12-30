#!/usr/bin/env python3
"""The sprites of A1: the dragons in all sizes (from the game's drawings) and the streaks of light."""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'common'))
from c64art import *
GEN = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen')
ship = drawings('ship.txt'); full = lambda t, h: np.hstack([ship[f'TAIL{t}'], ship[f'HEAD{h}']])
def dragons(first, left=False):
    """returns pictures and poses {name: (left sprite, right sprite)}; two pictures side by side, a small dragon needs only one"""
    pics, pose = [], {}
    def put(name, p):
        p = p[:, ::-1] if left and not name.startswith('turn') else p; names = []
        for q in (p[:, :12], p[:, 12:]) if p.shape[1] > 12 else (p,):
            b = sprite(q)
            if b not in pics: pics.append(b)
            names.append(first + pics.index(b))
        pose[name] = (names + [0])[:2]
    s = 'L' if left else 'R'
    for t in range(3):
        for h in range(2): put(f'{s}{t}{"o" if h else ""}', full(t, h))
    return pics, pose, put
def sizes(put, side, list_):
    """smaller and smaller; size n of the list becomes pose side + 'a', 'b' .. + wing"""
    for n, (w, h) in enumerate(list_):
        for wing in (0, 1):
            p = scaled(full(0 if wing == 0 or w < 10 else 2, 0)[:19], w, h)    # (nobody sees the wings of the smallest ones)
            box = 24 if w > 12 else 12; b = np.zeros((21, box), int); oy, ox = (21 - h) // 2, (box - w) // 2; b[oy:oy + h, ox:ox + w] = p; put(f'{side}{"abcdefgh"[n]}{wing}', b)
def streak(angle, length, thick=1.0):
    a = angle * np.pi / 8; y, x = np.mgrid[0:21, 0:24]; dx, dy = x - 11.5, y - 10; u = dx * np.cos(a) + dy * np.sin(a); v = -dx * np.sin(a) + dy * np.cos(a)
    return hires((np.abs(v) < thick * (.75 - .3 * np.abs(u) / length)) & (np.abs(u) < length))
def tunnel():
    pics, pose, put = dragons(224); sizes(put, 'R', [(19, 15), (15, 12), (12, 9), (9, 7), (6, 5)]); n = 224 + len(pics)
    streaks = [streak(a, 9) for a in range(8)] + [streak(0, 1.6, 2.2)]; print('tunnel sprites', len(pics) + len(streaks)); return pics + streaks, pose, n
if __name__ == '__main__':
    p, pose, n = tunnel(); assert len(p) <= 31; open(f'{GEN}/tunnel-sprites.bin', 'wb').write(b''.join(p).ljust(31 * 64, b'\0') + bytes(64))
