#!/usr/bin/env python3
"""Writes the hand-drawn pictures of drawn.txt (and the head from gfx/ship.txt) as sheets.
Usage: dragon.py PROJECT_DIR SHEETDIR"""
import sys
import numpy as np
from c64 import *

def blocks(path):
    out, cur = {}, None
    for l in open(path):
        l = l.strip()
        if l[:1] == '@': cur = out[l[1:].strip()] = []
        elif l and l[0] != '#': cur.append(['.kgw'.index(c) for c in l])
    for n, b in out.items(): assert len(b) == 21 and len({len(r) for r in b}) == 1, n
    return {n: np.array(b) for n, b in out.items()}

def shade(p):
    """The same outline, lit from the upper left: a dark underside and light catching the upper edges."""
    body = p == 2; out = p.copy(); H, W = p.shape; solid = p > 0
    up = np.zeros((H, W)); run = np.zeros(W)
    for y in range(H): run = np.where(solid[y], run + 1, 0); up[y] = run                       # depth below the upper edge
    down = np.zeros((H, W)); run = np.zeros(W)
    for y in range(H - 1, -1, -1): run = np.where(solid[y], run + 1, 0); down[y] = run
    t = up / np.maximum(up + down, 1); yy, xx = np.indices((H, W)); thick = up + down > 6
    out[body & thick & (t > 0.70) & ((xx + yy) % 2 == 0)] = 1
    out[body & thick & (up == 3) & (xx % 2 == 0)] = 3
    return out

def tile(p, own=5): return np.repeat(np.array([0, 11, own, 1], 'u1')[p], 2, 1)
if __name__ == '__main__':
    root, out = sys.argv[1] + '/', sys.argv[2] + '/'
    d, ship = blocks(root + 'tools/render/drawn.txt'), blocks(root + 'gfx/ship.txt')
    save(out + 'grease.png', sheet([tile(d['GREASE'], 7)], 1))
    whole = lambda a, b: np.concatenate([a, b], 1)
    wings = [whole(d[f'WING{i}'], ship['HEAD0']) for i in range(6)]
    front = whole(d['TURN2'], d['TURN2'][:, ::-1]); turn = [whole(ship['TAIL1'], ship['HEAD0']), d['TURN1'], front, d['TURN1'][:, ::-1], whole(ship['TAIL1'], ship['HEAD0'])[:, ::-1]]
    save(out + 'extra-dragon-wings.png', sheet([tile(p) for p in wings], 3)); save(out + 'extra-dragon-turn.png', sheet([tile(p) for p in turn], 5))
    old = [whole(ship[t], ship[h]) for t, h in (('TAIL0', 'HEAD0'), ('TAIL1', 'HEAD1'), ('TAIL2', 'HEAD0'))]
    save(out + 'extra-dragon-shaded.png', sheet([tile(shade(p)) for p in old], 3))
