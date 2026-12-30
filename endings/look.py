#!/usr/bin/env python3
"""Pictures and film of an ending, from VICE:  look.py a1   (after make end-a1; needs the Python modules of test/, ffmpeg)
look.py a1, arrive, bye. (A2: a2/film.py) Writes endings/a1/kepek.png (a contact sheet) and endings/a1/end-a1.mp4 (384x272 doubled, 30 pictures a second, with sound)."""
import sys, os, subprocess; ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, ROOT + '/test/vicetools')
from PIL import Image, ImageDraw
from play import Vice
from film import film
SHOW = {'a1': ([80, 170, 280, 420, 490, 580, 660, 690, 717, 760, 776, 795, 820, 870, 920, 980, 1010, 1060, 1100, 1160], 56, 24),       # pictures for the sheet, seconds, first picture
        'arrive': ([40, 90, 140, 200, 280, 340, 430, 470, 500, 540, 580, 620, 640, 655, 670, 700, 720, 760, 840, 870], 14, 17.8),
        'bye': ([60, 90, 115, 170, 300, 500, 650, 800, 1000, 1100, 1200, 1300, 1420, 1500, 1560, 1620, 1660, 1700, 1760, 1950], 14, 40.5)}
def sheet(name, frames, across=5):
    v = Vice(f'{ROOT}/build/end-{name}-raw.prg', sound=False, palette='colodore'); out = []
    for f in frames: v.run_to(f); w, h, rgb = v.rgb(); out.append(Image.frombytes('RGB', (w, h), rgb))
    v.close(); down = (len(out) + across - 1) // across; s = Image.new('RGB', (across * 392 + 8, down * 280 + 8), (32, 32, 32))
    for i, p in enumerate(out): s.paste(p, (8 + i % across * 392, 8 + i // across * 280))
    s.quantize(64, dither=Image.Dither.NONE).save(f'{ROOT}/endings/{name}/kepek.png')
def movie(name, first, seconds):
    whole, out = f'{ROOT}/build/{name}-50.mp4', f'{ROOT}/endings/{name}/end-{name}.mp4'; print(film(f'{ROOT}/build/end-{name}-raw.prg', None, whole, seconds, f'f{first}', scale=2, crf=14, preset='veryfast', palette='colodore'))
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', whole, '-r', '30', '-c:v', 'libx264', '-crf', '20', '-preset', 'veryfast', '-pix_fmt', 'yuv420p', '-c:a', 'copy', '-movflags', '+faststart', out], check=True); os.remove(whole)
if __name__ == '__main__':
    n = sys.argv[1]; frames, first, seconds = SHOW[n]; sheet(n, frames)
    if len(sys.argv) < 3: movie(n, first, seconds)
