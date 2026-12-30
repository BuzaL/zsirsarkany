#!/usr/bin/env python3
"""The dragon from the side, four concepts A-D: 48 x 21 pixels in two sprites, wings in three phases, mouth shut or open. A(w, o) ... -> 21 rows of 24 dots (0 empty, 1 dark, 2 own colour, 3 white).
    rajzol.py       writes A/ ... D/: ship.txt and dragon-turn.png, as gfx/ wants them (the turning and the front view are those of ../uj)"""
import os; import numpy as np
from PIL import Image, ImageDraw
S=8; W,H=48,21; N={'.':0,'k':1,'g':2,'w':3}
class Art:
    """coordinates: pixels of the C64, 48 x 21; every dot (2 x 1) takes what covers most of it"""
    def __init__(s): s.im=Image.new('L',(W*S,H*S),0); s.d=ImageDraw.Draw(s.im)
    P=staticmethod(lambda pts:[(x*S,y*S) for x,y in pts])
    def poly(s,c,*pts): s.d.polygon(s.P(pts),fill=N[c]); return s
    def oval(s,c,x,y,rx,ry): s.d.ellipse([(x-rx)*S,(y-ry)*S,(x+rx)*S,(y+ry)*S],fill=N[c]); return s
    def limb(s,c,*pts):                       # (x, y, radius)... a smooth thick curve
        p=np.array(pts,float); t=np.linspace(0,len(p)-1,60); q=np.array([[cr(p[:,k],u) for k in range(3)] for u in t])
        for x,y,r in q: s.oval(c,x,y,max(r,.3),max(r,.3))
        return s
    def line(s,c,w,*pts): s.d.line(s.P(pts),fill=N[c],width=int(w*S)); return s
    def dots(s,wt=(1,1.0,1,1.1)):
        a=np.asarray(s.im).reshape(H,S,W//2,2*S).transpose(0,2,1,3).reshape(H,W//2,-1); n=np.stack([(a==k).mean(2)*wt[k] for k in range(4)],2); return n.argmax(2)
def cr(v,u):
    i=min(int(u),len(v)-2); f=u-i; a,b,c,d=v[max(i-1,0)],v[i],v[i+1],v[min(i+2,len(v)-1)]; return .5*(2*b+(c-a)*f+(2*a-5*b+4*c-d)*f*f+(3*b-a-3*c+d)*f**3)
def put(a,x,y,rows):                          # drawn by hand on top: ' ' leaves what is there
    for j,r in enumerate(rows.strip('\n').split('\n')):
        for i,c in enumerate(r):
            if c!=' ': a[y+j,x+i]=N[c]
    return a
def wing(a,root,tips,ribs=True,c='g'):
    # root=(x0,y0),(x1,y1) on the back; tips: finger ends, front to back
    r0,r1=root; pts=[r1]+[]; 
    out=[r1]
    for i,t in enumerate(tips):
        out.append(t)
        if i<len(tips)-1: n=tips[i+1]; m=((t[0]+n[0])/2,(t[1]+n[1])/2); out.append((m[0]+(r0[0]-m[0])*.32,m[1]+(r0[1]-m[1])*.32))
    out.append(r0); a.poly(c,*out)
    if ribs:
        for t in (tips[1:2] if tips[0][1] > 12 else tips[1:]): a.line('k',.9,r1,t)
    a.line('k',1.0,r1,tips[0]); return a
R=lambda t:t.strip('\n')
def tail(a,pts,tip): a.limb('g',*pts); a.poly('g',*tip)
def join(d,h,o,op,at,dy=0): d[:,12:]=np.where(d[:,12:]*0==0,d[:,12:],0); put(d,12,dy,h); (put(d,12,at+dy,op) if o else 0); return d
TIP = 'g   \ngg  \nggg \n gg \n gg '                   # the point of the tail
def stripes(d,x0,x1,y0,y1,step=2,ph=0):        # dark lines on the white belly
    for y in range(y0,y1):
        for x in range(x0,x1):
            if d[y,x]==3 and (x%step==0 if ph is None else (x-(y+ph)//2)%step==0): d[y,x]=1
    return d
def A(w,o):
    a=Art(); tail(a,[(2.5,12,.9),(6,15,1.2),(13,13.6,3.6),(20,13.4,4.6),(26,11.8,3.6),(29,8,3)],[(3,12),(2,10),(4,12)])
    a.limb('w',(12,17,.4),(18,18,1.6),(25,16.4,1.8),(29,13,1)); a.limb('g',(13,17,1.1),(9,19.3,.9),(6,19,.6))
    wing(a,((12,11.5),(23,10)),[[(14,.4),(6,1),(2.5,7.5)],[(11,3),(2,4.5),(2.5,10.5)],[(16,20.8),(8.5,20.6),(5,15)]][w]); d=stripes(a.dots(),5,12,15,21,3,None)
    put(d,0,6,TIP); return join(d,R("""
ww..........
.www..w.....
..www.ww....
..kwwggwgg..
..gggggggg..
..ggkwwkgg..
..gkwwwwkg..
..gkwwkkggg.
.ggkwwkkgggg
.ggkwwwwggkg
ggggkwwkgggg
gggggggggggg
gggkkkkkkkkk
.ggggwkwkwkw
.ggggggggggg
..kgwwwwwww.
...kkkkkkk..
"""),o,R("""
.ggkwwwwggkg
ggggkwwkgwgw
ggggggkkwkwk
gggkkk......
.gggkkw.w.w.
..gggkkwkwkw
..kggggggggg
...kgwwwwww.
....kkkkkk..
"""),9)
def B(w,o):
    a=Art(); tail(a,[(3,18,.9),(6.5,16.5,1.2),(13,13.8,3.2),(20,13.6,4),(26,11.8,2.9),(29,8,2.5)],[(5.6,18.8),(4.4,15),(0,19.6)])
    a.limb('w',(14,17,.5),(19,17.3,1),(24,16,1),(28.6,12.5,.7)); wing(a,((12,12),(22,11)),[[(15,0.5),(6,1),(2,8)],[(12,3),(2,5),(2,11.5)],[(17,20.8),(9,20.8),(6,15.5)]][w]); d=a.dots()
    for x,y in((11,6),(10,8)): d[y,x]=3; d[y+1,x]=2
    return join(d,R("""
ww..........
.www..w.....
..wwwgww....
..kwwggwgg..
..ggggkkkk..
.ggggkwwkgg.
.ggggkwwkggg
gggggggggwkg
gggggggggggg
ggggkkkkkkkk
ggkkgwkkwkkw
gggggwgggggg
..gggggggggg
.kggwwwwwww.
...kkkkkkk..
"""),o,R("""
gggggggggwkg
gggggggwgwgw
ggggkkkkwkwk
gggkk.......
ggggkkw.w.w.
..gggkkwkwkw
..kggggggggg
...kgwwwwww.
.....kkkkk..
"""),7,1)
def bones(a,root,tips):
    r0,r1=root; out=[r1]
    for i,t in enumerate(tips):
        out.append(t)
        if i<len(tips)-1: n=tips[i+1]; m=((t[0]+n[0])/2,(t[1]+n[1])/2); out.append((m[0]+(r0[0]-m[0])*.3,m[1]+(r0[1]-m[1])*.3))
    a.poly('g',*out,r0); [a.line('w',1.0,r1,t) for t in tips[:-1]]; a.line('k',1,r0,r1); return a
def C(w,o):
    a=Art(); tail(a,[(3,10,.9),(6.5,14,1.1),(13,15.4,2.8),(20,15.2,3.6),(25.5,13,2.6),(28,10,2),(31,7.5,2)],[(5.8,10.4),(0,10.6),(2.4,5.4)])
    a.limb('w',(15,18.4,.5),(20,18.6,.9),(25,16.8,1),(28.4,12.5,.7)); a.limb('g',(17,17.5,.9),(13,19.8,.8),(10.5,19.6,.6))
    bones(a,((12,14.5),(23,12.5)),[[(18,.2),(8,0),(4.5,6.5)],[(12,2),(3,4),(4.5,11)],[(17,20.6),(8,20.8),(5.5,15.5)]][w]); d=a.dots()
    return join(d,R("""
............
.ww.........
..www.w.....
...wwgwwg...
..kggggkkk..
..gggkwwwk..
.kgggkwwkkg.
.ggggkwwkggg
.gggggggggkg
..ggkkkkkkkk
.kgggwkwkwkw
.ggggggggggg
gggkgwwwwww.
wg...kkkkk..
g...........
"""),o,R("""
.ggggkwwkggg
.gggggggggkg
..gggkkgwgwg
.kgggkkkwkwk
.ggggkk.....
ggggkkww.w.w
wg.gggkkwkwk
g...gggggggg
.....kwwwww.
"""),6,1)
def D(w,o):
    a=Art(); tail(a,[(3,8,.9),(4.6,12,1.4),(12,13.5,4.4),(19,13.4,6.2),(26,12,5),(30,8,3.4)],[(3,9),(2,9),(3,8)])
    a.limb('w',(13,17.6,.8),(19,17.4,3),(26,15.5,2.6),(30,12.5,1)); 
    wing(a,((13,8.4),(21,7.4)),[[(13.5,.4),(8,.6),(6,4.8)],[(11,1.6),(5.5,3),(6.5,7)],[(15.5,16),(9.5,16),(7,11.5)]][w]); d=stripes(a.dots(),4,16,11,21,4); d[:9,:4]=0; put(d,0,4,TIP)
    return join(d,R("""
ww..........
.www..w.....
..www.ww....
..kwwgggwg..
..gggkwwkgg.
..ggkwwwwkg.
.gggkwwkkkgg
.gggkwwkkggg
ggggkwwwwgkg
gggggkwwkggg
gggkgggggggg
ggggkkkkkkkk
  ggggwggggw
  ..gwwggwwg
    kgggggg.
    .kkkkk..
"""),o,R("""
ggggkwwwwgkg
gggggkwwkwgw
gggkggkkkwkw
ggggkk......
  gggkkw..w.
  ..gkkkwwkw
    kggggggg
    .kwwwww.
"""),8)
C4=(A,B,C,D)
def write(name,f,front,folder):
    """a concept as gfx/ship.txt and gfx/sheets/dragon-turn.png"""
    ch='.kgw'; p=[f(w,0) for w in range(3)]; q=f(1,1); o=open(HERE+'/../../../gfx/ship.txt').read(); o=o[:o.index('@TAIL0')]
    for n,a in (('TAIL0',p[0][:,:12]),('TAIL1',p[1][:,:12]),('TAIL2',p[2][:,:12]),('HEAD0',p[0][:,12:]),('HEAD1',q[:,12:])): o+='@'+n+'\n'+'\n'.join(''.join(ch[v] for v in r) for r in a)+'\n'
    os.makedirs(folder,exist_ok=True); open(folder+'/ship.txt','w').write(o); im=Image.open(front).convert('RGB'); col=[(0,0,0),(71,71,71),(65,185,54),(255,255,255)]
    for i,a in ((0,p[1]),(4,p[1][:,::-1])):
        for y in range(21):
            for x in range(48): im.putpixel((1+i*49+x,1+y),col[a[y,x//2]])
    im.save(folder+'/dragon-turn.png')
HERE=os.path.dirname(os.path.abspath(__file__))
if __name__=='__main__':
    for n,f in zip('ABCD',C4): write(n,f,HERE+'/../uj/dragon-turn.png',HERE+'/'+n)
