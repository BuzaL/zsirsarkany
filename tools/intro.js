// The introduction: four pages that can be read while the game is loading (src/intro.s).   node tools/intro.js [--show OUTDIR [hu,en,...]]
// Everything is made of characters of 8 x 8 pixels with one colour each, like the hole and the planet of the game, because sprites would
// disturb the timing of the fast loader. All pages share one character set: the pictures below, then the letters of the language.
const fs = require('fs'), png = require('./png.js'), letters = require('./letters.js'), SHEETS = 'gfx/sheets/', OUT = 'build/';
// ---- things worth changing --------------------------------------------------
// The colours of the dragons in the order of the menu
const COLOURS = [5, 2, 6, 7, 1, 4, 8, 3, 10, 13, 14, 15];
const WEAPON = ['fire', 'cone', 'ice', 'gun', 'laser', 'plasma', 'rocket', 'wave', 'charge', 'mine', 'seek', 'shot']; // of each colour (colour_weapon)
// How easy they are at the normal setting: the arrows of the game's menu (1: up, 2: down)
const EASY = WEAPON.map((w) => { const m = new RegExp(`ARROWS \\d,(\\d),\\d +; ${w}$`, 'm').exec(fs.readFileSync('src/game/title.s', 'utf8')); if (!m) throw new Error(`src/game/title.s: no arrow for ${w}`); return [0, 1, -1][+m[1]]; });
const NAME = [0, 1, 2, 3, 4, 7, 6, 5, 10, 11, 9, 8];                             // weapon0 ... in the texts, for each colour
// -----------------------------------------------------------------------------
const W = 40, H = 25, BLACK = 0, WHITE = 1, RED = 2, CYAN = 3, PURPLE = 4, GREEN = 5, BLUE = 6, YELLOW = 7, ORANGE = 8, BROWN = 9, PINK = 10, DARK = 11, GREY = 12, LIME = 13, SKY = 14, LIGHT = 15;
const rows = (f) => Array.from({ length: 8 }, (_, y) => { let v = 0; for (let x = 0; x < 8; x++) v = v * 2 + (f(x, y) ? 1 : 0); return v; });
// A picture: w x h cells, lit(x, y) and the colour of each cell (undefined: whatever the page says).
const picture = (w, h, lit, colour = () => undefined) => ({ w, h, cells: Array.from({ length: h }, (_, cy) => Array.from({ length: w }, (_, cx) => ({ g: rows((x, y) => lit(cx * 8 + x, cy * 8 + y)).join(), c: colour(cx, cy) }))) });
const drawn = (list, colour) => picture(Math.ceil(list[0].length / 8), Math.ceil(list.length / 8), (x, y) => (list[y] || '')[x] === '#', colour);
const blocks = (file) => { const o = {}; let cur; for (const l of fs.readFileSync(file, 'utf8').split('\n')) { if (l.startsWith('#')) continue; if (l[0] === '@') cur = o[l.slice(1).trim()] = []; else if (l.trim()) cur.push(l.trim()); } return o; };
const ship = blocks('gfx/ship.txt'), small = blocks('gfx/small.txt');
// A sprite of double pixels as fine pixels: body and white are lit, the dark outline is not; "eye": white inside a cell of its own colour
const fine = (r, x, y) => { const c = (r[y] || '')[x >> 1]; return c === 'g' || c === 'w'; };
const hole = (n) => { const p = png.cells(`${SHEETS}hole-${n}.png`, n, n, 4); return picture(n, n, (x, y) => p.lit(x, y, 0), (cx, cy) => p.colour(cx, cy)); };
const planet = () => { const p = png.cells(SHEETS + 'planet.png', 9, 5); const n = (cx, cy) => { let k = 0; for (let i = 0; i < 64; i++) if (p.lit(cx * 8 + i % 8, cy * 8 + (i >> 3))) k++; return k; }; // (single dots in a cell are not worth a character)
  return picture(9, 5, (x, y) => p.lit(x, y) && n(x >> 3, y >> 3) > 3, (cx, cy) => p.row(cy)); };
// The dragons, finer than the sprites but built like the game's own ones (gfx/medium/ship.txt): bat's wing with black bones, a neck, a long snout with
// a nostril, an eye with a heavy brow, teeth all along the mouth and a white lower jaw. A cell has one colour, so what is white lies in cells of its
// own; the maps say which: w = white, . = the dragon's colour. Whoever changes a drawing must keep that in mind.
const face = (list, map) => { const L = list.trim().split('\n'), p = picture(6, map.length, (x, y) => (L[y] || '')[x] === '#', (cx, cy) => (map[cy][cx] === 'w' ? WHITE : undefined)); p.own = true; return p; };
const dragon = face(`
..........#.....##..............................
..........##....####............................
...###....####...####.....####..................
...#######.####...#####.#######.................
....#######.###....###############..............
.....#######.###....##############..............
...##..######.##.....###.###########......##....
.######..#####.#......##...#########.....#####..
.########...###.....###.........##############..
..#########...##...####.##......##########.####.
....##########.....##########...################
#....###.######.#..#########..#.################
##.................#########..##################
###....#..#######.######.######.################
.##...##.###############..####..################
.###.##################.........###############.
..######.############...#.########.##.####.##.##
...#####..##########....#..#####.#...#...#...#..
....####....######..#...##......................
....###...........##....###.....################
...###...........#.#....###############.#######.
...#.#...................#######................
................................................
................................................`, ['..w...', '...w..', '.ww.ww']);
// The same in two rows, with its mouth open: for the weapons and for "go on". Only the eye, the teeth and the lower jaw are white
const low = face(`
..........##....................................
..##......###....##.............#...............
.#####...####.....####..........###.......##....
...#####..####.....#####.#......#####....#####..
.##..####..###......###..###....##############..
#######..#..###....####..##..#..##########.####.
.##########..##...#####..##..##.################
...#########......#####...####..###############.
#................#################.##.##.##.##.#
##.....#######.################..#..#.....#...#.
###...####################......................
.##..##################.##......................
.###################.....##.....................
..######..##......##.....####..........#..##....
....###..##.......#.#.....###################...
...#.#......................###############.....`, ['...w..', '....ww']);
const mirrored = (p) => ({ w: p.w, h: p.h, cells: p.cells.map((r) => [...r].reverse().map((c) => ({ c: c.c, g: c.g.split(',').map((v) => { let o = 0; for (let i = 0; i < 8; i++) o |= ((v >> i) & 1) << (7 - i); return o; }).join() }))) });
const cut = (p, x, y, w, h) => ({ w, h, cells: p.cells.slice(y, y + h).map((r) => r.slice(x, x + w)) });
const disc = (cx, cy, r) => (x, y) => Math.hypot(x - cx, y - cy) < r, any = (...f) => (x, y) => f.some((g) => g(x, y));

// ---- small pictures ----------------------------------------------------------
const KEYCAPS = {}; { const L = fs.readFileSync('gfx/keycaps.txt', 'utf8').split('\n').filter((l) => l[0] === '@' || /^[.#]{8}( |$)/.test(l));     // the letters on drawn keys
  for (let i = 0; i < L.length; i += 9) [...L[i].slice(1)].forEach((c, k) => { KEYCAPS[c] = L.slice(i + 1, i + 9).map((r) => parseInt(r.split(' ')[k].replace(/#/g, 1).replace(/\./g, 0), 2)); }); }
const key = (w) => picture(w, 3, (x, y) => { const R = w * 8 - 1; if (y < 3 || y > 21 || x < 1 || x > R - 1) return false; const top = y === 3, low = y >= 19, side = x === 1 || x === R - 1; if ((x < 3 || x > R - 3) && (y < 5 || y > 19)) return (x === 2 || x === R - 2) && (y === 4 || y === 20); return top || low || side; });
// A joystick with two buttons on its base; "on": one of them is pressed (an arrow points at it)
const stick = (x, y) => disc(20, 6, 6.2)(x, y) && !disc(17.5, 4, 1.5)(x, y), pole = (x, y) => x > 17 && x < 23 && y > 12 && y < 23, base = (x, y) => (y >= 21 && y < 23 && x > 11 && x < 29) || (y >= 24 && y < 32 && x > 1 + (31 - y) * 0.4 && x < 38 - (31 - y) * 0.4);
const joystick = picture(5, 4, (x, y) => stick(x, y) || pole(x, y) || base(x, y), (cx, cy) => (cy < 2 ? RED : GREY));
const button = picture(3, 3, (x, y) => (x > 9 && x < 14 && y < 3) || (y >= 3 && y < 8 && Math.abs(x - 11.5) < 7.6 - y) || (y >= 10 && y < 16 && Math.hypot(x - 11.5, (y - 16) * 1.5) < 9.4) || (y >= 17 && y < 23 && x > 0 && x < 23 && !(y === 17 && (x < 2 || x > 21))), (cx, cy) => [YELLOW, RED, GREY][cy]);
const cross = picture(3, 3, (x, y) => { const X = Math.abs(x - 11.5), Y = Math.abs(y - 11.5), a = Math.max(X, Y), b = Math.min(X, Y); return a > 3.6 && a < 11.6 && (a > 7 ? b < 11.8 - a : b < 1.6); }, () => WHITE);
const enter = picture(5, 2, (x, y) => { const box = (y === 0 || y === 13) ? x > 1 && x < 38 : y < 13 ? x === 1 || x === 38 : y < 16 && x > 1 && x < 38 && y !== 15; const arrow = (y >= 6 && y < 8 && x > 12 && x < 28) || (x >= 26 && x < 28 && y > 2 && y < 8) || (x > 9 && x < 15 && Math.abs(y - 6.5) < x - 9); return box || arrow; }, () => GREY);
const left = picture(1, 1, (x, y) => Math.abs(y - 3.5) < x && x < 5 && x > 0, () => WHITE), right = picture(1, 1, (x, y) => Math.abs(y - 3.5) < 7 - x && x > 2 && x < 7, () => WHITE);
const sprite = (n, w = 3, h = 2) => picture(w, h, (x, y) => fine(small[n], x + (24 - w * 8) / 2, y));
// a drop of grease with a thin gleam on its left, as broad as in the game
const drop = picture(2, 2, (x, y) => { const cy = 9.8, d = Math.hypot(x - 7.5, y - cy), t = y < cy && Math.abs(x - 7.5 + (y < 4 ? 0.6 : 0)) < 0.5 + (y / cy) ** 1.6 * 5.4; return (d < 6 || t) && !(x === 4 && y > 7 && y < 12) && !(x === 5 && y === 12); });
// the bomb: the cell with the fuse has a colour of its own, so the ball keeps out of it and wears a cap there
const bomb = drawn(`
.............#..
...........#.##.
..........#.###.
.........#...#..
........##......
...####.###.....
.######.####....
.########.##....
##..#######.....
##..########....
############....
############....
############....
.##########.....
..########......
....####........`.trim().split('\n'), (cx, cy) => (cx && !cy ? WHITE : PINK));
// what is picked up in the game: the shield
const guard = drawn(`
.##############.
.#............#.
.#.##########.#.
.#.##..###....#.
.#.##..###....#.
.#.##.####....#.
.#.#######....#.
.#.#######....#.
.#.#######....#.
..#.######...#..
..#.######...#..
..#..#####..#...
...#..####..#...
....#..##..#....
.....##..##.....
.......##.......`.trim().split('\n'), () => CYAN);
// the tub of the letter
const tub = drawn(`
................
.......##.......
.....#####......
...########.....
..##########.#..
.##############.
.##############.
..##.######.###.
................
################
################
.#####.#######..
.#####.#######..
#####...#######.
####.....######.
.###.....#####..
.####...######..
.#############..
.#############..
.#############..
................
.#############..
..###########...
................`.trim().split('\n'), (cx, cy) => (cy ? LIGHT : YELLOW));
// a rock of the game with craters, its far side in the shade
const rock = drawn(`
.......#####............
.....#########..........
....############........
..###########..##.......
..###....####..##.#.....
.###......#######.#.#...
.###.....########.##.#..
.####...#######.##.#.#..
##############.##.#.#.#.
####################.#..
#####..####....###.#.#..
#####..###......#.##.#..
.#########.....##.#.#.#.
.##########...##.##.#...
..#############.#.#.#...
..###..########.##.#....
....#.########.#.#.#....
.....########.#.#.#.....
.......######.#.#.......
.........###.#..........
........................`.trim().split('\n'), () => LIGHT);
const cup = picture(2, 2, (x, y) => (y < 8 && x > 3 && x < 12 && Math.abs(x - 7.5) < 4.5 - Math.max(0, y - 5) && !(x === 5 && y < 5)) || (y < 5 && (x === 1 || x === 14) && y > 0) || ((y === 0 || y === 5) && ((x > 1 && x < 4) || (x > 11 && x < 14))) || (y >= 8 && y < 11 && (x === 7 || x === 8)) || (y >= 11 && y < 13 && x > 4 && x < 11) || (y === 13 && x > 2 && x < 13), () => YELLOW);
const door = picture(2, 2, (x, y) => (x > 5 && x < 15 && (y === 0 || y === 14)) || ((x === 14 || x === 5) && y < 15 && !(x === 5 && y > 3 && y < 11)) || (y > 5 && y < 9 && x > 3 && x < 10) || (x < 5 && Math.abs(y - 7) <= x), () => LIGHT);
const turn = picture(3, 2, (x, y) => (y >= 2 && y < 5 && x > 6 && x < 22) || (x < 8 && x > 1 && Math.abs(y - 3) < Math.min(x - 1, 4)) || (y >= 11 && y < 14 && x > 1 && x < 17) || (x > 15 && x < 22 && Math.abs(y - 12) < Math.min(22 - x, 4)), (cx, cy) => (cy ? YELLOW : WHITE));
const easy = picture(1, 1, (x, y) => y > 0 && (y < 5 ? Math.abs(x - 3.5) <= y - 0.5 : x > 2 && x < 5), () => LIME), hard = picture(1, 1, (x, y) => y > 0 && (y > 3 ? Math.abs(x - 3.5) <= 7.5 - y : x > 2 && x < 5), () => PINK);
const spot = (r, c) => picture(1, 1, (x, y) => Math.hypot(x - 3.5, y - 3.5) < r, () => c), empty = picture(1, 1, (x, y) => { const d = Math.hypot(x - 3.5, y - 3.5); return d < 3.4 && d > 2; }, () => GREY);
const star = [0, 1, 2].map((k) => picture(1, 1, (x, y) => [x === 2 && y === 5, x === 6 && y === 1, (x === 4 && y > 1 && y < 5) || (y === 3 && x > 2 && x < 6)][k]));

// ---- the weapons: what comes out of the mouth. Two rows high at most, the middle of the mouth is line 12 ----------------------
// The dragon's fire: a tongue that grows thin and leaves two sparks. On the page of the keys there is a short one made of the same cells
const line = 12, fire = drawn(`
................................................................
................................................................
................................................................
.......................#########................................
..........###........##############.....######..................
.........#####.....##################.##########................
.........######.################################................
........########################################................
###################################################.............
#######################################################.........
###########################################################.....
#############################################################...
########################################################........
........############################################......###...
.........#####..##############..#############.............##....
...................########........######.......................`.trim().split('\n'), (cx) => [WHITE, YELLOW, YELLOW, YELLOW, ORANGE, ORANGE, RED, RED][cx]);
const fx = {
  fire,
  cone: picture(6, 2, (x, y) => { const d = Math.abs(y - 9.5) * 1.25, k = x >> 3; return d < 1.6 + x * 0.21 && Math.hypot(x, d * 2) < 47 && (k < 3 || (k < 4 ? (x + 2 * y) & 3 : k < 5 ? (x + y) & 1 : !(x & 1 || (x + y * 2) & 2))); }, (cx) => [WHITE, YELLOW, YELLOW, ORANGE, RED, RED][cx]),
  ice: picture(8, 2, (x, y) => { const z = Math.abs((x + 6) % 12 - 6) - 3; return Math.abs(y - line) < 1.1 || (x > 6 && (x % 12 === 0) && Math.abs(y - line) < 4) || (x > 6 && Math.abs(Math.abs(y - line) - Math.abs(((x + 6) % 12) - 6)) < 0.6 && Math.abs(y - line) < 3.4); }, (cx) => [WHITE, WHITE, CYAN, CYAN, CYAN, SKY, SKY, BLUE][cx]),
  gun: picture(9, 2, (x, y) => { const k = x % 24, up = [0, -1, 1][Math.floor(x / 24)]; return Math.abs(y - line - up) < 1.2 && k > 1 && k < 20 && (k - 1) % 7 < 5; }, (cx) => (cx % 3 ? YELLOW : WHITE)),
  laser: picture(12, 2, (x, y) => Math.abs(y - line) < 1.1 || (x < 5 && Math.abs(y - line) < 3.2 - x * 0.5), (cx) => (cx < 8 ? WHITE : cx < 10 ? CYAN : SKY)),
  plasma: picture(6, 2, (x, y) => { const d = Math.hypot(x - 39.5, y - 7.5); return (d < 7.5 && !(d > 4.6 && d < 5.8)) || (x < 28 && x > 4 && Math.abs(y - 10.6 - Math.sin(x * 0.5)) < (x - 2) / 14 && (x + y) % 3); }, (cx) => (cx < 4 ? PURPLE : PINK)),
  rocket: picture(9, 2, (x, y) => { const X = x - 34; return (X >= 0 && X < 14 && Math.abs(y - 9) < 3) || (X >= 14 && X < 20 && Math.abs(y - 9) < 3 - (X - 14) * 0.5) || (X >= 0 && X < 5 && Math.abs(y - 9) < 5.6 - X * 0.6) || (X < -1 && x > 2 && Math.abs(y - 10.5 - Math.sin(x * 0.8)) < 1.8 * x / 32 + 0.4 && (x * 3 + y * 2) % 5 > 1) && true; }, (cx) => [RED, RED, ORANGE, YELLOW, LIGHT, WHITE, ORANGE][cx]),
  wave: picture(10, 2, (x, y) => { const m = 8 + Math.sin(x * Math.PI / 16) * 5.4; return Math.abs(y - m) < 1.3 + 0.7 * Math.abs(Math.cos(x * Math.PI / 16)); }, (cx) => (cx < 2 ? WHITE : CYAN)),
  charge: picture(8, 2, (x, y) => disc(4, 10, 1.7)(x, y) || disc(11.5, 9.5, 2.9)(x, y) || (disc(30, 9, 4.6)(x, y) && !disc(28.5, 7.5, 1)(x, y)) || (disc(51, 8.5, 7.8)(x, y) && !disc(48.5, 6, 1.6)(x, y)), (cx) => (cx < 2 ? WHITE : PINK)),
  mine: picture(8, 2, (x, y) => { const X = x - 36, Y = y - 8, d = Math.hypot(X, Y), a = Math.atan2(Y, X); return (d < 4.6 && !(Math.hypot(X + 1.5, Y + 1.5) < 1.1)) || (d < 7.6 && Math.abs(Math.sin(a * 4)) < 0.3) || (x < 26 && x > 3 && Math.abs(y - line + (x - 3) * 0.13) < 0.8 && x % 6 < 3); }, (cx) => (cx < 3 ? GREEN : LIME)),
  seek: picture(10, 2, (x, y) => { const m = line - 8 * Math.max(0, (x - 14) / 40) ** 1.7; return (Math.abs(y - m) < 1.2 && x % 8 < 5 && x < 52) || (Math.hypot(x - 60, y - 6) < 5.6 && Math.hypot(x - 60, y - 6) > 4.2) || ((x === 60 || y === 6) && Math.abs(x - 60) + Math.abs(y - 6) < 8 && Math.abs(x - 60) + Math.abs(y - 6) > 2) || (x > 59 && x < 62 && y > 4 && y < 7); }, (cx) => (cx < 6 ? SKY : WHITE)),
  shot: picture(8, 2, (x, y) => [-1, 0, 1].some((k) => { const X = 54 - Math.abs(k) * 3, Y = 8 + k * 5.4, a = x / X, m = 11.5 + (Y - 11.5) * a; return Math.hypot(x - X, y - Y) < 2.6 || (x > 6 && x < X - 5 && Math.abs(y - m) < 0.6 && x % 4 < 2); }), (cx) => (cx < 3 ? YELLOW : cx < 5 ? GREY : WHITE)),
};
fx.rocket.w = 7; fx.rocket.cells.forEach((r) => { r.length = 7; });

// ---- texts ---------------------------------------------------------------------
const read = (l) => { const f = `src/texts/${l}.txt`; return Object.fromEntries(fs.readFileSync(f, 'utf8').split('\n').map((x) => x.match(/^(\w+)\s*=\s"(.*)"/)).filter((m) => m).map((m) => [m[1], m[2]])); };
const RTL = { he: 1, ar: 1, fa: 1, ur: 1 }, WIDE = /[\u3000-\u9fff\uac00-\ud7af\uff00-\uffef]/;
const size = (l, k, t) => letters.compose(l, k, t).length;
// Lines of at most n letters. Chinese and Japanese have no blanks: there a line may end anywhere but in front of a full stop.
const wrap = (l, k, t, n, first = n) => { const words = WIDE.test(t) && !/ko/.test(l) ? t.match(/[A-Z0-9]+|.[、。，．！？!?.,:」』）]*/gsu) : t.split(' ').flatMap((w, i) => (i ? [' ', w] : [w])), out = ['']; for (const w of words) { if (size(l, k, out.at(-1) + w) > (out.length > 1 ? n : first)) { if (w !== ' ') out.push(w); else out.push(''); } else out[out.length - 1] += w; } return out.map((x) => x.trim()).filter((x) => x); };

// ---- the pages -------------------------------------------------------------------
class Page {
  constructor(l, texts, own) { this.l = l; this.own = own; this.t = texts; this.texts = []; this.cells = Array.from({ length: H }, () => Array.from({ length: W }, () => null)); }
  put(p, x, y, colour) { p.cells.forEach((r, cy) => r.forEach((c, cx) => { const X = x + cx, Y = y + cy; if (X >= 0 && X < W && Y >= 0 && Y < H && c.g !== '0,0,0,0,0,0,0,0') this.cells[Y][X] = { g: c.g, c: (p.own && c.c) ?? (typeof colour === 'function' ? colour(cx, cy) : colour) ?? c.c ?? LIGHT }; })); return this; }
  text(k, x, y, colour, { align = 'left', wide = 0, line = null, arrow = 0 } = {}) { const g = letters.compose(line === null ? this.l : this.own, k, line ?? this.t[k]), X = align === 'middle' ? x + ((wide - g.length) >> 1) : align === 'right' ? x + wide - g.length : x; this.texts.push({ x: X, y, colour, g, name: line === null ? k : null, column: arrow > 2 ? x - 2 : x - x % 20, arrow }); g.forEach((p, i) => { if (X + i >= 0 && X + i < W) this.cells[y][X + i] = p === '0,0,0,0,0,0,0,0' ? null : { g: p, c: colour, letter: true }; }); return this; }
  arrow(up, x, y) { this.put(up > 0 ? easy : hard, x, y); this.cells[y][x].letter = true; }                          // (the C64 puts it there with the name)
  latin(s, x, y, colour) { [...s].forEach((c, i) => { if (c !== ' ') this.cells[y][x + i] = { g: (KEYCAPS[c] || letters.glyph(c, 'en')).join(), c: colour }; }); return this; }
  key(s, x, y, colour = LIGHT) { const w = s.length + 2; this.put(key(w), x, y, colour); return this.latin(s, x + 1, y + 1, WHITE); }
  stars(n, seed, x0 = 0, y0 = 0, x1 = W, y1 = 21) { let r = seed; const next = () => (r = (r * 1103515245 + 12345) % 2147483648) / 2147483648; for (let i = 0; i < n; i++) { const x = x0 + Math.floor(next() * (x1 - x0)), y = y0 + Math.floor(next() * (y1 - y0)), k = Math.floor(next() * 7); if (!this.cells[y][x]) this.put(star[k % 2], x, y, [GREY, DARK, LIGHT, SKY, DARK][Math.floor(next() * 5)]); } return this; }
  foot(n) { for (let i = 0; i < 4; i++) this.put(i === n ? spot(3.4, WHITE) : empty, 16 + i * 2, 24); return this.put(left, 13, 24, n > 0 ? WHITE : DARK).put(right, 25, 24, n < 3 ? WHITE : DARK).put(enter, 28, 23).put(low, 34, 23, DARK); } // back, forward; return: the game
}
// A sheet of paper with a folded corner: only its edge is drawn, the letters on it are light on black like all others.
const sheet = (w, h) => picture(w, h, (x, y) => { const R = w * 8 - 3, B = h * 8 - 4, fold = x - (R - 13) - (y - 3); if (x < 2 || x > R || y < 3 || y > B || fold > 0) return false;
  return x === 2 || y === 3 || y === B || (x === R && y >= 16) || fold === 0 || (y === 16 && x >= R - 13) || (x === R - 13 && y < 16); }, () => LIGHT);
// The letter (its signature on the far side, then the postscript), and below the paper what the dragons say to it.
const story = (l, t, o) => { const p = new Page(l, t, o), [letter, answer] = t.intro.split(' // '), [body, name, ps] = letter.split(' / ')
    .map((x, i) => wrap(o, 'intro', x, 34, i ? 34 : 32)), far = !RTL[o];
  if (!answer || !ps) throw new Error(`intro-${o}.txt: the story is "LETTER / SIGNATURE / POSTSCRIPT // ANSWER"`);
  const n = body.length + name.length + ps.length, step = n > 6 ? 1 : 2, air = step > 1 ? 0 : Math.min(2, 11 - n), h = 13, top = 8; // (all languages share the sheet)
  if (n > 11) throw new Error(`intro-${o}.txt: the letter has ${n} lines, 11 are the most`);
  if (size(o, 'intro', answer) > 36) throw new Error(`intro-${o}.txt: the answer has more than 36 letters`);
  p.put(planet(), 0, 0); p.put(hole(8), 31, 0); p.put(dragon, 4, 5, GREEN); p.put(dragon, 12, 2, RED);
  p.put(tub, 28, 3); [[20, 3], [24, 1], [23, 5]].forEach(([x, y]) => p.put(drop, x, y, YELLOW));
  for (let y = top; y < 22; y++) p.cells[y].fill(null); p.put(sheet(38, h), 1, top);
  let y = top + 1 + (step > 1 ? 0 : (11 - n - air) >> 1); const fold = y; const put = (list, right) => list.forEach((s) => { p.text('intro', 3, y, WHITE, { line: s, align: right ? 'right' : 'left', wide: y < fold + 1 ? 32 : 34 }); y += step; }); // the first line leaves room for the folded corner
  put(body, !far); if (air) y++; put(name, far); if (air > 1) y++; put(ps, !far);                                // (up to six lines with an empty one between them)
  return p.text('intro', 2, 21, YELLOW, { line: answer, align: 'middle', wide: 36 }).stars(21, 7, 0, 0, W, top).foot(0); };
// One line for each thing to do; what to press for the first dragon (a joystick or keys) and for the second one.
const controls = (l, t, o) => { const p = new Page(l, t, o), or = (y) => p.latin('/', 11, y, GREY);
  p.put(dragon, 9, 0, GREEN).put(dragon, 30, 0, RED);
  p.put(cross, 1, 4).put(joystick, 5, 3).latin('JOY 2', 5, 7, WHITE); or(5); p.key(';', 16, 3).key('Z', 13, 6).key('/', 16, 6).key('X', 19, 6).put(joystick, 31, 3).latin('JOY 1', 31, 7, WHITE);
  p.put(cut(fire, 0, 0, 2, 2), 0, 9).put(cut(fire, 1, 0, 1, 2), 2, 9, ORANGE).put(cut(fire, 6, 0, 2, 2), 3, 9).put(button, 6, 9); or(10); p.key('SPACE', 14, 9).put(button, 32, 9);
  p.put(bomb, 1, 12).key('B', 13, 12).latin('/', 17, 13, GREY).key('Q', 19, 12).key('K', 32, 12);
  p.put(turn, 1, 15).put(right, 5, 16, YELLOW).put(left, 7, 16, YELLOW).put(button, 8, 15); or(16); p.key('SHIFT', 14, 15).put(key(3), 32, 15, LIGHT); p.cells[16][33] = { g: [0x3c, 0x66, 0x6e, 0x6e, 0x60, 0x62, 0x3c, 0].join(), c: WHITE };
  p.put(cup, 1, 18).key('F7', 15, 18).put(door, 25, 18).key('RUN/STOP', 29, 18);
  return p.foot(1); };
// The name stands above the dragon and its shot, in the middle; the arrow right beside it. On the C64 the names are those of the language,
// so src/intro.s finds their places: the same rule.
const middle = (n) => (18 - n) >> 1;
const weapons = (l, t, o) => { const p = new Page(l, t, o), named = (k, x, y, colour, arrow) => { const n = size(l, k, t[k]); p.text(k, x + middle(n), y, colour, { arrow }); if (arrow) p.arrow(arrow, x + middle(n) + n + 1, y); };
  const legend = (k, y, colour, arrow) => { if (size(l, k, t[k]) > 10) throw new Error(`${l}.txt: ${k} has more than 10 letters`); p.text(k, 2, y, colour, { arrow: arrow + 8 }).arrow(arrow, 0, y); };
  COLOURS.forEach((c, i) => { const x = i % 2 * 20, y = Math.min((i >> 1) * 4, 19), w = fx[WEAPON[i]]; named('weapon' + NAME[i], x, y, c === BLUE ? SKY : c === RED ? PINK : c, EASY[i]); p.put(low, x + 1, y + 1, c).put({ ...w, cells: w.cells }, x + 7, y + 1); });
  legend('mode0', 23, LIME, 1); legend('mode2', 24, PINK, -1); return p.foot(2); };
const things = (l, t, o) => { const p = new Page(l, t, o), at = (k, y, colour) => { const [head, ...more] = t[k].split(/\s*[:：]\s*/), side = { align: RTL[o] ? 'right' : 'left', wide: 22 }, put = (line, y, c) => { if (size(o, k, line) > 22) throw new Error(`intro-${o}.txt, ${k}: more than 22 letters: ${line}`); p.text(k, 17, y, c, { line, ...side }); }; put(head, y, colour); wrap(o, k, more.join(': '), 22).forEach((x, i) => put(x, y + 1 + i, WHITE)); };
  p.put(dragon, 1, 1, GREEN).put(drop, 9, 1, YELLOW).put(drop, 12, 2, YELLOW); at('intro_grease', 1, YELLOW);
  p.put(guard, 1, 5).put(dragon, 4, 5, CYAN).put(rock, 13, 4); at('intro_shield', 5, CYAN);
  p.put(bomb, 4, 9).put(rock, 9, 8).put(rock, 0, 10); at('intro_bomb', 9, PINK);
  p.put(dragon, 0, 13, RED); t.intro_two.split(' / ').forEach((x, i, all) => { if (all.length !== 2 || size(o, 'intro_two', x) > 22) throw new Error(`intro-${o}.txt, intro_two: two lines of at most 22 letters: ${x}`); p.text('intro_two', 17, 13 + i, LIME, { line: x, align: RTL[o] ? 'right' : 'left', wide: 22 }); });
  p.put(hole(8), 6, 14).put(dragon, 0, 17, GREEN); at('intro_hole', 17, ORANGE); if (l !== 'ko') /* (no room for it) */ p.text('turn', 17, 20, YELLOW, { line: t.turn, align: RTL[o] ? 'right' : 'left', wide: 22 }); return p.foot(3); };
const LANGS = /^LANGS = (.*)/m.exec(fs.readFileSync('Makefile', 'utf8'))[1].trim().split(' '), NEW = ['intro', 'intro_grease', 'intro_shield', 'intro_bomb', 'intro_two', 'intro_hole'];
const INTRO = Object.fromEntries(LANGS.map((l) => [l, `src/texts/intro-${l}.txt`]).filter(([, f]) => fs.existsSync(f)).map(([l, f]) => [l, Object.fromEntries([...fs.readFileSync(f, 'utf8').matchAll(/^(\w+)\s*=\s"(.*)"/gm)].map((m) => [m[1], m[2]]))]));
// A language without its own introduction gets the English one; what is in the game's texts is its own in any case.
const pages = (l, more) => { const own = more || INTRO[l], t = { ...read(l), ...(own || INTRO.en) }; for (const k of NEW) if (!t[k]) throw new Error(`intro-${l}.txt: ${k} is missing`); return [story, controls, weapons, things].map((f) => f(l, t, own ? l : 'en')); };
module.exports = { W, H, pages, png, INTRO };

const ROWS = 22, BAR = [240, 249], bits = (g) => g.split(',').map(Number), BLANK = '0,0,0,0,0,0,0,0';
if (require.main === module && process.argv[2] === '--show') {                       // pictures of all pages, for looking at them
  const S = 3, dir = process.argv[3], more = process.argv[5] ? JSON.parse(fs.readFileSync(process.argv[5], 'utf8')) : {};
  for (const l of (process.argv[4] || 'hu').split(',')) { const list = pages(l, more[l]), w = W * 8 + 16, h = H * 8 + 16, sheet = new Uint8Array(w * 2 * S * h * 2 * S).fill(DARK);
    list.forEach((p, n) => { const ox = (n & 1) * w + 8, oy = (n >> 1) * h + 8; for (let y = 0; y < H * 8; y++) for (let x = 0; x < W * 8; x++) { const c = p.cells[y >> 3][x >> 3], v = c && bits(c.g)[y & 7] >> (7 - (x & 7)) & 1 ? c.c : 0; for (let a = 0; a < S; a++) for (let b = 0; b < S; b++) sheet[((oy + y) * S + a) * w * 2 * S + (ox + x) * S + b] = v; } });
    png.write(`${dir}/intro-${l}.png`, w * 2 * S, h * 2 * S, sheet, png.PALETTE); }
} else if (require.main === module) {                                                // build/intro.inc, build/intro-*.bin
  const { crunchTogether, classBytes } = require('./pack.js'), gfx = fs.readFileSync(OUT + 'gfx.inc', 'utf8'), num = (n) => +new RegExp(`^${n} = (\\d+)`, 'm').exec(gfx)[1], list = pages('en');
  // what more than one page shows stays in the character set
  const seen = new Map(); list.forEach((p, n) => p.cells.forEach((r) => r.forEach((c) => { if (c && !c.letter && c.g !== BLANK) seen.set(c.g, (seen.get(c.g) || new Set()).add(n)); })));
  const common = [...seen].filter(([, s]) => s.size > 1).map(([g]) => g).concat([easy, hard].map((a) => a.cells[0][0].g)), code = new Map(common.map((g, i) => [g, i + 1])), streams = [common.flatMap(bits)]; let most = 0;
  for (const p of list) { const own = new Map(), screen = [], colours = []; let last = 0;
    for (let y = 0; y < ROWS; y++) for (let x = 0; x < W; x++) { const c = p.cells[y][x]; if (!c || c.letter || c.g === BLANK) { screen.push(0); colours.push(last); continue; } const now = code.has(c.g) || own.has(c.g); if (!now) own.set(c.g, common.length + 1 + own.size); screen.push(now ? code.get(c.g) || own.get(c.g) : 255); /* 255: the next one of the page's own */ colours.push(last = c.c); }
    most = Math.max(most, common.length + own.size); streams.push([...own.keys()].flatMap(bits), screen, colours); }
  const owns = streams.slice(1).filter((_, i) => i % 3 === 0).map((x) => x.length / 8), packed = crunchTogether(streams), first = packed.packed.slice(0, 1), rest = packed.packed.slice(1), sizes = (a) => a.map((b, i) => a.slice(0, i).reduce((n, x) => n + x.length, 0));
  fs.writeFileSync(OUT + 'intro-first.bin', Buffer.concat(first)); fs.writeFileSync(OUT + 'intro-rest.bin', Buffer.concat(rest));
  // The texts of a language as codes of the game: its Latin letters, the language's own ones from CH_SLOT on and those behind its texts from EXTRA
  // letters downwards (see tools/gfx.js); from 128 on letters that only the introduction needs, they come with it.
  const texts = Object.fromEntries(LANGS.map((l) => [l, Object.entries(read(l))])), FIRST = num('CH_B') - 1, base = letters.order.filter((c) => letters.BASE.includes(c)), latin = new Map(base.map((c, i) => [letters.glyph(c).join(), FIRST + i]));
  const names = Object.keys(read(LANGS[0])).filter((k) => !['name', 'best'].includes(k)); let biggest = 0;
  const block = (l) => { const plan = letters.assign({ [BLANK]: 0, ...Object.fromEntries(latin) }, texts[l].map(([k, t]) => [k, letters.compose(l, k, t)])), codes = new Map([[BLANK, 0], ...latin]), own = []; plan.slots.forEach((g, i) => codes.set(g, num('CH_SLOT') + i)); plan.extra.forEach((g, i) => codes.set(g, letters.EXTRA - i));
    const out = [2, 3, 0].map((i) => pages(l)[i]).map((p) => [...p.texts.flatMap((t) => { const at = t.y * W + t.x, line = t.name ? [names.indexOf(t.name), t.y * W + t.column & 255, t.y * W + t.column >> 8, t.arrow > 2 ? 128 | (t.arrow > 8 ? 1 : 2) : t.arrow & 3 && (t.arrow > 0 ? 1 : 2), t.colour] : [255, at & 255, at >> 8, t.g.length, t.colour, ...t.g.map((g) => { if (!codes.has(g)) { codes.set(g, 128 + own.length); own.push(g); } return codes.get(g); })]; return line; }), 254]);
    if (own.length > 64) throw new Error(`intro-${l}.txt: ${own.length} letters that the game does not have, 64 are the most`); return { own, text: out.flat() }; };
  fs.writeFileSync(OUT + 'intro-texts.json', JSON.stringify(Object.fromEntries(LANGS.map((l) => { const b = block(l), all = [b.own.length, ...b.own.flatMap(bits), ...b.text]; biggest = Math.max(biggest, all.length); return [l, all]; }))));   // for tools/langfile.js
  // how much room the texts of the pages behind the first one need on the C64: place, colour, length, letters
  const lasting = BAR[0] - 1 - most, spare = [0, 3].map((n) => most - common.length - owns[n]);
  const need = LANGS.map((l) => { const ps = pages(l), letters_in = (list) => new Set(list.flatMap((p) => p.texts.flatMap((t) => t.g.filter((g) => g !== BLANK)))).size, different = letters_in(ps), extra = Math.max(0, different - lasting);
    if (letters_in([ps[2]]) > lasting || extra > Math.min(...spare)) throw new Error(`intro-${l}.txt: ${different} different letters are too many`);
    return ps.reduce((n, p) => n + 1 + p.texts.reduce((n, t) => n + 4 + t.g.length + (t.arrow ? 2 : 0), 0), 0) + 8 * extra; }), most_text = Math.max(...need); if (process.env.SHOW) console.log(LANGS.map((l, i) => [need[i], l]).sort((a, b) => b[0] - a[0]).slice(0, 14).join('  '));
  const at = (k, arr) => sizes(arr)[k], foot = list[0], cell = (x, y) => { const c = foot.cells[y][x]; return [code.get(c.g) || 0, c.c]; };
  const TAPE_ROOM = 690; fs.writeFileSync(OUT + 'intro-need.json', JSON.stringify({ room: TAPE_ROOM, need: Object.fromEntries(LANGS.map((l, i) => [l, need[i]])) }));
  fs.writeFileSync(OUT + 'intro.inc', `; generated by tools/intro.js
INTRO_ROWS = ${ROWS}
COMMON     = ${common.length}                     ; characters that stay
LETTERS_TO = ${BAR[0] - 1}                    ; letters get the characters from here downwards ...
PICTURES_TO = ${most}                   ; ... and pictures up to this one
FIRST_LETTER = ${FIRST}
BASE_COUNT = ${base.length}
TEXTS_ALL = ${most_text}                     ; bytes for all texts, in the language that needs most
TEXTS_TAPE = ${TAPE_ROOM}                    ; the tape has less room: tools/tapename.js looks whether its languages fit
ARROW_UP = ${code.get(easy.cells[0][0].g)}
ARROW_DOWN = ${code.get(hard.cells[0][0].g)}
ENTER_COLOUR = ${GREY}
.define SPARE_CODES ${[...letters.SPARE].map((c) => latin.get(letters.glyph(c).join())).join(', ')}
REST_SIZE = ${Buffer.concat(rest).length}
.define PAGES_AT ${[0, 3, 6, 9].map((i) => 'INTRO_TOP + ' + at(i, rest)).join(', ')}
DOT_ON = ${cell(16, 24)[0]}
DOT_OFF = ${cell(18, 24)[0]}
.macro intro_classes
        .byte ${classBytes(packed)}
.endmacro
.macro intro_foot                       ; places in the last two rows, character, colour
        .byte ${[23, 24].flatMap((y) => Array.from({ length: W }, (_, x) => x).filter((x) => foot.cells[y][x] && foot.cells[y][x].g !== BLANK).flatMap((x) => [(y - 23) * W + x, ...cell(x, y)]))}, $ff
.endmacro
.macro intro_letters
        .byte ${base.flatMap((c) => letters.glyph(c))}
.endmacro
`);
  console.log(`introduction: ${common.length} characters stay, a page has up to ${most}; packed ${Buffer.concat(first).length} + ${Buffer.concat(rest).length} bytes; texts up to ${biggest}`);
}
