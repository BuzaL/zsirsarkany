// Pictures for fields of 8 x FH dots with two free colours each, and perhaps a layer of sprites behind them.
//
// dots.js is the common part of flipic.js (the big picture, fields of 8 x 2 and five sprites) and hole.js (the hole that
// is eaten, plain hires fields of 8 x 8).  How a picture is found:
//   1. for every field (and every possible sprite colour) the best pair is looked up: a dot costs the distance between
//      its colour and the nearest mixture of two colours that it can have, plus something for a coarse mixture;
//   2. then every single dot (and every 2 x 2 dots of the sprites) is tried the other way round, as long as the error
//      of the BLURRED picture gets smaller ("direct binary search", Analoui and Allebach 1992): the eye mixes the dots.
// Distances are those of OKLab (Bjorn Ottosson, public domain), made linear round the colour that is wanted.
'use strict';
const fs = require('fs');
let W, H, FH, CW, CH, FIRST, SEGS, BLACK = 0;                              // fields across and down, the first that is seen, sprites
function shape(o) { W = o.w; H = o.h; FH = o.fh; FIRST = o.first || 0; SEGS = o.segs || 0; CW = W / 8; CH = H / FH; COARSE = o.coarse || 0.10; }
const HEX = ['000000', 'ffffff', '96282e', '5bd6ce', '9f2dad', '41b936', '2724c4', 'eff347', '9f4815', '5e3500', 'da5f66', '474747', '787878', '91ff84', '6864ff', 'aeaeae'];
const lin = (v) => (v /= 255) <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4;
const PAL = HEX.map((h) => [0, 2, 4].map((i) => lin(parseInt(h.substr(i, 2), 16))));
const LINV = Float64Array.from({ length: 256 }, (_, i) => lin(i));
let COARSE = 0.10; const SATURATION = 1.12;

function pam(file) { const b = fs.readFileSync(file), at = b.indexOf('ENDHDR\n') + 7, k = Object.fromEntries(b.subarray(0, at).toString('latin1').split('\n').map((l) => l.split(' '))); return { w: +k.WIDTH, h: +k.HEIGHT, d: b.subarray(at) }; }
// the wanted picture in linear light, averaged down to W x H
function target(file) {
  const p = pam(file), n = p.w / W, T = new Float64Array(W * H * 3); if (p.h !== H * n) throw new Error(file + ': wrong shape');
  const cover = new Float64Array(W * H);
  for (let y = 0; y < p.h; y++) for (let x = 0; x < p.w; x++) { const i = (y / n | 0) * W + (x / n | 0), a = (y * p.w + x) * 4; cover[i] += p.d[a + 3] / 255 / (n * n); for (let c = 0; c < 3; c++) T[i * 3 + c] += LINV[p.d[a + c]] / (n * n); }
  // crisp outlines: a dot belongs to the dragon or to the black behind him
  for (let i = 0; i < W * H; i++) { const f = i % W < FIRST * 8 || cover[i] < 0.5 ? 0 : 1 / cover[i], [r, g, b] = [0, 1, 2].map((c) => T[i * 3 + c] * f), l = 0.2126 * r + 0.7152 * g + 0.0722 * b; for (let c = 0; c < 3; c++) T[i * 3 + c] = l < 0.0035 ? 0 : Math.max(0, l + ([r, g, b][c] - l) * SATURATION); }
  return T; }
// what an error is worth at every dot: M = J'J, J = the slope of OKLab there
function metric(T) {
  const M = new Float64Array(W * H * 6), A = [[0.4122214708, 0.5363325363, 0.0514459929], [0.2119034982, 0.6806995451, 0.1073969566], [0.0883024619, 0.2817188376, 0.6299787005]], B = [[0.2104542553, 0.7936177850, -0.0040720468], [1.9779984951, -2.4285922050, 0.4505937099], [0.0259040371, 0.7827717662, -0.8086757660]], CHROMA = [1, 1.5, 1.5];
  for (let i = 0; i < W * H; i++) { const t = [T[i * 3], T[i * 3 + 1], T[i * 3 + 2]], s = A.map((r) => (r[0] * t[0] + r[1] * t[1] + r[2] * t[2] + 0.012) ** (-2 / 3) / 3), J = B.map((b, k) => [0, 1, 2].map((c) => CHROMA[k] * (b[0] * s[0] * A[0][c] + b[1] * s[1] * A[1][c] + b[2] * s[2] * A[2][c])));
    let n = 0; for (let a = 0; a < 3; a++) for (let b = a; b < 3; b++) M[i * 6 + n++] = J[0][a] * J[0][b] + J[1][a] * J[1][b] + J[2][a] * J[2][b]; }
  return M; }
const quad = (M, o, x, y, z) => x * (M[o] * x + 2 * (M[o + 1] * y + M[o + 2] * z)) + y * (M[o + 3] * y + 2 * M[o + 4] * z) + M[o + 5] * z * z;
const pairs = []; const pairNo = Array.from({ length: 16 }, () => new Array(16)); for (let a = 0; a < 16; a++) for (let b = a; b < 16; b++) { pairNo[a][b] = pairNo[b][a] = pairs.length; pairs.push([a, b]); }
// cost of the mixtures of every pair for the four 2 x 2 blocks of every field: [field * 4 + block][pair]
function mixtures(T, M, fields) {
  const C = new Float32Array(W * H / 4 * pairs.length);
  for (const f of fields) { const cx = f % CW, cy = f / CW | 0; for (let y = 0; y < FH; y++) for (let x = 0; x < 8; x++) { const i = (cy * FH + y) * W + cx * 8 + x, o = i * 6, at = ((cy * FH + y >> 1) * W / 2 + cx * 4 + (x >> 1)) * pairs.length, r = T[i * 3], g = T[i * 3 + 1], b = T[i * 3 + 2];
      for (let k = 0; k < pairs.length; k++) { const P = PAL[pairs[k][0]], Q = PAL[pairs[k][1]], ex = r - P[0], ey = g - P[1], ez = b - P[2], dx = Q[0] - P[0], dy = Q[1] - P[1], dz = Q[2] - P[2]; if (pairs[k][0] === pairs[k][1]) { C[at + k] += quad(M, o, ex, ey, ez); continue; }
        const mx = M[o] * dx + M[o + 1] * dy + M[o + 2] * dz, my = M[o + 1] * dx + M[o + 3] * dy + M[o + 4] * dz, mz = M[o + 2] * dx + M[o + 4] * dy + M[o + 5] * dz, dd = dx * mx + dy * my + dz * mz; let a = (ex * mx + ey * my + ez * mz) / dd; a = a < 0 ? 0 : a > 1 ? 1 : a; C[at + k] += quad(M, o, ex - a * dx, ey - a * dy, ez - a * dz) + COARSE * a * (1 - a) * dd; } } }
  return C; }
const blocks = (f) => { const l = [], at = (f / CW | 0) * FH / 2 * (W / 2) + f % CW * 4; for (let y = 0; y < FH / 2; y++) for (let x = 0; x < 4; x++) l.push(at + y * W / 2 + x); return l; };
const seg = (f) => { const c = f % CW; return c < FIRST || c >= FIRST + SEGS * 6 ? -1 : ((c - FIRST) / 6 | 0); };
// colours of the fields; S[line pair * SEGS + sprite]. lockS: sprite colours that must stay (or null); extra(f, a, b): what a pair of colours costs besides its look
function choose(C, fields, sol, noSprite, lockS, extra) {
  const N = pairs.length, by = new Map(); for (const f of fields) { const s = seg(f), k = s < 0 ? 'x' + f : (f / CW | 0) * SEGS + s; if (!by.has(k)) by.set(k, []); by.get(k).push(f); }
  for (const [key, list] of by) { let best = null; const free = typeof key === 'string', choices = free ? [0] : lockS && lockS(key) ? [sol.S[key]] : Array.from({ length: 16 }, (_, i) => i);
    for (const s of choices) { let sum = 0; const got = []; for (const f of list) { const bl = blocks(f); let m = Infinity, mA = 0, mB = 0; const plain = free || noSprite[f];
        for (let a = 0; a < 16; a++) for (let b = 0; b < 16; b++) { if (plain && b > a) break; if (BLACK && b) break; let c = 0; for (let q = 0; q < bl.length; q++) { const at = bl[q] * N, u = C[at + pairNo[a][b]], v = plain ? u : C[at + pairNo[a][s]]; c += u < v ? u : v; } if (extra) c += extra(f, a, b); if (c < m) { m = c; mA = a; mB = b; } }
        sum += m; got.push([f, mA, mB]); } if (!best || sum < best.sum - 1e-9) best = { sum, s, got }; }
    if (!free) sol.S[key] = best.s; for (const [f, a, b] of best.got) { sol.A[f] = a; sol.B[f] = b; } } }

const R = 3, SIGMA = 1.05, G1 = Array.from({ length: 2 * R + 1 }, (_, i) => Math.exp(-((i - R) ** 2) / (2 * SIGMA * SIGMA))), GS = G1.reduce((a, b) => a + b), G = G1.flatMap((a) => G1.map((b) => a * b / GS / GS));
class Search { // the error of the blurred picture for one set of dots
  constructor(T, M, sol, ink) { this.T = T; this.M = M; this.sol = sol; this.ink = ink; const D = new Float64Array(W * H * 3); this.E = new Float64Array(W * H * 3);
    for (let i = 0; i < W * H; i++) { const p = PAL[this.colour(i)]; for (let c = 0; c < 3; c++) D[i * 3 + c] = p[c] - T[i * 3 + c]; }
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) for (let j = -R; j <= R; j++) for (let i = -R; i <= R; i++) { const X = x + i, Y = y + j; if (X < 0 || Y < 0 || X >= W || Y >= H) continue; const g = G[(j + R) * (2 * R + 1) + i + R]; for (let c = 0; c < 3; c++) this.E[(y * W + x) * 3 + c] += g * D[(Y * W + X) * 3 + c]; } }
  colour(i) { const x = i % W, y = i / W | 0, f = (y / FH | 0) * CW + (x >> 3), s = this.sol; if (this.ink[i]) return s.A[f]; const k = seg(f); return k >= 0 && s.P[(y >> 1) * (W >> 1) + (x >> 1)] ? s.S[(y / FH | 0) * SEGS + k] : s.B[f]; }
  // change of the error if the dots in the list [i, dr, dg, db ...] change; apply: do it
  delta(list, apply) { const { E, M } = this; let sum = 0; const single = list.length === 1;
    if (single) { const [i, r, g, b] = list[0], x = i % W, y = i / W | 0; for (let v = -R; v <= R; v++) { const Y = y + v; if (Y < 0 || Y >= H) continue; for (let u = -R; u <= R; u++) { const X = x + u; if (X < FIRST * 8 || X >= W) continue; const k = G[(v + R) * 7 + u + R], q = Y * W + X, o = q * 6, e = q * 3, dr = r * k, dg = g * k, db = b * k;
          if (apply) { E[e] += dr; E[e + 1] += dg; E[e + 2] += db; continue; } const ar = 2 * E[e] + dr, ag = 2 * E[e + 1] + dg, ab = 2 * E[e + 2] + db; sum += dr * (M[o] * ar + M[o + 1] * ag + M[o + 2] * ab) + dg * (M[o + 1] * ar + M[o + 3] * ag + M[o + 4] * ab) + db * (M[o + 2] * ar + M[o + 4] * ag + M[o + 5] * ab); } } return sum; }
    for (const one of list) { sum += this.delta([one]); this.delta([one], true); } if (!apply) for (const [i, r, g, b] of list) this.delta([[i, -r, -g, -b]], true); return sum; }
}
const diff = (i, a, b) => [i, PAL[b][0] - PAL[a][0], PAL[b][1] - PAL[a][1], PAL[b][2] - PAL[a][2]];
const HOLD = 0.0035; // price that holds a dot to its own colour: keeps edges crisp
function own(T, M, i, c) { const p = PAL[c]; return HOLD * Math.min(quad(M, i * 6, T[i * 3] - p[0], T[i * 3 + 1] - p[1], T[i * 3 + 2] - p[2]), 0.25); }
function solveDots(T, M, sol, ink, fields, spritesToo, noSprite, passes) {
  const S = new Search(T, M, sol, ink); let changed;
  for (let pass = 0; pass < passes; pass++) { changed = 0;
    for (const f of fields) { const cx = f % CW, cy = f / CW | 0, k = seg(f), A = sol.A[f], B = sol.B[f], s = k >= 0 ? sol.S[cy * SEGS + k] : B;
      for (const at of blocks(f)) { const dots = [0, 1, W, W + 1].map((d) => (at / (W / 2) | 0) * 2 * W + at % (W / 2) * 2 + d);
        for (const i of dots) { const now = S.colour(i), other = ink[i] ? (k >= 0 && sol.P[at] ? s : B) : A; if (now === other) continue; const d = [diff(i, now, other)]; if (S.delta(d) + own(T, M, i, other) - own(T, M, i, now) < -1e-7) { S.delta(d, true); ink[i] ^= 1; changed++; } }
        if (spritesToo && k >= 0 && !noSprite[f] && B !== s) { // the block as a whole: every way to set its four dots with the sprite the other way
          const other = sol.P[at] ? B : s, before = dots.map((i) => S.colour(i)), was = dots.map((i) => ink[i]); let gain = 0; const tries = []; for (let m = 0; m < 16; m++) { const list = [], cost = dots.reduce((c, i, n) => { const to = m >> n & 1 ? A : other; if (to !== before[n]) list.push(diff(i, before[n], to)); return c + own(T, M, i, to) - own(T, M, i, before[n]); }, 0); tries.push([list.length ? S.delta(list) + cost : 0, m, list]); }
          const b = tries.reduce((a, c) => (c[0] < a[0] ? c : a)); if (b[0] < -1e-7) { S.delta(b[2], true); sol.P[at] ^= 1; dots.forEach((i, n) => { ink[i] = b[1] >> n & 1; }); changed++; } } } }
    if (!changed) break; }
  return S; }
// a first guess: ordered dots
const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
function guess(T, M, C, sol, ink, fields, noSprite, sprites) { const N = pairs.length;
  for (const f of fields) { const cx = f % CW, cy = f / CW | 0, k = seg(f), A = sol.A[f], B = sol.B[f], s = k >= 0 ? sol.S[cy * SEGS + k] : B; for (const bl of blocks(f)) { const at = bl * N; if (sprites) sol.P[bl] = k >= 0 && !noSprite[f] && C[at + pairNo[A][s]] < C[at + pairNo[A][B]] ? 1 : 0; const back = sol.P[bl] && k >= 0 ? s : B;
      for (const d of [0, 1, W, W + 1]) { const i = (bl / (W / 2) | 0) * 2 * W + bl % (W / 2) * 2 + d, o = i * 6, P = PAL[back], Q = PAL[A], ex = [0, 1, 2].map((c) => T[i * 3 + c] - P[c]), dv = [0, 1, 2].map((c) => Q[c] - P[c]); let dd = quad(M, o, ...dv), a = dd ? (quad(M, o, ex[0] + dv[0], ex[1] + dv[1], ex[2] + dv[2]) - quad(M, o, ...ex) - dd) / (2 * dd) : 0; ink[i] = a > (BAYER[(i / W & 3) * 4 + (i % W & 3)] + 0.5) / 16 ? 1 : 0; } } } }

function show(sol, ink, file, zoom = 2) { const S = { sol, ink, colour: Search.prototype.colour }, out = Buffer.alloc(W * H * zoom * zoom * 3); for (let y = 0; y < H * zoom; y++) for (let x = 0; x < W * zoom; x++) { const c = HEX[S.colour((y / zoom | 0) * W + (x / zoom | 0))]; for (let k = 0; k < 3; k++) out[(y * W * zoom + x) * 3 + k] = parseInt(c.substr(k * 2, 2), 16); } fs.writeFileSync(file, Buffer.concat([Buffer.from(`P6 ${W * zoom} ${H * zoom} 255\n`), out])); }
const bitmap = (ink) => { const b = Buffer.alloc(W * H / 8); for (let i = 0; i < W * H; i++) if (ink[i]) { const x = i % W, y = i / W | 0; b[(y >> 3) * W + (x & ~7) + (y & 7)] |= 128 >> (x & 7); } return b; };
module.exports = { Search, diff, quad, shape, target, metric, mixtures, pairs, choose, guess, solveDots, show, bitmap, blocks, blackPaper: (v) => { BLACK = v; } };
