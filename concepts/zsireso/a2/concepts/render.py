#!/usr/bin/env python3
"""render.py SCENE OUT.png [width] [aa]: one scene of scenes.c, with the dragon and the rocks of gfx/title/title3d.c"""
import sys, os, subprocess; HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE + '/../../..'); W = os.environ.get('WORK', '/tmp/wk-end12'); os.makedirs(W, exist_ok=True)
def build():
    s = open(ROOT + '/gfx/title/title3d.c').read()
    def r(a, b): 
        nonlocal s; assert a in s, a; s = s.replace(a, b)
    r('static Frame F_body, F_head, F_wing[2];', 'static __thread Frame F_body, F_head, F_wing[2];'); r('static V LKEY, LDISK, LDISK2, LFILL, LUNDER;', 'static __thread V LKEY, LDISK, LDISK2, LFILL, LUNDER; static float KEYI = 2.2f, UNDER = 1, DISKI = 2.4f;')
    r('2.2f*dk*', 'KEYI*dk*'); r('2.4f*dd*sd', 'DISKI*dd*sd'); r('mul(v(1,1,.97f), 15*box)', 'mul(v(1,1,.97f), 6.8f*KEYI*box)'); r('mul(v(1,.80f,.34f), (', 'mul(v(1,.80f,.34f), UNDER*('); r('3.2f*back*band', '.8f*back*band'); r('int main(', 'int title_main(')
    r('float side = hp.z > 0 ?', 'float side = hp.z*FLIP > 0 ?'); r('g = hp.z > 0 ?', 'g = hp.z*FLIP > 0 ?'); r('static __thread V LKEY', 'static __thread float FLIP = 1; static __thread V LKEY')
    open(W + '/title3d_.c', 'w').write(s); subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-fopenmp', '-w', f'-DTITLE="{W}/title3d_.c"', HERE + '/scenes.c', '-o', W + '/scenes', '-lm'], check=True)
def render(scene, out, width=640, aa=2):
    if not os.path.exists(W + '/scenes') or os.path.getmtime(W + '/scenes') < max(os.path.getmtime(HERE + '/scenes.c'), os.path.getmtime(__file__)): build()
    subprocess.run([W + '/scenes', W + '/s.ppm', scene, str(width), str(aa)], check=True, env=dict(os.environ, OMP_NUM_THREADS='2')); from PIL import Image; Image.open(W + '/s.ppm').save(out)
if __name__ == '__main__': render(sys.argv[1], sys.argv[2], *[int(x) for x in sys.argv[3:]])
