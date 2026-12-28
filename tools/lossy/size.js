const fs=require('fs'); const {crunch,encode}=require('../pack.js');
const d=fs.readFileSync(process.argv[2]); const p=crunch(d); const b=encode(d,p).length;
console.log(b, p.long.widths.join(' '), p.short.widths.join(' '));
