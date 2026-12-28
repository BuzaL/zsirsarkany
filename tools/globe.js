// Everything the language menu (src/globe.s) shows: the round world, the names, the dragon and the flags.
//   node tools/globe.js   -> build/globe.inc, build/globe-*.bin, build/flag-1.prg ... flag-6.prg (one file per continent)
const fs = require('fs'), lz = require('./lz.js'), flags = require('./flags.js'), OUT = 'build/';
const inc = [], def = (n, v) => inc.push(`${n} = ${v}`), list = (n, a, t = '.byte') => { let s = `${n}:\n`; for (let i = 0; i < a.length; i += 24) s += `        ${t} ${a.slice(i, i + 24).join(',')}\n`; inc.push(s); }, bin = (n, a) => fs.writeFileSync(`${OUT}globe-${n}.bin`, Buffer.from(a));
const glyph = {}; { const L = fs.readFileSync('gfx/font.txt', 'utf8').split('\n').filter((l) => l && l[0] !== '#' || /^#+[.# ]{20}/.test(l)); for (let i = 0; i < L.length; i += 9) [...L[i].slice(1)].forEach((n, k) => { glyph[n] = L.slice(i + 1, i + 9).map((r) => r.split(' ')[k]); }); }

// ---- the globe: 112 x 112 pixels = 14 x 14 cells, 24 views 15 degrees apart ----
const R = 56, VIEWS = 24, BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]];
const world = fs.readFileSync('gfx/world.txt', 'utf8').split('\n').filter((l) => /^[.1-7]{128}$/.test(l)).map((l) => [...l].map((c) => +c || 0)); if (world.length !== 64) throw new Error('gfx/world.txt: 64 lines of 128, please');
const map = []; for (let c = 0; c < 128; c++) for (let k = 0; k < 8; k++) { let v = 0; for (let b = 0; b < 8; b++) v = v * 2 + (world[k * 8 + b][c] ? 1 : 0); map.push(v); } bin('map', map);           // 8 bytes for each column, bit 7 on top
{ // which continent is near: only for the colour of a cell, so half as fine, and the sea takes the nearest land
  const near = []; for (let y = 0; y < 32; y++) for (let x = 0; x < 64; x++) { let best = 99, v = 0; for (let j = -5; j <= 5; j++) for (let i = -8; i <= 8; i++) { const yy = y * 2 + j, q = yy >= 0 && yy < 64 ? world[yy][(x * 2 + i + 128) % 128] : 0, d = Math.hypot(i, j); if (q && d < best) { best = d; v = q; } } near.push(v); } bin('near', near); }
const lat = Array.from({ length: 2 * R }, (_, L) => Math.max(0, Math.min(63, Math.floor((90 + Math.asin((L + .5 - R) / R) * 180 / Math.PI) / 180 * 64)))); list('lat_row', lat);
const wide = Array.from({ length: R }, (_, j) => Math.sqrt(R * R - (j + .5) ** 2)); // half the width of the line j lines from the middle
list('step_lo', wide.map((w) => Math.round(2 / w * 64 * 256) & 255)); list('step_hi', wide.map((w) => Math.round(2 / w * 64 * 256) >> 8));
list('arc', Array.from({ length: 65 }, (_, i) => Math.min(31, Math.floor(Math.asin(Math.min(1, i / 64)) / Math.PI * 128 / 2 * 1)))); // sine in 1/64 -> columns of the map (32 = 90 degrees)
list('first_byte', wide.map((w) => Math.floor((R - w) / 16)));
def('VIEWS', VIEWS); def('RADIUS', R);
const rot = (deg) => Math.round(((deg - 90 + 540) % 360) / 360 * 128) % 128; list('view_rot', Array.from({ length: VIEWS }, (_, v) => rot(v * 15)));
{ // light from the upper left: what the sea looks like, and the bits in which land differs from it (its dark side)
  const sea = [], land = []; for (let cy = 0; cy < 14; cy++) for (let cx = 0; cx < 14; cx++) for (let l = 0; l < 8; l++) { let a = 0, b = 0; for (let p = 0; p < 4; p++) { const x = cx * 8 + p * 2 + 1 - R, y = cy * 8 + l + .5 - R, d = (x * x + y * y) / (R * R); let s = 0, g = 0; const e = BAYER[(cy * 8 + l) & 3][(cx * 4 + p) & 3] / 16;
    if (d <= 1) { const z = Math.sqrt(1 - d), h = (-x * .5 - y * .5) / R * .75 + z * .75; s = h > .5 + e * .55 ? 2 : h > .02 + e * .26 ? 1 : 0; g = h > -.02 + e * .28 ? 3 : 0; } a = a * 4 + s; b = b * 4 + g; } sea.push(a); land.push(a ^ b); } bin('sea', sea); bin('land', land);
  const cellEmpty = (cx, cy) => !sea.slice((cy * 14 + cx) * 8, (cy * 14 + cx) * 8 + 8).some((v) => v) && !land.slice((cy * 14 + cx) * 8, (cy * 14 + cx) * 8 + 8).some((v) => v), first = []; for (let cy = 0; cy < 14; cy++) { let k = 0; while (cellEmpty(k, cy) && cellEmpty(13 - k, cy)) k++; first.push(k); } list('first_cell', first);
  const co = []; for (let cy = 0; cy < 14; cy++) for (let cx = 0; cx < 14; cx++) { const y = cy * 8 + 4 - R, w = Math.sqrt(R * R - y * y), x = Math.max(-1, Math.min(1, (cx * 8 + 4 - R) / w)); co.push(Math.max(0, Math.min(63, Math.floor(32 + Math.asin(x) / Math.PI * 64)))); } list('cell_column', co);
  list('cell_lat', Array.from({ length: 14 }, (_, cy) => lat[cy * 8 + 4] >> 1)); }

// ---- names, files, flags (the first flag to be shown is the first one in its file: it is there after one sector) ----
const conts = []; for (const l of fs.readFileSync('gfx/languages.txt', 'utf8').split('\n')) { if (!l.trim() || l[0] === '#') continue; if (l[0] === '@') { const [, k, d] = l.split(/\s+/); conts.push({ k: +k, view: ((+d / 15) + VIEWS) % VIEWS, items: [] }); continue; } const [n, f, g] = l.replace(/^>\s*/, '').split('|').map((s) => s.trim()); if (l[0] === '>') { def('FIRST_CONTINENT', conts.length - 1); def('FIRST_ITEM', conts.at(-1).items.length); } if (!fs.existsSync(`src/texts/${f}.txt`)) { console.log('no texts yet:', f); if (!process.env.DRAFT) throw new Error('src/texts/' + f + '.txt is missing'); } conts.at(-1).items.push({ n, f, g }); }
const codes = {}, order = []; const disk = (f) => f.split('-').pop().toUpperCase(); const code = (c) => { if (!(c in codes)) { if (!glyph[c]) throw new Error('no letter ' + c); codes[c] = order.length; order.push(c); } return codes[c]; };
const trimmed = (c) => { const g = glyph[c]; let a = 8, b = 0; for (const r of g) for (let x = 0; x < 8; x++) if (r[x] === '#') { a = Math.min(a, x); b = Math.max(b, x); } return { rows: g.map((r) => [...r.slice(a, b + 1).padEnd(8, '.')].reduce((v, x) => v * 2 + (x === '#' ? 1 : 0), 0)), w: b - a + 1 }; };
const all = conts.flatMap((c) => c.items); for (const it of all) { it.codes = [...it.n].map(code); it.w = [...it.n].reduce((a, c) => a + trimmed(c).w + 1, -1); if (it.w > 80) throw new Error(`${it.n}: ${it.w} pixels wide, 80 is the most`); }
def('CONTINENTS', conts.length); list('cont_first', conts.map((c) => all.indexOf(c.items[0]))); list('cont_count', conts.map((c) => c.items.length)); list('cont_view', conts.map((c) => c.view)); list('cont_number', conts.map((c) => c.k));
{ const strings = [], where = []; for (const it of all) { const s = it.codes.join(); let at = strings.findIndex((x) => x.s === s); if (at < 0) { at = strings.length; strings.push({ s, b: it.codes.map((c, i) => c + (i === it.codes.length - 1 ? 128 : 0)) }); } where.push(at); }
  const pos = []; let p = 0; for (const s of strings) { pos.push(p); p += s.b.length; } list('strings', strings.flatMap((s) => s.b)); inc.push(`name_lo: .lobytes ${where.map((w) => 'strings+' + pos[w]).join(',')}\nname_hi: .hibytes ${where.map((w) => 'strings+' + pos[w]).join(',')}`); }
list('name_left', all.map((it) => (80 - it.w) >> 1)); list('file_1', all.map((it) => disk(it.f).charCodeAt(0))); list('file_2', all.map((it) => disk(it.f).charCodeAt(1)));
list('letters', order.flatMap((c) => trimmed(c).rows)); list('letter_width', order.map((c) => trimmed(c).w + 1)); if (order.length > 127) throw new Error('too many letters');
list('title', [...'ZSÍRSÁRKÁNY'].flatMap((c) => glyph[c].map((r) => { let v = 0; for (let x = 0; x < 4; x++) v = v * 4 + (r[x * 2] === '#' || r[x * 2 + 1] === '#' ? 3 : 0); return v; }))); // as wide pixels
const sizes = []; const of = []; conts.forEach((c, i) => { const start = inc.find((s) => s.startsWith('FIRST_ITEM')).split('= ')[1], own = [...new Set([...(i === +inc.find((s) => s.startsWith('FIRST_CONTINENT')).split('= ')[1] ? [c.items[start].g] : []), ...c.items.map((it) => it.g)])], packs = own.map((g) => { const e = flags.encode(g); if (e.lost) console.log(`flag ${g}: ${e.lost} pixels lost`); return lz.pack([e.bytes]); }); c.items.forEach((it) => of.push(own.indexOf(it.g)));
  let at = own.length * 2; const head = packs.map((p) => { const a = at; at += p.length; return a; }); fs.writeFileSync(`${OUT}flag-${i + 1}.prg`, Buffer.from([0, 0x90, ...head.map((a) => a & 255), ...head.map((a) => a >> 8), ...packs.flat()])); sizes.push(at); }); list('item_flag', of);
inc.push(`pack_lo: .lobytes ${sizes}\npack_hi: .hibytes ${sizes}`); list('pack_flags', conts.map((c) => new Set(c.items.map((it) => it.g)).size)); def('PACKS_SIZE', sizes.reduce((a, b) => a + b, 0));

// ---- sprites: the dragon, its flame, the ropes with the pole ----
const S = []; const ship = {}; { let cur; for (const l of fs.readFileSync('gfx/ship.txt', 'utf8').split('\n')) { if (l[0] === '#') continue; if (l[0] === '@') cur = ship[l.slice(1).trim()] = []; else if (l.trim()) cur.push(l.trim()); } }
for (const n of ['TAIL0', 'TAIL1', 'TAIL2', 'HEAD0']) { for (const r of ship[n]) for (let c = 0; c < 3; c++) S.push([...r.slice(c * 4, c * 4 + 4)].reduce((v, x) => v * 4 + { '.': 0, k: 1, g: 2, w: 3 }[x], 0)); S.push(0); }
const hires = (f) => { for (let y = 0; y < 21; y++) for (let c = 0; c < 3; c++) { let v = 0; for (let i = 0; i < 8; i++) v = v * 2 + (f(c * 8 + i, y) ? 1 : 0); S.push(v); } S.push(0); };
for (let f = 0; f < 2; f++) hires((x, y) => { const len = 9 + [3, 11][f], d = (23 - x) / len, wy = Math.abs(y - 12.5 + Math.sin(x * .7 + f * 2) * d * 1.4); return d <= 1 && wy < 3.6 * (1 - d) ** .7 && (d < .35 || (x + y + f) % 3); });
for (const side of [0, 1]) hires((x, y) => { const X = side ? 23 - x : x; return y >= 19 || (y > 9 && Math.abs(X - (1.5 + (19 - y) * .95)) < .6); });       // twice as wide on the screen
bin('sprites', S);
// ---- movement ----
const ease = (x) => x * x * (3 - 2 * x), FLY = 22, ROLL = 14, FY = 36, FH = 56; def('FLY', FLY); def('ROLL', ROLL); def('FLAG_Y', FY);
list('fly_y', Array.from({ length: FLY + 1 }, (_, i) => (FY - Math.round((i / FLY) ** 2 * (FY + FH + 12))) & 255)); list('roll_open', Array.from({ length: ROLL + 1 }, (_, i) => Math.round(FH * (1 - ease(i / ROLL))))); list('roll_thick', Array.from({ length: ROLL + 1 }, (_, i) => i ? Math.round(3 + 8 * ease(i / ROLL)) : 0));
fs.writeFileSync(OUT + 'globe.inc', '; generated by tools/globe.js\n' + inc.join('\n') + '\n');
console.log(`language menu: ${all.length} lines, ${new Set(all.map((i) => i.f)).size} files, ${order.length} letters, flags ${sizes} bytes`);
module.exports = {};
if (process.argv.includes('--files')) console.log([...new Set(all.map((i) => i.f))].join(' '));
