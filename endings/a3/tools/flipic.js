#!/usr/bin/env node
// The converter of the big picture of ending A3: hires FLI with a layer of sprites behind it.
//
//   node flipic.js OUTDIR calm.pam burp.pam blink.pam belly-0.pam ... belly-7.pam
//
// The mode (src/picture.s shows it): 320 x 168 single dots, the first 24 are lost to the FLI bug and stay black.
//   - a field of 8 x 2 dots has two free colours (hires bitmap, a new video matrix in every second line);
//   - behind it lie five sprites, twice as wide and high: they give a third colour, one for every 48 x 2 dots,
//     which any 2 x 2 dots may show instead of the field's second colour.
// burp.pam and blink.pam differ from calm.pam only in his head, and only that is solved again; belly-N.pam are the pictures of
// the turning hole: colours and sprites are common to all of them, only the dots of the bitmap change.
// How the dots are found: see dots.js.
'use strict';
const fs = require('fs'), { shape, target, metric, mixtures, pairs, choose, guess, solveDots, show, bitmap, blocks: blocksOf } = require('./dots.js');
const W = 320, H = 168, CW = 40, CH = 84, FIRST = 3, SEGS = 5;
shape({ w: W, h: H, fh: 2, first: FIRST, segs: SEGS });
const HEAD = { left: 15, right: 27, top: 0, bottom: 9 }, FEATHER = 12; // the characters that his other faces may change
const [out, calmFile, burpFile, blinkFile, ...belly] = process.argv.slice(2), all = Array.from({ length: CW * CH }, (_, f) => f).filter((f) => f % CW >= FIRST), T = target(calmFile), Tn = belly.map(target);
// where the picture is calm between the turning ones and the first, it stays the same to the last bit
const M = metric(T), differs = (X, Y, f, eps) => { let e = 0; for (let y = 0; y < 2; y++) for (let x = 0; x < 24; x++) { const o = ((f / CW | 0) * 2 + y) * W * 3 + (f % CW) * 24 + x; e = Math.max(e, Math.abs(X[o] - Y[o])); } return e > eps; };
const cellOf = (f) => (f / CW >> 2) * CW + f % CW, turning = new Uint8Array(840), noSprite = new Uint8Array(CW * CH), N = pairs.length; // (whole characters turn)
for (const f of all) if (Tn.some((X) => differs(T, X, f, 0.02))) turning[cellOf(f)] = 1; for (const f of all) noSprite[f] = turning[cellOf(f)];
const sol = { A: new Uint8Array(CW * CH), B: new Uint8Array(CW * CH), S: new Uint8Array(CH * SEGS), P: new Uint8Array(160 * CH) }, ink = new Uint8Array(W * H), C = mixtures(T, M, all), moving = all.filter((f) => noSprite[f]);
for (const X of Tn) { const c = mixtures(X, metric(X), moving); for (const f of moving) for (const b of blocksOf(f)) for (let k = b * N; k < (b + 1) * N; k++) C[k] += c[k]; } // the turning part: the mean cost over its pictures
for (const f of moving) for (const b of blocksOf(f)) for (let k = b * N; k < (b + 1) * N; k++) C[k] /= Tn.length + 1;
choose(C, all, sol, noSprite); guess(T, M, C, sol, ink, all, noSprite, true); solveDots(T, M, sol, ink, all, true, noSprite, 12); show(sol, ink, out + '/calm.ppm');
let before = ink; const inks = Tn.map((X, n) => { const k = before = Uint8Array.from(before), m = metric(X); solveDots(X, m, sol, k, moving, false, noSprite, 8); show(sol, k, `${out}/belly-${n}.ppm`); return k; });

// ---- his other faces
function face(file, name) {
  const X = target(file), low = (HEAD.bottom + 1) * 8; for (let y = 0; y < H; y++) { const f = Math.min(1, Math.max(0, (low - 2 - y) / FEATHER)); for (let x = 0; x < W * 3; x++) if (x < HEAD.left * 24 || x >= (HEAD.right + 1) * 24) X[y * W * 3 + x] = T[y * W * 3 + x]; else X[y * W * 3 + x] = f * X[y * W * 3 + x] + (1 - f) * T[y * W * 3 + x]; }
  const changed = all.filter((f) => differs(T, X, f, 0.004)), s = { A: Uint8Array.from(sol.A), B: Uint8Array.from(sol.B), S: Uint8Array.from(sol.S), P: Uint8Array.from(sol.P) }, k = Uint8Array.from(ink), m = metric(X), is = new Uint8Array(CW * CH); for (const f of changed) { is[f] = 1; const x = f % CW, y = f / CW >> 2; if (x < HEAD.left || x > HEAD.right || y > HEAD.bottom ) throw new Error(`${name}: field ${x}, ${y} is outside of the head`); }
  const c = mixtures(X, m, changed); choose(c, changed, s, noSprite, (key) => { const cy = key / SEGS | 0, g = key % SEGS; for (let i = 0; i < 6; i++) if (!is[cy * CW + FIRST + g * 6 + i]) return true; return false; });
  guess(X, m, c, s, k, changed, noSprite, true); solveDots(X, m, s, k, changed, true, noSprite, 12); show(s, k, `${out}/${name}.ppm`); return { s, k, rows: [Math.min(...changed.map((f) => f / CW >> 2)), Math.max(...changed.map((f) => f / CW >> 2))], n: changed.length }; }
const faces = [{ s: sol, k: ink }, face(burpFile, 'burp'), face(blinkFile, 'blink')];

// ---- files. calm.bin: bitmap (6720), colours (4 x 840: ink * 16 + paper), sprites (20 x 64, rows of five), sprite colours (84 x 5)
const colours = (s) => { const col = Buffer.alloc(3360); for (let f = 0; f < CW * CH; f++) if (f % CW >= FIRST) col[(f / CW & 3) * 840 + (f / CW >> 2) * CW + f % CW] = s.A[f] << 4 | s.B[f]; return col; };
const sprites = (s) => { const spr = Buffer.alloc(1280); for (let cy = 0; cy < CH; cy++) for (let x = 0; x < 120; x++) if (s.P[cy * 160 + FIRST * 4 + x]) spr[((cy / 21 | 0) * SEGS + (x / 24 | 0)) * 64 + cy % 21 * 3 + (x % 24 >> 3)] |= 128 >> (x & 7); return spr; };
fs.writeFileSync(out + '/calm.bin', Buffer.concat([bitmap(ink), colours(sol), sprites(sol), Buffer.from(sol.S)]));
// belly.bin: the turning characters, picture by picture; turning.json: which ones they are
fs.writeFileSync(out + '/belly.bin', Buffer.concat(inks.map((k) => { const b = bitmap(k), o = []; turning.forEach((t, c) => { if (t) o.push(b.subarray(c * 8, c * 8 + 8)); }); return Buffer.concat(o); }))); fs.writeFileSync(out + '/turning.json', JSON.stringify([...turning.keys()].filter((c) => turning[c])));
// heads.json: his three faces, all bytes of the picture as they should be then
fs.writeFileSync(out + '/heads.json', JSON.stringify({ ...HEAD, faces: faces.map((f) => ({ rows: f.rows, bitmap: [...bitmap(f.k)], colours: [...colours(f.s)], sprites: [...sprites(f.s)], S: [...f.s.S] })) }));
console.log(`turning characters: ${turning.reduce((a, b) => a + b)}; ${faces.slice(1).map((f) => `${f.n} fields change, characters ${f.rows.join(' to ')}`).join('; ')}`);
