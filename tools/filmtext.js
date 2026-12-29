// The texts of a film in one language, as the film wants them (docs/BEFEJEZES.md): how many letters, their pictures, then the texts in the order of
// hu.txt, every letter as its number, 255 = blank, 0 = end. For tools/film.js and tools/langfile.js
'use strict';
const fs = require('fs'), letters = require('./letters.js'), LONGEST = 768;
const read = (folder, l) => { const f = `${folder}/${l}.txt`; return fs.existsSync(f) ? new Map([...fs.readFileSync(f, 'utf8').matchAll(/^(\w+)\s*=\s*"(.*)"/gm)].map((m) => [m[1], m[2]])) : null; };
function block(folder, l) { // a language without a file of its own gets the English one
  const own = read(folder, l), lang = own ? l : 'en', t = own || read(folder, 'en'), pics = [], out = [];
  for (const k of read(folder, 'hu').keys()) { if (!t.has(k)) throw new Error(`${folder}/${lang}.txt has no ${k}`); for (const pic of letters.compose(lang, k, t.get(k))) { if (!/[1-9]/.test(pic)) { out.push(255); continue; } let i = pics.indexOf(pic); if (i < 0) i = pics.push(pic) - 1; out.push(i + 1); } out.push(0); }
  const b = [pics.length, ...pics.flatMap((p) => p.split(',').map(Number)), ...out]; if (b.length > LONGEST || pics.length > 64) throw new Error(`${folder}/${lang}.txt is too long: ${b.length} bytes, ${pics.length} letters`); return b; }
module.exports = { block, LONGEST };
