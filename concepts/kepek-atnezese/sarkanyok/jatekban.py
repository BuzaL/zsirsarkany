#!/usr/bin/env python3
"""The same moments of real rounds with every dragon"""
import sys,re; sys.argv=['x','/tmp/sarkany/play','/tmp/uj/build']; src=open('concepts/kepek-atnezese/ugyanaz.py').read(); src=src[:src.index('def both(')]; __file__='concepts/kepek-atnezese/ugyanaz.py'; exec(compile(src,'u','exec'))
sys.path.insert(0,'concepts/kepek-atnezese/sarkanyok'); import rajzol as c3
def sprite(a): return [int(v) for v in ((a.reshape(21,3,4)*[64,16,4,1]).sum(2)).reshape(-1)]
def dragon(f):
    m=g.ram
    p=[f(w,0) for w in range(3)]; q=f(1,1); T,H,TL,HL=[C['DR_'+k] for k in('TAIL_R','HEAD_R','TAIL_L','HEAD_L')]
    for i in range(3): m[0xd000+(T+i)*64:0xd000+(T+i)*64+63]=sprite(p[i][:,:12]); m[0xd000+(TL+i)*64:0xd000+(TL+i)*64+63]=sprite(p[i][:,:12][:,::-1])
    for i,a in enumerate((p[0],q)): m[0xd000+(H+i)*64:0xd000+(H+i)*64+63]=sprite(a[:,12:]); m[0xd000+(HL+i)*64:0xd000+(HL+i)*64+63]=sprite(a[:,12:][:,::-1])
def each(name,frames,joy):
    for t in ['now',*'ABCD']:
        def go():
            if t!='now': patch(); dragon(getattr(c3,t))
            g.L.joy_raw(2,joy)
            for n in frames:
                for _ in range(n): alive(); g.run_frames(1)
                k=globals().setdefault('kk',{}); k[t]=k.get(t,0)+1; save(g,f'{name}_{t}_{k[t]}')
        part(go)
for c in (0,4,3,7):
    def go(): begin(1,0,colour=c,level=2); ride({0:330,4:300,3:352,7:318}[c]); each(f'c{c}',(9,5,5,5),FIRE)
    part(go)
