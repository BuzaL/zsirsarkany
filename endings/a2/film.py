#!/usr/bin/env python3
"""A2 (make end-a2): contact sheet and film with sound, 30 pictures a second -> sivatag.png, .mp4"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import look, subprocess
from film import film
for n,out in (('a2','sivatag'),):
    d=f'{look.ROOT}/endings/a2'; frames=[40,110,180,240,290,336,350,366,392,420,446,520,640,740,900,1009,1025,1031,1039,1097,1267,1367,1500,1680,1947]
    v=look.Vice(f'{look.ROOT}/build/end-{n}-raw.prg',sound=False,palette='colodore'); ims=[]
    for f in frames: v.run_to(f); w,h,r=v.rgb(); ims.append(look.Image.frombytes('RGB',(w,h),r))
    v.close(); s=look.Image.new('RGB',(5*392+8,5*280+8),(32,32,32))
    for i,p in enumerate(ims): s.paste(p,(8+i%5*392,8+i//5*280))
    s.quantize(64,dither=look.Image.Dither.NONE).save(f'{d}/{out}.png')
    t=f'{look.ROOT}/build/{out}-50.mp4'; print(film(f'{look.ROOT}/build/end-{n}-raw.prg',None,t,39,'f10',scale=2,crf=14,preset='veryfast',palette='colodore'),flush=True)
    subprocess.run(['ffmpeg','-y','-v','error','-i',t,'-r','30','-c:v','libx264','-crf','20','-preset','veryfast','-pix_fmt','yuv420p','-c:a','copy','-movflags','+faststart',f'{d}/{out}.mp4'],check=True); os.remove(t)
