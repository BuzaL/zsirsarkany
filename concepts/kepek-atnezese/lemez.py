#!/usr/bin/env python3
"""What is on the screen while a true 1541 (in VICE) works: the turning disk, the loading bars.   lemez.py OUTDIR"""
import os, sys, shutil, numpy as np; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE + '/../../test/drive', HERE + '/../../test']
OUT = os.path.abspath(sys.argv[1]); os.makedirs(OUT, exist_ok=True); sys.argv = ['turn.py']; import turn, drive; from drive import *; from play import Vice
real, tag, count, last = Vice.run_frames, 'x', [0], [None]
def run(self, n=1, *a, **k):
    r = real(self, n, *a, **k); count[0] += n
    if count[0] % 25 < n:
        w, h, p = self.pixels(); q = np.frombuffer(p, np.uint8).reshape(h, w)
        if last[0] is None or (q != last[0]).any(): np.save(f'{OUT}/{tag}_{count[0]:05}.npy', q); last[0] = q
    return r
Vice.run_frames = run
for tag, name, way in (('lemezforditas', 'fi', 'swap'), ('toltes', 'hu', 'key')): shutil.copy(turn.SIDES[0], turn.RW); count[0] = 0; print(tag, turn.start(name, way, 0))
