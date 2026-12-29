// A small stand-in for the C64's picture: 40 x 25 characters with one colour each on a background that may
// change per line, sprites of 24 x 21 dots, at most eight of them on a line, 16 colours, nothing in between.
const PAL = ['000000', 'ffffff', '96282e', '5bd6ce', '9f2dad', '41b936', '2724c4', 'eff347', '9f4815', '5e3500', 'da5f66', '474747', '787878', '91ff84', '6864ff', 'aeaeae'].map((h) => parseInt(h, 16));
const RGBA = Uint32Array.from(PAL.map((c) => (255 << 24 | (c & 255) << 16 | (c >> 8 & 255) << 8 | c >> 16) >>> 0));
const bin = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));
const SPR = {}, FONT = {}, PICS = {}, KOALA = {};
for (const [k, s] of Object.entries(ASSETS.sprites)) { const b = bin(s); SPR[k] = Array.from({ length: b.length / 63 }, (_, i) => b.subarray(i * 63, i * 63 + 63)); }
for (const [k, s] of Object.entries(ASSETS.font)) FONT[k] = bin(s);
for (const [k, p] of Object.entries(ASSETS.pics)) PICS[k] = { ...p, bits: bin(p.bits), col: bin(p.col) };
for (const [k, s] of Object.entries(ASSETS.koala)) { const b = bin(s), p = new Uint8Array(32000);
  for (let c = 0; c < 1000; c++) for (let y = 0; y < 8; y++) for (let x = 0; x < 4; x++) { const v = b[c * 8 + y] >> (6 - x * 2) & 3; p[((c / 40 | 0) * 8 + y) * 160 + (c % 40) * 4 + x] = [0, b[8000 + c] >> 4, b[8000 + c] & 15, b[9000 + c] & 15][v]; } KOALA[k] = p; }
const rng = (s) => () => { s |= 0; s = s + 0x6d2b79f5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
const clamp = (x, a, b) => x < a ? a : x > b ? b : x, lerp = (a, b, t) => a + (b - a) * t, ease = (t) => { t = clamp(t, 0, 1); return t * t * (3 - 2 * t); };
const ramp = (list, t) => list[clamp(Math.floor(t * list.length), 0, list.length - 1)];

// twice as big letters with rounded corners: four characters each
const BIG = {};
for (const [k, g] of Object.entries(FONT)) { const p = (x, y) => x >= 0 && y >= 0 && x < 8 && y < 8 ? g[y] >> (7 - x) & 1 : 0, r = new Uint16Array(16);
  for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) { const e = p(x, y), a = p(x, y - 1), b = p(x + 1, y), c = p(x - 1, y), d = p(x, y + 1); const q = a !== d && b !== c ? [c === a ? a : e, a === b ? b : e, c === d ? c : e, d === b ? b : e] : [e, e, e, e];
    r[y * 2] |= q[0] << (15 - x * 2) | q[1] << (14 - x * 2); r[y * 2 + 1] |= q[2] << (15 - x * 2) | q[3] << (14 - x * 2); }
  BIG[k] = r; }
// ... and as a sprite
const BIGSPR = {}; for (const [k, r] of Object.entries(BIG)) { const b = new Uint8Array(63); for (let y = 0; y < 16; y++) { b[y * 3] = r[y] >> 8; b[y * 3 + 1] = r[y] & 255; } BIGSPR[k] = b; }

class Vic {
  constructor() { this.bits = new Uint8Array(8000); this.col = new Uint8Array(1000); this.bg = new Uint8Array(200); this.xs = new Uint8Array(25); this.mcA = new Uint8Array(200); this.mcB = new Uint8Array(200);
    this.out = new Uint8Array(64000); this.fg = new Uint8Array(64000); this.image = new Uint32Array(384 * 272).fill(RGBA[0]); this.over = 0; this.lost = []; this.clear(); }
  clear() { this.bits.fill(0); this.col.fill(0); this.bg.fill(0); this.xs.fill(0); this.mcA.fill(11); this.mcB.fill(1); this.sprites = []; this.mc = null; this.ys = 0; this.rows24 = false; this.cols38 = false; }
  // ---- characters
  cell(cx, cy, g, c) { if (cx < 0 || cx > 39 || cy < 0 || cy > 24) return; const a = cy * 40 + cx; for (let i = 0; i < 8; i++) this.bits[a * 8 + i] = g[i]; this.col[a] = c; }
  text(cx, cy, s, c) { let i = 0; for (const ch of s) { if (ch !== ' ') this.cell(cx + i, cy, FONT[ch], typeof c === 'function' ? c(i, cy) : c); i++; } }
  big(cx, cy, s, c) { let i = 0; for (const ch of s) { if (ch !== ' ') for (let q = 0; q < 4; q++) { const X = i * 2 + (q & 1), Y = q >> 1, r = BIG[ch], g = new Uint8Array(8); for (let y = 0; y < 8; y++) g[y] = q & 1 ? r[Y * 8 + y] & 255 : r[Y * 8 + y] >> 8; if (g.some((v) => v)) this.cell(cx + X, cy + Y, g, typeof c === 'function' ? c(X, Y, i) : c); } i++; } }
  // a dot at any place; it takes the colour of its 8 x 8 field with it, unless keep is set
  dot(x, y, c, keep) { x = Math.floor(x); y = Math.floor(y); if (x < 0 || y < 0 || x > 319 || y > 199) return; const a = (y >> 3) * 40 + (x >> 3); if (keep && this.bits.subarray(a * 8, a * 8 + 8).some((v) => v)) return; this.bits[a * 8 + (y & 7)] |= 128 >> (x & 7); this.col[a] = c; }
  // bits of a mask at any place ("soft sprite" made of characters)
  mask(x, y, rows, w, c) { x = Math.round(x); y = Math.round(y); for (let j = 0; j < rows.length; j++) for (let i = 0; i < w; i++) if (rows[j] >> (w - 1 - i) & 1) this.dot(x + i, y + j, c); }
  pic(name, cx, cy, f = 0, hide) { const p = PICS[name], n = p.w * p.h; for (let i = 0; i < n; i++) { const g = p.bits.subarray((f * n + i) * 8, (f * n + i) * 8 + 8), X = cx + i % p.w, Y = cy + (i / p.w | 0); if (!hide && g.some((v) => v)) this.cell(X, Y, g, p.col[i]); else if (hide) { const h = hide(i, g); if (h.some((v) => v)) this.cell(X, Y, h, p.col[i]); } } }
  // ---- sprites; the first ones lie on top. o: ex, ey twice as wide/high, back = behind the characters, hi = one colour
  sprite(x, y, d, c, o) { this.sprites.push({ x: Math.round(x), y: Math.round(y), d, c, ...o }); }
  dragon(x, y, o = {}) { const t = [0, 1, 2, 1][(o.flap | 0) & 3], h = o.open ? 1 : 0, c = o.c || 5, L = o.left; this.sprite(x, y, (L ? SPR.headL : SPR.tailR)[L ? h : t], c, o.s); this.sprite(x + 24, y, (L ? SPR.tailL : SPR.headR)[L ? t : h], c, o.s); }
  turned(x, y, n, c = 5) { this.sprite(x, y, SPR.turn[n * 2], c); this.sprite(x + 24, y, SPR.turn[n * 2 + 1], c); }
  block(x, y, list, across, c, o) { list.forEach((d, i) => { if (d.some((v) => v)) this.sprite(x + (i % across) * 24, y + (i / across | 0) * 21, d, c, { ...o, block: true }); }); }
  // ---- the picture
  render() {
    const { out, fg, bits, col, bg } = this; fg.fill(0);
    for (let y = 0; y < 200; y++) { const line = y * 320; out.fill(bg[y], line, line + 320); let L = y; if (this.rows24) { if (y < 4 || y > 195) { out.fill(0, line, line + 320); continue; } L = y - 4 + this.ys; }
      if (this.mc) { for (let x = 0; x < 160; x++) { const v = this.mc[y * 160 + x]; if (v) { out[line + x * 2] = out[line + x * 2 + 1] = v; fg[line + x * 2] = fg[line + x * 2 + 1] = 1; } } continue; }
      const cy = L >> 3, s = this.xs[cy] || 0; for (let cx = 0; cx < 40; cx++) { const a = cy * 40 + cx, v = bits[a * 8 + (L & 7)]; if (v) for (let i = 0; i < 8; i++) if (v & 128 >> i) { const X = cx * 8 + i + s; if (X < 320) { out[line + X] = col[a]; fg[line + X] = 1; } } } }
    // The chip shows eight sprites on a line; a line more above and below is what changing them costs
    // (none inside a block: there the same sprites go on with other pictures).
    const room = new Uint8Array(224), shown = []; for (const s of this.sprites) { const h = 21 * (s.ey ? 2 : 1), a = clamp(s.y + (s.block ? 2 : 1), 0, 223), b = clamp(s.y + h + (s.block ? 2 : 3), 0, 223); if (s.y > 199 || s.y + h <= 0 || s.x > 319 || s.x + 24 * (s.ex ? 2 : 1) <= 0) continue; let full = false; for (let i = a; i < b; i++) if (++room[i] > 8) full = true; if (full) { this.over++; this.lost.push(s); continue; } shown.push(s); }
    for (let k = shown.length - 1; k >= 0; k--) { const s = shown[k], X = s.ex ? 2 : 1, Y = s.ey ? 2 : 1;
      for (let j = 0; j < 21 * Y; j++) { const y = s.y + j; if (y < 0 || y > 199 || (this.rows24 && (y < 4 || y > 195))) continue; const r = (j / Y | 0) * 3, v = s.d[r] << 16 | s.d[r + 1] << 8 | s.d[r + 2]; if (!v) continue;
        for (let i = 0; i < 24 * X; i++) { const x = s.x + i; if (x < 0 || x > 319) continue; const p = i / X | 0; let c; if (s.hi) { if (!(v >> (23 - p) & 1)) continue; c = s.c; } else { const w = v >> (22 - (p & 30)) & 3; if (!w) continue; c = w === 1 ? this.mcA[y] : w === 2 ? s.c : this.mcB[y]; }
          const a = y * 320 + x; if (s.back && fg[a]) continue; out[a] = c; } } }
    const im = this.image; for (let y = 0; y < 200; y++) for (let x = 0, a = (y + 36) * 384 + 32, b = y * 320; x < 320; x++) im[a++] = RGBA[out[b++]];
  }
  // for the tests: different characters on the screen, colours per field of a bitmap
  chars() { const s = new Set(); for (let a = 0; a < 1000; a++) s.add(this.bits.subarray(a * 8, a * 8 + 8).join()); return s.size; }
  crowded() { let n = 0; if (this.mc) for (let c = 0; c < 1000; c++) { const s = new Set(); for (let y = 0; y < 8; y++) for (let x = 0; x < 4; x++) s.add(this.mc[((c / 40 | 0) * 8 + y) * 160 + (c % 40) * 4 + x]); s.delete(0); if (s.size > 3) n++; } return n; }
}

// ---- things all concepts use -------------------------------------------------------------------
const OUTLINE = {}; // middle and size of the lit part of a sprite, for bumping
const outline = (d) => { if (d.box) return d.box; let a = 24, b = 0, t = 21, u = 0; for (let y = 0; y < 21; y++) for (let x = 0; x < 24; x++) if (d[y * 3 + (x >> 3)] >> (7 - (x & 7)) & 1) { a = Math.min(a, x); b = Math.max(b, x); t = Math.min(t, y); u = Math.max(u, y); } return d.box = { cx: (a + b + 1) / 2, cy: (t + u + 1) / 2, w: b - a + 1, h: u - t + 1 }; };
class Stars { constructor(n, seed, speed = 1, colours = [11, 12, 15, 1]) { const r = rng(seed); this.s = Array.from({ length: n }, (_, i) => { const k = i % 4; return { x: r() * 320, y: r() * 200 | 0, v: (0.12 + k * k * 0.13) * speed, c: colours[k] }; }); }
  draw(V, move = 1, bottom = 200) { for (const s of this.s) { s.x -= s.v * move; if (s.x < 0) s.x += 320; if (s.x >= 320) s.x -= 320; if (s.y < bottom) V.dot(s.x, s.y, s.c, true); } } }
const GOLD = [9, 8, 7, 7, 1, 7, 7, 8]; // the running shimmer
const gold = (t) => (x, y) => GOLD[(x + y + 800 - (t >> 2)) & 7];
const ROWS = [['BLZ', 412850], ['CLAUDE', 398200], ['SARKAN', 241375], ['GOMBOC', 187640], ['TEPERT', 96410]], OWN = 3;
const digits = (n) => String(n).padStart(6, '0');
const concepts = {};
