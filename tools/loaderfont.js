// The loader's own characters (with accents) and its texts in screen codes: build/loaderfont.bin, build/loader.inc
const fs = require('fs');
const glyph = {}; { const L = fs.readFileSync('gfx/font.txt', 'utf8').split('\n').filter((l) => l && l[0] !== '#' || /^#+[.# ]{20}/.test(l)); for (let i = 0; i < L.length; i += 9) [...L[i].slice(1)].forEach((n, k) => { glyph[n] = L.slice(i + 1, i + 9).map((r) => r.split(' ')[k]); }); }
const names = { MAGYAR: 'hu', ENGLISH: 'en', DEUTSCH: 'de', 'FRANÇAIS': 'fr', 'ESPAÑOL': 'es', ITALIANO: 'it' };
const texts = { title: 'ZSÍRSÁRKÁNY', wait: '...' }, chars = [new Array(8).fill(0)], at = { ' ': 0 };
const put = (s) => [...s].map((c) => { if (at[c] === undefined) { if (!glyph[c]) throw new Error('no letter ' + c); at[c] = chars.push(glyph[c].map((r) => parseInt(r.replace(/\./g, '0').replace(/#/g, '1'), 2))) - 1; } return at[c]; });
let s = `LANGUAGES = ${Object.keys(names).length}\n.macro loader_texts\nt_title: .byte ${put(texts.title)}, 255\nt_wait: .byte ${put(texts.wait)}, 255\nLEN_TITLE = ${[...texts.title].length}\n`;
Object.keys(names).forEach((n, i) => { s += `name${i}: .byte ${put(n.padEnd(8))}, 255\n`; });
s += `CH_MARK = ${put('*')[0]}\nCH_DOT = ${put('.')[0]}\nname_lo: .lobytes ${Object.keys(names).map((_, i) => 'name' + i)}\nname_hi: .hibytes ${Object.keys(names).map((_, i) => 'name' + i)}\ncodes: .byte ${Object.values(names).map((c) => `"${c.toUpperCase()}"`)}\n.endmacro\n`;
fs.writeFileSync('build/loader.inc', s); fs.writeFileSync('build/loaderfont.bin', Buffer.from(chars.flat()));
