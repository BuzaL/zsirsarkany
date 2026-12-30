#!/usr/bin/env node
// The converter of the big picture of ending A3: hires FLI with a layer of sprites behind it.
//
//   node flipic.js OUTDIR calm.pam full.pam ajar.pam burp.pam blink.pam belly-0.pam ... belly-5.pam
//
// The mode (src/picture.s shows it): 320 x 168 single dots, the first 24 are lost to the FLI bug and stay black.
//   - a field of 8 x 2 dots has two free colours (hires bitmap, a new video matrix in every second line);
//   - behind it lie five sprites, twice as wide and high: they give a third colour, one for every 48 x 2 dots,
//     which any 2 x 2 dots may show instead of the field's second colour.
// full, ajar, burp and blink differ from calm.pam only in his head, and only that is solved again; belly-N.pam are the pictures of
// the turning hole: colours and sprites are common to all of them, only the dots of the bitmap change.
// How the dots are found: see dots.js.
'use strict';
const fs = require('fs'), { turn } = require('./turn.js'), { squeeze } = require('./squeeze.js'), { crunch } = require('../../../tools/pack.js'), { Search, diff, quad, shape, target, metric, mixtures, pairs, choose, guess, solveDots, show, bitmap, blocks: blocksOf } = require('./dots.js');
const W = 320, H = 168, CW = 40, CH = 84, FIRST = 3, SEGS = 5;
shape({ w: W, h: H, fh: 2, first: FIRST, segs: SEGS });
const HEAD = { left: 15, right: 27, top: 0, bottom: 9 }, FEATHER = 12; // the characters that his other faces may change
const [out, calmFile, fullFile, ajarFile, burpFile, blinkFile, ...belly] = process.argv.slice(2), all = Array.from({ length: CW * CH }, (_, f) => f).filter((f) => f % CW >= FIRST), T = target(calmFile), Tn = belly.map(target);
// where the picture is calm between the turning ones and the first, it stays the same to the last bit
const M = metric(T), differs = (X, Y, f, eps) => { let e = 0; for (let y = 0; y < 2; y++) for (let x = 0; x < 24; x++) { const o = ((f / CW | 0) * 2 + y) * W * 3 + (f % CW) * 24 + x; e = Math.max(e, Math.abs(X[o] - Y[o])); } return e > eps; };
const cellOf = (f) => (f / CW >> 2) * CW + f % CW, turning = new Uint8Array(840), noSprite = new Uint8Array(CW * CH), N = pairs.length; // (whole characters turn)
for (const f of all) if (Tn.some((X) => differs(T, X, f, 0.02))) turning[cellOf(f)] = 1; for (const f of all) noSprite[f] = turning[cellOf(f)];
const sol = { A: new Uint8Array(CW * CH), B: new Uint8Array(CW * CH), S: new Uint8Array(CH * SEGS), P: new Uint8Array(160 * CH) }, ink = new Uint8Array(W * H), C = mixtures(T, M, all), moving = all.filter((f) => noSprite[f]);
for (const X of Tn) { const c = mixtures(X, metric(X), moving); for (const f of moving) for (const b of blocksOf(f)) for (let k = b * N; k < (b + 1) * N; k++) C[k] += c[k]; } // the turning part: the mean cost over its pictures
for (const f of moving) for (const b of blocksOf(f)) for (let k = b * N; k < (b + 1) * N; k++) C[k] /= Tn.length + 1;
// (the colours of a pair of lines cost next to nothing if they are those of the pair above it in the same row of characters)
const SAME = 0.012, above = (f, a, b) => ((f / CW & 3) && sol.A[f - CW] === a && sol.B[f - CW] === b ? 0 : SAME);
choose(C, all, sol, noSprite, null, above); guess(T, M, C, sol, ink, all, noSprite, true); solveDots(T, M, sol, ink, all, true, noSprite, 12); show(sol, ink, out + '/calm.ppm');
let before = ink; const inks = [ink, ...Tn.slice(1).map((X) => { const k = before = Uint8Array.from(before); solveDots(X, metric(X), sol, k, moving, false, noSprite, 8); return k; })]; // (the first is the calm picture)
// ... and made cheap to pack: see turn.js
const PRICE = 0.03, searches = inks.map((k, n) => { const X = n ? Tn[n] : T; return new Search(X, metric(X), sol, k); }), turningCells = [...turning.keys()].filter((c) => turning[c]); searches.diff = diff;
turn(searches, inks, turningCells, { W, price: PRICE, passes: 8 });
{ const S = searches[0], dot = (i) => (i / 320 | 0) * 8 * W + (i % 320 >> 3) * 8 + (i & 7) * W, bytes = () => bitmap(ink), change = (i, v) => { const o = dot(i), l = []; let sum = 0; for (let x = 0; x < 8; x++) { const to = v >> (7 - x) & 1; if (ink[o + x] !== to) { const a = S.colour(o + x); ink[o + x] = to; const b = S.colour(o + x); if (a !== b) l.push(diff(o + x, a, b)); } } if (l.length) { sum = S.delta(l); S.delta(l, true); } return sum; };
  squeeze(bytes, change, { price: 0.003, passes: 14, locked: (i) => turning[i >> 3] || (i % 320 >> 3) < FIRST, crunch }); } inks.forEach((k, n) => show(sol, k, `${out}/belly-${n}.ppm`)); show(sol, ink, out + '/calm.ppm');

// ---- his other faces: one step after the other, calm -> full (he holds it back) -> burp -> ajar (half open); blink is calm with the eyes shut. Each face is made
// from the one before it: whatever may stay as it is stays, for only the differences are stored (assets.js) and only they take time in the film.
const KEEP = 0.03;        // price of a byte that is different
function face(file, name, base) {
  const X = target(file), low = (HEAD.bottom + 1) * 8; for (let y = 0; y < H; y++) { const f = Math.min(1, Math.max(0, (low - 2 - y) / FEATHER)); for (let x = 0; x < W * 3; x++) if (x < HEAD.left * 24 || x >= (HEAD.right + 1) * 24) X[y * W * 3 + x] = T[y * W * 3 + x]; else X[y * W * 3 + x] = f * X[y * W * 3 + x] + (1 - f) * T[y * W * 3 + x]; }
  const changed = all.filter((f) => differs(base.X, X, f, 0.008)), s = { A: Uint8Array.from(base.s.A), B: Uint8Array.from(base.s.B), S: Uint8Array.from(base.s.S), P: Uint8Array.from(base.s.P) }, k = Uint8Array.from(base.k), m = metric(X), is = new Uint8Array(CW * CH); for (const f of changed) { is[f] = 1; const x = f % CW, y = f / CW >> 2; if (x < HEAD.left || x > HEAD.right || y > HEAD.bottom ) throw new Error(`${name}: field ${x}, ${y} is outside of the head`); }
  const c = mixtures(X, m, changed); choose(c, changed, s, noSprite, (key) => { const cy = key / SEGS | 0, g = key % SEGS; for (let i = 0; i < 6; i++) if (!is[cy * CW + FIRST + g * 6 + i]) return true; return false; }, (f, a, b) => (base.s.A[f] === a && base.s.B[f] === b ? 0 : KEEP * 2));
  guess(X, m, c, s, k, changed, noSprite, true); let S = solveDots(X, m, s, k, changed, true, noSprite, 12);
  // back to what the byte was, where nobody sees the difference; the dots round it then make up for it
  const bytes = []; for (const f of changed) for (let y = 0; y < 2; y++) bytes.push([f, ((f / CW | 0) * 2 + y) * W + f % CW * 8]);
  const PASSES = 6; for (let pass = 0; pass < PASSES; pass++) for (const [f, o] of bytes) { const price = KEEP * Math.min(1, (pass + 1) / 4); const now = [], old = []; for (let x = 0; x < 8; x++) { now.push(k[o + x]); old.push(base.k[o + x]); } const same = now.every((v, x) => v === old[x]);
      const to = (v) => { const l = []; for (let x = 0; x < 8; x++) if (v[x] !== k[o + x]) { const a = S.colour(o + x); k[o + x] ^= 1; const b = S.colour(o + x); k[o + x] ^= 1; if (a !== b) l.push(diff(o + x, a, b)); } return l; };
      let best = [-1e-9, null, null]; const tries = same ? [] : [old]; for (let x = 0; x < 8; x++) { const v = now.slice(); v[x] ^= 1; tries.push(v); }
      for (const v of tries) { const l = to(v), d = (l.length ? S.delta(l) : 0) + price * ((v.every((q, x) => q === old[x]) ? 0 : 1) - (same ? 0 : 1)); if (d < best[0]) best = [d, v, l]; }
      if (best[1]) { if (best[2].length) S.delta(best[2], true); best[1].forEach((v, x) => { k[o + x] = v; }); } }
  show(s, k, `${out}/${name}.ppm`); return { s, k, X, rows: [Math.min(...changed.map((f) => f / CW >> 2)), Math.max(...changed.map((f) => f / CW >> 2))], n: changed.length }; }
const calm = { s: sol, k: ink, X: T }, full = face(fullFile, 'full', calm), burp = face(burpFile, 'burp', full), faces = [calm, full, burp, face(ajarFile, 'ajar', burp), face(blinkFile, 'blink', calm)];

// ---- files. calm.bin: bitmap (6720), colours (4 x 840: ink * 16 + paper), sprites (20 x 64, rows of five), sprite colours (84 x 5)
const colours = (s) => { const col = Buffer.alloc(3360); for (let f = 0; f < CW * CH; f++) if (f % CW >= FIRST) col[(f / CW & 3) * 840 + (f / CW >> 2) * CW + f % CW] = s.A[f] << 4 | s.B[f]; return col; };
const sprites = (s) => { const spr = Buffer.alloc(1280); for (let cy = 0; cy < CH; cy++) for (let x = 0; x < 120; x++) if (s.P[cy * 160 + FIRST * 4 + x]) spr[((cy / 21 | 0) * SEGS + (x / 24 | 0)) * 64 + cy % 21 * 3 + (x % 24 >> 3)] |= 128 >> (x & 7); return spr; };
fs.writeFileSync(out + '/calm.bin', Buffer.concat([bitmap(ink), colours(sol), sprites(sol), Buffer.from(sol.S)]));
// belly.bin: the turning characters, picture by picture; turning.json: which ones they are
fs.writeFileSync(out + '/belly.bin', Buffer.concat(inks.map((k) => { const b = bitmap(k), o = []; turning.forEach((t, c) => { if (t) o.push(b.subarray(c * 8, c * 8 + 8)); }); return Buffer.concat(o); }))); fs.writeFileSync(out + '/turning.json', JSON.stringify([...turning.keys()].filter((c) => turning[c])));
// heads.json: his five faces, all bytes of the picture as they should be then
fs.writeFileSync(out + '/heads.json', JSON.stringify({ ...HEAD, faces: faces.map((f) => ({ rows: f.rows, bitmap: [...bitmap(f.k)], colours: [...colours(f.s)], sprites: [...sprites(f.s)], S: [...f.s.S] })) }));
console.log(`turning characters: ${turning.reduce((a, b) => a + b)}; ${faces.slice(1).map((f) => `${f.n} fields change, characters ${f.rows.join(' to ')}`).join('; ')}`);
