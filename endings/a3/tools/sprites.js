// Cuts rendered pictures (PAM with alpha) into C64 sprites: multicolour ones and, if wanted, a layer of
// single-dot sprites in front of them. Every sprite gets the own colour that fits it best.
'use strict';
const fs = require('fs');
const HEX = ['000000', 'ffffff', '96282e', '5bd6ce', '9f2dad', '41b936', '2724c4', 'eff347', '9f4815', '5e3500', 'da5f66', '474747', '787878', '91ff84', '6864ff', 'aeaeae'];
const lin = (v) => (v /= 255) <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4;
const lab = ([r, g, b]) => { const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b), m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b), s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b); return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.3 * (1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s), 1.3 * (0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s)]; };
const LAB = HEX.map((h) => lab([0, 2, 4].map((i) => lin(parseInt(h.substr(i, 2), 16)))));
const LINV = Float64Array.from({ length: 256 }, (_, i) => lin(i));
function pam(file) { const b = fs.readFileSync(file), at = b.indexOf('ENDHDR\n') + 7, k = Object.fromEntries(b.subarray(0, at).toString('latin1').split('\n').map((l) => l.split(' '))); return { w: +k.WIDTH, h: +k.HEIGHT, d: b.subarray(at) }; }
// picture averaged to w x h single dots: { lab, cover }
function shrink(file, w, h) { const p = pam(file), n = p.w / w, T = new Float64Array(w * h * 3), cover = new Float64Array(w * h); if (p.h !== h * n) throw new Error(file + ': wrong shape');
  for (let y = 0; y < p.h; y++) for (let x = 0; x < p.w; x++) { const i = (y / n | 0) * w + (x / n | 0), a = (y * p.w + x) * 4; cover[i] += p.d[a + 3] / 255 / (n * n); for (let c = 0; c < 3; c++) T[i * 3 + c] += LINV[p.d[a + c]] / (n * n); }
  return { w, h, cover, rgb: T }; }
const dist = (a, b) => (a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2;
// opts: across, down, shared: [colour of %01, colour of %11], own: colours to choose from, front: colours of the layer in front (or none)
// result: { sprites: [{ data, colour }], front: [{ data, colour }] }, row by row; empty sprites are null
function cut(file, { across, down, shared, own, front, dither = 0 }) {
  const w = across * 24, h = down * 21, s = shrink(file, w, h), L = []; for (let i = 0; i < w * h; i++) { const f = 1 / Math.max(s.cover[i], 0.01); L.push(lab([0, 1, 2].map((c) => s.rgb[i * 3 + c] * f))); }
  const out = { sprites: [], front: [], costs: [], see: Array.from({ length: h }, () => new Int8Array(w).fill(-1)) };
  for (let j = 0; j < down; j++) for (let i = 0; i < across; i++) { let best = null;
    for (const o of own) for (const fr of front || [-1]) { const base = [-1, shared[0], o, shared[1]], data = new Uint8Array(63), over = new Uint8Array(63), see = [], costs = []; let sum = 0, any = 0, anyFront = 0;
      for (let y = 0; y < 21; y++) for (let x = 0; x < 24; x += 2) { const at = (j * 21 + y) * w + i * 24 + x, inside = [s.cover[at] >= 0.5, s.cover[at + 1] >= 0.5], n = inside[0] + inside[1]; if (!n) { see.push(-1, -1); costs.push(null); continue; } const C = []; costs.push(C);
          let m = Infinity, mv = 0, mf = 0; const bump = dither * (((x >> 1) + y & 1) - 0.5);
          for (let v = 0; v < 4; v++) { if (!front && v === 0) continue; if (v === 0 && n === 1 && false) continue; for (let f = 0; f < (fr >= 0 ? 4 : 1); f++) { let c = 0; for (let k = 0; k < 2; k++) { const col = f >> (1 - k) & 1 ? fr : base[v]; if (!inside[k]) { c += col === -1 ? 0 : col === 0 ? 0.004 : 0.05; continue; } if (col === -1) { c += dist(L[at + k], LAB[0]) + 0.03; continue; } const t = L[at + k]; c += dist([t[0] + bump, t[1], t[2]], LAB[col]); } c += f ? 0.0004 : 0; C[v * 4 + f] = c; if (c < m) { m = c; mv = v; mf = f; } } }
          if (!front && n === 1 && !inside[0] && false) mv = 0; sum += m; any |= mv; anyFront |= mf; data[y * 3 + (x >> 3)] |= mv << (6 - (x & 6)); over[y * 3 + (x >> 3)] |= mf << (6 - (x & 6)); for (let k = 0; k < 2; k++) see.push(mf >> (1 - k) & 1 ? fr : base[mv]); }
      if (!best || sum < best.sum) best = { sum, data: any ? data : null, over: anyFront ? over : null, o, fr, see, costs }; }
    out.sprites.push(best.data && { data: best.data, colour: best.o }); out.costs.push(best.costs); out.front.push(best.over && { data: best.over, colour: best.fr }); best.see.forEach((c, n) => { out.see[j * 21 + (n / 24 | 0)][i * 24 + n % 24] = c; }); }
  return out; }
function sheet(list, file, zoom, back = [70, 40, 90]) { const w = Math.max(...list.map((l) => l.reduce((a, s) => a + s[0].length + 4, 0))), hs = list.map((l) => Math.max(...l.map((s) => s.length)) + 4), h = hs.reduce((a, b) => a + b), px = Buffer.alloc(w * h * 3); for (let i = 0; i < w * h; i++) back.forEach((v, k) => { px[i * 3 + k] = v; }); let y0 = 0;
  list.forEach((l, n) => { let x0 = 0; for (const s of l) { s.forEach((r, y) => r.forEach((c, x) => { if (c >= 0) for (let k = 0; k < 3; k++) px[((y0 + y) * w + x0 + x) * 3 + k] = parseInt(HEX[c].substr(k * 2, 2), 16); })); x0 += s[0].length + 4; } y0 += hs[n]; });
  const o = Buffer.alloc(w * h * zoom * zoom * 3); for (let y = 0; y < h * zoom; y++) for (let x = 0; x < w * zoom; x++) for (let k = 0; k < 3; k++) o[(y * w * zoom + x) * 3 + k] = px[((y / zoom | 0) * w + (x / zoom | 0)) * 3 + k]; fs.writeFileSync(file, Buffer.concat([Buffer.from(`P6 ${w * zoom} ${h * zoom} 255\n`), o])); }
module.exports = { cut, sheet, HEX };
