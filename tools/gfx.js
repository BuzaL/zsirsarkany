// Draws every picture of the game and writes it to build/ in C64 format.
// Hand-drawn parts come from gfx/*.txt, the rest is computed here.
const fs = require('fs');
const OUT = 'build/';
// ---- things worth changing --------------------------------------------------
const ROCKS = {               // r = radius in pixels, sym = the outline repeats this many times per turn
  SMALL:   { r: 6.2,  sym: 2, frames: 8,  seed: 1.3, w: 1, h: 1, cx: 12, cy: 6,   pits: [[0.3, 0.4, 0.42]] },
  MEDIUM1: { r: 10.2, sym: 2, frames: 12, seed: 2.1, w: 1, h: 1, cx: 12, cy: 9.6, pits: [[0.5, 0.5, 0.33], [0.1, 1.9, 0.2]] },
  MEDIUM2: { r: 10.0, sym: 3, frames: 8,  seed: 4.4, w: 1, h: 1, cx: 12, cy: 9.6, pits: [[0.55, 0.3, 0.3]] },
  BIG:     { r: 22,   sym: 2, frames: 12, seed: 0.6, w: 2, h: 2, cx: 24, cy: 21,  pits: [[0.5, 0.4, 0.27], [0.62, 1.7, 0.17], [0.2, 2.4, 0.13]] },
};
const HOLES = [5, 8, 11, 14]; // sizes of the black hole in characters
const LOGO = 'ZSÍRSÁRKÁNY';
const DYN = 118;              // characters from here on are loaded when needed (logo, planet, hole)
const SPRITE_BASE = 144;      // sprite pointer of the first sprite ($6400)
// -----------------------------------------------------------------------------
const rnd = (n) => { const s = Math.sin(n * 127.1 + 11.7) * 43758.5453; return s - Math.floor(s); };
const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((v) => (v + 0.5) / 16);
const bayer = (x, y) => BAYER[(y & 3) * 4 + (x & 3)];
const consts = [], tables = [], low = [], globals = ['bar_tempo, wobble, orbit_x, orbit_y']; const def = (n, v) => consts.push(`${n} = ${v}`);
const bytes = (a) => { let s = ''; for (let i = 0; i < a.length; i += 24) s += '        .byte ' + a.slice(i, i + 24).join(',') + '\n'; return s; };

// ---- sprites ------------------------------------------------------------------
const sprites = []; const BITS = { '.': 0, k: 1, g: 2, w: 3 };
const addSprite = (px) => { const b = []; for (let y = 0; y < 21; y++) for (let c = 0; c < 3; c++) { let v = 0; for (let i = 0; i < 4; i++) v = v * 4 + px[y][c * 4 + i]; b.push(v); } b.push(0); sprites.push(b); };
const addHires = (f) => { const b = []; for (let y = 0; y < 21; y++) for (let c = 0; c < 3; c++) { let v = 0; for (let i = 0; i < 8; i++) v = v * 2 + (f(c * 8 + i, y) ? 1 : 0); b.push(v); } b.push(0); sprites.push(b); };
const here = (name) => def('SPR_' + name, SPRITE_BASE + sprites.length);
const blocks = (file) => { const o = {}; let cur; for (const l of fs.readFileSync(file, 'utf8').split('\n')) { if (l.startsWith('#')) continue; if (l[0] === '@') cur = o[l.slice(1).trim()] = []; else if (l.trim()) cur.push([...l.trim()].map((c) => BITS[c])); } return o; };
const ship = blocks('gfx/ship.txt'), small = blocks('gfx/small.txt');
for (const [n, b] of Object.entries({ ...ship, ...small })) if (b.length !== 21 || b.some((r) => r.length !== 12)) throw new Error('sprite ' + n + ' is not 12 x 21');
// The dragon's pictures live in normal memory and are copied to live sprites when needed.
const dragons = []; const mirror = (r) => [...r].reverse(); const dragon = (name, list) => { def('DR_' + name, dragons.length); const keep = sprites.length; list.forEach(addSprite); dragons.push(...sprites.splice(keep)); };
dragon('TAIL_R', ['TAIL0', 'TAIL1', 'TAIL2'].map((n) => ship[n])); dragon('HEAD_R', ['HEAD0', 'HEAD1'].map((n) => ship[n]));
dragon('TAIL_L', ['TAIL0', 'TAIL1', 'TAIL2'].map((n) => ship[n].map(mirror))); dragon('HEAD_L', ['HEAD0', 'HEAD1'].map((n) => ship[n].map(mirror)));
{ const whole = ship.TAIL1.map((r, j) => [...r, ...ship.HEAD0[j]]), squash = (w, f) => w.map((r) => r.map((_, i) => { const k = Math.round((i - 11.5) / f + 11.5); return k < 0 || k > 23 ? 0 : r[k]; })), halves = (w) => [w.map((r) => r.slice(0, 12)), w.map((r) => r.slice(12))];
  const p0 = squash(whole, 0.62); dragon('TURN', [...halves(p0), ...halves(squash(whole, 0.28)), ...halves(p0.map(mirror))]); }
{ // the dragon spins and shrinks: one sprite per step
  const N = 10, pix = (x, y) => { const i = Math.floor(x / 2 + 12), j = Math.floor(y + 11); if (i < 0 || i > 23 || j < 0 || j > 20) return 0; return i < 12 ? ship.TAIL1[j][i] : ship.HEAD1[j][i - 12]; }, list = [];
  for (let f = 0; f < N; f++) { const a = f * 0.7, s = 1 / (0.62 * (1 - f / (N + 1))), px = []; for (let y = 0; y < 21; y++) { const row = []; for (let i = 0; i < 12; i++) { const x = (i * 2 + 1 - 12) * s, yy = (y - 10) * s; row.push(pix(x * Math.cos(a) + yy * Math.sin(a), -x * Math.sin(a) + yy * Math.cos(a))); } px.push(row); } list.push(px); }
  dragon('SWALLOW', list); def('SWALLOW_FRAMES', N); }
def('DRAGON_FRAMES', dragons.length); fs.writeFileSync(OUT + 'dragons.bin', Buffer.from(dragons.flat()));
const flame = (left) => (X, y) => { const f = X >> 8, x = left ? 23 - (X & 255) : X & 255, len = 9 + [3, 11][f], d = (23 - x) / len, wy = Math.abs(y - 12.5 + Math.sin(x * 0.7 + f * 2) * d * 1.4); return d <= 1 && wy < 3.6 * (1 - d) ** 0.7 && (d < 0.35 || (x + y + f) % 3); };
here('FLAME'); for (const left of [false, true]) for (let f = 0; f < 2; f++) addHires((x, y) => flame(left)(x + f * 256, y)); // two to the right, two to the left
here('GREASE'); addSprite(small.GREASE);
here('EXPLOSION'); def('EXPLOSION_FRAMES', 6);
for (let f = 0; f < 6; f++) { const px = []; for (let y = 0; y < 21; y++) { const row = []; for (let i = 0; i < 12; i++) {
  const x = i * 2 + 1 - 12, yy = y - 9.5, d = Math.hypot(x, yy), an = Math.atan2(yy, x), R = [5, 8.5, 10.5, 11, 11.5, 12][f], in0 = [-1, -1, 2.5, 5.5, 8, 9.6][f];
  const edge = R * (0.82 + 0.18 * Math.sin(an * 5 + f * 1.3)), n = rnd(i * 7 + y * 31 + f * 3); let v = 0;
  if (d < edge && d > in0 && n > f * 0.13) v = d < R * 0.42 ? 3 : d < R * 0.85 ? 2 : 1; row.push(v); } px.push(row); } addSprite(px); }
const rockPixel = (o, x, y, spin) => { // x, y relative to the centre
  const d = Math.hypot(x, y), an = Math.atan2(y, x) - spin, k = o.sym;
  const edge = o.r * (0.87 + 0.075 * Math.sin(an * k + o.seed) + 0.06 * Math.sin(an * 2 * k + o.seed * 2.3) + 0.03 * Math.sin(an * 3 * k + o.seed * 5)); if (d > edge) return -1;
  const q = Math.min(1, d / edge), nz = Math.sqrt(1 - q * q * 0.94); let nx = x / edge, ny = y / edge, l;
  for (const [pr, pa, ps] of o.pits) for (let s = 0; s < k; s++) { const a = pa + spin + s * 2 * Math.PI / k, dx = x / o.r - Math.cos(a) * pr, dy = y / o.r - Math.sin(a) * pr, pd = Math.hypot(dx, dy); if (pd < ps) { nx -= dx / ps * 1.15; ny -= dy / ps * 1.15; } }
  l = (-nx * 0.62 - ny * 0.62 + nz * 0.52); return l; };
for (const [name, o] of Object.entries(ROCKS)) {
  here(name); def(name + '_FRAMES', o.frames);
  for (let f = 0; f < o.frames; f++) { const spin = f / o.frames * 2 * Math.PI / o.sym;
    for (let sy = 0; sy < o.h; sy++) for (let sx = 0; sx < o.w; sx++) { const px = []; for (let y = 0; y < 21; y++) { const row = []; for (let i = 0; i < 12; i++) {
      const l = rockPixel(o, sx * 24 + i * 2 + 1 - o.cx, sy * 21 + y + 0.5 - o.cy, spin), t = (((i + y) & 1) - 0.5) * 0.16;
      row.push(l < -0.5 && l === -1 ? 0 : l + t > (o.w > 1 ? 1.0 : 0.88) ? 3 : l + t > 0.22 ? 2 : 1); } px.push(row); } addSprite(px); } } }
here('LIVE'); for (let i = 0; i < 8; i++) addHires(() => 0); // the dragons: 2 players x 2 halves x 2 (one shown, one being filled)
def('SPRITE_COUNT', sprites.length); if (sprites.length > 112) throw new Error('too many sprites: ' + sprites.length);
fs.writeFileSync(OUT + 'sprites.bin', Buffer.from(sprites.flat()));

// ---- characters ---------------------------------------------------------------
const chars = [new Array(8).fill(0)]; const put = (c) => chars.push(c) - 1; const rows = (f) => Array.from({ length: 8 }, (_, y) => { let v = 0; for (let x = 0; x < 8; x++) v = v * 2 + (f(x, y) ? 1 : 0); return v; });
def('CH_STAR', chars.length); for (let p = 0; p < 8; p++) put(rows((x, y) => y === 3 && x === p));
def('CH_STREAK', chars.length); for (let p = 0; p < 8; p++) put(rows((x, y) => y === 4 && (x === p || x === p + 1 || (p === 7 && x === 6))));
def('CH_STAR_END', chars.length);
{ // pebbles: 6 x 6 pixels, moved in steps of 2 across and 4 down; every place has its own turn
  const peb = (x, y, a) => { const dx = x - 2.5, dy = y - 2.5, d = Math.hypot(dx, dy), an = Math.atan2(dy, dx) - a; if (d > 2.75 + 0.55 * Math.sin(an * 3 + 0.5)) return false; const px = dx * Math.cos(a) + dy * Math.sin(a), py = -dx * Math.sin(a) + dy * Math.cos(a); return !(Math.abs(px - 0.9) < 0.75 && Math.abs(py + 0.4) < 0.75) && !(dx + dy > 2.2 && (x + y) % 2); };
  def('CH_PEBBLE', chars.length); const cells = [];
  for (let half = 0; half < 2; half++) for (let odd = 0; odd < 2; odd++) for (let ph = 0; ph < 4; ph++) { if (half && odd) { cells.push(...cells.slice(-16, -12)); continue; }
    const a = (odd * 4 + ph) * Math.PI / 12, f = (cx, cy) => rows((x, y) => { const X = cx * 8 + x - ph * 2, Y = cy * 8 + y - 1 - half * 4; return X >= 0 && X < 6 && Y >= 0 && Y < 6 && peb(X, Y, a); });
    for (const [cx, cy] of [[0, 0], [1, 0], [0, 1], [1, 1]]) { const c = f(cx, cy); cells.push(c.some((v) => v) ? put(c) : 0); } }
  def('CH_PEBBLE_END', chars.length); tables.push(`.export pebble_cells\npebble_cells:\n${bytes(cells)}`); globals.push('pebble_cells'); }
const beam = (x, y, w) => y >= 0 && y < 4 && (y === 1 || y === 2 || (((x >> 1) + w + (y === 3 ? 1 : 0)) & 1) === 0);
def('CH_BEAM', chars.length); for (let o = 0; o < 8; o++) for (let w = 0; w < 2; w++) put(rows((x, y) => beam(x, y - o, w)));
def('CH_BEAM_LOW', chars.length); for (let o = 5; o < 8; o++) for (let w = 0; w < 2; w++) put(rows((x, y) => beam(x, y + 8 - o, w)));
const drop = ['...#....', '...#....', '..###...', '.#####..', '.#.###..', '.#.###..', '..###...', '........'], dry = ['........', '........', '........', '...#....', '..#.#...', '..###...', '........', '........'];
def('CH_DROP', chars.length); put(rows((x, y) => drop[y][x] === '#')); def('CH_DRY', chars.length); put(rows((x, y) => dry[y][x] === '#'));
def('CH_BLOCK', chars.length); put(rows(() => 1)); def('CH_LINE', chars.length); put(rows((x, y) => y === 3 || y === 4)); def('CH_FRONT', chars.length); put(rows((x) => x < 2)); // the red front, redrawn as it moves
const used = new Set([...'0123456789:.', ...fs.readFileSync('src/texts.txt', 'utf8').split('\n').map((l) => (l.match(/^\w+\s*=\s"(.*)"/) || ['', ''])[1]).join('')]); // only the letters we need
const font = { ' ': 0 }; const glyph = {}; { const L = fs.readFileSync('gfx/font.txt', 'utf8').split('\n').filter((l) => l && l[0] !== '#' || /^#+[.# ]{20}/.test(l)); for (let i = 0; i < L.length; i += 9) { const names = [...L[i].slice(1)], g = L.slice(i + 1, i + 9).map((r) => r.split(' ')); names.forEach((n, k) => { glyph[n] = g.map((r) => r[k]); if (glyph[n].some((r) => !r || r.length !== 8)) throw new Error('bad glyph ' + n); if (used.has(n)) font[n] = put(rows((x, y) => glyph[n][y][x] === '#')); }); } }
def('CH_0', font['0']); if (font['9'] !== font['0'] + 9) throw new Error('digits must stay in order');
def('CH_COLON', font[':']); def('CH_DOT', font['.']);
if (chars.length > DYN) throw new Error('too many fixed characters: ' + chars.length); while (chars.length < DYN) chars.push(new Array(8).fill(0));
def('DYN', DYN); fs.writeFileSync(OUT + 'chars.bin', Buffer.from(chars.flat()));

// ---- pictures made of loaded characters: logo, planet, hole ----------------------
// f(x, y, frame) -> lit?   Every cell gets the same character number in all frames.
const picture = (name, w, h, frames, f, colour) => { const map = [], col = [], data = Array.from({ length: frames }, () => []), seen = new Map();
  for (let cy = 0; cy < h; cy++) for (let cx = 0; cx < w; cx++) { const cells = data.map((_, k) => rows((x, y) => f(cx * 8 + x, cy * 8 + y, k))); col.push(colour(cx, cy)); const key = cells.flat().join();
    if (cells.flat().every((v) => !v)) { map.push(0); continue; } if (!seen.has(key)) { seen.set(key, DYN + data[0].length); cells.forEach((c, k) => data[k].push(c)); } map.push(seen.get(key)); }
  const n = data[0].length; if (n > 256 - DYN) throw new Error(`${name}: ${n} characters do not fit`);
  globals.push(`${name}_data, ${name}_map, ${name}_col`); (name === 'hole3' || name === 'logo' ? low : tables).push(`.export ${name}_data, ${name}_map, ${name}_col\n${name}_data:\n${bytes(data.flat(2))}${name}_map:\n${bytes(map)}${name}_col:\n${bytes(col)}`);
  const N = name.toUpperCase(); def(N + '_W', w); def(N + '_H', h); def(N + '_CHARS', n); return { name, w, h, n }; };
{ const S = 3, letters = [...LOGO], lit = (x, y) => { const c = Math.floor(x / 8), g = glyph[letters[c]]; return y >= 0 && y < 8 && x >= 0 && !!g && g[y][x - c * 8] === '#'; };
  const drip = {}; for (let c = 0; c < letters.length; c++) for (let k = 0; k < 2; k++) { const x = c * 8 + Math.floor(rnd(c * 3 + k) * 6); const low = lit(x, 7) ? 24 : 21; if (lit(x, low / 3 - 1)) drip[x] = [low, Math.min(32 - low, 3 + Math.floor(rnd(c * 5 + k + 1) * 9))]; }
  picture('logo', letters.length * S, 4, 1, (px, py) => { const x = Math.floor(px / S), y = Math.floor(py / S); if (lit(x, y)) return !(py % S === 0 && !lit(x, y - 1) && ((px % S === 0 && !lit(x - 1, y)) || (px % S === 2 && !lit(x + 1, y)))); // rounded corners
    const [low, d] = drip[x] || [0, 0]; return d > 0 && py >= low && py < low + d && (px % S === 1 || py < low + d - 2 || (py >= low + d - 3 && d > 6)); }, (cx, cy) => [13, 5, 13, 5][cy]); }
{ // the planet: 72 x 40 pixels, stored in columns because it is moved by single pixels; one colour per row of characters
  const lit = (x, y) => { const dx = x - 36, dy = y - 20, d = Math.hypot(dx, dy), ry = dy + dx * 0.18, ring = Math.hypot(dx, ry * 4.2), l = (-dx * 0.7 - dy * 0.7) / 17 + 0.55;
    if (ring > 25 && ring < 35 && (ry > 0 || d > 17)) return ring < 29 || ring > 31; if (ring > 22 && ring < 37 && ry > 0) return false; return d < 17 && l + Math.sin(dy * 0.7 + dx * 0.1) * 0.12 > bayer(x, y); };
  const col = []; for (let c = 0; c < 9; c++) for (let y = 0; y < 40; y++) { let v = 0; for (let i = 0; i < 8; i++) v = v * 2 + (lit(c * 8 + i, y) ? 1 : 0); col.push(v); }
  tables.push(`.export planet_data, planet_colours\nplanet_data:\n${bytes(col)}planet_colours: .byte 4, 4, 10, 4, 4\n`); globals.push('planet_data, planet_colours'); }
HOLES.forEach((n, i) => { const R = n * 4, r = R / 2.55;
  picture('hole' + i, n, n, 4, (x, y, f) => { const dx = x + 0.5 - R, dy = (y + 0.5 - R) * 1.08, d = Math.hypot(dx, dy); if (d < r) return false; const q = d / r; if (q < 1.09) return true; if (q > 2.44) return false;
    const s = 0.55 + 0.5 * Math.sin(2 * Math.atan2(dy, dx) - 7 * Math.log(q) - f * Math.PI / 2), fade = (2.55 - q) / 1.45; return s * fade ** 0.8 * 1.25 > bayer(x, y); },
  (cx, cy) => { const q = Math.hypot(cx + 0.5 - n / 2, cy + 0.5 - n / 2) * 8 / r; return q < 1.2 ? 1 : q < 1.45 ? 7 : q < 1.75 ? 8 : q < 2.05 ? 2 : q < 2.3 ? 4 : 6; }); });

// ---- texts ----------------------------------------------------------------------
let texts = ''; for (const l of fs.readFileSync('src/texts.txt', 'utf8').split('\n')) { const m = l.match(/^(\w+)\s*=\s"(.*)"/); if (!m) continue;
  const c = [...m[2]].map((ch) => { if (font[ch] === undefined) throw new Error(`no letter for "${ch}" in: ${l}`); return font[ch]; }); if (c.length > 40) throw new Error('longer than a line: ' + l);
  globals.push('t_' + m[1]); texts += `.export t_${m[1]}\nt_${m[1]}: .byte ${[...c, 255].join(',')}\n`; def('LEN_' + m[1].toUpperCase(), c.length); }
// ---- tables taken from the song: tempo of every bar ---------------------------------
const S = require('./song.js'); const tempo = Array.from({ length: S.GRID.length / 4 | 0 }, (_, b) => { const e = S.GRID[Math.min(S.GRID.length - 1, b * 4 + 4)] - S.GRID[b * 4]; return e > 0 ? Math.min(255, Math.round(240 / e)) : 160; });
tables.push(`.export bar_tempo\nbar_tempo:\n${bytes(tempo)}`);
// wobble: 32 steps each for none, medium, small (lines)
const wob = [0, 5, 6] /* more than 6 would leave the band */.flatMap((a) => Array.from({ length: 32 }, (_, i) => Math.round((1 - Math.cos(i * Math.PI / 16)) / 2 * a)));
tables.push(`.export wobble\nwobble:\n${bytes(wob)}.export orbit_x, orbit_y\norbit_x:\n${bytes(Array.from({ length: 64 }, (_, i) => Math.round(Math.sin(i / 63 * 4 * Math.PI) * 13 * Math.sin(i / 63 * Math.PI)) & 255))}orbit_y:\n${bytes(Array.from({ length: 64 }, (_, i) => Math.round((Math.cos(i / 63 * 4 * Math.PI) - 1) * 13 * Math.sin(i / 63 * Math.PI)) & 255))}`);
fs.writeFileSync(OUT + 'gfx.inc', '; generated by tools/gfx.js\n' + consts.join('\n') + '\n' + globals.map((s) => '.import ' + s + '\n').join(''));
fs.writeFileSync(OUT + 'pictures.s', '; generated by tools/gfx.js\n.segment "PICTURES"\n' + low.join('\n') + '.segment "PICTURE2"\n' + tables.join('\n') + texts);
