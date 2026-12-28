// Is a language file fit for the game?   node tools/checktexts.js src/texts/xx.txt ...
// Checks the names, the room for every line, the letters and the total size.
const fs = require('fs'); let bad = 0;
const read = (f) => fs.readFileSync(f, 'utf8').split('\n').map((x) => x.match(/^(\w+)\s*=\s"(.*)"/)).filter((m) => m).map((m) => [m[1], m[2]]);
const model = read(__dirname + '/../src/texts/en.txt').map((t) => t[0]), BASE = ' 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ.,:!?*-/', SLOTS = 19;
const L = fs.readFileSync(__dirname + '/../gfx/font.txt', 'utf8').split('\n').filter((l) => l[0] === '@').map((l) => l.slice(1)).join('');
const CENTRED = ['author', 'start', 'control1', 'control2', 'open', 'saving', 'turn', 'over', 'survived'];
const most = (n) => /^(players|dragon\d|mode|shot|stage)$/.test(n) ? 12 : /^colour/.test(n) ? 9 : /^(weapon|mode\d|cpu)/.test(n) ? 15 : /^shot\d/.test(n) ? 15 : /^set/.test(n) ? 21 : /^stage\d/.test(n) ? 23 : /^(ready|hole)$/.test(n) ? 24 : /^(yes|mainmenu)$/.test(n) ? 20 : CENTRED.includes(n) ? 40 : 36;
for (const f of process.argv.slice(2)) { const T = read(f), H = Object.fromEntries(T), e = [];
  for (const n of model) if (!(n in H)) e.push('missing: ' + n); for (const n in H) if (!model.includes(n)) e.push('unknown: ' + n);
  if (e.length) { console.log(f, e.join('; ')); bad++; continue; }
  for (const [n, t] of T) { const k = [...t].length; if (!k) e.push(n + ' is empty'); if (/line$|title$/.test(n)) { if (k !== 24) e.push(`${n} has ${k} letters, must have exactly 24`); } else if (k > most(n)) e.push(`${n} has ${k} letters, at most ${most(n)}`);
    for (const c of t) if (!BASE.includes(c) && !L.includes(c)) e.push(`${n}: no such letter: ${c}`); }
  if (H.topline !== '000000              0:00') e.push('topline must stay as it is');
  if (!/^.\.00 .{5} 000 ..\.000000$/u.test(H.lowline)) e.push('lowline must look like "R.00 TEMPO 000 HI.000000": 1 letter, 5 letters, 2 letters, the rest unchanged');
  if (![...H.toptitle].slice(12).join('').startsWith('CLAUDE')) e.push('toptitle: CLAUDE must begin at the 13th place'); if ([...H.lowtitle][14] !== ' ' && [...H.lowtitle][15] !== ' ') e.push('lowtitle: the colour changes behind the 15th place, so place 15 or 16 must be a blank, the word(s) for "space bar" behind it');
  if (!/^1\. .*/.test(H.stage0) || !/^2\. /.test(H.stage1) || !/^3\. /.test(H.stage2) || !/^4\. /.test(H.stage3)) e.push('stage0-3 begin with "1. " to "4. "');
  if (!/999999/.test(H.holes) || !/ 1( |$)/.test(H.eaten) || !/ 1( |$)/.test(H.saved) || !/ 1( |$)/.test(H.crashed)) e.push('holes needs 999999; eaten, saved, crashed a single " 1" for the number'); if (!H.yours.endsWith(' ')) e.push('yours ends with a blank');
  if ([...H.yours].length + 8 + [...H.newhigh].length > 38) e.push('yours and newhigh together: at most 30 letters');
  const x = new Set(T.map((t) => t[1]).join('')); for (const c of BASE) x.delete(c); if (x.size > SLOTS) e.push(`${x.size} different letters beyond A-Z, at most ${SLOTS}: ${[...x].join('')}`);
  const size = 4 + model.reduce((a, n) => { const k = [...H[n]].length; return a + k + (CENTRED.includes(n) ? (40 - k) >> 1 : 0); }, 0); if (size > 1024) e.push(`${size} bytes, at most 1024: ${size - 1024} letters too many (a centred line also costs the blanks in front of it: 1 letter less saves only a half)`);
  console.log(`${f}: ${e.length ? e.join('\n    ') : 'fits, ' + size + ' bytes, letters ' + [...x].sort().join('')}`); bad += e.length ? 1 : 0; }
process.exit(bad ? 1 : 0);
