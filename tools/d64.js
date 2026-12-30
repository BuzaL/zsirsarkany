// Puts one file into a .d64, on places of our own choice: node tools/d64.js IMAGE NAME FILE TRACK [INTERLEAVE [SKEW]]
//   From TRACK on, each track with INTERLEAVE sectors from one block to the next (10, if none is given), without track 18. With SKEW the
//   file is meant to be read in its order: a track begins that many sectors later than INTERLEAVE behind the end of the last one, because
//   the head has to move. "round" in its place: go round what is there already (without it that is an error).
//   INTERLEAVE = "pace": FILE's twin with the ending .pace (tools/pace.js) says how long the film loader is busy with each block; every block
//   comes to the first free place that passes the head when the loader is ready to ask for it. Milliseconds, at 300 turns a minute.
//   Beyond track 35 the image gets 40 tracks (196608 bytes). Commodore's DOS does not know them, so they are in no table of free blocks; our
//   loaders do not mind. Who copies only 35 tracks loses what is there and nothing else.
//   Beyond track 40, up to 44: only for the browser version, whose LOAD does not care; no drive and not VICE.
//   TRACK 18: what the directory leaves free there, except for four blocks of it (32 files); what does not fit goes on in the tracks beside it.
//   node tools/d64.js IMAGE NAME FILE =OTHER    a second name for the end of the file OTHER, which has to be the same as FILE
//   node tools/d64.js IMAGE --order NAME NAME ...    these files are listed in this order; a name that is not there does not matter. The blocks stay
// All files become SEQ (src/filetype.inc), but "NAME,p" a program. Everything else on the disk is written by c1541, before and after this.
const fs = require('fs');
if (process.argv[3] === '--order') {
  const [, , file, , ...want] = process.argv, d = fs.readFileSync(file), at = (s) => (17 * 21 + s) * 256, places = []; for (let t = 18, s = 1; t;) { for (let e = 0; e < 256; e += 32) places.push(at(s) + e); [t, s] = [d[at(s)], d[at(s) + 1]]; }
  const all = places.map((e) => Buffer.from(d.subarray(e + 2, e + 32))).filter((b) => b[0]), name = (b) => b.toString('latin1', 3, 19).replace(/\xa0+$/, ''), rank = (b) => want.map((w) => w.toUpperCase()).indexOf(name(b)); const lost = all.filter((b) => rank(b) < 0).map(name);
  if (lost.length) throw new Error('d64.js --order: where does this one belong? ' + lost); all.sort((a, b) => rank(a) - rank(b)); places.forEach((e, i) => { d.fill(0, e + 2, e + 32); if (all[i]) all[i].copy(d, e + 2); }); fs.writeFileSync(file, d); return;
}
const [image, called, file, first, own, skew] = process.argv.slice(2), [name, kind] = called.split(','), data = fs.readFileSync(file), LAST = 40, step = +own || 10;
let d = fs.readFileSync(image); const DIR = 18, KEEP = [0, 1, 4, 7, 10], per = (t) => (t < 18 ? 21 : t < 25 ? 19 : t < 31 ? 18 : 17), at = (t, s) => { let n = 0; for (let k = 1; k < t; k++) n += per(k); return (n + s) * 256; }, blocks = Math.ceil(data.length / 254);
const bam = (t, s) => [at(DIR, 0) + t * 4, at(DIR, 0) + t * 4 + 1 + (s >> 3), 1 << (s & 7)], free = (t, s) => { if (t > 35) return !d[at(t, s)] && !d[at(t, s) + 1]; const [, b, bit] = bam(t, s); return d[b] & bit; }, take = (t, s) => { if (!free(t, s)) throw new Error(`d64.js: ${t}/${s} is not free`); if (t > 35) return; const [n, b, bit] = bam(t, s); d[b] &= ~bit; d[n]--; };
const find = (want) => { // the place of a name in the directory, or of the first free one
  for (let t = DIR, s = 1; ;) { const o = at(t, s); for (let e = o; e < o + 256; e += 32) if (want ? d[e + 2] && d.toString('latin1', e + 5, e + 21).replace(/\xa0+$/, '') === want.toUpperCase() : !d[e + 2]) return e;
    if (!d[o]) { if (want) throw new Error(`d64.js: there is no ${want}`); const more = KEEP.slice(2).find((k) => free(DIR, k)); if (!more) throw new Error('d64.js: the directory is full'); take(DIR, more); d.set([DIR, more], o); d.fill(0, at(DIR, more), at(DIR, more) + 256); d[at(DIR, more) + 1] = 255; }
    [t, s] = [d[o], d[o + 1]]; } };
let chain = [];
if (first[0] === '=') { // follow the other file to its last blocks
  const e = find(first.slice(1)); for (let t = d[e + 3], s = d[e + 4]; t; ) { chain.push([t, s]); const o = at(t, s); [t, s] = [d[o], d[o + 1]]; }
  chain = chain.slice(-blocks); const got = Buffer.concat(chain.map(([t, s]) => { const o = at(t, s); return d.subarray(o + 2, d[o] ? o + 256 : o + d[o + 1] + 1); })); if (!got.equals(data)) throw new Error(`d64.js: ${first.slice(1)} does not end with ${file}`);
} else if (own === 'pace') {
  const TRANSFER = 26.8, ASK = 2.7, SPARE = 6, HEAD = 25, busy = JSON.parse(fs.readFileSync(file.replace(/\.prg$/, '.pace'), 'utf8')); let t = +first, used = new Set([0]), ready = 200 / per(t); // when the drive has the block and the C64 begins to fetch it
  chain.push([t, 0]);
  for (let k = 1; k < blocks; k++) { let ask = ready + TRANSFER + ASK + SPARE; const idle = ready + TRANSFER + busy[k - 1]; if (used.size === per(t)) { t += t === DIR - 1 ? 2 : 1; if (t > LAST) throw new Error(`d64.js: no room for ${name}`); used = new Set(); ask += HEAD; }
    const time = 200 / per(t), turn = ask % 200; let best = null; for (let s = 0; s < per(t); s++) if (!used.has(s)) { const wait = (s * time - turn + 400) % 200; if (!best || wait < best[1]) best = [s, wait]; }
    used.add(best[0]); chain.push([t, best[0]]); ready = Math.max(ask + best[1] + time, idle); }
  console.log(`${name}: about ${(ready / 1000).toFixed(1)} s`);
} else {
  const special = +first === DIR, round = special || skew === 'round'; for (let k = 0, t = +first, s = special ? 2 : 0; chain.length < blocks; t = special ? DIR + (++k & 1 ? -(k + 1 >> 1) : k >> 1) : t + 1) { if (t === DIR && !special) t++; if (t > LAST || k > 20) throw new Error(`d64.js: no room for ${name}`);
    const used = new Set(round ? [...Array(per(t)).keys()].filter((k) => t === DIR && KEEP.includes(k) || !free(t, k)) : []); s %= per(t); while (used.size < per(t) && chain.length < blocks) { while (used.has(s)) s = (s + 1) % per(t); used.add(s); chain.push([t, s]); s = (s + step) % per(t); } s = +skew ? s + +skew : 0; }
}
if (first[0] !== '=') {
  if (chain[blocks - 1][0] > 35 && d.length < at(LAST + 1, 0)) d = Buffer.concat([d, Buffer.alloc(at(LAST + 1, 0) - d.length)]);
  chain.forEach(([t, s], k) => { take(t, s); const o = at(t, s), part = data.subarray(k * 254, k * 254 + 254); d.fill(0, o, o + 256); part.copy(d, o + 2); d.set(k < blocks - 1 ? chain[k + 1] : [0, part.length + 1], o); });
}
const e = find(); d[e + 2] = kind === 'p' ? 0x82 : +('0x' + /^FILE_TYPE = \$(\w+)/m.exec(fs.readFileSync('src/filetype.inc', 'utf8'))[1]); d.set(chain[0], e + 3); d.fill(0xa0, e + 5, e + 21); d.write(name.toUpperCase(), e + 5, 'latin1'); d.fill(0, e + 21, e + 32); d.set([blocks & 255, blocks >> 8], e + 30);
fs.writeFileSync(image, d); console.log(`${name}: ${blocks} blocks, ${first[0] === '=' ? 'the end of ' + first.slice(1) : `tracks ${chain[0][0]}-${chain[blocks - 1][0]}`}`);
