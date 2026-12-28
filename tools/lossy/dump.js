// arranged picture + classes -> files for lossy.c ; usage node dump.js outprefix (runs in zsir64)
const fs=require('fs'); process.chdir(__dirname + '/../..');
const src=fs.readFileSync('tools/titlepic.js','utf8').split("const { crunch, encode }")[0].replace(/^#!.*/,'').replace(/gfx\/title\//,process.argv[3]?process.argv[3]+'/':'gfx/title/');
const r=new Function('require',src+';return {cells,newScreen,newColour};')((m)=>require(m));
fs.writeFileSync(process.argv[2]+'.bm',Buffer.from(r.cells.flat())); fs.writeFileSync(process.argv[2]+'.sc',Buffer.from(r.newScreen)); fs.writeFileSync(process.argv[2]+'.co',Buffer.from(r.newColour));
