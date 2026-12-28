// A simple packer for pictures that are unpacked while the game runs (src/game/unlz.s): whole bytes only, so it is fast.
//   0          end of a part
//   1-$3f      that many plain bytes follow
//   $40-$7f    1-64 bytes as in the part before, at the same place ($800 lower: the character set before this one)
//   $80-$bf    3-66 bytes from a little further back, the next byte says how far (1-255)
//   $c0-$ff    2-65 bytes from the part before, the next byte is added to the place (-128 to 127)
// Every part is packed for itself as cheaply as this format allows (shortest path from its end).
function pack(parts) {
  const out = [];
  parts.forEach((f, k) => {
    const n = f.length, before = k ? parts[k - 1] : [], best = new Array(n + 1).fill(Infinity), step = []; best[n] = 1;
    for (let i = n - 1; i >= 0; i--) {
      const offer = (cost, len, token) => { if (cost + best[i + len] < best[i]) { best[i] = cost + best[i + len]; step[i] = [len, token]; } };
      for (let r = 1; r <= Math.min(63, n - i); r++) offer(1 + r, r, () => [r, ...f.slice(i, i + r)]);
      const run = (list, at) => { let l = 0; while (i + l < n && at + l >= 0 && at + l < list.length && l < 66 && list[at + l] === f[i + l]) l++; return l; };
      for (let d = 1; d <= Math.min(255, i); d++) for (let l = run(f, i - d); l >= 3; l--) offer(2, l, () => [0x80 + l - 3, d]);
      for (let s = -128; s < 128; s++) { const l = Math.min(run(before, i + s), 65);
        for (let m = l; m >= 2; m--) offer(2, m, () => [0xc0 + m - 2, s & 255]); if (!s) for (let m = Math.min(l, 64); m >= 1; m--) offer(1, m, () => [0x40 + m - 1]); } }
    for (let i = 0; i < n; i += step[i][0]) out.push(...step[i][1]()); out.push(0); });
  const back = unpack(out, parts.length); if (JSON.stringify(back) !== JSON.stringify(parts.map((p) => [...p]))) throw new Error('lz.js: does not unpack to the same');
  return out;
}
function unpack(b, count) {
  const parts = []; let p = 0;
  for (let k = 0; k < count; k++) { const o = [], before = parts[k - 1]; let t;
    while ((t = b[p++])) { if (t < 0x40) for (; t; t--) o.push(b[p++]); else if (t < 0x80) for (let l = t - 0x3f; l; l--) o.push(before[o.length]);
      else if (t < 0xc0) { const d = b[p++]; for (let l = t - 0x7d; l; l--) o.push(o[o.length - d]); } else { const s = (b[p++] ^ 128) - 128; for (let l = t - 0xbe; l; l--) o.push(before[o.length + s]); } }
    parts.push(o); }
  return parts;
}
module.exports = { pack, unpack };
