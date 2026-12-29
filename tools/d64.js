// Puts one file into a .d64, on places of our own choice: node tools/d64.js IMAGE NAME FILE TRACK [INTERLEAVE [SKEW]]
//   From TRACK on, each track in the order that src/langload.s computes (INTERLEAVE there, if none is given), without track 18. With SKEW the
//   file is meant to be read in its order: a track begins that many sectors later than INTERLEAVE behind the end of the last one, because
//   the head has to move.
//   TRACK 18: what the directory leaves free there, except for three blocks of it (24 files).
//   node tools/d64.js IMAGE NAME FILE =OTHER    a second name for the end of the file OTHER, which has to be the same as FILE
// Everything else on the disk is written by c1541, before and after this.
const fs = require('fs'), [image, name, file, first, own, skew] = process.argv.slice(2), d = fs.readFileSync(image), data = fs.readFileSync(file), step = +own || +/^INTERLEAVE = (\d+)/m.exec(fs.readFileSync('src/langload.s', 'utf8'))[1];
const DIR = 18, KEEP = [0, 1, 4, 7], per = (t) => (t < 18 ? 21 : t < 25 ? 19 : t < 31 ? 18 : 17), at = (t, s) => { let n = 0; for (let k = 1; k < t; k++) n += per(k); return (n + s) * 256; }, blocks = Math.ceil(data.length / 254);
const bam = (t, s) => [at(DIR, 0) + t * 4, at(DIR, 0) + t * 4 + 1 + (s >> 3), 1 << (s & 7)], free = (t, s) => { const [, b, bit] = bam(t, s); return d[b] & bit; }, take = (t, s) => { const [n, b, bit] = bam(t, s); if (!(d[b] & bit)) throw new Error(`d64.js: ${t}/${s} is not free`); d[b] &= ~bit; d[n]--; };
const find = (want) => { // the place of a name in the directory, or of the first free one
  for (let t = DIR, s = 1; ;) { const o = at(t, s); for (let e = o; e < o + 256; e += 32) if (want ? d[e + 2] && d.toString('latin1', e + 5, e + 21).replace(/\xa0+$/, '') === want.toUpperCase() : !d[e + 2]) return e;
    if (!d[o]) { if (want) throw new Error(`d64.js: there is no ${want}`); const more = KEEP.slice(2).find((k) => free(DIR, k)); if (!more) throw new Error('d64.js: the directory is full'); take(DIR, more); d.set([DIR, more], o); d.fill(0, at(DIR, more), at(DIR, more) + 256); d[at(DIR, more) + 1] = 255; }
    [t, s] = [d[o], d[o + 1]]; } };
let chain = [];
if (first[0] === '=') { // follow the other file to its last blocks
  const e = find(first.slice(1)); for (let t = d[e + 3], s = d[e + 4]; t; ) { chain.push([t, s]); const o = at(t, s); [t, s] = [d[o], d[o + 1]]; }
  chain = chain.slice(-blocks); const got = Buffer.concat(chain.map(([t, s]) => { const o = at(t, s); return d.subarray(o + 2, d[o] ? o + 256 : o + d[o + 1] + 1); })); if (!got.equals(data)) throw new Error(`d64.js: ${first.slice(1)} does not end with ${file}`);
} else {
  const special = +first === DIR; for (let t = +first, s = special ? 2 : 0; chain.length < blocks; t++) { if (t === DIR && !special) t++; if (t > 35 || special && t > DIR) throw new Error(`d64.js: no room for ${name}`);
    const used = new Set(special ? [...Array(per(DIR)).keys()].filter((k) => KEEP.includes(k) || !free(DIR, k)) : []); s %= per(t); while (used.size < per(t) && chain.length < blocks) { while (used.has(s)) s = (s + 1) % per(t); used.add(s); chain.push([t, s]); s = (s + step) % per(t); } s = skew ? s + +skew : 0; }
  chain.forEach(([t, s], k) => { take(t, s); const o = at(t, s), part = data.subarray(k * 254, k * 254 + 254); d.fill(0, o, o + 256); part.copy(d, o + 2); d.set(k < blocks - 1 ? chain[k + 1] : [0, part.length + 1], o); });
}
const e = find(); d[e + 2] = 0x82; d.set(chain[0], e + 3); d.fill(0xa0, e + 5, e + 21); d.write(name.toUpperCase(), e + 5, 'latin1'); d.fill(0, e + 21, e + 32); d.set([blocks & 255, blocks >> 8], e + 30);
fs.writeFileSync(image, d); console.log(`${name}: ${blocks} blocks, ${first[0] === '=' ? 'the end of ' + first.slice(1) : `tracks ${chain[0][0]}-${chain[blocks - 1][0]}`}`);
