// What should stand on the screens, for test/screens.py: node test/screens.js OUT.json [hu ja ...]
// For every language: the game's texts and those of the films as pictures of their letters (from left to right, as on the screen; "" = blank) with
// the names of these letters, and the pages of the introduction cell by cell.
'use strict';
const fs = require('fs'), path = require('path'), letters = require('../tools/letters.js'); process.chdir(path.join(__dirname, '..'));
const LANGS = /^LANGS = (.*)/m.exec(fs.readFileSync('Makefile', 'utf8'))[1].trim().split(' '), [out, ...some] = process.argv.slice(2);
const read = (f) => [...fs.readFileSync(f, 'utf8').matchAll(/^(\w+)\s*=\s*"(.*)"/gm)].map((m) => [m[1], m[2]]);
const empty = (g) => (/[1-9]/.test(g) ? g : ''), one = (l, k, t) => ({ text: t, names: letters.names(l, k, t), pics: letters.compose(l, k, t).map(empty) });
const all = (l, f) => Object.fromEntries(read(f).map(([k, t]) => [k, one(l, k, t)]));
const film = (l, d) => { const t = all(l, d + (fs.existsSync(`${d}${l}.txt`) ? l : 'en') + '.txt'); return Object.fromEntries(read(d + 'hu.txt').map(([k]) => [k, t[k]])); }; // (as tools/filmtext.js: what is not in hu.txt is not used)
let intro = null; try { intro = require('../tools/intro.js'); } catch (e) { console.log('no introduction: ' + e.message); }
const films = fs.readdirSync('endings').filter((d) => fs.existsSync(`endings/${d}/texts/hu.txt`)), o = {};
for (const l of some.length ? some : LANGS) { const word = (t) => one('en', 'x', t).pics;
  o[l] = { game: all(l, `src/texts/${l}.txt`), films: Object.fromEntries(films.map((d) => [d, film(l, `endings/${d}/texts/`)])), round: word('ROUND'),
    intro: intro && intro.INTRO[l] ? intro.pages(l).map((p) => p.cells.map((r) => r.map((c) => (c && empty(c.g) ? [c.g, c.c, c.letter ? 1 : 0] : 0)))) : null }; }
fs.writeFileSync(out, JSON.stringify({ langs: LANGS, centred: letters.CENTRED, texts: o }));
