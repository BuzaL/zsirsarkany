// Builds concepts/koncepciok.html: the game's own pictures (gfx/) as data + concepts/src/page.html, engine.js, scenes.js.
// Run in the project folder:  node concepts/build.js
const fs = require('fs'), { execFileSync } = require('child_process'), png = require('../tools/png.js'), letters = require('../tools/letters.js'), lz = require('../tools/lz.js');
const SRC = __dirname + '/src/', BITS = { '.': 0, k: 1, g: 2, w: 3 }, S = {}, sizes = {};
const pack = (px) => { const b = []; for (let y = 0; y < 21; y++) for (let c = 0; c < 3; c++) { let v = 0; for (let i = 0; i < 4; i++) v = v * 4 + px[y][c * 4 + i]; b.push(v); } return b; };
const hires = (f) => { const b = []; for (let y = 0; y < 21; y++) for (let c = 0; c < 3; c++) { let v = 0; for (let i = 0; i < 8; i++) v = v * 2 + (f(c * 8 + i, y) ? 1 : 0); b.push(v); } return b; };
const blocks = (file) => { const o = {}; let cur; for (const l of fs.readFileSync(file, 'utf8').split('\n')) { if (l.startsWith('#')) continue; if (l[0] === '@') cur = o[l.slice(1).trim()] = []; else if (l.trim()) cur.push([...l.trim()].map((c) => BITS[c])); } return o; };
const ship = blocks('gfx/ship.txt'), small = blocks('gfx/small.txt'), SH = 'gfx/sheets/', mirror = (r) => [...r].reverse();
// cut a picture of any size (rows of 2-pixel dots) into sprites, row by row
const cut = (px, across, down) => { const out = []; for (let j = 0; j < down; j++) for (let i = 0; i < across; i++) out.push(pack(Array.from({ length: 21 }, (_, y) => Array.from({ length: 12 }, (_, x) => (px[j * 21 + y] || [])[i * 12 + x] || 0)))); return out; };
S.tailR = [0, 1, 2].map((n) => pack(ship['TAIL' + n])); S.headR = [0, 1].map((n) => pack(ship['HEAD' + n]));
S.tailL = [0, 1, 2].map((n) => pack(ship['TAIL' + n].map(mirror))); S.headL = [0, 1].map((n) => pack(ship['HEAD' + n].map(mirror)));
S.turn = png.sprites(SH + 'dragon-turn.png', 5, 2, 1).slice(2, 8).map(pack);
S.grease = [pack(small.GREASE)]; S.boom = png.sprites(SH + 'explosion.png', 6).map(pack);
S.small = png.sprites(SH + 'rock-small.png', 8).map(pack); S.med1 = png.sprites(SH + 'rock-medium1.png', 12).map(pack); S.med2 = png.sprites(SH + 'rock-medium2.png', 8).map(pack);
S.big = png.sprites(SH + 'rock-big.png', 12, 2, 2).map(pack);
const flame = (left) => (X, y) => { const f = X >> 8, x = left ? 23 - (X & 255) : X & 255, len = 9 + [3, 11][f], d = (23 - x) / len, wy = Math.abs(y - 12.5 + Math.sin(x * 0.7 + f * 2) * d * 1.4); return d <= 1 && wy < 3.6 * (1 - d) ** 0.7 && (d < 0.35 || (x + y + f) % 3); };
// the fire of the third table: longer than the flame of the shots, two pictures each way (new)
const fire = (left) => (f) => hires((X, y) => { const x = left ? 23 - X : X, d = x / 23, w = 1.5 + 7.5 * d ** 0.8, c = 11 + Math.sin(x * 0.5 + f * 2.6) * d * 2, e = Math.abs(y - c) / w; return e < 1 && !(e > 0.55 && (X * 3 + y * 5 + f * 4) % 4 === 0) && !(d > 0.75 && (X + y * 2 + f) % 3 === 0); });
S.fireR = [0, 1, 2].map(fire(false)); S.fireL = [0, 1, 2].map(fire(true));

// ---- the dragon in other sizes: every dot takes the colour that covers most of it ----
const full = (h, t) => ship['TAIL' + t].map((r, y) => r.concat(ship['HEAD' + h][y])).slice(0, 19);
const scaled = (src, w, h, warp) => Array.from({ length: h }, (_, y) => Array.from({ length: w }, (_, x) => { const n = [0, 0, 0, 0]; const Q = 5;
  for (let j = 0; j < Q; j++) for (let i = 0; i < Q; i++) { let u = (x + (i + 0.5) / Q) / w, v = (y + (j + 0.5) / Q) / h; if (warp) [u, v] = warp(u, v); const r = src[Math.floor(v * src.length)]; n[(r && r[Math.floor(u * 24)]) || 0]++; }
  n[1] *= 1.15; n[3] *= 1.25; return n.indexOf(Math.max(...n)); }));
const front = png.sheet(SH + 'dragon-turn.png', 48, 21, 5)[2].slice(0, 20).map((r) => Array.from({ length: 24 }, (_, i) => ({ 0: 0, 11: 1, 1: 3 }[r[i * 2]] ?? 2)));
const mini = (src, k) => { const w = Math.round(24 * k), h = Math.round(19 * k), p = scaled(src, w, h), ox = (12 - w) >> 1, oy = (21 - h) >> 1; return pack(Array.from({ length: 21 }, (_, y) => Array.from({ length: 12 }, (_, x) => (p[y - oy] || [])[x - ox] || 0))); };
S.mini = [0.5, 0.38, 0.28, 0.18].map((k) => mini(full(0, 1), k)); S.kid = [mini(front, 0.5), mini(full(1, 0), 0.5), mini(full(0, 2), 0.5)];
// fatter and fatter, looking to the right, mouth closed and open: the belly is pulled out
// (the head keeps its size, the body behind it is drawn as a ball that hangs lower)
const fatten = (m, w, h, ball) => { const k = w / 24, src = full(m, 1), H = Math.round(19 * k), p = scaled(src, w, H); while (p.length < h) p.push(new Array(w).fill(0)); const [cx, cy, rx, ry] = ball.map((v) => v * k);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const X = x - cx, Y = y - cy, d = Math.hypot(X / rx, Y / ry); if (d >= 1 || (x > 13.5 * k && y < 11 * k) || (x > 15 * k && y < 14.6 * k)) continue; const edge = Math.hypot(X / (rx - 1.1), Y / (ry - 1.4)) >= 1, white = X * 0.35 + Y * 1 > ry * 0.28 && !edge;
    p[y][x] = edge ? (Y > 0 ? 1 : 2) : white ? ((x + (y >> 2)) % 5 === 0 ? 2 : 3) : (X * -0.5 - Y > ry * 0.62 && Math.hypot(X / rx + 0.35, Y / ry + 0.5) < 0.16) ? 3 : 2; } return p; };
S.fat1 = [0, 1].flatMap((m) => cut(fatten(m, 32, 29, [11, 11.6, 7.4, 8.6]), 3, 2)); // 36 x 42 dots of room
S.fat2 = [0, 1].flatMap((m) => cut(fatten(m, 42, 42, [11, 12.4, 9.6, 11.2]), 4, 2));

// ---- a golden asteroid, seven sprites wide ----
const hash = (n) => { const s = Math.sin(n * 127.1 + 11.7) * 43758.5453; return s - Math.floor(s); };
const noise = (x, y) => { const X = Math.floor(x), Y = Math.floor(y), f = x - X, g = y - Y, u = f * f * (3 - 2 * f), w = g * g * (3 - 2 * g), h = (i, j) => hash((X + i) * 31.7 + (Y + j) * 57.3 + 5); return (h(0, 0) * (1 - u) + h(1, 0) * u) * (1 - w) + (h(0, 1) * (1 - u) + h(1, 1) * u) * w; };
{ const W = 84, craters = Array.from({ length: 17 }, (_, i) => [3 + hash(i + 3) * 78, 5 + hash(i + 40) * 12, 1.6 + 3.2 * hash(i + 77) ** 2]);
  const height = (x, y) => { const X = x * 2, u = (X - 84) / 84, edge = 1 - Math.abs(u) ** 5, top = 1.4 + 1.8 * noise(x * 0.16, 3), low = 10 + 9.5 * Math.sqrt(Math.max(0, edge)) - 4 * noise(x * 0.13 + 9, 8) * edge; if (y < top || y > low || edge < 0.02) return -1;
    const k = (y - top) / (low - top); let h = Math.sin(Math.min(1, k * 1.3 + 0.12) * Math.PI) * 6 + 5 * noise(x * 0.33, y * 0.2); for (const [cx, cy, r] of craters) { const d = Math.hypot((x - cx) * 1.6, y - cy) / r; if (d < 1.3) h -= d < 1 ? 2.6 * (1 - d * d) : -0.7; } return h; };
  const px = Array.from({ length: 21 }, (_, y) => Array.from({ length: W }, (_, x) => { const h = height(x, y); if (h < 0) return 0; const a = height(x - 1, y - 1), light = (h - (a < 0 ? h - 3 : a)) + (1 - y / 20) * 1.7; return light > 2.4 ? 3 : light > 0.25 ? 2 : 1; }));
  S.gold = cut(px, 7, 1); }

// ---- small new sprites, drawn here: medal and star ----
const draw = (rows) => pack(Array.from({ length: 21 }, (_, y) => [...(rows[y] || '').padEnd(12, '.')].map((c) => BITS[c])));
S.medal = [draw(['....kkkk....', '...kggggk...', '..kgwwgggk..', '.kgwgggggk..', '.kgwggwgggk.', 'kgwgggwggggk', 'kggwwwwwwwgk', 'kgggwwwwwggk', 'kggggwwwgggk', 'kgggwwgwwggk', 'kgggwgggwggk', '.kgggggggggk', '.kggggggggk.', '..kggggggk..', '...kggggk...', '....kkkk....'].map((r) => r.slice(0, 12)))];
S.star = [0, 1].map((f) => hires((x, y) => { const a = Math.atan2(y - 10, x - 11) + f * 0.63, r = Math.hypot(x - 11, y - 10), k = Math.cos(5 * a - Math.PI / 2) * 0.5 + 0.5; return r < 3.6 + 5 * k ** 1.5; }));

// ---- pictures made of characters ----
const cells = (p, w, h, frames) => { const bits = []; for (let f = 0; f < frames; f++) for (let cy = 0; cy < h; cy++) for (let cx = 0; cx < w; cx++) for (let y = 0; y < 8; y++) { let v = 0; for (let x = 0; x < 8; x++) v = v * 2 + (p.lit(cx * 8 + x, cy * 8 + y, f) ? 1 : 0); bits.push(v); } const col = []; for (let cy = 0; cy < h; cy++) for (let cx = 0; cx < w; cx++) col.push(p.colour(cx, cy)); return { w, h, frames, bits, col }; };
const hole = cells(png.cells(SH + 'hole-14.png', 14, 14, 4), 14, 14, 4), planetSheet = png.cells(SH + 'planet.png', 9, 5), planet = cells({ lit: planetSheet.lit, colour: (x, y) => planetSheet.row(y) }, 9, 5, 1);
{ // the name of the game as in the menu (see "picture('logo'" in tools/gfx.js)
  const Z = 3, word = [...'ZSÍRSÁRKÁNY'], rnd = hash, lit = (x, y) => { const c = Math.floor(x / 8); return y >= 0 && y < 8 && x >= 0 && c < word.length && !!(letters.glyph(word[c])[y] >> (7 - x + c * 8) & 1); }, drip = {};
  for (let c = 0; c < word.length; c++) for (let k = 0; k < 2; k++) { const x = c * 8 + Math.floor(rnd(c * 3 + k) * 6), low = lit(x, 7) ? 24 : 21; if (lit(x, low / 3 - 1)) drip[x] = [low, Math.min(32 - low, 3 + Math.floor(rnd(c * 5 + k + 1) * 9))]; }
  var logo = cells({ lit: (px, py) => { const x = Math.floor(px / Z), y = Math.floor(py / Z); if (lit(x, y)) return !(py % Z === 0 && !lit(x, y - 1) && ((px % Z === 0 && !lit(x - 1, y)) || (px % Z === 2 && !lit(x + 1, y)))); const [low, d] = drip[x] || [0, 0]; return d > 0 && py >= low && py < low + d && (px % Z === 1 || py < low + d - 2 || (py >= low + d - 3 && d > 6)); }, colour: (cx, cy) => [13, 5, 13, 5][cy] }, word.length * Z, 4, 1); }

const b64 = (a) => Buffer.from(a).toString('base64'), font = {};
for (const c of ' 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZÁÉÍÓÖŐÚÜŰ.,:!?*-/') font[c] = c === ' ' ? [0, 0, 0, 0, 0, 0, 0, 0] : letters.glyph(c);
const assets = { sprites: Object.fromEntries(Object.entries(S).map(([k, v]) => [k, b64(v.flat())])), font: Object.fromEntries(Object.entries(font).map(([k, v]) => [k, b64(v)])),
  pics: Object.fromEntries(Object.entries({ hole, planet, logo }).map(([k, p]) => [k, { w: p.w, h: p.h, frames: p.frames, bits: b64(p.bits), col: b64(p.col) }])),
  koala: Object.fromEntries(['calm', 'burp'].map((n) => [n, fs.readFileSync(`${SRC}fat-${n}.koa`).toString('base64')])) };
execFileSync('python3', [SRC + 'font.py', '/tmp/zsirbetu.woff']);
const read = (f) => fs.readFileSync(SRC + f, 'utf8'), put = { ASSETS: JSON.stringify(assets), ENGINE: read('engine.js'), SCENES: read('scenes.js'), FONT: fs.readFileSync('/tmp/zsirbetu.woff').toString('base64') };
fs.writeFileSync(__dirname + '/koncepciok.html', read('page.html').replace(/\/\*@(\w+)@\*\//g, (_, k) => put[k]));

// what the new pictures take when packed as in the game (for the estimates on the page)
const columns = (l) => { const o = []; for (let c = 0; c < 3; c++) for (const s of l) for (let y = 0; y < 21; y++) o.push(s[y * 3 + c]); return o; };
for (const k of ['fat1', 'fat2', 'gold', 'medal', 'star', 'mini', 'kid', 'fireR']) sizes[k] = `${S[k].length} sprites, ${S[k].length * 64} -> ${lz.pack([columns(S[k])]).length}`;
{ const k = ['calm', 'burp'].map((n) => fs.readFileSync(`${SRC}fat-${n}.koa`)), order = (b) => { const o = []; for (let x = 0; x < 40; x++) for (let y = 0; y < 25; y++) o.push(...b.subarray((y * 40 + x) * 8, (y * 40 + x) * 8 + 8)); return o; };
  sizes.calm = lz.pack([order(k[0])]).length + lz.pack([[...k[0].subarray(8000)]]).length; let diff = 0; for (let c = 0; c < 1000; c++) if (!k[0].subarray(c * 8, c * 8 + 8).equals(k[1].subarray(c * 8, c * 8 + 8)) || k[0][8000 + c] !== k[1][8000 + c] || k[0][9000 + c] !== k[1][9000 + c]) diff++; sizes.burpCells = diff; }
console.log(sizes, fs.statSync(__dirname + '/koncepciok.html').size);
