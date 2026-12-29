#!/usr/bin/env python3
"""Compares what VICE shows with what the program of ending A3 asked for, dot by dot (after "make end-a3"):
   check.py picture FROM TO STEP     the big picture against bitmap, matrices, sprites and their colours (frames from its beginning)
   check.py sprites FROM TO STEP     the dragon of the first scene against its sprite tables (frames from its beginning)
"""
import os, re, sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, ROOT + '/test/vicetools')
from play import *
R = ROOT + '/build/'


def picture():
    v=Vice(R+'end-a3-alone.prg', labels=R+'end-a3-raw.lbl',sound=False)
    v.run_until('play_stage'); v.run_frames(100); v.poke('scene_over', b'\1'); v.run_until('picture'); v._advance_to(100,200); v._advance_to(288,311); v.frame=0
    a,b,st=map(int,sys.argv[2:5]); v.run_to(a); I=dict(re.findall(r'^(\w+) = \$([0-9a-f]+)',open(R+'a3/assets.inc').read(),re.M)); lo=v.mem(int(I['fli_colour_lo'],16),84); hi=v.mem(int(I['fli_colour_hi'],16),84); adr=np.array([[lo[n]+256*hi[n]+5*k for k in range(5)] for n in range(84)])
    yy,xx=np.mgrid[0:168,0:320]; N=yy//2; bad=[];n=0;sh=set()
    while v.frame<b:
        v.run_until('shown'); s=v.byte('shaken'); m=np.frombuffer(v.mem(0,0x10000,'ram'),np.uint8); v._advance_to(288,311); v.frame+=1
        w,h,px=v.pixels(); f=np.frombuffer(px,np.uint8).reshape(h,w)
        sc=0x4000+(((N//21)&1)*4+(N&3))*0x400+(N//4)*40+xx//8; c=m[sc]; bit=(m[0x6000+(yy//8)*320+(xx&~7)+(yy&7)]>>(7-xx%8))&1
        X=np.clip(xx-24,0,239); k=X//48; sp=(m[0x6000+6720+((N//21)*5+k)*64+(N%21)*3+(X%48)//16]>>(7-(X%16)//2))&1; sp=np.where((xx>=24)&(xx<264),sp,0)
        e=np.where(bit==1,c>>4,np.where(sp==1,m[adr[N,k]],c&15)); e=np.where(xx<24,0,e)
        full=np.zeros((h,w),int); full[51:51+168,32+s:32+s+320]=e[:,:w-32-s if w-32-s<320 else 320]; full[:,:39]=0; full[:,343:]=0
        d=(full!=f); q=int(d.sum()); n+=1; sh.add(s)
        if q: ys,xs=np.nonzero(d); bad.append((v.frame,s,q,int(ys.min()),int(ys.max()),int(xs.min()),int(xs.max())))
        if st>1 and v.frame+st-1<b: v.run_frames(st-1)
    print('frames',n,'shifts',sorted(sh),'wrong',len(bad)); print(bad[:20]); v.close()


def sprites():
    v=Vice(R+'end-a3-alone.prg', labels=R+'end-a3-raw.lbl',sound=False)
    v.run_until('play_stage'); v._advance_to(100,200); v._advance_to(288,311); v.frame=0
    a,b,st=map(int,sys.argv[2:5]); v.run_to(a); tot=0; bad=[]; n=0
    A=v.addr('n_x')
    while v.frame<b:
        v.run_until('story'); r=v.mem('n_x',8*4+6+3+12,'ram'); ram=v.mem(0x4400,0x1c00,'ram')
        v._advance_to(288,311); v.frame+=1
        w,h,px=v.pixels(); p=np.frombuffer(px,np.uint8).reshape(h,w)
        X=[r[i]+(256 if r[32]>>i&1 else 0) for i in range(8)]; Y=r[8:16]; P=r[16:24]; C=list(r[24:32]); on=r[33]; multi=r[34]; sh=r[35]; mode=r[37]; L=r[38:41]; P2=r[41:53]
        img=np.full((h,w),-1)
        def put(i,ptr,y,col):
            for l in range(21):
                row=y+1+l-51+35
                if not 0<=row<h: continue
                d=ram[(ptr-16)*64+l*3:(ptr-16)*64+l*3+3]; bits=d[0]<<16|d[1]<<8|d[2]
                for k in range(24):
                    x=X[i]-24+32+k
                    if x>=w or x<39 or x>=343: continue
                    if multi>>i&1:
                        q=bits>>(22-(k&~1))&3; c={0:None,1:11,2:col,3:sh}[q]
                    else: c=col if bits>>(23-k)&1 else None
                    if c is not None: img[row,x]=c
        for i in range(7,-1,-1):
            if not on>>i&1: continue
            if i>=4 and mode==2: put(i,P2[8+i-4],Y[i]+42,1)
            if mode: put(i,P2[i],Y[i]+21,1 if i>=4 else C[i])
            put(i,P[i],Y[i],C[i])
        m=img>=0; m&=~((p==0)&(img==0)); d=(p!=img)&m; e=int(d.sum()); n+=1
        if e:
            ys=np.nonzero(d.any(axis=1))[0]; bad.append((v.frame,mode,e,ys.min()-35+51,ys.max()-35+51,list(L)))
        if st>1 and v.frame+st-1<b: v.run_frames(st-1)
    print('frames',n,'wrong',len(bad)); print(bad[:25]); v.close()


{'picture': picture, 'sprites': sprites}[sys.argv[1]]()
