#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
typedef unsigned char u8;
#define R 3
int n,nc,cx[128],cy[128],cc[128],len[4];u8 B[4][1100];float T[4][112][112],E[4][112][112],G[4][112][112],K[2*R+1][2*R+1],lum[16];
static float D[1100][256];
static const float LU[16]={0,1,.42,.8,.5,.68,.37,.93,.5,.4,.63,.4,.57,.9,.6,.75}; // OKLab lightness, rounded
void grad(int k){for(int y=0;y<n*8;y++)for(int x=0;x<n*8;x++){float s=0;for(int dy=-R;dy<=R;dy++)for(int dx=-R;dx<=R;dx++){int yy=y+dy,xx=x+dx;if(yy<0||xx<0||yy>=n*8||xx>=n*8)continue;s+=K[dy+R][dx+R]*E[k][yy][xx];}G[k][y][x]=s;}}
double setb(int k,int i,int nv){int c=i/8,y=cy[c]*8+i%8;double r=0;int ch=B[k][i]^nv;for(int b=0;b<8;b++)if(ch>>(7-b)&1){int x=cx[c]*8+b;float d=(nv>>(7-b)&1?1:-1)*LU[cc[c]];r+=2*d*G[k][y][x]+d*d*K[R][R];for(int dy=-R;dy<=R;dy++)for(int dx=-R;dx<=R;dx++){int yy=y+dy,xx=x+dx;if(yy<0||xx<0||yy>=n*8||xx>=n*8)continue;G[k][yy][xx]+=d*K[dy+R][dx+R];}E[k][y][x]+=d;}B[k][i]=nv;return r;}
void tables(int k){for(int i=0;i<len[k];i++){if(i>=nc*8){for(int v=0;v<256;v++)D[i][v]=v==B[k][i]?0:1e6;continue;}int c=i/8,y=cy[c]*8+i%8;for(int v=0;v<256;v++){int ch=v^B[k][i];float s=0,d[8];for(int b=0;b<8;b++){d[b]=ch>>(7-b)&1?(v>>(7-b)&1?1:-1)*LU[cc[c]]:0;if(d[b])s+=2*d[b]*G[k][y][cx[c]*8+b];}
  for(int a=0;a<8;a++)if(d[a])for(int b=a;b<8&&b<=a+R;b++)s+=d[a]*d[b]*K[R][R+b-a]*(a==b?1:2);D[i][v]=s;}}}
float mu;typedef struct{int l,type,arg;}St;St step[1100];float best[1101];
void one(int k){grad(k);tables(k);int L=len[k];best[L]=1;static u8 O[1100];memcpy(O,B[k],L);int pl=k?len[k-1]:0;
 for(int i=L-1;i>=0;i--){best[i]=1e18;
  for(int r=1;r<=63&&i+r<=L;r++){float c=1+r+best[i+r];if(c<best[i]){best[i]=c;step[i]=(St){r,0,0};}}
  for(int d=1;d<=255&&d<=i;d++){float s=0;for(int l=1;l<=66&&i+l<=L;l++){s+=mu*D[i+l-1][O[i-d+(l-1)%d]];if(s>l+3)break;if(l>=3&&2+s+best[i+l]<best[i]){best[i]=2+s+best[i+l];step[i]=(St){l,1,d};}}}
  if(k)for(int q=-128;q<128;q++){if(i+q<0)continue;float s=0;for(int l=1;l<=65&&i+l<=L&&i+q+l<=pl;l++){s+=mu*D[i+l-1][B[k-1][i+q+l-1]];if(s>l+3)break;if(l>=2&&2+s+best[i+l]<best[i]){best[i]=2+s+best[i+l];step[i]=(St){l,2,q};}if(!q&&l<=64&&1+s+best[i+l]<best[i]){best[i]=1+s+best[i+l];step[i]=(St){l,2,q};}}}}
 for(int i=0;i<L;i+=step[i].l){St s=step[i];if(!s.type)continue;double tr=0,est=0;u8 old[70];for(int j=0;j<s.l;j++){int a=i+j;old[j]=B[k][a];int v=s.type==1?B[k][a-s.arg]:B[k-1][a+s.arg];int v0=s.type==1?O[i-s.arg+j%s.arg]:v;est+=D[a][v0];if(a<nc*8)tr+=setb(k,a,v);else if(v!=B[k][a])tr+=1e6;}
  if(mu*tr>mu*(est>0?est*1.3:0)+.15)for(int j=s.l-1;j>=0;j--)if(i+j<nc*8)setb(k,i+j,old[j]);}}
int main(int c,char**v){FILE*F=fopen(v[1],"r");fscanf(F,"%d%d",&n,&nc);for(int i=0;i<nc;i++)fscanf(F,"%d%d%d",cx+i,cy+i,cc+i);for(int k=0;k<4;k++){fscanf(F,"%d",len+k);for(int i=0;i<len[k];i++){int a;fscanf(F,"%d",&a);B[k][i]=a;}}fclose(F);
 float s=0,sg=.95;for(int y=-R;y<=R;y++)for(int x=-R;x<=R;x++)s+=K[y+R][x+R]=expf(-(x*x+y*y)/(4*sg*sg));for(int y=0;y<=2*R;y++)for(int x=0;x<=2*R;x++)K[y][x]/=s;K[R][R]+=.05;
 float tg=atof(v[3]);int it=24;for(int i=0;i<it;i++){mu=i<it-6?tg*(1+3.0*(it-6-i)/(it-6)):tg;for(int k=0;k<4;k++)one(k);}
 double e=0;for(int k=0;k<4;k++){grad(k);for(int y=0;y<n*8;y++)for(int x=0;x<n*8;x++)e+=E[k][y][x]*G[k][y][x];}printf("energy %.2f ",e);
 F=fopen(v[2],"w");fprintf(F,"%d %d",n,nc);for(int i=0;i<nc;i++)fprintf(F," %d %d %d",cx[i],cy[i],cc[i]);for(int k=0;k<4;k++){fprintf(F," %d",len[k]);for(int i=0;i<len[k];i++)fprintf(F," %d",B[k][i]);}fclose(F);}
