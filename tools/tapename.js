// The name of the game as it stands below the opening picture while the tape loads: node tools/tapename.js hu
// -> build/tape-name.bin: 8 sprites, of each the upper 8 rows of 3 letters
const fs = require('fs'), letters = require('./letters.js'), lang = process.argv[2];
const text = /^name\s*= "(.*)"/m.exec(fs.readFileSync(`src/texts/${lang}.txt`, 'utf8'))[1], row = letters.compose(lang, 'name', text).map((p) => p.split(',').map(Number));
row.unshift(...new Array((24 - row.length) >> 1).fill(new Array(8).fill(0))); while (row.length < 24) row.push(new Array(8).fill(0));
const out = []; for (let s = 0; s < 8; s++) for (let y = 0; y < 8; y++) for (let k = 0; k < 3; k++) out.push(row[s * 3 + k][y]);
fs.writeFileSync('build/tape-name.bin', Buffer.from(out)); fs.copyFileSync(`build/lang-${lang}.prg`, 'build/tape-lang.prg');
