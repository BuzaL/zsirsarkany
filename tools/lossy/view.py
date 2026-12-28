import sys; from PIL import Image
P='000000 ffffff 96282e 5bd6ce 9f2dad 41b936 2724c4 eff347 9f4815 5e3500 da5f66 474747 787878 91ff84 6864ff aeaeae'.split()
P=[tuple(int(h[i:i+2],16) for i in(0,2,4)) for h in P]
def img(bm,pre):
    b=open(bm,'rb').read(); s=open(pre+'.sc','rb').read(); c=open(pre+'.co','rb').read(); o=Image.new('RGB',(160,200))
    for i in range(8000):
        k=i//8; col=[0,s[k]>>4,s[k]&15,c[k]&15]
        for j in range(4): o.putpixel((k%40*4+j,k//40*8+i%8),P[col[b[i]>>(6-2*j)&3]])
    return o.resize((960,600),0)
if __name__=='__main__':
    L=[a.split('@') for a in sys.argv[2:]]; I=[img(a,b) for a,b in L]; n=2; o=Image.new('RGB',(960*n,610*((len(I)+1)//n)),(60,0,60))
    for i,m in enumerate(I): o.paste(m,(i%n*960,i//n*610))
    o.save(sys.argv[1])
