// The pictures of something that turns, made cheap to pack without looking worse than the eye notices: used by hole.js and flipic.js.
//
// Pictures that are dotted one by one differ in more than half of their bytes, although only the light moves a little: the packer
// finds nothing in them. Here every byte (8 dots) is tried again with what it is in the pictures before and behind it, with
// single dots the other way round, and with what stands above it; it is taken if
//     the error of the blurred picture (dots.js, all pictures together)  +  price * bits for the packer
// becomes smaller. So a byte only changes where the light really does.
//   turn(searches, inks, cells, { price, passes })    searches: one Search of dots.js for each picture; cells: numbers of the
//                                                     characters, in the order in which they are packed; W dots across
'use strict';
function turn(S, inks, cells, { W, price, passes = 6, log }) {
  const K = S.length, N = cells.length * 8, dotOf = (i) => { const c = cells[i >> 3]; return ((c / (W / 8) | 0) * 8 + (i & 7)) * W + c % (W / 8) * 8; };
  const at = Array.from({ length: N }, (_, i) => dotOf(i)), B = inks.map((ink) => Uint8Array.from(at, (o) => { let v = 0; for (let x = 0; x < 8; x++) v = v * 2 + ink[o + x]; return v; }));
  const LIT = 8, EDGE = 3.2, UP = 7;      // bits, more or less as tools/pack.js spends them: a new byte, going over from "as before" to new ones or back, a byte like the one above it
  const same = (k, i, v, w) => (k ? v === w : false);
  // bits of byte i in picture k and of what stands behind it, if the bytes are as get(k, i) says
  const cost = (k, i, get) => { const kind = (j) => { if (j < 0 || j >= N) return 1; const v = get(k, j); return k && v === get(k - 1, j) ? 0 : j & 7 && v === get(k, j - 1) ? 2 : 1; }; let c = 0; const a = [kind(i - 1), kind(i), kind(i + 1)]; c += a[1] === 0 ? 0.15 : a[1] === 1 ? LIT : UP; c += (a[0] !== a[1]) * EDGE + (a[1] !== a[2]) * EDGE; if (a[2] === 2) c += UP; if (a[2] === 1) c += LIT; return c; };
  const list = (k, i, from, to) => { const s = S[k], o = at[i], l = []; for (let x = 0; x < 8; x++) { const m = 128 >> x; if ((from ^ to) & m) { const now = s.colour(o + x); s.ink[o + x] ^= 1; const other = s.colour(o + x); s.ink[o + x] ^= 1; if (now !== other) l.push(S.diff(o + x, now, other)); } } return l; };
  for (let pass = 0; pass < passes; pass++) { let changed = 0; const p = price * Math.min(1, (pass + 1) / Math.max(1, passes - 3));
    for (let i = 0; i < N; i++) for (let k = 0; k < K; k++) { const cur = B[k][i]; let a = k, b = k; while (a > 0 && B[a - 1][i] === cur) a--; while (b < K - 1 && B[b + 1][i] === cur) b++;
        const spans = [[k, k]]; if (a === k && b > k) spans.push([a, b]); const cands = new Set(); if (k) cands.add(B[k - 1][i]); if (k < K - 1) cands.add(B[k + 1][i]); if (b < K - 1) cands.add(B[b + 1][i]); if (i & 7) cands.add(B[k][i - 1]); for (let x = 0; x < 8; x++) cands.add(cur ^ 128 >> x); cands.delete(cur);
        let best = [-1e-9, 0, null];
        for (const [f, t] of spans) for (const v of cands) { let d = 0; const get = (q, j) => (q >= f && q <= t && j === i ? v : B[q][j]), was = (q, j) => B[q][j];
            for (let q = f; q <= Math.min(K - 1, t + 1); q++) d += p * (cost(q, i, get) - cost(q, i, was)); if (d > 40 * p) continue;
            for (let q = f; q <= t; q++) { const l = list(q, i, cur, v); if (l.length) d += S[q].delta(l); } if (d < best[0]) best = [d, v, [f, t]]; }
        if (best[2]) { const [f, t] = best[2]; for (let q = f; q <= t; q++) { const l = list(q, i, cur, best[1]); if (l.length) S[q].delta(l, true); for (let x = 0; x < 8; x++) S[q].ink[at[i] + x] = best[1] >> (7 - x) & 1; B[q][i] = best[1]; } changed++; } }
    if (log) log(pass, changed, B); if (!changed) break; }
  return B; }
module.exports = { turn };
