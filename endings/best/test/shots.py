"""Pictures of a program in the browser's emulator core: shots.py PRG OUT.png FRAME,FRAME,... [COLUMNS]"""
import sys, os, numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, ROOT + '/webc64/test')
from native import Core
PAL = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in '000000 ffffff 96282e 5bd6ce 9f2dad 41b936 2724c4 eff347 9f4815 5e3500 da5f66 474747 787878 91ff84 6864ff aeaeae'.split()], np.uint8)
def picture(c): return PAL[c.pix & 15]
def labels(prg): return {l.split()[2].lstrip('.'): int(l.split()[1], 16) for l in open(prg[:-4] + '.lbl')}
if __name__ == '__main__':
    prg, out, frames = sys.argv[1], sys.argv[2], sorted(map(int, sys.argv[3].split(','))); across = int(sys.argv[4]) if len(sys.argv) > 4 else 3
    c = Core(prg); tiles = []
    for f in frames: c.run_frames(f - c.frame); tiles.append(picture(c).copy())
    h, w = tiles[0].shape[:2]; rows = -(-len(tiles) // across); sheet = np.full((rows * (h + 4), across * (w + 4), 3), (90, 0, 90), np.uint8)
    for i, t in enumerate(tiles): y, x = i // across * (h + 4), i % across * (w + 4); sheet[y:y + h, x:x + w] = t
    Image.fromarray(sheet).save(out)
