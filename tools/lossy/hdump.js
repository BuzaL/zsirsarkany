process.chdir(__dirname + '/../..'); const fs=require('fs'),png=require('../png.js');
for(const [i,n] of [5,8,11,14].entries()){const p=png.cells(`gfx/sheets/hole-${n}.png`,n,n,4);const data=[[],[],[],[]],map=[],col=[],pos=[],seen=new Map();
 for(let cx=0;cx<n;cx++)for(let cy=0;cy<n;cy++){const at=cy*n+cx;col[at]=p.colour(cx,cy);const cells=data.map((_,k)=>Array.from({length:8},(_,y)=>{let v=0;for(let x=0;x<8;x++)v=v*2+(p.lit(cx*8+x,cy*8+y,k)?1:0);return v;}));const key=cells.flat().join();
  if(cells.flat().every(v=>!v)){map[at]=0;continue;} if(!seen.has(key)){seen.set(key,128+data[0].length);cells.forEach((c,k)=>data[k].push(c));pos.push([cx,cy,col[at]]);}else console.log('dup',n);map[at]=seen.get(key);}
 const parts=data.map(d=>d.flat());parts[1].push(...map);parts[2].push(...col);
 fs.writeFileSync(`${__dirname}/h${i}.txt`,[n,pos.length,...pos.flat(),...parts.flatMap(q=>[q.length,...q])].join(' '));}
