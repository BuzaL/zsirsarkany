#!/usr/bin/env python3
"""Draws the pictures of camp.c: draw.py STAGE SAND PHASE SHUT OUT.png [width] [aa]"""
import sys, os, subprocess; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + '/../concepts'); import render as concepts
W = concepts.W; BIN = W + '/campfire'
def build():
    concepts.build(); s = open(W + '/title3d_.c').read(); a = 'dot(eq, cut) + .02f'; assert s.count(a) == 1
    open(W + '/campdragon.c', 'w').write('static float SHUT;\n' + s.replace(a, a + ' - SHUT')); subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-fopenmp', '-w', f'-DTITLE="{W}/campdragon.c"', HERE + '/camp.c', '-o', BIN, '-lm'], check=True)
def render(stage, sand, phase, shut, out, width=640, aa=2):
    if not os.path.exists(BIN) or os.path.getmtime(BIN) < os.path.getmtime(HERE + '/camp.c'): build()
    t = f'{W}/c{stage}{sand}{phase}{shut}.ppm'; subprocess.run([BIN, t, str(stage), str(sand), str(phase), str(shut), str(width), str(aa)], check=True, env=dict(os.environ, OMP_NUM_THREADS='2')); from PIL import Image; Image.open(t).save(out); os.remove(t)
if __name__ == '__main__': render(int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), sys.argv[5], *[int(x) for x in sys.argv[6:]])
