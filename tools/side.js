// The disk that turns round (src/side.s): build/side.inc, packed by tools/pack.js as a language is: src/langload.s, which is in memory then, unpacks it.   node tools/side.js [--show FILE.png]
// Seven pictures, side 1 in front in the first one and side 2 in the last one; for the other way they are shown backwards. Characters with one
// colour each, because the drive's data comes in between and sprites would disturb it: first those of the sleeve, from LABEL_FROM on those of the label.
// A 5 1/4 inch disk in millimetres: the sleeve is 133 square, a pixel of a PAL machine 0.936 times as wide as it is high, so 96 x 88 pixels look square.
const fs = require('fs'), png = require('./png.js'), W = 12, H = 11, MM = 133, WIDE = [96, 80, 48, 8, 48, 80, 96], SLEEVE = 12, LABEL = 1, MIDDLE = MM / 2;
const DIGIT = [['...##...', '..###...', '.####...', '...##...', '...##...', '...##...', '...##...', '...##...', '.######.'], ['.#####..', '##...##.', '##...##.', '.....##.', '....##..', '..###...', '.##.....', '##......', '#######.']]; // twice as large on the label
// one side: 0 nothing, 1 the sleeve, 2 the label. x and y in millimetres, seen from its front; the holes of side 2 are those of side 1 from behind
const side = (n) => (x, y) => { const X = n === 1 ? x : MM - x, r = Math.hypot(x - MIDDLE, y - MIDDLE);
  if (x < 0 || y < 0 || x >= MM || y >= MM || Math.min(x, MM - x) + Math.min(y, MM - y) < 1.6) return 0;                       // (its corners)
  if (r < 14.3 || (r > 17.2 && r < 18.6)) return 0;                                                                     // the hole in the middle, 29 mm, and the ring around it
  if (Math.hypot(x - MIDDLE, y - Math.max(102, Math.min(124, y))) < 6.6) return 0;                                       // where the head reads: 13 x 35
  if (Math.hypot(X - MIDDLE - 23, y - MIDDLE + 11) < 3) return 0;                                                       // the index hole
  if (X > MM - 5.2 && y > 27 && y < 34.5) return 0;                                                                     // the notch for writing
  if (y > MM - 3.4 && Math.abs(Math.abs(x - MIDDLE) - 12.5) < 2.1) return 0;                                            // two small ones at the lower edge
  return y >= 12.1 && y < 48.3 ? 3 : 1; };                                                                              // (3: label or sleeve)
const frame = (k) => { const n = k < 3 ? 1 : 2, f = side(n), w = WIDE[k], left = (W * 8 - w) / 2, edge = 8;                 // the label has whole characters, one less than the sleeve on each side
  return (px, py) => { const x = (px + .5 - left) / w * MM, y = (py + .5) / (H * 8) * MM; if (px < left || px >= left + w) return 0; if (w < 10) return 1;
    const v = f(x, y); if (v !== 3) return v; if (px < left + edge || px >= left + w - edge) return 1;
    const gx = Math.floor((px + .5 - W * 4) * WIDE[0] / w / 2 + 4), gy = Math.floor((py - 11) / 2); return (gy >= 0 && gy < 9 && gx >= 0 && gx < 8 && DIGIT[n - 1][gy][gx] === '#') ? -2 : 2; }; };
const chars = [[], []], maps = [], seen = new Map([['0,0,0,0,0,0,0,0/0', [0, -1]]]);
WIDE.forEach((_, k) => { const f = frame(k); for (let cy = 0; cy < H; cy++) for (let cx = 0; cx < W; cx++) { let label = 0; const g = Array.from({ length: 8 }, (_, y) => { let v = 0; for (let x = 0; x < 8; x++) { const c = f(cx * 8 + x, cy * 8 + y); if (Math.abs(c) === 2) label = 1; v = v * 2 + (c > 0 ? 1 : 0); } return v; });
  const key = g.join() + '/' + (g.some((v) => v) ? label : 0); if (!seen.has(key)) seen.set(key, [label, chars[label].push(g) - 1]); maps.push(seen.get(key)); } });
const place = ([l, i]) => (i < 0 ? 0 : 1 + i + (l ? chars[0].length : 0)), all = [...chars[0], ...chars[1]], solid = place(seen.get('255,255,255,255,255,255,255,255/0'));
if (all.length > 196) throw new Error(`side.js: ${all.length} characters, there is room for 196`);
// below it: from which side to which, made of whole characters. 17 columns, 5 rows: the number (3), an arrow (7), the number that is wanted (3)
const ONE = ['.#.', '##.', '.#.', '.#.', '###'], TWO = ['###', '..#', '###', '#..', '###'], ARROW = ['....#..', '....##.', '#######', '....##.', '....#..'], line = (a, b) => ARROW.flatMap((r, i) => { const s = (a[i] + '..' + r + '..' + b[i]).padEnd(24, '.'); return [0, 8, 16].map((o) => parseInt(s.substr(o, 8).replace(/\./g, '0').replace(/#/g, '1'), 2)); });
if (process.argv[2] === '--show') { const S = 3, w = W * 8 + 8, px = new Uint8Array(w * 7 * S * H * 8 * S); maps.forEach((m, i) => { const c = place(m), k = Math.floor(i / (W * H)), cy = Math.floor(i % (W * H) / W), cx = i % W; if (c) all[c - 1].forEach((v, y) => { for (let x = 0; x < 8; x++) if (v >> (7 - x) & 1) for (let a = 0; a < S; a++) for (let b = 0; b < S; b++) px[((cy * 8 + y) * S + a) * w * 7 * S + (k * w + cx * 8 + x) * S + b] = c > chars[0].length ? LABEL : SLEEVE; }); }); png.write(process.argv[3], w * 7 * S, H * 8 * S, px, png.PALETTE); }
const bytes = (a) => { let s = ''; for (let i = 0; i < a.length; i += 32) s += `        .byte ${a.slice(i, i + 32)}\n`; return s; };
const data = [...all.flat(), ...maps.map(place)], pack = require('./pack.js'), plan = pack.crunch(Buffer.from(data)), packed = [...pack.classBytes(plan), ...pack.encode(Buffer.from(data), plan)];
fs.writeFileSync('build/side.inc', `; generated by tools/side.js\nDISK_W = ${W}\nDISK_H = ${H}\nDISK_CHARS = ${all.length}\nLABEL_FROM = ${1 + chars[0].length}\nSOLID = ${solid}\nSLEEVE = ${SLEEVE}\nLABEL = ${LABEL}\nDISK_SIZE = ${data.length}\nPACKED_SIZE = ${packed.length}\n.macro disk_packed\n${bytes(packed)}.endmacro\n.macro which_way\n${bytes(line(ONE, TWO))}${bytes(line(TWO, ONE))}.endmacro\n`);
console.log(`the turning disk: ${all.length} characters, ${data.length} -> ${packed.length} bytes`);
