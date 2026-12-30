// Makes a dotted picture cheaper to pack: where the packer has to spell out some bytes behind (or in front of) a repetition, the
// repetition is allowed to go on, if nobody sees the difference: the error of the blurred picture (dots.js) must not grow by more
// than the price of the bits that are saved. (The idea is that of tools/lossy, here on the packer's real decisions.)
//   squeeze(get, change, { price, passes, locked, crunch })
//     get(): all bytes as they are; change(i, byte, apply): what the error does if byte i becomes that one; locked(i): byte i must stay
'use strict';
function squeeze(get, change, { price, passes, locked, crunch, log }) {
  for (let pass = 0; pass < passes; pass++) {
    const d = Buffer.from(get()), plan = crunch(d), t = plan.tokens, copied = new Uint8Array(d.length); let changed = 0;
    for (const k of t) if (k.type !== 'literals') for (let i = k.pos; i < k.pos + k.size; i++) copied[i - k.offset]++; // who stands model for others stays as he is
    if (log) log(pass, Math.ceil(plan.bits / 8));
    const run = (from, step, most, offset) => { let sum = 0, best = [0, 0]; const undo = []; for (let m = 1; m <= most; m++) { const i = from + step * (m - 1); if (i - offset < 0 || locked(i) || copied[i] && d[i] !== d[i - offset]) break; const v = d[i - offset]; if (v !== d[i]) { sum += change(i, v, true); undo.push([i, d[i]]); d[i] = v; } const gain = price * (8 * m + (m === most ? 5 : 0)) - sum; if (gain > best[1]) best = [m, gain, undo.length]; }
      while (undo.length > (best[2] || 0)) { const [i, v] = undo.pop(); change(i, v, true); d[i] = v; } changed += undo.length; return best[0]; };
    for (let n = 0; n < t.length; n++) { const k = t[n]; if (k.type !== 'literals') continue; const a = t[n - 1], b = t[n + 1]; let used = 0; if (a && a.type !== 'literals') used = run(k.pos, 1, k.size, a.offset); if (b && b.type !== 'literals' && used < k.size) run(k.pos + k.size - 1, -1, k.size - used, b.offset); }
    if (!changed) break; } }
module.exports = { squeeze };
