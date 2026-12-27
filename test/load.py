# How many frames the game misses in every part of the song: load.py ROUND [god]
import sys; import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from robot import *
import collections
rd=int(sys.argv[1]); god=len(sys.argv)>2
v=Vice(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/build/game-raw.prg',labels=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/build/game.lbl',sound=False)
v.run_frames(60); v.joy(16); v.run_frames(4); v.joy(0); v.poke('round',rd)
r=Robot(v); f=0; mx=0; hits=[]; prev=0; lost=collections.Counter(); og=3; prog=[]
while f<2900:
    v.joy(r.think()); v.run_frames(2); f+=2
    _,_,_,mode,_,g=r.sees(); l=g('lost'); b=v.byte('music_bar'); lost[g('part')]+=(l-prev)&255; prev=l
    n=sum(1 for q in v.mem('r_kind',30) if q); mx=max(mx,n)
    gr=g('grease')
    if gr<og: hits.append(b)
    og=gr
    if god and gr<3: v.poke('grease',3); og=3
    if mode and not prog: prog=[f,b,mode]
print('round',rd,'lost per part',dict(lost),'most rocks',mx,'hits in bars',hits,'end',prog,'score',v.mem('score',3)[::-1].hex()); v.close()
