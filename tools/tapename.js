// What the second program on the tape needs to know about its languages: node tools/tapename.js hu en de fr
// -> build/tape-name.bin: 8 sprites, of each the upper 8 rows of 3 letters: below the opening picture while the tape loads stands
//    the name of the game in the only language, or, with two to four of them, which key chooses which
//    build/tape-lang.bin: the languages' files one after the other (tools/langfile.js, without addresses and without the films, which the
//    tape does not have), build/tape-lang.inc: their numbers and where they begin
const fs = require('fs'), letters = require('./letters.js'), langs = process.argv.slice(2), n = langs.length;
if (n < 1 || n > 4) throw new Error('one to four languages');
const fits = JSON.parse(fs.readFileSync('build/intro-need.json', 'utf8')); for (const l of langs) if (fits.need[l] > fits.room) throw new Error(`${l}: the texts of the introduction (${fits.need[l]} bytes) are too long for the tape (${fits.room})`);
const own = /^name\s*= "(.*)"/m.exec(fs.readFileSync(`src/texts/${langs[0]}.txt`, 'utf8'))[1], wide = 24 / n;
const text = n === 1 ? own : langs.map((l, i) => `${i + 1} ${l.toUpperCase()}`.padEnd(wide)).join('');
const row = letters.compose(n === 1 ? langs[0] : 'en', 'name', text).map((p) => p.split(',').map(Number));
if (n === 1) row.unshift(...new Array((24 - row.length) >> 1).fill(new Array(8).fill(0))); while (row.length < 24) row.push(new Array(8).fill(0));
const out = []; for (let s = 0; s < 8; s++) for (let y = 0; y < 8; y++) for (let k = 0; k < 3; k++) out.push(row[s * 3 + k][y]);
fs.writeFileSync('build/tape-name.bin', Buffer.from(out));
const all = /^LANGS = (.*)/m.exec(fs.readFileSync('Makefile', 'utf8'))[1].trim().split(' '), { tape_file } = require('./langfile.js');
const files = langs.map((l) => Buffer.from(tape_file(l))), at = files.map((f, i) => files.slice(0, i).reduce((a, g) => a + g.length, 0));
fs.writeFileSync('build/tape-lang.bin', Buffer.concat(files));
fs.writeFileSync('build/tape-lang.inc', `TAPE_LANGS = ${n}\nTAPE_SPRITES = ${8 / n}\n.define TAPE_NUMBERS ${langs.map((l) => all.indexOf(l))}\n.define TAPE_STARTS ${at.map((a) => 'languages + ' + a).join(', ')}\n`);
