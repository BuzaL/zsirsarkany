#!/usr/bin/env python3
"""All variants of the red zone, one after the other: redzone.mp4 (30 pictures a second, with the 6581's sound) and kepek.png.   film.py [sheet]"""
import os, subprocess, sys; HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE + '/../..'); sys.path.insert(0, ROOT + '/test/vicetools')
from PIL import Image
from play import Vice, Script
from film import film
B = ROOT + '/build/redzone/redzone'; joy, shots = [], []
v = Vice(B + '-raw.prg', labels=B + '.lbl', sound=False, palette='colodore'); v.run_to(60)
def shot(): w, h, rgb = v.rgb(); shots.append(Image.frombytes('RGB', (w, h), rgb))
while not v.byte('front_on'): v.run_frames(1)
first = v.frame - 45
for k in range(1, 6):
    while v.byte('variant') != k or not v.byte('front_on') or v.byte('ending'): v.run_frames(1)
    for x in (128, 100, 72):
        while v.byte('front_x') > x: v.run_frames(1)
        shot()
    while v.byte('ending') < 45: v.run_frames(1)
    shot()
    while v.byte('music_bar') < 53 or v.byte('music_tick') < 20: v.run_frames(1)
    print('variant', k, 'ends in picture', v.frame, flush=True); joy += [[v.frame, 16], [v.frame + 4, 0]]; v.joy(16); v.run_frames(4); v.joy(0)          # the button: the next one
last = joy[-2][0]; v.close(); print('film from', first, 'to', last, joy)
w, h = shots[0].size; s = Image.new('RGB', (4 * (w + 6) + 6, 5 * (h + 6) + 6), (60, 60, 60)); [s.paste(p, (6 + i % 4 * (w + 6), 6 + i // 4 * (h + 6))) for i, p in enumerate(shots)]; s.quantize(48, dither=Image.Dither.NONE).save(HERE + '/kepek.png')
if 'sheet' in sys.argv: sys.exit()
tmp = B + '-50.mp4'; print(film(B + '-raw.prg', Script({'joy': joy}), tmp, (last - first) / 50, f'f{first}', scale=2, crf=14, preset='veryfast', palette='colodore'))
subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', tmp, '-r', '30', '-c:v', 'libx264', '-crf', '20', '-preset', 'veryfast', '-pix_fmt', 'yuv420p', '-c:a', 'copy', '-movflags', '+faststart', HERE + '/redzone.mp4'], check=True); os.remove(tmp)
