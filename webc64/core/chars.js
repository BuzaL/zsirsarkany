/* core/font.txt (the game's own letters) -> core/chars.inc: 256 characters in C64 screen code order, the upper half reversed */
const fs = require('fs'), path = require('path'), here = (f) => path.join(__dirname, f);
const L = fs.readFileSync(here('font.txt'), 'utf8').split('\n').filter((l) => l && (l[0] !== '#' || /^#+[.# ]{20}/.test(l))), g = {};
for (let i = 0; i + 8 < L.length; i += 9) [...L[i].slice(1)].forEach((n, k) => { g[n] = L.slice(i + 1, i + 9).map((r) => parseInt((r.split(' ')[k] || '').replace(/\./g, '0').replace(/#/g, '1') || '0', 2)); });
const out = Buffer.alloc(2048);
for (let c = 0; c < 128; c++) { const n = c >= 1 && c <= 26 ? String.fromCharCode(64 + c) : c >= 65 && c <= 90 ? '' : c >= 32 && c < 64 ? String.fromCharCode(c) : '';
  const b = c === 0x51 ? [60, 126, 255, 255, 255, 255, 126, 60] : g[n] || [0, 0, 0, 0, 0, 0, 0, 0]; b.forEach((v, y) => { out[c * 8 + y] = v; out[1024 + c * 8 + y] = 255 ^ v; }); }
fs.writeFileSync(here('chars.inc'), out.join(',').replace(/(.{100}\d*),/g, '$1,\n') + '\n');
