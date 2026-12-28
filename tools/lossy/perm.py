import sys; b=open(sys.argv[1],'rb').read(); o=bytearray(8000); inv=sys.argv[3]=='inv'
for i in range(8000):
    c=i//8%25*40+i//200; p=c*8+i%8
    if inv: o[p]=b[i]
    else: o[i]=b[p]
open(sys.argv[2],'wb').write(o)
