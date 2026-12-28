import sys; from PIL import Image
P='000000 ffffff 96282e 5bd6ce 9f2dad 41b936 2724c4 eff347 9f4815 5e3500 da5f66 474747 787878 91ff84 6864ff aeaeae'.split()
P=[tuple(int(h[i:i+2],16) for i in(0,2,4)) for h in P]
R=[]
for f in sys.argv[2:]:
    a=list(map(int,open(f).read().split())); n,nc=a[:2]; pos=[a[2+3*i:5+3*i] for i in range(nc)]; q=2+3*nc; row=Image.new('RGB',(4*(n*8+4),n*8+4),(40,0,40))
    for k in range(4):
        L=a[q]; d=a[q+1:q+1+L]; q+=1+L
        im=Image.new('RGB',(n*8,n*8))
        for i in range(nc*8):
            x,y,c=pos[i//8]
            for b in range(8):
                if d[i]>>(7-b)&1: im.putpixel((x*8+b,y*8+i%8),P[c])
        row.paste(im,(k*(n*8+4),0))
    R.append(row)
o=Image.new('RGB',(max(r.width for r in R),sum(r.height for r in R))); y=0
for r in R: o.paste(r,(0,y)); y+=r.height
o.resize((o.width*3,o.height*3),0).save(sys.argv[1])
