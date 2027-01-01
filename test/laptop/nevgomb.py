"""Melyik gombbal jut el a jatekos a nevbeirasig? nevkulcs.py VALTOZAT disk|cart|tape"""
import os,sys
ver,var=sys.argv[1:3]; JAV=len(sys.argv)>3; pass
from jatek import *
n='nk-%s-%s'%(ver,var); X=['-residsamp','0']
if var!='disk': A.clear(); A.update(cimkek('game-'+var)); c=WORK.replace('/',chr(92))+r'\lemez\%s.%s'%(n,'crt' if var=='cart' else 'tap'); shutil.copyfile(MAPPA+'/jatek.'+c[-3:],c)
v=meghajto(n,'1541',ports=(0,0),extra=X) if var=='disk' else Jatek(n,(['-cartcrt',c,'+easyflashcrtwrite'] if var=='cart' else ['-autostart',c])+X,console=True,ports=(0,0))
def bot(be): q=b'JoyPort2Device'; v.cmd(0x52,struct.pack('<BB',1,len(q))+q+struct.pack('<BB',1,37 if be else 0)); v.sticks={2:0} if be else {}
try:
    for g in ('return','space','tuz'):
        for h in ((3,5,8,20) if g=='return' else (3,20)):
            v.undump(WORK.replace('/',chr(92))+r'\run\ny-menu-%s-%s.vsf'%(ver,var)); v.sticks={}; v.key(); v.run(4)
            if JAV:
                a=A['table_open']; m=v.mem(a,60); lk=A['last_key']; p=b'\x85'+bytes([lk]) if lk<256 else b'\x8d'+lk.to_bytes(2,'little'); i=m.index(p)-2; assert m[i]==0xa9; v.poke(a+i,b'\x20'+A['type_key'].to_bytes(2,'little')+b'\xea'*(len(p)-1))
            v.poke(A['set_players'],bytes([0,0,6,1,0,1,0,1])); v.key('return'); v.run(6); v.key(); v.until(lambda: v.b('state')==1,900); v.run(60); v.poke(A['score'],bytes([0,0,0x25])); v.key('stop'); v.run(6); v.key(); v.until(lambda: v.b('scene')==2,400); v.run(320)
            if g=='tuz': bot(True); v.joy(0); v.run(3); v.joy(FIRE)
            else: v.key(g)
            s=[]
            for i in range(h): v.run(1); s.append((v.b('state'),v.b('naming')))
            if g=='tuz': v.joy(0)
            else: v.key()
            for i in range(60): v.run(1); s.append((v.b('state'),v.b('naming')))
            k=[i for i,x in enumerate(s) if x==(6,1)]; print('%s %s %2d kockaig: nevbeiras %s'%(n,g,h,'%d kepkockaig volt, a vegen %s'%(len(k),'VAR A NEVRE' if s[-1]==(6,1) else 'ATUGROTTA') if k else 'NEM JOTT, allapot %d'%s[-1][0]),flush=True)
            if g=='tuz': bot(False)
finally: v.close()
