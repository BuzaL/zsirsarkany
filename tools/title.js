#!/usr/bin/env node
// Any PNG -> C64 multicolour bitmap (Koala layout), written for the opening picture.
//
//   node tools/title.js in.png outdir [key=value ...] [@options-file]
//   node tools/title.js gfx/title/title-render.png gfx/title @gfx/title/title.opts      this game's picture
//
// Writes bitmap.bin (8000), screen.bin (1000), colour.bin (1000), title-c64.png (320x200) and
// title-c64-3x.png (960x600).  The background colour is 0 (black).  Only Node's own modules are used.
//
// The picture is fitted to 320x200 (cropped around the middle if its shape differs), averaged in
// linear light to 160x200 double-width pixels, and then:
//   1. every 8x8 cell tries all 455 triples of the 15 other colours; a pixel's cost is the distance
//      (OKLab) to the nearest mixture of two of the four colours, plus a price for coarse mixtures;
//   2. the best triples of each cell compete again with the real dither pattern, judged after a blur
//      that stands for the eye, together with the neighbouring cells;
//   3. single pixels are changed while that blurred error falls (direct binary search).
'use strict';
const fs = require('fs'), path = require('path'), zlib = require('zlib');

const opt = {
  dither: 'bayer',   // bayer, line, noise, diffuse or none
  refine: 2,         // passes of single-pixel search, 0 = pure pattern
  coarse: 0.16,      // price of mixing two very different colours; higher = calmer, more banded
  chroma: 2.0,       // weight of hue and saturation against brightness
  keep: 3,        // how strongly a pixel is held to its own target colour; higher = crisper edges
  sharpen: 0.45,     // unsharp mask before conversion
  sat: 1.12,         // saturation
  gain: 1.0,         // brightness in linear light
  gamma: 1.0,        // >1 darkens the middle tones
  black: 0.012,      // linear light at or below this becomes black: no colour noise in the dark
  avoid: '',         // colours never used, e.g. avoid=4,6
  only: '',          // colours allowed in a part of the screen: only=0,1,5,13@0,0,319,47 (x,y,x,y), only=!0,1... also without dithering; join more with /
  palette: 'colodore', // colodore or pepto
};
const [inFile, outDir, ...rest] = process.argv.slice(2);
if (!outDir) { console.error('node title.js in.png outdir [' + Object.keys(opt).map(k => k + '=' + opt[k]).join(' ') + ']'); process.exit(1); }
const args = rest.flatMap(a => a[0] === '@' ? fs.readFileSync(a.slice(1), 'utf8').split('\n').map(l => l.replace(/#.*/, '').trim()).filter(Boolean) : [a]);
for (const a of args) {
  const k = a.slice(0, a.indexOf('=')), x = a.slice(a.indexOf('=') + 1);
  if (k === 'only' && opt.only) { opt.only += '/' + x; continue; }         // rules add up, the last one wins
  if (!(k in opt)) { console.error('unknown option ' + k); process.exit(1); }
  opt[k] = typeof opt[k] === 'number' ? Number(x) : x;
}

// Palettes as shipped with VICE: colodore.vpl (Philip "Pepto" Timmermann, colodore.com) and
// pepto-pal.vpl (the same author, pepto.de/projects/colorvic)
const PALETTES = {
  colodore: '000000 ffffff 96282e 5bd6ce 9f2dad 41b936 2724c4 eff347 9f4815 5e3500 da5f66 474747 787878 91ff84 6864ff aeaeae',
  pepto: '000000 ffffff 68372b 70a4b2 6f3d86 588d43 352879 b8c76f 6f4f25 433900 9a6759 444444 6c6c6c 9ad284 6c5eb5 959595',
};
const PAL = PALETTES[opt.palette].split(' ').map(h => [0, 2, 4].map(i => parseInt(h.substr(i, 2), 16)));

// ---- PNG ---------------------------------------------------------------------------------
function readPng(file) {
  const b = fs.readFileSync(file);
  if (b.readUInt32BE(0) !== 0x89504e47) throw new Error(file + ' is not a PNG');
  let p = 8, w, h, depth, type, plte, trns; const idat = [];
  while (p < b.length) {
    const n = b.readUInt32BE(p), t = b.toString('latin1', p + 4, p + 8), d = b.subarray(p + 8, p + 8 + n);
    if (t === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); depth = d[8]; type = d[9]; if (d[12]) throw new Error('interlaced PNG: save it without interlacing'); }
    else if (t === 'PLTE') plte = d; else if (t === 'tRNS') trns = d; else if (t === 'IDAT') idat.push(d);
    p += n + 12;
  }
  const ch = { 0: 1, 2: 3, 3: 1, 4: 2, 6: 4 }[type], bpp = Math.max(1, ch * depth >> 3), stride = Math.ceil(w * ch * depth / 8);
  const raw = zlib.inflateSync(Buffer.concat(idat)), px = Buffer.alloc(stride * h);
  for (let y = 0; y < h; y++) {                         // undo the line filters
    const f = raw[y * (stride + 1)], s = y * (stride + 1) + 1, o = y * stride;
    for (let x = 0; x < stride; x++) {
      const a = x >= bpp ? px[o + x - bpp] : 0, u = y ? px[o + x - stride] : 0, c = x >= bpp && y ? px[o + x - stride - bpp] : 0;
      let q = 0;
      if (f === 1) q = a; else if (f === 2) q = u; else if (f === 3) q = (a + u) >> 1;
      else if (f === 4) { const e = a + u - c, pa = Math.abs(e - a), pb = Math.abs(e - u), pc = Math.abs(e - c); q = pa <= pb && pa <= pc ? a : pb <= pc ? u : c; }
      px[o + x] = raw[s + x] + q;
    }
  }
  const at = (y, i) => {                                // sample i of line y, 0..1
    if (depth === 8) return px[y * stride + i] / 255;
    if (depth === 16) return px.readUInt16BE(y * stride + i * 2) / 65535;
    return (px[y * stride + (i * depth >> 3)] >> (8 - depth - i * depth % 8) & (1 << depth) - 1) / ((1 << depth) - 1);
  };
  const rgb = new Float32Array(w * h * 3);              // linear light, on black
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    let c, a = 1;
    if (type === 3) { const i = Math.round(at(y, x) * ((1 << depth) - 1)); c = [plte[i * 3] / 255, plte[i * 3 + 1] / 255, plte[i * 3 + 2] / 255]; if (trns && i < trns.length) a = trns[i] / 255; }
    else if (ch < 3) { c = [at(y, x * ch), at(y, x * ch), at(y, x * ch)]; if (ch === 2) a = at(y, x * 2 + 1); }
    else { c = [at(y, x * ch), at(y, x * ch + 1), at(y, x * ch + 2)]; if (ch === 4) a = at(y, x * 4 + 3); }
    for (let k = 0; k < 3; k++) rgb[(y * w + x) * 3 + k] = lin(c[k]) * a;
  }
  return { w, h, rgb };
}
const CRC = new Uint32Array(256).map((_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ n >>> 1 : n >>> 1; return n; });
function writePng(file, w, h, idx) {                    // palette picture
  const chunk = (t, d) => {
    const b = Buffer.concat([Buffer.alloc(4), Buffer.from(t, 'latin1'), d, Buffer.alloc(4)]); b.writeUInt32BE(d.length, 0);
    let c = -1; for (let i = 4; i < b.length - 4; i++) c = CRC[(c ^ b[i]) & 255] ^ c >>> 8;
    b.writeUInt32BE(~c >>> 0, b.length - 4); return b;
  };
  const head = Buffer.alloc(13); head.writeUInt32BE(w, 0); head.writeUInt32BE(h, 4); head.set([8, 3, 0, 0, 0], 8);
  const raw = Buffer.alloc((w + 1) * h); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) raw[y * (w + 1) + x + 1] = idx(x, y);
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head),
    chunk('PLTE', Buffer.from(PAL.flat())), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
}

// ---- colour ------------------------------------------------------------------------------
function lin(c) { return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
function lab(r, g, b) {                                 // OKLab, Bjorn Ottosson 2020
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b),
    m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b),
    s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return [0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s];
}
const LIN = PAL.map(c => c.map(x => lin(x / 255))), LAB = LIN.map(c => lab(...c));
const banned = new Set(opt.avoid.split(',').filter(Boolean).map(Number));

// ---- target: 160x200 in linear light --------------------------------------------------------
const W = 160, H = 200, N = W * H, CX = 40, CY = 25;
function target() {
  const s = readPng(inFile), k = Math.min(s.w / 320, s.h / 200), x0 = (s.w - 320 * k) / 2, y0 = (s.h - 200 * k) / 2;
  const t = new Float64Array(N * 3);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {          // exact area average
    const xa = x0 + x * 2 * k, xb = xa + 2 * k, ya = y0 + y * k, yb = ya + k; let sum = 0; const c = [0, 0, 0];
    for (let v = Math.floor(ya); v < yb && v < s.h; v++) { const fy = Math.min(v + 1, yb) - Math.max(v, ya);
      for (let u = Math.floor(xa); u < xb && u < s.w; u++) { const f = fy * (Math.min(u + 1, xb) - Math.max(u, xa)), i = (v * s.w + u) * 3;
        sum += f; for (let q = 0; q < 3; q++) c[q] += f * s.rgb[i + q]; } }
    for (let q = 0; q < 3; q++) t[(y * W + x) * 3 + q] = c[q] / sum;
  }
  if (opt.sharpen) {                                    // in a roughly perceptual scale, so dark edges count too
    const g = t.map(Math.sqrt), b = blur(g, 3);
    for (let i = 0; i < t.length; i++) { const e = Math.max(0, g[i] + opt.sharpen * (g[i] - b[i])); t[i] = Math.min(1, e * e); }
  }
  for (let i = 0; i < N; i++) {
    const r = t[i * 3], g = t[i * 3 + 1], b = t[i * 3 + 2], l = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    const cut = Math.max(0, Math.min(1, (l - opt.black) / (opt.black * 1.5 + 1e-9)));
    const f = l > 0 ? opt.gain * Math.pow(l, opt.gamma - 1) * cut : 0;
    [r, g, b].forEach((c, q) => { t[i * 3 + q] = Math.max(0, Math.min(1, (l + (c - l) * opt.sat) * f)); });
  }
  return t;
}

// The eye: a gaussian over about one 8x8 cell; pixels are twice as wide as tall
const KY = 3, KX = 2, SIG = 1.35, KER = [];
{ let sum = 0;
  for (let y = -KY; y <= KY; y++) for (let x = -KX; x <= KX; x++) { const e = Math.exp(-(y * y + 4 * x * x) / (2 * SIG * SIG)); KER.push([x, y, e]); sum += e; }
  KER.forEach(k => { k[2] /= sum; }); }
function blur(a, ch) {
  const o = new Float64Array(a.length);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) for (const [dx, dy, k] of KER) {
    const X = Math.max(0, Math.min(W - 1, x + dx)), Y = Math.max(0, Math.min(H - 1, y + dy));
    for (let q = 0; q < ch; q++) o[(y * W + x) * ch + q] += k * a[(Y * W + X) * ch + q];
  }
  return o;
}

const T = target(), TL = [];
for (let i = 0; i < N; i++) TL.push(lab(T[i * 3], T[i * 3 + 1], T[i * 3 + 2]));

// ---- step 1: two-colour mixtures ------------------------------------------------------------
const STEPS = 16, pairs = [], pairOf = [...Array(16)].map(() => Array(16));
for (let a = 0; a < 16; a++) for (let b = a + 1; b < 16; b++) {
  const [lo, hi] = LAB[a][0] <= LAB[b][0] ? [a, b] : [b, a], mix = [];
  const d = Math.hypot(...LAB[a].map((v, q) => v - LAB[b][q]));
  for (let s = 0; s <= STEPS; s++) { const f = s / STEPS, m = lab(...LIN[lo].map((v, q) => v + (LIN[hi][q] - v) * f)); m.push(opt.coarse * 4 * f * (1 - f) * d * d); mix.push(m); }
  pairOf[a][b] = pairOf[b][a] = pairs.length; pairs.push({ lo, hi, mix });
}
const P = pairs.length, cost = new Float32Array(N * P), step = new Uint8Array(N * P);
for (let i = 0; i < N; i++) for (let p = 0; p < P; p++) {
  let best = 1e9, bs = 0; const t = TL[i], m = pairs[p].mix;
  for (let s = 0; s <= STEPS; s++) { const e = m[s], l = t[0] - e[0], a = t[1] - e[1], b = t[2] - e[2], d = l * l + opt.chroma * (a * a + b * b) + e[3]; if (d < best) { best = d; bs = s; } }
  cost[i * P + p] = best; step[i * P + p] = bs;
}
const rules = opt.only.split('/').filter(Boolean).map(r => { const [c, b] = r.split('@'), [x0, y0, x1, y1] = b.split(',').map(Number); return { flat: c[0] === '!', set: new Set(c.replace('!', '').split(',').map(Number)), x0, y0, x1, y1 }; });
const ruleOf = (cx, cy) => rules.filter(q => cx * 8 >= q.x0 - 7 && cx * 8 <= q.x1 && cy * 8 >= q.y0 - 7 && cy * 8 <= q.y1).pop();
const allowed = (cx, cy) => { const r = ruleOf(cx, cy);
  return [...Array(16).keys()].filter(c => c && !banned.has(c) && (!r || r.set.has(c))); };
const cellPixels = (cx, cy) => { const r = []; for (let y = 0; y < 8; y++) for (let x = 0; x < 4; x++) r.push((cy * 8 + y) * W + cx * 4 + x); return r; };
const cells = [];
for (let cy = 0; cy < CY; cy++) for (let cx = 0; cx < CX; cx++) {
  const px = cellPixels(cx, cy), all = [];
  const ok = allowed(cx, cy); while (ok.length < 3) ok.push(ok[0] || 1);
  for (let i = 0; i < ok.length; i++) for (let j = i + 1; j < ok.length; j++) for (let k = j + 1; k < ok.length; k++) {
    const a = ok[i], b = ok[j], c = ok[k];
    const ps = [pairOf[0][a], pairOf[0][b], pairOf[0][c], pairOf[a][b], pairOf[a][c], pairOf[b][c]]; let e = 0;
    for (const i of px) { let m = 1e9; for (const p of ps) { const d = cost[i * P + p]; if (d < m) m = d; } e += m; }
    all.push({ e, set: [0, a, b, c] });
  }
  all.sort((u, v) => u.e - v.e); const r = ruleOf(cx, cy); cells.push({ flat: r && r.flat, px, best: all.slice(0, 24), set: all[0].set });
}

// ---- step 2: the pattern ---------------------------------------------------------------------
const M4 = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5], ML = [0, 4, 2, 6, 8, 12, 10, 14, 3, 7, 1, 5, 11, 15, 9, 13];
function noiseMap() {                                   // void and cluster, Ulichney 1993, 32x32
  const n = 32, on = new Uint8Array(n * n), rank = new Float64Array(n * n), en = new Float64Array(n * n); let seed = 7;
  const add = (i, s) => { const x = i % n, y = i / n | 0; for (let j = 0; j < n * n; j++) { let dx = Math.abs(j % n - x), dy = Math.abs((j / n | 0) - y); dx = Math.min(dx, n - dx) * 2; dy = Math.min(dy, n - dy); en[j] += s * Math.exp(-(dx * dx + dy * dy) / 4.5); } };
  const pick = (v, sign) => { let b = -1; for (let j = 0; j < n * n; j++) if (on[j] === v && (b < 0 || sign * en[j] > sign * en[b])) b = j; return b; };
  for (let k = 0; k < 100;) { seed = seed * 16807 % 2147483647; const i = seed % (n * n); if (!on[i]) { on[i] = 1; add(i, 1); k++; } }
  for (;;) { const c = pick(1, 1); on[c] = 0; add(c, -1); const v0 = pick(0, -1); on[v0] = 1; add(v0, 1); if (v0 === c) break; }
  const keepOn = on.slice(), keepEn = en.slice();
  for (let k = 99; k >= 0; k--) { const c = pick(1, 1); on[c] = 0; add(c, -1); rank[c] = k; }
  on.set(keepOn); en.set(keepEn);
  for (let k = 100; k < n * n; k++) { const v0 = pick(0, -1); on[v0] = 1; add(v0, 1); rank[v0] = k; }
  return (x, y) => (rank[(y % n) * n + x % n] + 0.5) / (n * n);
}
const threshold = opt.dither === 'noise' ? noiseMap()
  : opt.dither === 'line' ? (x, y) => (ML[(y & 3) * 4 + (x & 3)] + 0.5) / 16
    : opt.dither === 'none' ? () => 0.5 : (x, y) => (M4[(y & 3) * 4 + (x & 3)] + 0.5) / 16;
const TH = new Float64Array(N); for (let i = 0; i < N; i++) TH[i] = threshold(i % W, i / W | 0);
function paint(px, set, out, flat) {
  if (flat) { px.forEach((i, k) => { let m = 1e9; for (const c of set) { const d = own(i, c); if (d < m) { m = d; out[k] = c; } } }); return; }
  const ps = []; for (let a = 0; a < 4; a++) for (let b = a + 1; b < 4; b++) ps.push(pairOf[set[a]][set[b]]);
  px.forEach((i, k) => { let m = 1e9, q = 0; for (const p of ps) { const d = cost[i * P + p]; if (d < m) { m = d; q = p; } }
    out[k] = step[i * P + q] / STEPS > TH[i] ? pairs[q].hi : pairs[q].lo; });
}
const img = new Uint8Array(N), tmp = new Uint8Array(32);
if (opt.dither === 'diffuse') {                         // Floyd-Steinberg, serpentine, inside each cell's colours
  const err = new Float64Array((W + 2) * (H + 1) * 3);
  for (let y = 0; y < H; y++) for (let k = 0; k < W; k++) {
    const dir = y & 1 ? -1 : 1, x = dir > 0 ? k : W - 1 - k, i = y * W + x, e0 = (y * (W + 2) + x + 1) * 3;
    const want = [0, 1, 2].map(q => Math.max(0, Math.min(1.05, T[i * 3 + q] + 0.85 * err[e0 + q]))), l = lab(...want);
    let b = 0, bd = 1e9; for (const c of cells[(y >> 3) * CX + (x >> 2)].set) { const d = Math.hypot(...l.map((v, q) => v - LAB[c][q])); if (d < bd) { bd = d; b = c; } }
    img[i] = b;
    for (let q = 0; q < 3; q++) { const e = want[q] - LIN[b][q], dn = (W + 2) * 3;
      err[e0 + dir * 3 + q] += e * 7 / 16; err[e0 + dn - dir * 3 + q] += e * 3 / 16; err[e0 + dn + q] += e * 5 / 16; err[e0 + dn + dir * 3 + q] += e / 16; }
  }
} else for (const c of cells) { paint(c.px, c.set, tmp, c.flat); c.px.forEach((i, k) => { img[i] = tmp[k]; }); }

// ---- step 3: search on the blurred error -------------------------------------------------------
// Opponent axes of linear light, weighted by the slope of the cube root at the target: near enough
// to OKLab for small errors, and linear, so one changed pixel touches only its neighbourhood.
const opp = c => { const y = 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]; return [y, 0.62 * (c[0] - y), 0.40 * (c[2] - y)]; };
const OP = LIN.map(opp), wt = new Float64Array(N), diff = new Float64Array(N * 3);
for (let i = 0; i < N; i++) { const o = opp([T[i * 3], T[i * 3 + 1], T[i * 3 + 2]]); wt[i] = 1 / Math.pow(o[0] + 0.02, 1.25); for (let q = 0; q < 3; q++) diff[i * 3 + q] = -o[q]; }
const TO = diff.map(x => -x);
for (let i = 0; i < N; i++) for (let q = 0; q < 3; q++) diff[i * 3 + q] += OP[img[i]][q];
let E = blur(diff, 3);
function own(i, c) { const a = LAB[c], b = TL[i], l = a[0] - b[0], u = a[1] - b[1], v = a[2] - b[2]; return opt.keep * (l * l + 2 * opt.chroma * (u * u + v * v)); }
function change(i, c, commit) {                         // error difference when pixel i takes colour c
  const x = i % W, y = i / W | 0, o = img[i], d0 = OP[c][0] - OP[o][0], d1 = OP[c][1] - OP[o][1], d2 = OP[c][2] - OP[o][2];
  let e = commit ? 0 : own(i, c) - own(i, o);
  for (const [dx, dy, k] of KER) { const X = x + dx, Y = y + dy; if (X < 0 || Y < 0 || X >= W || Y >= H) continue;
    const j = (Y * W + X) * 3, a = d0 * k, b = d1 * k, g = d2 * k;
    if (commit) { E[j] += a; E[j + 1] += b; E[j + 2] += g; }
    else e += wt[Y * W + X] * (a * (2 * E[j] + a) + b * (2 * E[j + 1] + b) + g * (2 * E[j + 2] + g)); }
  if (commit) img[i] = c;
  return e;
}
function total() { let e = 0; for (let i = 0; i < N; i++) { e += own(i, img[i]); for (let q = 0; q < 3; q++) e += wt[i] * E[i * 3 + q] ** 2; } return e; }
function blurred() { let e = 0; for (let i = 0; i < N; i++) for (let q = 0; q < 3; q++) e += wt[i] * E[i * 3 + q] ** 2; return Math.sqrt(e / N); }
const report = s => console.error(s.padEnd(22) + 'blurred error ' + blurred().toFixed(4));
report('pattern ' + opt.dither);

if (opt.dither !== 'diffuse') {                         // cells: does another triple look better in place?
  for (let pass = 0; pass < 2; pass++) { let n = 0;
    for (const c of cells) {
      const was = c.px.map(i => img[i]); let bestE = 0, bestSet = null, sum = 0;
      for (const { set } of c.best) {
        if (set === c.set) continue;
        paint(c.px, set, tmp, c.flat); const now = tmp.slice();
        let e = 0; c.px.forEach((i, k) => { if (now[k] !== img[i]) { e += change(i, now[k], false); change(i, now[k], true); } });
        sum = e;
        if (sum < bestE - 1e-9) { bestE = sum; bestSet = set; }
        c.px.forEach((i, k) => { if (img[i] !== was[k]) change(i, was[k], true); });
      }
      if (bestSet) { c.set = bestSet; paint(c.px, bestSet, tmp, c.flat); const now = tmp.slice(); c.px.forEach((i, k) => { if (now[k] !== img[i]) change(i, now[k], true); }); n++; }
    }
    if (!n) break; }
  report('cells in place');
}
for (let pass = 0; pass < opt.refine; pass++) {
  let n = 0;
  for (const c of cells) if (!c.flat) for (const i of c.px) {
    let b = -1, be = -1e-7; for (const q of c.set) if (q !== img[i]) { const e = change(i, q, false); if (e < be) { be = e; b = q; } }
    if (b >= 0) { change(i, b, true); n++; }
  }
  if (!n) break;
}
if (opt.refine) report('pixels refined');

// ---- output ---------------------------------------------------------------------------------
// %01 = high nibble of the screen, %10 = low nibble, %11 = colour RAM.  Unused slots repeat the
// neighbour's value: it packs better.
const bitmap = Buffer.alloc(8000), screen = Buffer.alloc(1000), colour = Buffer.alloc(1000);
const count = Array(16).fill(0); for (const c of img) count[c]++;
let last = [1, 5, 13];
cells.forEach((c, n) => {
  const used = [...new Set(c.px.map(i => img[i]))].filter(x => x), slot = [0, 0, 0];
  const left = []; for (const u of used) { const k = last.indexOf(u); if (k >= 0 && !slot[k]) slot[k] = u; else left.push(u); }
  for (const u of left) slot[slot.indexOf(0)] = u;
  slot.forEach((s, k) => { if (!s) slot[k] = last[k]; }); last = slot;
  screen[n] = slot[0] << 4 | slot[1]; colour[n] = slot[2];
  c.px.forEach((i, k) => { const v = img[i] ? slot.indexOf(img[i]) + 1 : 0; bitmap[n * 8 + (k >> 2)] |= v << 6 - 2 * (k & 3); });
});
fs.mkdirSync(outDir, { recursive: true });
const save = (n, d) => fs.writeFileSync(path.join(outDir, n), d);
save('bitmap.bin', bitmap); save('screen.bin', screen); save('colour.bin', colour);
// the pictures are drawn back from the C64 data, not from the converter's own copy
const show = (x, y) => { const n = (y >> 3) * 40 + (x >> 3), v = bitmap[n * 8 + (y & 7)] >> 6 - (x & 6) & 3; return [0, screen[n] >> 4, screen[n] & 15, colour[n]][v]; };
writePng(path.join(outDir, 'title-c64.png'), 320, 200, show);
writePng(path.join(outDir, 'title-c64-3x.png'), 960, 600, (x, y) => show(x / 3 | 0, y / 3 | 0));
console.error('colours  ' + count.map((n, c) => c + ':' + n).join(' '));
console.error('deflate of the 10000 bytes: ' + zlib.deflateRawSync(Buffer.concat([bitmap, screen, colour]), { level: 9 }).length);
