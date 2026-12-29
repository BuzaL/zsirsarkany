#!/usr/bin/env python3
"""Pictures and film of an ending, from VICE:  look.py a1   (after make end-a1; needs the Python modules of test/, ffmpeg)
Writes endings/a1/kepek.png (a contact sheet) and endings/a1/end-a1.mp4 (384x272 doubled, 50 pictures a second, with sound)."""
import sys, os; ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, ROOT + '/test/vicetools')
from PIL import Image, ImageDraw
from play import Vice
from film import film
SHOW = {'a1': ([60, 150, 260, 400, 470, 560, 640, 670, 697, 740, 756, 775, 800, 850, 1060, 1200, 1400, 1640, 1890, 1960, 2060, 2200, 2310, 2420, 2640], 18, 56),
        'a2': ([110, 210, 280, 380, 448, 470, 560, 625, 690, 720, 750, 790, 830, 880, 930, 1000, 1060, 1160, 1240, 1380, 1488, 1580, 1690, 1830, 2010], 18, 48)}
def sheet(name, frames, across=5):
    v = Vice(f'{ROOT}/build/end-{name}-raw.prg', sound=False, palette='colodore'); out = []
    for f in frames: v.run_to(f); w, h, rgb = v.rgb(); out.append(Image.frombytes('RGB', (w, h), rgb))
    v.close(); down = (len(out) + across - 1) // across; s = Image.new('RGB', (across * 392 + 8, down * 280 + 8), (32, 32, 32))
    for i, p in enumerate(out): s.paste(p, (8 + i % across * 392, 8 + i // across * 280))
    s.quantize(64, dither=Image.Dither.NONE).save(f'{ROOT}/endings/{name}/kepek.png')
if __name__ == '__main__':
    n = sys.argv[1]; frames, first, seconds = SHOW[n]; sheet(n, frames)
    if len(sys.argv) < 3: print(film(f'{ROOT}/build/end-{n}-raw.prg', None, f'{ROOT}/endings/{n}/end-{n}.mp4', seconds, f'f{first}', scale=2, crf=26, palette='colodore'))
