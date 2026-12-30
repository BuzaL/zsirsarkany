// Draws every picture of the game and writes it to build/ in C64 format.
// Hand-drawn parts come from gfx/*.txt, the rest is computed here.
const fs = require('fs'), png = require('./png.js'), lz = require('./lz.js'), letters = require('./letters.js'), packedBytes = [];
const OUT = 'build/', LANGS = (process.argv[2] || 'hu').split(','); // node tools/gfx.js hu,en,de: the first one is built into the game
const TEXTS = Object.fromEntries(LANGS.map((l) => [l, fs.readFileSync(`src/texts/${l}.txt`, 'utf8').split('\n').map((x) => x.match(/^(\w+)\s*=\s"(.*)"/)).filter((m) => m).map((m) => [m[1], m[2]])]));
// ---- things worth changing --------------------------------------------------
const SHEETS = 'gfx/sheets/';  // artwork to edit in any paint program, see NOTES.md there
const ROCKS = {               // the sheet, how many pictures, how many sprites across and down
  SMALL:   { sheet: 'rock-small.png',   frames: 8,  w: 1, h: 1 },
  MEDIUM1: { sheet: 'rock-medium1.png', frames: 12, w: 1, h: 1 },
  MEDIUM2: { sheet: 'rock-medium2.png', frames: 8,  w: 1, h: 1 },
  BIG:     { sheet: 'rock-big.png',     frames: 12, w: 2, h: 2 },
};
const HOLES = [5, 8, 11, 14]; // sizes of the black hole in characters
const LOGO = 'ZSÍRSÁRKÁNY';
const DYN = 128;              // characters from here on are loaded when needed (logo, planet, hole)
const SPRITE_BASE = 144;      // sprite pointer of the first sprite ($6400)
// -----------------------------------------------------------------------------
const rnd = (n) => { const s = Math.sin(n * 127.1 + 11.7) * 43758.5453; return s - Math.floor(s); };
const consts = [], low = [], late = [], late2 = [], globals = ['wobble, orbit_x, orbit_y']; const def = (n, v) => consts.push(`${n} = ${v}`);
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
dragon('TURN', png.sprites(SHEETS + 'dragon-turn.png', 5, 2, 1).slice(2, 8)); // 3/4, from the front, 3/4 the other way
{ // the dragon spins and shrinks: one sprite per step
  const N = 10, pix = (x, y) => { const i = Math.floor(x / 2 + 12), j = Math.floor(y + 11); if (i < 0 || i > 23 || j < 0 || j > 20) return 0; return i < 12 ? ship.TAIL1[j][i] : ship.HEAD1[j][i - 12]; }, list = [];
  for (let f = 0; f < N; f++) { const a = f * 0.7, s = 1 / (0.62 * (1 - f / (N + 1))), px = []; for (let y = 0; y < 21; y++) { const row = []; for (let i = 0; i < 12; i++) { const x = (i * 2 + 1 - 12) * s, yy = (y - 10) * s; row.push(pix(x * Math.cos(a) + yy * Math.sin(a), -x * Math.sin(a) + yy * Math.cos(a))); } px.push(row); } list.push(px); }
  dragon('SWALLOW', list); def('SWALLOW_FRAMES', N); }
{ const sad = blocks('gfx/sad.txt'), list = []; for (const [n, b] of Object.entries(sad)) { if (b.length !== 21 || b.some((r) => r.length !== 24)) throw new Error(n + ' is not 24 x 21'); for (const x of [0, 12]) list.push(b.map((r) => r.slice(x, x + 12))); }
  dragon('SAD', list); } // left and right half of each step
def('DRAGON_FRAMES', dragons.length); if (dragons.length > 32) throw new Error('DRAGONS in cfg/game.cfg has room for 32 pictures');
const flame = (left) => (X, y) => { const f = X >> 8, x = left ? 23 - (X & 255) : X & 255, len = 9 + [3, 11][f], d = (23 - x) / len, wy = Math.abs(y - 12.5 + Math.sin(x * 0.7 + f * 2) * d * 1.4); return d <= 1 && wy < 3.6 * (1 - d) ** 0.7 && (d < 0.35 || (x + y + f) % 3); };
here('FLAME'); for (const left of [false, true]) for (let f = 0; f < 2; f++) addHires((x, y) => flame(left)(x + f * 256, y)); // two to the right, two to the left
here('GREASE'); png.sprites(SHEETS + 'grease.png', 1).forEach(addSprite); here('SHIELD'); addSprite(small.SHIELD);
here('BOMB'); addSprite(small.BOMB);
const BANG = [0, 1, 3, 4, 5]; // which pictures of the sheet: there is no room for the sixth
here('EXPLOSION'); def('EXPLOSION_FRAMES', BANG.length);
{ const all = png.sprites(SHEETS + 'explosion.png', 6); BANG.forEach((n) => addSprite(all[n])); }
for (const [name, o] of Object.entries(ROCKS)) { here(name); def(name + '_FRAMES', o.frames); png.sprites(SHEETS + o.sheet, o.frames, o.w, o.h).forEach(addSprite); }
here('LIVE'); for (let i = 0; i < 8; i++) addHires(() => 0); // the dragons: 2 players x 2 halves x 2 (one shown, one being filled)
here('HUD'); for (let i = 0; i < 16; i++) addHires(() => 0); // two score lines of 24 characters
def('SPRITE_COUNT', sprites.length); if (sprites.length > 112) throw new Error('too many sprites: ' + sprites.length);
// Stored column by column (left, middle, right third of all pictures of a group), which packs better;
// unfold_sprites (sprites.s) puts them in order at the start. Groups: first picture, how many, step.
// The two halves of the big rocks are columns 42 lines high.
const folded = [], groups = []; globals.push('sprite_groups'); const fold = (list, start, first, n, step) => {
  for (let c = 0; c < 3; c++) for (let i = 0; i < n; i++) for (let y = 0; y < 21; y++) folded.push(list[first + i * step][y * 3 + c]);
  groups.push(`<(${start} + ${first * 64}), >(${start} + ${first * 64}), ${n}, ${step * 64}`); };
const finish = (file, count) => fs.writeFileSync(OUT + file, Buffer.from(folded.splice(0).concat(new Array(count).fill(0)))); // zeros replace the unused 64th bytes
fold(dragons, 'DRAGON_DATA', 0, dragons.length, 1); finish('dragons.bin', dragons.length);
{ const big = consts.map((c) => c.match(/^SPR_BIG = (\d+)/)).find((m) => m)[1] - SPRITE_BASE, quarters = 2 * ROCKS.BIG.frames;
  fold(sprites, 'SPRITE_DATA', 0, big, 1); fold(sprites, 'SPRITE_DATA', big, quarters, 2); fold(sprites, 'SPRITE_DATA', big + 1, quarters, 2);
  if (sprites.slice(big + 2 * quarters).flat().some((v) => v)) throw new Error('sprites after the big rocks are not stored');
  finish('sprites.bin', big + 2 * quarters); }

// ---- characters ---------------------------------------------------------------
const chars = [new Array(8).fill(0)]; const put = (c) => chars.push(c) - 1; const rows = (f) => Array.from({ length: 8 }, (_, y) => { let v = 0; for (let x = 0; x < 8; x++) v = v * 2 + (f(x, y) ? 1 : 0); return v; });
def('CH_STAR', chars.length); for (let p = 0; p < 8; p++) put(rows((x, y) => y === 3 && x === p));
def('CH_STREAK', chars.length); for (let p = 0; p < 8; p++) put(rows((x, y) => y === 4 && (x === p || x === p + 1 || (p === 7 && x === 6))));
def('CH_STAR_END', chars.length);
{ // pebbles: 6 x 6 pixels, 8 places one pixel apart; every place has its own turn
  const peb = (x, y, a) => { const dx = x - 2.5, dy = y - 2.5, d = Math.hypot(dx, dy), an = Math.atan2(dy, dx) - a; if (d > 2.75 + 0.55 * Math.sin(an * 3 + 0.5)) return false; const px = dx * Math.cos(a) + dy * Math.sin(a), py = -dx * Math.sin(a) + dy * Math.cos(a); return !(Math.abs(px - 0.9) < 0.75 && Math.abs(py + 0.4) < 0.75) && !(dx + dy > 2.2 && (x + y) % 2); };
  def('CH_PEBBLE', chars.length); const cells = [[], []];
  for (let ph = 0; ph < 8; ph++) for (let cx = 0; cx < 2; cx++) { const c = rows((x, y) => { const X = cx * 8 + x - ph, Y = y - 1; return X >= 0 && X < 6 && Y >= 0 && Y < 6 && peb(X, Y, -ph * Math.PI / 12); }); cells[cx].push(c.some((v) => v) ? put(c) : 0); }
  def('CH_PEBBLE_END', chars.length); low.push(`.export pebble_left, pebble_right\npebble_left:\n${bytes(cells[0].reverse())}pebble_right:\n${bytes(cells[1].reverse())}`); globals.push('pebble_left, pebble_right'); }
const beam = (x, y, w) => y >= 0 && y < 4 && (y === 1 || y === 2 || (((x >> 1) + w + (y === 3 ? 1 : 0)) & 1) === 0);
def('CH_BEAM', chars.length); for (let o = 0; o < 8; o++) for (let w = 0; w < 2; w++) put(rows((x, y) => beam(x, y - o, w)));
def('CH_BEAM_LOW', chars.length); for (let o = 5; o < 8; o++) for (let w = 0; w < 2; w++) put(rows((x, y) => beam(x, y + 8 - o, w)));
const bomb = ['.....#..', '....#...', '..###...', '.##.##..', '.#.###..', '.#####..', '..###...', '........']; // in the score line
def('CH_BOMB', chars.length); put(rows((x, y) => bomb[y][x] === '#'));
// the ring of the vacuum bomb: two pictures each of its dense front, the thinner glow and the last embers
def('CH_SPARKS', chars.length); [0.62, 0.3, 0.1].forEach((full, i) => { for (let k = 0; k < 2; k++) { const order = Array.from({ length: 64 }, (_, n) => n).sort((a, b) => rnd(a + 90 * i + 777 * k + 3) - rnd(b + 90 * i + 777 * k + 3)), on = new Set(order.slice(0, Math.round(64 * full))); put(rows((x, y) => on.has(y * 8 + x))); } });
def('CH_BLOCK', chars.length); put(rows(() => 1)); def('CH_LINE', chars.length); put(rows((x, y) => y === 3 || y === 4)); def('CH_FRONT', chars.length); put(rows((x) => x < 2)); // the red front, redrawn as it moves
def('CH_DISC', chars.length); put(rows((x, y) => Math.hypot(x - 3.5, y - 3.5) < 4.1 && !(x === 2 && y === 2))); // a small ball, for orbs.s
def('CH_BOX', chars.length); put(rows((x, y) => x > 0 && x < 7 && y > 0 && y < 7)); put(rows((x, y) => x > 2 && x < 5 && y > 2 && y < 5)); // a step of a setting: full, empty
// Every language can use BASE; the letters beyond it have SLOTS places, which a language file fills with its own ones
// (tools/letters.js). A language with more of them has EXTRA places among the characters that belong to a round's pictures.
const { BASE, SLOTS, EXTRA, ROOM, CENTRED, BLANKS } = letters, font = { ' ': 0 }, common = {}, lines = {}, plan = {};
for (const c of letters.order) if (BASE.includes(c)) { font[c] = put(letters.glyph(c)); common[letters.glyph(c).join()] = font[c]; }
common[letters.picture('en', ' ')] = 0; for (const l of LANGS) { lines[l] = TEXTS[l].map(([k, t]) => { try { return [k, letters.compose(l, k, t)]; } catch (e) { throw new Error(`${l}.txt, ${k}: ${e.message}`); } }); plan[l] = letters.assign(common, lines[l]); }
const slot = chars.length; def('CH_SLOT', slot); def('LETTER_SLOTS', SLOTS); for (let i = 0; i < SLOTS; i++) put(plan[LANGS[0]].slots[i] ? plan[LANGS[0]].slots[i].split(',').map(Number) : new Array(8).fill(0));
def('EXTRA_LETTERS', EXTRA); def('FIRST_EXTRA', 256 - EXTRA); def('CENTRED', EXTRA + 1); def('SPARE_LETTERS', letters.SPARE.length); globals.push('spare_letters'); low.push(`.export spare_letters\nspare_letters: .byte ${[...letters.SPARE].map((c) => font[c])}\n`); // see "letter" and print_at in screen.s
def('CH_0', font['0']); for (const c of 'BDLMNOPRU') def('CH_' + c, font[c]); if (font['9'] !== font['0'] + 9) throw new Error('digits must stay in order');
def('CH_MARK', font['*']); def('CH_COLON', font[':']); def('CH_DOT', font['.']);
if (chars.length > DYN) throw new Error('too many fixed characters: ' + chars.length); const usedChars = chars.length; while (chars.length < DYN) chars.push(new Array(8).fill(0));
def('DYN', DYN); fs.writeFileSync(OUT + 'chars.bin', Buffer.from(chars.flat()));

// ---- pictures made of loaded characters: logo, planet, hole ----------------------
// f(x, y, frame) -> lit?   Every cell gets the same character number in all frames.
const picture = (name, w, h, frames, f, colour, more = []) => { const map = [], col = [], data = Array.from({ length: frames }, () => []), seen = new Map();
  // numbered down the columns: bytes that touch on the screen follow each other, which packs better
  for (let cx = 0; cx < w; cx++) for (let cy = 0; cy < h; cy++) { const cells = data.map((_, k) => rows((x, y) => f(cx * 8 + x, cy * 8 + y, k))), at = cy * w + cx; col[at] = colour(cx, cy); const key = cells.flat().join();
    if (cells.flat().every((v) => !v)) { map[at] = 0; continue; } if (!seen.has(key)) { seen.set(key, DYN + data[0].length); cells.forEach((c, k) => data[k].push(c)); } map[at] = seen.get(key); }
  data[0].push(...more); const n = data[0].length; if (n > 256 - DYN) throw new Error(`${name}: ${n} characters do not fit`);
  // packed (lz.js): one part for each character set; the map follows the characters of the second set, the colours those of the
  // third one (the logo has only one set: map and colours behind its characters)
  const parts = data.map((d) => d.flat()); parts[frames > 1 ? 1 : 0].push(...map); parts[frames > 1 ? 2 : 0].push(...col);
  if (parts.some((p) => p.length > 1024)) throw new Error(`${name}: too long for a character set`);
  globals.push(`${name}_packed`); const packed = lz.pack(parts); packedBytes.push(`${name} ${parts.flat().length} -> ${packed.length}`);
  const own = name.startsWith('hole');                     // (a file of their own on the disk, see src/game/disk.s)
  late.push(`.segment "${own ? 'HOLES' : 'BEHIND'}"\n.export ${name}_packed\n${name}_packed:\n${bytes(packed)}.segment "LATE"\n`);  // where there is room, see cfg/game.cfg
  const N = name.toUpperCase(); def(N + '_W', w); def(N + '_H', h); def(N + '_CHARS', n); return { name, w, h, n }; };
{ const S = 3, word = [...LOGO], OWN = { Á: [24, 48, 0, 120, 204, 252, 204, 204], Í: [24, 48, 0, 120, 48, 48, 48, 120] }, // the logo keeps its lower Á and Í
    lit = (x, y) => { const c = Math.floor(x / 8); return y >= 0 && y < 8 && x >= 0 && c < word.length && !!((OWN[word[c]] || letters.glyph(word[c]))[y] >> (7 - x + c * 8) & 1); };
  const drip = {}; for (let c = 0; c < word.length; c++) for (let k = 0; k < 2; k++) { const x = c * 8 + Math.floor(rnd(c * 3 + k) * 6); const low = lit(x, 7) ? 24 : 21; if (lit(x, low / 3 - 1)) drip[x] = [low, x === 29 ? 7 : Math.min(32 - low, 3 + Math.floor(rnd(c * 5 + k + 1) * 9))]; } // (29: a shape that is there already)
  picture('logo', word.length * S, 4, 1, (px, py) => { const x = Math.floor(px / S), y = Math.floor(py / S); if (lit(x, y)) return !(py % S === 0 && !lit(x, y - 1) && ((px % S === 0 && !lit(x - 1, y)) || (px % S === 2 && !lit(x + 1, y)))); // rounded corners
    const [low, d] = drip[x] || [0, 0]; return d > 0 && py >= low && py < low + d && (px % S === 1 || py < low + d - 2 || (py >= low + d - 3 && d > 6)); }, (cx, cy) => [13, 5, 13, 5][cy],
    [[0x18, 0x3c, 0x7e, 0xff, 0x18, 0x18, 0x18, 0], [0x18, 0x18, 0x18, 0xff, 0x7e, 0x3c, 0x18, 0]]); // behind it two arrows, up and down, for the menu: no fixed character is free. more_letters fills everything behind these 66
  const n = +consts.find((c) => /^LOGO_CHARS = /.test(c)).split(' = ')[1]; if (n > 66) throw new Error(`logo: ${n} characters, the language's letters begin behind 66`); def('CH_ARROW', DYN + n - 2); }
{ // the planet: 72 x 40 pixels, stored in columns because it is moved by single pixels; one colour per row of characters
  const { lit, row } = png.cells(SHEETS + 'planet.png', 9, 5);
  const col = []; for (let c = 0; c < 9; c++) for (let y = 0; y < 40; y++) { let v = 0; for (let i = 0; i < 8; i++) v = v * 2 + (lit(c * 8 + i, y) ? 1 : 0); col.push(v); }
  late.push(`.export planet_data, planet_colours\n.segment "BEHIND"\nplanet_data:\n${bytes(col)}.segment "LATE"\nplanet_colours: .byte ${[0, 1, 2, 3, 4].map(row)}\n`); globals.push('planet_data, planet_colours'); }
HOLES.forEach((n, i) => { const p = png.cells(`${SHEETS}hole-${n}.png`, n, n, 4); picture('hole' + i, n, n, 4, p.lit, p.colour); });

// ---- texts ----------------------------------------------------------------------
// All texts of a language in one block, one after the other; bit 7 marks the last letter of each. The game
// knows only their numbers: when it starts it copies one block into place and looks up where every text
// begins (take_texts in src/game/texts.s). The game itself has none of them, only the mark; all
// of them are written to build/lang-xx.prg, which the loader puts at $0375:
// first its accented letters, from $0400 on the texts.
// Behind them, at the end of the file, a language with many letters brings those that have no place in front.
const EXTRAS = ['name', 'best']; // these two have a place of their own (name_text, best_text)
const names = TEXTS[LANGS[0]].map((t) => t[0]).filter((n) => !EXTRAS.includes(n)), sizes = [], fileSizes = [];
const mark = [...names.join() + chars.length + ROOM].reduce((a, c) => (a * 31 + c.charCodeAt(0)) & 0xffff, 8); // language file and game must belong together
for (const l of LANGS) {
  const have = Object.fromEntries(TEXTS[l]), odd = [...names.filter((n) => !(n in have)), ...Object.keys(have).filter((n) => !EXTRAS.includes(n) && !names.includes(n)), ...EXTRAS.filter((n) => !(n in have))]; if (odd.length) throw new Error(`${l}.txt: missing or unknown: ${odd}`);
  const { slots, extra, instead, latin, spare, size } = plan[l], codes = { ...common }, pics = Object.fromEntries(lines[l]), bits = (p) => p.split(',').map(Number); slots.forEach((p, i) => { codes[p] = slot + i; }); extra.forEach((p, i) => { codes[p] = EXTRA - i; }); instead.forEach((p, i) => { codes[p] = font[letters.SPARE[i]]; });
  if (instead.length > spare) throw new Error(`${l}.txt: ${instead.length - spare} different letters too many`);
  const block = names.flatMap((n) => { const c = pics[n].map((p) => codes[p]), left = (40 - c.length) >> 1; if (c.length > 40) throw new Error(`${l}.txt: longer than a line: ${have[n]}`); if (!c.length) throw new Error(`${l}.txt: ${n} is empty`);
    c.push(c.pop() | 128); return CENTRED.includes(n) && left ? [EXTRA + 1, left, ...c] : BLANKS.includes(n) ? [...new Array(left).fill(0), ...c] : c; });
  const tail = [...[...extra, ...instead, ...latin].reverse().flatMap((p) => bits(p).slice(8 - size)), size + 16 * instead.length], free = ROOM - block.length - tail.length; if (free < 0) throw new Error(`${l}.txt: ${ROOM - free} bytes, ${ROOM} is the most`); sizes.push(ROOM - free);
  const file = [0x5a, 0x53, mark & 255, mark >> 8, ...block, ...new Array(free).fill(0), ...tail], front = slots.flatMap(bits);
while (front.length < SLOTS * 8) front.push(0);
  const title = EXTRAS.flatMap((n) => { const c = pics[n].map((p) => codes[p]); if (c.length > 24) throw new Error(`${l}.txt: ${n}: more than 24 letters`); if (n === 'best' && !c.length) throw new Error(`${l}.txt: best is empty`);
    c.unshift(...new Array((24 - c.length) >> 1).fill(0)); while (c.length < 24) c.push(0); c.push(c.pop() | 128); return c; }); // under the opening picture (empty: blanks), over the table
  const packed = [...lz.pack([front]), ...lz.pack([file.slice(4)]), ...lz.pack([title])]; // (each for itself: they do not lie $800 apart)
  if (4 + packed.length > 0x800 - 0x375) throw new Error(`${l}.txt: ${4 + packed.length} bytes packed, ${0x800 - 0x375} fit between $0375 and $07FF`); fileSizes.push(packed.length + 6);
  fs.writeFileSync(`${OUT}lang-${l}.prg`, Buffer.from([0x75, 3, ...file.slice(0, 4), ...packed])); if (l === LANGS[0]) fs.writeFileSync(OUT + 'reserve.bin', Buffer.from(file));
}
names.forEach((n, i) => def('t_' + n, i)); def('TEXT_COUNT', names.length); def('TEXT_BYTES', ROOM);
// ---- tables ---------------------------------------------------------------------
def('FIRST_TEMPO', require('./song.js').SONG.tempo); // of the first stage: from here on rocks get faster with the song
// wobble: 32 steps each for medium, small (lines)
const wob = [5, 6] /* more than 6 would leave the band */.flatMap((a) => Array.from({ length: 32 }, (_, i) => Math.round((1 - Math.cos(i * Math.PI / 16)) / 2 * a)));
low.push(`.export wobble\nwobble:\n${bytes(wob)}.export orbit_x, orbit_y\norbit_x:\n${bytes(Array.from({ length: 64 }, (_, i) => Math.round(Math.sin(i / 63 * 4 * Math.PI) * 13 * Math.sin(i / 63 * Math.PI)) & 255))}orbit_y:\n${bytes(Array.from({ length: 64 }, (_, i) => Math.round((Math.cos(i / 63 * 4 * Math.PI) - 1) * 13 * Math.sin(i / 63 * Math.PI)) & 255))}`);
fs.writeFileSync(OUT + 'gfx.inc', '; generated by tools/gfx.js\n' + consts.join('\n') + '\n' + globals.map((s) => '.import ' + s + '\n').join(''));
const boot = `.segment "BOOT2"\n.import DRAGON_DATA, SPRITE_DATA\n.export sprite_groups\nsprite_groups:\n${groups.map((g) => `        .byte ${g}\n`).join('')}        .byte 0, 0\n`;
console.log('packed:', packedBytes.join(', '));
console.log(`letters and fixed characters: ${usedChars} of ${DYN}, texts: ${sizes} bytes, language files: ${fileSizes.reduce((a, n) => a + Math.ceil(n / 254), 0)} blocks`);
fs.writeFileSync(OUT + 'pictures.s', '; generated by tools/gfx.js\n.segment "PICTURES"\n' + low.join('\n') + '.segment "LATE"\n' + late.join('\n') + '.segment "LATE2"\n' + late2.join('\n') + boot);
