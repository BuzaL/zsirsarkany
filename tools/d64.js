// Puts one file onto whole tracks of a .d64: node tools/d64.js IMAGE NAME FILE TRACK [INTERLEAVE]
// From TRACK on, each track in the order that src/langload.s computes (INTERLEAVE there, if none is given). Everything else on the disk is written
// by c1541, before and after this.
const fs = require('fs'), [image, name, file, first, own] = process.argv.slice(2), track = +first, d = fs.readFileSync(image), data = fs.readFileSync(file), step = +own || +/^INTERLEAVE = (\d+)/m.exec(fs.readFileSync('src/langload.s', 'utf8'))[1];
const PER = 21, at = (t, s) => { let n = 0; for (let k = 1; k < t; k++) n += k < 18 ? 21 : k < 25 ? 19 : k < 31 ? 18 : 17; return (n + s) * 256; }, bam = at(18, 0), blocks = Math.ceil(data.length / 254);
const place = (k) => [track + Math.floor(k / PER), k % PER * step % PER]; if (track < 1 || place(blocks - 1)[0] > 17) throw new Error('d64.js: tracks 1 to 17 only');
for (let k = 0; k < blocks; k++) { const [t, s] = place(k), o = at(t, s), part = data.subarray(k * 254, k * 254 + 254), b = bam + t * 4, bit = 1 << (s & 7); if (!(d[b + 1 + (s >> 3)] & bit)) throw new Error(`d64.js: ${t}/${s} is not free`);
  d[b + 1 + (s >> 3)] &= ~bit; d[b]--; d.fill(0, o, o + 256); part.copy(d, o + 2); if (k < blocks - 1) d.set(place(k + 1), o); else d.set([0, part.length + 1], o); }
let t = 18, s = 1; for (;;) { const o = at(t, s); let e = 0; while (e < 256 && d[o + e + 2]) e += 32; if (e < 256) { d[o + e + 2] = 0x82; d.set(place(0), o + e + 3); d.fill(0xa0, o + e + 5, o + e + 21); d.write(name.toUpperCase(), o + e + 5, 'latin1'); d.fill(0, o + e + 21, o + e + 32); d.set([blocks & 255, blocks >> 8], o + e + 30); break; } if (!d[o]) throw new Error('d64.js: the first directory block is full'); [t, s] = [d[o], d[o + 1]]; }
fs.writeFileSync(image, d); console.log(`${name}: ${blocks} blocks on tracks ${track}-${place(blocks - 1)[0]}`);
