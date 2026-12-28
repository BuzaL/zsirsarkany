// lossy.c: changes single bytes of a multicolour bitmap so that the LZ packer finds longer matches, where the eye hardly sees it
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#define N 8000
#define W 160
#define H 200
typedef unsigned char u8;
u8 B[N],P0[N],sc[1000],co[1000],best[N]; float pal[16][3];
static const char*PALS="000000 ffffff 96282e 5bd6ce 9f2dad 41b936 2724c4 eff347 9f4815 5e3500 da5f66 474747 787878 91ff84 6864ff aeaeae";
static float lin(float v){v/=255;return v<=.04045f?v/12.92f:powf((v+.055f)/1.055f,2.4f);}
float T[H][W][3],E[H][W][3],G[H][W][3]; // target, difference, gradient K*E
#define RX 3
#define RY 4
float K[2*RY+1][2*RX+1]; float keep=.06,chroma=.8; float wt[H][W];
static float D[N][256]; int lw[8],sw[8]; int lb[8],sb[8]; u8 costL[N+1],costS[N+1]; u8 gam[N+2];
static inline float*colr(int cell,int v){int c=v==0?0:v==1?sc[cell]>>4:v==2?sc[cell]&15:co[cell]&15;return pal[c];}
void diff(void){for(int i=0;i<N;i++){int c=i/8%25*40+i/200,y=c/40*8+i%8,x=c%40*4;for(int k=0;k<4;k++){float*p=colr(c,B[i]>>(6-2*k)&3);for(int j=0;j<3;j++)E[y][x+k][j]=p[j]-T[y][x+k][j];}}
 for(int y=0;y<H;y++)for(int x=0;x<W;x++)for(int j=0;j<3;j++){float s=0;for(int dy=-RY;dy<=RY;dy++){int yy=y+dy;if(yy<0||yy>=H)continue;for(int dx=-RX;dx<=RX;dx++){int xx=x+dx;if(xx<0||xx>=W)continue;s+=K[dy+RY][dx+RX]*E[yy][xx][j];}}G[y][x][j]=s;}}
double energy(void){double s=0;for(int y=0;y<H;y++)for(int x=0;x<W;x++)for(int j=0;j<3;j++)s+=E[y][x][j]*G[y][x][j];return s;}
void tables(void){for(int i=0;i<N;i++){int c=i/8%25*40+i/200,y=c/40*8+i%8,x=c%40*4;float g[4][4][3]; // delta for pixel k value v
  float lnr[4][4];for(int k=0;k<4;k++)for(int v=0;v<4;v++){float s=0;float*p=colr(c,v);for(int j=0;j<3;j++){g[k][v][j]=p[j]-T[y][x+k][j]-E[y][x+k][j];s+=2*g[k][v][j]*G[y][x+k][j];}lnr[k][v]=s;}
  float q[4][4][4][4];for(int a=0;a<4;a++)for(int b=a;b<4;b++)for(int v=0;v<4;v++)for(int w=0;w<4;w++){float s=0;for(int j=0;j<3;j++)s+=g[a][v][j]*g[b][w][j];q[a][b][v][w]=s*K[RY][RX+b-a]*(a==b?1:2);}
  float mn=1e9;for(int v=0;v<256;v++){int p[4]={v>>6,v>>4&3,v>>2&3,v&3};float s=0;for(int a=0;a<4;a++){s+=lnr[a][p[a]];for(int b=a;b<4;b++)s+=q[a][b][p[a]][p[b]];}D[i][v]=s;if(s<mn)mn=s;}
  for(int v=0;v<256;v++)D[i][v]-=mn;}}
typedef struct{float c;int from,size,off;char type,fs;}S; S st[N+1][2]; // 0 after match, 1 after literals
static inline void put(int p,int t,float c,int from,int fs,int size,int off,int type){S*s=&st[p][t];if(c<s->c){s->c=c;s->from=from;s->size=size;s->off=off;s->type=type;s->fs=fs;}}
float mu;
void pass(void){for(int i=0;i<=N;i++)st[i][0].c=st[i][1].c=1e18;st[0][0].c=0;st[0][0].off=0;static float lit[N];for(int i=0;i<N;i++){float m=1e9;for(int v=0;v<256;v++)if(D[i][v]<m)m=D[i][v];lit[i]=m;(void)0;}
 for(int p=0;p<N;p++){S m=st[p][0],l=st[p][1];
  if(m.c<1e17)put(p+1,1,m.c+10+mu*lit[p],p,0,1,m.off,0);
  if(l.c<1e17){put(p+1,1,l.c+8+gam[l.size+1]-gam[l.size]+mu*lit[p],l.from,0,l.size+1,l.off,0);}
  if(!p)continue; float c0=m.c<l.c?m.c:l.c;int f0=m.c<l.c?0:1;
  if(l.c<1e17&&l.off){int o=l.off;float d=0;for(int L=1;p+L<=N;L++){int s=p-o+(L-1)%o;d+=mu*D[p+L-1][B[s]];if(d>8*L+24)break;put(p+L,0,l.c+1+gam[L]+d,p,1,L,o,2);}}
  for(int o=1;o<=p;o++){if(costL[o]==255)break;float d=0;int cs=costS[o];int s=p-o;for(int L=1;p+L<=N;L++){d+=mu*D[p+L-1][B[s]];if(++s==p)s=p-o;if(d>7*L+6)break;if(L==1)continue;if(L==2){if(cs!=255)put(p+2,0,c0+2+cs+d,p,f0,2,o,1);}else put(p+L,0,c0+1+costL[o]+gam[L-1]+d,p,f0,L,o,1);}}
 }}

static double setb(int a,int nv){ // change one byte, keep E and G exact, return the change of the energy
 int c=a/8%25*40+a/200,y=c/40*8+a%8,x=c%40*4;double r=0;int ov=B[a];if(ov==nv)return 0;for(int k=0;k<4;k++){int o=ov>>(6-2*k)&3,n=nv>>(6-2*k)&3;if(o==n)continue;float*p=colr(c,o),*q=colr(c,n);float d[3];for(int j=0;j<3;j++){d[j]=q[j]-p[j];r+=2*d[j]*G[y][x+k][j]+d[j]*d[j]*K[RY][RX];E[y][x+k][j]+=d[j];}
  for(int dy=-RY;dy<=RY;dy++){int yy=y+dy;if(yy<0||yy>=H)continue;for(int dx=-RX;dx<=RX;dx++){int xx=x+k+dx;if(xx<0||xx>=W)continue;float w=K[dy+RY][dx+RX];for(int j=0;j<3;j++)G[yy][xx][j]+=w*d[j];}}}
 B[a]=nv;return r;}
float slack=1.3;int nacc,nrej;
void rebuild(void){static S tk[N];int n=0,p=N,t=st[N][0].c<st[N][1].c?0:1;while(p>0){S s=st[p][t];if(s.type==0)s.fs=0;tk[n++]=s;p=s.from;t=s.fs;}
 nacc=nrej=0;static u8 old[N],B0[N];memcpy(B0,B,N);for(int i=n-1;i>=0;i--){S s=tk[i];if(s.type==0){for(int k=0;k<s.size;k++){int a=s.from+k,b=B[a];setb(a,b);}continue;}
  double est=0,tr=0;int o=s.off;for(int k=0;k<s.size;k++){int a=s.from+k;old[k]=B[a];est+=D[a][B0[s.from-o+k%o]]-D[a][B[a]];}
  for(int k=0;k<s.size;k++)tr+=setb(s.from+k,B[s.from+k-o]);
  if(mu*tr>mu*(est>0?est*slack:0)+1.0){for(int k=s.size-1;k>=0;k--)setb(s.from+k,old[k]);nrej++;}else nacc++;}}
int main(int c,char**v){ // lossy prefix out mu widths(16)
 char f[300];FILE*F;const char*e[3]={"bm","sc","co"};void*q[3]={P0,sc,co};int z[3]={N,1000,1000};for(int i=0;i<3;i++){sprintf(f,"%s.%s",v[1],e[i]);F=fopen(f,"rb");if(fread(q[i],1,z[i],F)!=z[i])return 1;fclose(F);}
 mu=atof(v[3]);float target=mu;for(int i=0;i<8;i++){lw[i]=atoi(v[4+i]);sw[i]=atoi(v[12+i]);}
 memset(costL,255,sizeof costL);memset(costS,255,sizeof costS);{int b=1;for(int i=0;i<8;i++){for(int o=b;o<b+(1<<lw[i])&&o<=N;o++)costL[o]=3+lw[i];b+=1<<lw[i];}b=1;for(int i=0;i<8;i++){for(int o=b;o<b+(1<<sw[i])&&o<=N;o++)costS[o]=3+sw[i];b+=1<<sw[i];}}
 for(int i=1;i<=N+1;i++){int b=31-__builtin_clz(i);gam[i]=2*b+1;}
 for(int i=0;i<16;i++){unsigned x;sscanf(PALS+7*i,"%x",&x);float r=lin(x>>16),g=lin(x>>8&255),b=lin(x&255);float l=cbrtf(.4122214708f*r+.5363325363f*g+.0514459929f*b),m=cbrtf(.2119034982f*r+.6806995451f*g+.1073969566f*b),s=cbrtf(.0883024619f*r+.2817188376f*g+.6299787005f*b);
  pal[i][0]=.2104542553f*l+.793617785f*m-.0040720468f*s;pal[i][1]=chroma*(1.9779984951f*l-2.428592205f*m+.4505937099f*s);pal[i][2]=chroma*(.0259040371f*l+.7827717662f*m-.808675766f*s);}
 {float hx[2]={0},h[7][5],s=0;(void)hx;float a[9][7];memset(a,0,sizeof a);float sx=.75,sy=1.1; // eye: gaussian; K = its autocorrelation
  for(int y=0;y<=2*RY;y++)for(int x=0;x<=2*RX;x++){float dy=y-RY,dx=x-RX;K[y][x]=expf(-dx*dx/(4*sx*sx)-dy*dy/(4*sy*sy));}
  for(int y=0;y<=2*RY;y++)for(int x=0;x<=2*RX;x++)s+=K[y][x];for(int y=0;y<=2*RY;y++)for(int x=0;x<=2*RX;x++)K[y][x]/=s;K[RY][RX]+=keep;(void)h;}
 memcpy(B,P0,N);for(int i=0;i<N;i++){int cc=i/8%25*40+i/200,y=cc/40*8+i%8,x=cc%40*4;for(int k=0;k<4;k++)memcpy(T[y][x+k],colr(cc,B[i]>>(6-2*k)&3),12);}
 double bo=1e18;int it=atoi(v[20]);for(int i=0;i<it;i++){mu=i<it-6?target*(1+3.0*(it-6-i)/(it-6)):target;diff();tables();pass();float x=st[N][0].c<st[N][1].c?st[N][0].c:st[N][1].c;rebuild();diff();double en=energy();
  // the true rate: what this state would cost without any further change is close to x minus the distortion paid; keep the last
  fprintf(stderr,"%d mu %.0f cost %.0f energy %.4f acc %d rej %d\n",i,mu,x,en,nacc,nrej);(void)bo;}
 F=fopen(v[2],"wb");fwrite(B,1,N,F);fclose(F);}
