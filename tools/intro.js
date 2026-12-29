// The introduction: four pages that can be read while the game is loading (src/intro.s).   node tools/intro.js [--show OUTDIR [hu,en,...]]
// Everything is made of characters of 8 x 8 pixels with one colour each, like the hole and the planet of the game, because sprites would
// disturb the timing of the fast loader. All pages share one character set: the pictures below, then the letters of the language.
const fs = require('fs'), png = require('./png.js'), letters = require('./letters.js'), SHEETS = 'gfx/sheets/', OUT = 'build/';
// ---- things worth changing --------------------------------------------------
// The colours of the dragons in the order of the menu, and how easy their weapons are at the normal setting: 1 = arrow up, -1 = arrow down
const COLOURS = [5, 2, 6, 7, 1, 4, 8, 3, 10, 13, 14, 15];
const EASY =    [0, 0, -1, 0, 0, 0, 1, -1, 0, -1, 1, 1];
const WEAPON = ['fire', 'cone', 'ice', 'gun', 'laser', 'plasma', 'rocket', 'wave', 'charge', 'mine', 'seek', 'shot']; // of each colour (colour_weapon)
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
const planet = () => { const p = png.cells(SHEETS + 'planet.png', 9, 5); return picture(9, 5, (x, y) => p.lit(x, y), (cx, cy) => p.row(cy)); };
// The dragon, finer than the sprite: stairs at its edge are smoothed, the belly gets stripes and the eye a dark ring.
const dragonPixels = (() => { const r = Array.from({ length: 21 }, (_, y) => ship.TAIL1[y] + ship.HEAD1[y]), at = (x, y) => (r[y] || '')[x] || '.', on = (x, y) => 'gw'.includes(at(x, y));
  return (x, y) => { const X = x >> 1, right = x & 1, c = at(X, y); if (!on(X, y)) return false;
    if (y > 14 && X < 13 && c === 'g' && (at(X - 1, y) === 'w' || at(X + 1, y) === 'w')) return false;                                    // belly
    if (c === 'g' && y > 4 && y < 11 && (right ? at(X + 1, y) : at(X - 1, y)) === 'w') return false;                                      // beside the eye
    if (c === 'g' && y > 4 && y < 11 && (at(X, y + 1) === 'w' || at(X, y - 1) === 'w')) return false;
    const s = right ? 1 : -1; if (!on(X + s, y) && on(X, y - 1) !== on(X, y + 1) && c === 'g') return false; return true; }; })();
const dragon = picture(6, 3, dragonPixels);
const mirrored = (p) => ({ w: p.w, h: p.h, cells: p.cells.map((r) => [...r].reverse().map((c) => ({ c: c.c, g: c.g.split(',').map((v) => { let o = 0; for (let i = 0; i < 8; i++) o |= ((v >> i) & 1) << (7 - i); return o; }).join() }))) });
const cut = (p, x, y, w, h) => ({ w, h, cells: p.cells.slice(y, y + h).map((r) => r.slice(x, x + w)) });
const disc = (cx, cy, r) => (x, y) => Math.hypot(x - cx, y - cy) < r, any = (...f) => (x, y) => f.some((g) => g(x, y));

// ---- small pictures ----------------------------------------------------------
const key = (w) => picture(w, 3, (x, y) => { const R = w * 8 - 1; if (y < 3 || y > 21 || x < 1 || x > R - 1) return false; const top = y === 3, low = y >= 19, side = x === 1 || x === R - 1; if ((x < 3 || x > R - 3) && (y < 5 || y > 19)) return (x === 2 || x === R - 2) && (y === 4 || y === 20); return top || low || side; });
const joystick = picture(5, 5, (x, y) => { const ball = disc(20, 8, 7.4)(x, y) && !disc(17.5, 5.5, 1.7)(x, y), stick = x > 17 && x < 23 && y > 15 && y < 27, collar = y >= 24 && y < 27 && x > 12 && x < 28, base = y >= 27 && y < 38 && x > 2 + (37 - y) * 0.35 && x < 37 - (37 - y) * 0.35 && !(y === 30), knob = x >= 5 && x < 12 && y >= 22 && y < 26; return ball || stick || collar || base || knob; },
  (cx, cy) => (cy < 2 ? RED : cy === 2 && cx === 0 ? RED : cy === 2 && cx === 1 ? RED : cy === 2 ? LIGHT : GREY));
const button = picture(3, 3, (x, y) => { const d = Math.hypot(x - 11.5, (y - 9) * 1.5), low = y >= 9 && y < 14 && Math.abs(x - 11.5) < 9.5, ring = Math.hypot(x - 11.5, (y - 15) * 1.7) < 11.6 && y > 13; return (d < 9.3 && !(d > 5.5 && d < 7 && y < 8 && x < 11)) || (low && y !== 13 && Math.hypot(x - 11.5, (y - 13) * 1.5) < 9.6) || (ring && y > 15); }, (cx, cy) => (cy < 2 ? RED : GREY));
const sprite = (n, w = 3, h = 2) => picture(w, h, (x, y) => fine(small[n], x + (24 - w * 8) / 2, y));
const drop = picture(2, 2, (x, y) => { const cy = 10, r = 5.4, d = Math.hypot(x - 7.5, y - cy), t = y < cy && Math.abs(x - 7.5 + (y < 4 ? 0.8 : 0)) < 0.4 + (y / cy) ** 1.5 * 5; return (d < r || t) && !(Math.abs(x - 5.5) < 1.2 && y > 8 && y < 12); });
const bomb = picture(2, 2, (x, y) => { const d = Math.hypot(x - 6.5, y - 9.5); return (d < 5.8 && !(Math.hypot(x - 4.5, y - 7.5) < 1.4)) || (x > 8 && x < 12 && y > 1 && y < 5 && x + y > 11 && x + y < 15) || (x === 13 && y === 1) || (x === 12 && y === 0) || (x === 14 && y === 3); }, (cx, cy) => (cx && !cy ? YELLOW : LIGHT));
const rock = (() => { const t = png.sheet(SHEETS + 'rock-medium1.png', 24, 21, 12)[8]; return picture(3, 3, (x, y) => { const c = (t[y] || [])[x] || 0; return c === 1 || (c === 12 && (x + y) % 2 === 0) || (c === 11 && x % 4 === (y % 2) * 2 && (y >> 1) % 1 === 0); }, () => LIGHT); })();
const cup = picture(2, 2, (x, y) => (y < 8 && x > 3 && x < 12 && Math.abs(x - 7.5) < 4.5 - Math.max(0, y - 5) && !(x === 5 && y < 5)) || (y < 5 && (x === 1 || x === 14) && y > 0) || ((y === 0 || y === 5) && ((x > 1 && x < 4) || (x > 11 && x < 14))) || (y >= 8 && y < 11 && (x === 7 || x === 8)) || (y >= 11 && y < 13 && x > 4 && x < 11) || (y === 13 && x > 2 && x < 13), () => YELLOW);
const door = picture(2, 2, (x, y) => (x > 5 && x < 15 && (y === 0 || y === 14)) || ((x === 14 || x === 5) && y < 15 && !(x === 5 && y > 3 && y < 11)) || (y > 5 && y < 9 && x > 3 && x < 10) || (x < 5 && Math.abs(y - 7) <= x), () => LIGHT);
const turn = picture(3, 2, (x, y) => (y >= 3 && y < 6 && x > 6 && x < 22) || (x < 8 && x > 1 && Math.abs(y - 4) < x - 1) || (y >= 10 && y < 13 && x > 1 && x < 17) || (x > 15 && x < 22 && Math.abs(y - 11) < 22 - x), (cx, cy) => (cy ? YELLOW : WHITE));
const easy = picture(1, 2, (x, y) => (y < 6 && Math.abs(x - 3.5) <= y * 0.75 + 0.5 && y > 0) || (y >= 6 && y < 12 && x > 1 && x < 6), () => LIME);
const hard = picture(1, 2, (x, y) => { y = 12 - y; return (y < 6 && y > 0 && Math.abs(x - 3.5) <= y * 0.75 + 0.5) || (y >= 6 && y < 12 && x > 1 && x < 6); }, () => PINK);
const pointer = [picture(1, 1, (x, y) => x > 1 && Math.abs(y - 3.5) < (8 - x) * 0.6 && x < 7, () => WHITE)];
const spot = (r, c) => picture(1, 1, (x, y) => Math.hypot(x - 3.5, y - 3.5) < r, () => c), empty = picture(1, 1, (x, y) => { const d = Math.hypot(x - 3.5, y - 3.5); return d < 3.4 && d > 2; }, () => GREY);
const star = [0, 1, 2].map((k) => picture(1, 1, (x, y) => [x === 2 && y === 5, x === 6 && y === 1, (x === 4 && y > 1 && y < 5) || (y === 3 && x > 2 && x < 6)][k]));

// ---- the weapons: what comes out of the mouth. Two rows high at most, the middle of the mouth is line 12 ----------------------
const line = 12, fx = {
  fire: picture(9, 2, (x, y) => { const w = 1.6 + 2.6 * Math.sin(Math.min(1, x / 66) * Math.PI * 0.8) + Math.sin(x * 0.9) * 0.8; return Math.abs(y - line - Math.sin(x * 0.35) * 1.2) < w && (x < 40 || (x + y * 3) % 5 > (x - 40) / 11) && x < 70; }, (cx) => [WHITE, YELLOW, YELLOW, YELLOW, ORANGE, ORANGE, RED, RED, RED][cx]),
  cone: picture(6, 2, (x, y) => { const d = Math.abs(y - 10), n = Math.sin(x * 12.9 + y * 78.2) * 43758.5, r = n - Math.floor(n); return d < 1 + x * 0.24 && r < 0.95 - x / 62; }, (cx) => [WHITE, YELLOW, YELLOW, ORANGE, RED, RED][cx]),
  ice: picture(8, 2, (x, y) => { const z = Math.abs((x + 6) % 12 - 6) - 3; return Math.abs(y - line) < 1.1 || (x > 6 && (x % 12 === 0) && Math.abs(y - line) < 4) || (x > 6 && Math.abs(Math.abs(y - line) - Math.abs(((x + 6) % 12) - 6)) < 0.6 && Math.abs(y - line) < 3.4); }, (cx) => [WHITE, WHITE, CYAN, CYAN, CYAN, SKY, SKY, BLUE][cx]),
  gun: picture(9, 2, (x, y) => { const k = x % 24, up = [0, -1, 1][Math.floor(x / 24)]; return Math.abs(y - line - up) < 1.2 && k > 1 && k < 20 && (k - 1) % 7 < 5; }, (cx) => (cx % 3 ? YELLOW : WHITE)),
  laser: picture(12, 2, (x, y) => Math.abs(y - line) < 1.1 || (x < 5 && Math.abs(y - line) < 3.2 - x * 0.5), (cx) => (cx < 8 ? WHITE : cx < 10 ? CYAN : SKY)),
  plasma: picture(6, 2, (x, y) => { const d = Math.hypot(x - 38, y - 8.5); return (d < 7.5 && !(d > 4.6 && d < 5.8)) || (x < 28 && x > 4 && Math.abs(y - 9 - Math.sin(x * 0.5)) < (x - 2) / 14 && (x + y) % 3); }, (cx) => (cx < 4 ? PURPLE : PINK)),
  rocket: picture(9, 2, (x, y) => { const X = x - 34; return (X >= 0 && X < 14 && Math.abs(y - 9) < 3) || (X >= 14 && X < 20 && Math.abs(y - 9) < 3 - (X - 14) * 0.5) || (X >= 0 && X < 5 && Math.abs(y - 9) < 5.6 - X * 0.6) || (X < -1 && x > 2 && Math.abs(y - 9 - Math.sin(x * 0.8)) < 1.8 * x / 32 + 0.4 && (x * 3 + y * 2) % 5 > 1) && true; }, (cx) => [RED, RED, ORANGE, YELLOW, LIGHT, WHITE, ORANGE][cx]),
  wave: picture(10, 2, (x, y) => { const m = 8 + Math.sin(x * Math.PI / 16) * 5.4; return Math.abs(y - m) < 1.3 + 0.7 * Math.abs(Math.cos(x * Math.PI / 16)); }, (cx) => (cx < 2 ? WHITE : CYAN)),
  charge: picture(8, 2, (x, y) => disc(6, 10, 1.7)(x, y) || disc(16, 10, 2.6)(x, y) || (disc(30, 9, 4.6)(x, y) && !disc(28.5, 7.5, 1)(x, y)) || (disc(51, 8.5, 7.6)(x, y) && !disc(48.5, 6, 1.6)(x, y)), (cx) => (cx < 2 ? WHITE : PINK)),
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
const wrap = (l, k, t, n) => { const words = WIDE.test(t) && !/ko/.test(l) ? t.match(/[A-Z0-9]+|.[、。，．！？!?.,:」』）]*/gsu) : t.split(' ').flatMap((w, i) => (i ? [' ', w] : [w])), out = ['']; for (const w of words) { if (size(l, k, out.at(-1) + w) > n) { if (w !== ' ') out.push(w); else out.push(''); } else out[out.length - 1] += w; } return out.map((x) => x.trim()).filter((x) => x); };

// ---- the pages -------------------------------------------------------------------
class Page {
  constructor(l, texts, own) { this.l = l; this.own = own; this.t = texts; this.texts = []; this.cells = Array.from({ length: H }, () => Array.from({ length: W }, () => null)); }
  put(p, x, y, colour) { p.cells.forEach((r, cy) => r.forEach((c, cx) => { const X = x + cx, Y = y + cy; if (X >= 0 && X < W && Y >= 0 && Y < H && c.g !== '0,0,0,0,0,0,0,0') this.cells[Y][X] = { g: c.g, c: (typeof colour === 'function' ? colour(cx, cy) : colour) ?? c.c ?? LIGHT }; })); return this; }
  text(k, x, y, colour, { align = 'left', wide = 0, line = null } = {}) { const g = letters.compose(line === null ? this.l : this.own, k, line ?? this.t[k]), X = align === 'middle' ? x + ((wide - g.length) >> 1) : align === 'right' ? x + wide - g.length : x; this.texts.push({ x: X, y, colour, g, name: line === null ? k : null, column: x - x % 20, from: x % 20 }); g.forEach((p, i) => { if (X + i >= 0 && X + i < W) this.cells[y][X + i] = p === '0,0,0,0,0,0,0,0' ? null : { g: p, c: colour, letter: true }; }); return this; }
  latin(s, x, y, colour) { [...s].forEach((c, i) => { if (c !== ' ') this.cells[y][x + i] = { g: letters.glyph(c, 'en').join(), c: colour }; }); return this; }
  key(s, x, y, colour = LIGHT) { const w = s.length + 2; this.put(key(w), x, y, colour); return this.latin(s, x + 1, y + 1, WHITE); }
  stars(n, seed, x0 = 0, y0 = 0, x1 = W, y1 = 21) { let r = seed; const next = () => (r = (r * 1103515245 + 12345) % 2147483648) / 2147483648; for (let i = 0; i < n; i++) { const x = x0 + Math.floor(next() * (x1 - x0)), y = y0 + Math.floor(next() * (y1 - y0)), k = Math.floor(next() * 7); if (!this.cells[y][x]) this.put(star[k > 5 ? 2 : k % 2], x, y, [GREY, DARK, LIGHT, SKY, DARK][Math.floor(next() * 5)]); } return this; }
  foot(n) { for (let i = 0; i < 4; i++) this.put(i === n ? spot(3.4, WHITE) : empty, 16 + i * 2, 24); return this.put(cut(button, 0, 0, 3, 2), 35, 23).put(pointer[0], 38, 23); }
}
// A sheet of paper with a folded corner: only its edge is drawn, the letters on it are light on black like all others.
const sheet = (w, h) => picture(w, h, (x, y) => { const R = w * 8 - 3, B = h * 8 - 4, fold = x - (R - 13) - (y - 3); if (x < 2 || x > R || y < 3 || y > B || fold > 0) return false;
  return x === 2 || y === 3 || y === B || (x === R && y >= 16) || fold === 0 || (y === 16 && x >= R - 13) || (x === R - 13 && y < 16); }, () => LIGHT);
// The letter (its signature on the far side, then the postscript), and below the paper what the dragons say to it.
const story = (l, t, o) => { const p = new Page(l, t, o), [letter, answer] = t.intro.split(' // '), [body, name, ps] = letter.split(' / ').map((x) => wrap(o, 'intro', x, 34)), far = !RTL[o];
  if (!answer || !ps) throw new Error(`intro-${o}.txt: the story is "LETTER / SIGNATURE / POSTSCRIPT // ANSWER"`);
  const n = body.length + name.length + ps.length, step = n > 6 ? 1 : 2, air = step > 1 ? 0 : Math.min(2, 11 - n), h = (n - 1) * step + 1 + air + 2, top = 21 - h; if (n > 11) throw new Error(`intro-${o}.txt: the letter has ${n} lines, 11 are the most`);
  if (size(o, 'intro', answer) > 36) throw new Error(`intro-${o}.txt: the answer has more than 36 letters`);
  p.put(planet(), 0, 0); p.put(hole(8), 31, 0); p.put(dragon, 4, 5, GREEN); p.put(dragon, 12, 2, RED);
  [[20, 3], [24, 1], [23, 5], [28, 4]].forEach(([x, y]) => p.put(drop, x, y, YELLOW));
  for (let y = top; y < 22; y++) p.cells[y].fill(null); p.put(sheet(38, h), 1, top);
  let y = top + 1; const put = (list, right) => list.forEach((s) => { p.text('intro', 3, y, WHITE, { line: s, align: right ? 'right' : 'left', wide: 34 }); y += step; });
  put(body, !far); if (air) y++; put(name, far); if (air > 1) y++; put(ps, !far);                                // (up to six lines with an empty one between them)
  return p.text('intro', 2, 21, YELLOW, { line: answer, align: 'middle', wide: 36 }).stars(24, 7, 0, 0, W, top).foot(0); };
const controls = (l, t, o) => { const p = new Page(l, t, o), A = 7, B = 24, C = 32;
  p.put(dragon, 11, 0, GREEN); p.put(dragon, B, 0, GREEN); p.put(dragon, C + 1, 0, RED);
  p.put(joystick, 0, 4); p.latin('JOY 2', A, 6, WHITE); p.key(';', 16, 3).key('Z', 13, 6).key('/', 16, 6).key('X', 19, 6); p.latin('JOY 2', B, 6, WHITE).latin('JOY 1', C + 1, 6, WHITE);
  p.put(button, 1, 9); p.key('SPACE', 14, 9); p.put(button, B + 1, 9).put(button, C + 2, 9);
  p.put(bomb, 1, 12); p.key('B', 16, 12).key('Q', B + 1, 12).key('K', C + 2, 12);
  p.put(turn, 1, 15); p.key('SHIFT', 14, 15).key('SHIFT', B - 1, 15); p.put(key(3), C + 2, 15, LIGHT); p.cells[16][C + 3] = { g: [0x3c, 0x66, 0x6e, 0x6e, 0x60, 0x62, 0x3c, 0].join(), c: WHITE };
  p.put(cup, 1, 18); p.key('F7', 4, 18); p.put(door, 14, 18); p.key('RUN/STOP', 17, 18);
  return p.stars(12, 99).foot(1); };
const weapons = (l, t, o) => { const p = new Page(l, t, o); COLOURS.forEach((c, i) => { const x = i % 2 * 20, y = (i >> 1) * 3; p.put(dragon, x, y, c); p.put(fx[WEAPON[i]], x + 6, y); const n = size(l, 'weapon' + NAME[i], t['weapon' + NAME[i]]); p.text('weapon' + NAME[i], x + Math.min(6, 20 - n), y + 2, c === BLUE ? SKY : c === RED ? PINK : c); if (EASY[i]) p.put(EASY[i] > 0 ? easy : hard, x + 18, y); });
  const e = size(l, 'mode0', t.mode0); p.put(easy, 4, 19).text('mode0', 6, 19, LIME).put(hard, 24, 19).text('mode2', 26, 19, PINK); return p.foot(2); };
const things = (l, t, o) => { const p = new Page(l, t, o), at = (k, y, colour) => { const [head, ...more] = t[k].split(/\s*[:：]\s*/), side = { align: RTL[o] ? 'right' : 'left', wide: 22 }, put = (line, y, c) => { if (size(o, k, line) > 22) throw new Error(`intro-${o}.txt, ${k}: more than 22 letters: ${line}`); p.text(k, 17, y, c, { line, ...side }); }; put(head, y, colour); wrap(o, k, more.join(': '), 22).forEach((x, i) => put(x, y + 2 + i, WHITE)); };
  p.put(dragon, 1, 1, GREEN).put(drop, 9, 1, YELLOW).put(drop, 12, 2, YELLOW); at('intro_grease', 1, YELLOW);
  p.put(dragon, 4, 6, GREEN).put(rock, 13, 5); ring(p, 2, 5); at('intro_shield', 6, SKY);
  p.put(bomb, 4, 11).put(rock, 9, 10).put(rock, 0, 12); at('intro_bomb', 11, LIGHT);
  p.put(hole(8), 6, 14).put(dragon, 0, 16, GREEN); at('intro_hole', 16, ORANGE); return p.stars(9, 1234, 0, 0, 16, 20).foot(3); };
// the shield: an egg of light around the dragon
const shell = picture(11, 5, (x, y) => { const d = Math.hypot((x - 43.5) / 42, (y - 19.5) / 18.5); return d < 1 && d > 0.9 && (x + y) % 2 === 0 || (d < 1 && d > 0.95); }, () => SKY);
const ring = (p, x, y) => { shell.cells.forEach((r, cy) => r.forEach((c, cx) => { if (c.g !== '0,0,0,0,0,0,0,0' && !p.cells[y + cy][x + cx]) p.cells[y + cy][x + cx] = { g: c.g, c: SKY }; })); };
const LANGS = /^LANGS = (.*)/m.exec(fs.readFileSync('Makefile', 'utf8'))[1].trim().split(' '), NEW = ['intro', 'intro_grease', 'intro_shield', 'intro_bomb', 'intro_hole'];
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
  const common = [...seen].filter(([, s]) => s.size > 1).map(([g]) => g), code = new Map(common.map((g, i) => [g, i + 1])), streams = [common.flatMap(bits)]; let most = 0;
  for (const p of list) { const own = new Map(), screen = [], colours = []; let last = 0;
    for (let y = 0; y < ROWS; y++) for (let x = 0; x < W; x++) { const c = p.cells[y][x]; if (!c || c.letter || c.g === BLANK) { screen.push(0); colours.push(last); continue; } if (!code.has(c.g) && !own.has(c.g)) own.set(c.g, common.length + 1 + own.size); screen.push(code.get(c.g) || own.get(c.g)); colours.push(last = c.c); }
    most = Math.max(most, common.length + own.size); streams.push([...own.keys()].flatMap(bits), screen, colours); }
  const packed = crunchTogether(streams), first = packed.packed.slice(0, 4), rest = packed.packed.slice(4), sizes = (a) => a.map((b, i) => a.slice(0, i).reduce((n, x) => n + x.length, 0));
  fs.writeFileSync(OUT + 'intro-first.bin', Buffer.concat(first)); fs.writeFileSync(OUT + 'intro-rest.bin', Buffer.concat(rest));
  // The texts of a language as codes of the game: its Latin letters, the language's own ones from CH_SLOT on and those behind its texts from EXTRA
  // letters downwards (see tools/gfx.js); from 128 on letters that only the introduction needs, they come with it.
  const texts = Object.fromEntries(LANGS.map((l) => [l, Object.entries(read(l))])), FIRST = num('CH_B') - 1, base = letters.order.filter((c) => letters.BASE.includes(c)), latin = new Map(base.map((c, i) => [letters.glyph(c).join(), FIRST + i]));
  const names = Object.keys(read(LANGS[0])).filter((k) => !['name', 'best'].includes(k)); let inc = '', biggest = 0;
  const block = (l) => { const plan = letters.assign({ [BLANK]: 0, ...Object.fromEntries(latin) }, texts[l].map(([k, t]) => [k, letters.compose(l, k, t)])), codes = new Map([[BLANK, 0], ...latin]), own = []; plan.slots.forEach((g, i) => codes.set(g, num('CH_SLOT') + i)); plan.extra.forEach((g, i) => codes.set(g, letters.EXTRA - i));
    const out = pages(l).map((p) => [...p.texts.flatMap((t) => { const at = t.y * W + t.x, line = t.name ? [names.indexOf(t.name), t.y * W + t.column & 255, t.y * W + t.column >> 8, t.from, t.colour] : [255, at & 255, at >> 8, t.g.length, t.colour, ...t.g.map((g) => { if (!codes.has(g)) { codes.set(g, 128 + own.length); own.push(g); } return codes.get(g); })]; return line; }), 254]);
    if (own.length > 64) throw new Error(`intro-${l}.txt: ${own.length} letters that the game does not have, 64 are the most`); return { own, text: out.flat() }; };
  const have = LANGS.filter((l) => INTRO[l]); have.forEach((l) => { const b = block(l); biggest = Math.max(biggest, b.text.length); inc += `block_${l}: .byte ${b.own.length}\n${b.own.length ? `        .byte ${b.own.flatMap(bits)}\n` : ''}        .byte ${b.text}\n`; });
  // how much room the texts of the pages behind the first one need on the C64: place, colour, length, letters
  const need = LANGS.map((l) => pages(l).map((p) => 1 + p.texts.reduce((n, t) => n + 4 + t.g.length, 0))), before = Math.max(...need.map((n) => n[1] + n[2])), last = Math.max(...need.map((n) => n[3]));
  const at = (k, arr) => sizes(arr)[k], foot = list[0], cell = (x, y) => { const c = foot.cells[y][x]; return [code.get(c.g) || 0, c.c]; };
  fs.writeFileSync(OUT + 'intro.inc', `; generated by tools/intro.js
INTRO_ROWS = ${ROWS}
COMMON     = ${common.length}                     ; characters that stay
LETTERS_TO = ${BAR[0] - 1}                    ; letters get the characters from here downwards ...
PICTURES_TO = ${most}                   ; ... and pictures up to this one
FIRST_LETTER = ${FIRST}
BASE_COUNT = ${base.length}
TEXTS_BEFORE = ${before}
TEXTS_LAST = ${last}
.define SPARE_CODES ${[...letters.SPARE].map((c) => latin.get(letters.glyph(c).join())).join(', ')}
REST_SIZE = ${Buffer.concat(rest).length}
STREAM_OWN = ${at(1, first)}
STREAM_SCREEN = ${at(2, first)}
STREAM_COLOURS = ${at(3, first)}
.define REST_STREAMS ${rest.map((_, i) => at(i, rest)).join(', ')}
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
.macro intro_texts
${inc}.endmacro
.macro intro_languages
block_lo: .lobytes ${LANGS.map((l) => 'block_' + (INTRO[l] ? l : 'en'))}
block_hi: .hibytes ${LANGS.map((l) => 'block_' + (INTRO[l] ? l : 'en'))}
.endmacro
`);
  console.log(`introduction: ${common.length} characters stay, a page has up to ${most}; packed ${Buffer.concat(first).length} + ${Buffer.concat(rest).length} bytes; texts up to ${biggest}`);
}
