#!/usr/bin/env node
// The black hole that is eaten in ending A3: hires fields of 8 x 8 dots, two colours each, eight pictures of its turning.
//   node hole.js OUTDIR WIDTH HEIGHT hole-0.pam ... hole-7.pam
// Colours are common to all pictures. Writes hole.bin: which fields are used (one byte each, 0 or 1), their colours, their dots
// picture by picture.
'use strict';
const fs = require('fs'), { turn } = require('./turn.js'), { Search, diff, shape, target, metric, mixtures, pairs, choose, guess, solveDots, show, bitmap } = require('./dots.js');
const [out, w, h, ...files] = process.argv.slice(2), W = +w, H = +h, n = W * H / 64; shape({ w: W, h: H, fh: 8, coarse: 0.06 });
const all = Array.from({ length: n }, (_, f) => f), T = files.map(target), none = new Uint8Array(n), sol = { A: new Uint8Array(n), B: new Uint8Array(n), S: [], P: new Uint8Array(W * H / 4) }; let C;
for (const X of T) { const c = mixtures(X, metric(X), all); if (!C) C = c; else for (let i = 0; i < c.length; i++) C[i] += c[i]; }
for (let i = 0; i < C.length; i++) C[i] /= T.length; choose(C, all, sol, none);
for (const f of all) if (sol.A[f] === 0 || (sol.B[f] !== 0 && [9, 11].includes(sol.A[f]))) { const a = sol.A[f]; sol.A[f] = sol.B[f]; sol.B[f] = a; } // black is the paper
let before; // (every picture grows out of the one before)
const inks = T.map((X, k) => { const ink = before ? Uint8Array.from(before) : new Uint8Array(W * H), m = metric(X); if (!before) guess(X, m, C, sol, ink, all, none, false); before = ink; solveDots(X, m, sol, ink, all, false, none, 8); return ink; });
const used = all.filter((f) => inks.some((k) => bitmap(k).subarray(f * 8, f * 8 + 8).some((v) => v)) || sol.B[f]);
// ... and is made cheap to pack: 5041 -> about 2100 bytes (turn.js)
const searches = T.map((X, k) => new Search(X, metric(X), sol, inks[k])); searches.diff = diff; turn(searches, inks, used, { W, price: 0.055, passes: 9 });
const maps = inks.map((ink, k) => { show(sol, ink, `${out}/hole-${k}.ppm`, 3); return bitmap(ink); });
fs.writeFileSync(out + '/hole.bin', Buffer.concat([Buffer.from(all.map((f) => +used.includes(f))), Buffer.from(all.map((f) => sol.A[f] << 4 | sol.B[f])), ...maps.map((b) => Buffer.concat(used.map((f) => b.subarray(f * 8, f * 8 + 8))))]));
console.log(`hole: ${used.length} of ${n} fields, ${files.length} pictures`);
