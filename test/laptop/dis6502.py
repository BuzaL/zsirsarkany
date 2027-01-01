"""dis6502.py RAM LBL KEZDET VEG : egyszeru visszafejto cimkekkel"""
import sys
T={}
def d(s,mode):
    for q in s.split(): T[int(q[:2],16)]=(q[3:],mode)
d('69:adc 29:and c9:cmp e0:cpx c0:cpy 49:eor a9:lda a2:ldx a0:ldy 09:ora e9:sbc','#')
d('65:adc 25:and 06:asl 24:bit c5:cmp e4:cpx c4:cpy c6:dec 45:eor e6:inc a5:lda a6:ldx a4:ldy 46:lsr 05:ora 26:rol 66:ror e5:sbc 85:sta 86:stx 84:sty','z')
d('75:adc 35:and 16:asl d5:cmp d6:dec 55:eor f6:inc b5:lda b4:ldy 56:lsr 15:ora 36:rol 76:ror f5:sbc 95:sta 94:sty','zx'); d('b6:ldx 96:stx','zy')
d('6d:adc 2d:and 0e:asl 2c:bit cd:cmp ec:cpx cc:cpy ce:dec 4d:eor ee:inc 4c:jmp 20:jsr ad:lda ae:ldx ac:ldy 4e:lsr 0d:ora 2e:rol 6e:ror ed:sbc 8d:sta 8e:stx 8c:sty','a')
d('7d:adc 3d:and 1e:asl dd:cmp de:dec 5d:eor fe:inc bd:lda bc:ldy 5e:lsr 1d:ora 3e:rol 7e:ror fd:sbc 9d:sta','ax'); d('79:adc 39:and d9:cmp 59:eor b9:lda be:ldx 19:ora f9:sbc 99:sta','ay')
d('61:adc 21:and c1:cmp 41:eor a1:lda 01:ora e1:sbc 81:sta','ix'); d('71:adc 31:and d1:cmp 51:eor b1:lda 11:ora f1:sbc 91:sta','iy'); d('6c:jmp','i')
d('90:bcc b0:bcs f0:beq 30:bmi d0:bne 10:bpl 50:bvc 70:bvs','r')
d('0a:asl 00:brk 18:clc d8:cld 58:cli b8:clv ca:dex 88:dey e8:inx c8:iny 4a:lsr ea:nop 48:pha 08:php 68:pla 28:plp 2a:rol 6a:ror 40:rti 60:rts 38:sec f8:sed 78:sei aa:tax a8:tay ba:tsx 8a:txa 9a:txs 98:tya','')
m=open(sys.argv[1],'rb').read(); N={}
for l in open(sys.argv[2]):
    if l.startswith('al ') and '__' not in l: N.setdefault(int(l.split()[1],16),l.split()[2][1:])
a,e=int(sys.argv[3],16),int(sys.argv[4],16)
while a<e:
    o=m[a]; n,k=T.get(o,('???',None)); s=3 if k in('a','ax','ay','i') else 1 if k in('',None) else 2; v=m[a+1]|(m[a+2]<<8 if s==3 else 0) if s>1 else 0
    if k=='r': v=(a+2+(v^128)-128)&65535
    t={'':'',None:'','#':'#$%02x'%v}.get(k,'%s$%04x%s %s'%('(' if k in('ix','iy','i') else '',v,{'zx':',x','ax':',x','zy':',y','ay':',y','ix':',x)','iy':'),y','i':')'}.get(k,''),N.get(v,'')))
    print('%04x %-9s%-14s %s %s'%(a,m[a:a+s].hex(' '),N.get(a,'')[:14],n,t)); a+=s
