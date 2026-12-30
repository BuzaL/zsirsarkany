// Tells two files on a .d64 where others begin (next_file in src/game/vortex.s): BLACK HOLE the red zone, STAGE-5 the film loader: node tools/zoneat.js IMAGE
// The loader's table has no place for more files, and the game needs these only when the others are there.
const fs = require('fs'), image = process.argv[2], d = fs.readFileSync(image), per = (t) => (t < 18 ? 21 : t < 25 ? 19 : t < 31 ? 18 : 17), at = (t, s) => { let n = 0; for (let k = 1; k < t; k++) n += per(k); return (n + s) * 256; };
const find = (want) => { for (let t = 18, s = 1; t;) { const o = at(t, s); for (let e = o; e < o + 256; e += 32) if (d[e + 2] && d.toString('latin1', e + 5, e + 21).replace(/\xa0+$/, '') === want) return [d[e + 3], d[e + 4]]; [t, s] = [d[o], d[o + 1]]; } throw new Error(`zoneat.js: there is no ${want}`); };
for (const [name, next] of [['BLACK HOLE', 'RED ZONE'], ['STAGE-5', 'FILM LOADER']]) { const [t, s] = find(name), o = at(t, s) + 4, to = find(next); if (d[o] || d[o + 1]) throw new Error(`zoneat.js: ${name} does not begin with a free place`); d.set(to, o); console.log(`${name}: ${next} begins on track ${to[0]}, sector ${to[1]}`); }
// ... and FAST START, whose second half is for a drive that has lost our program (src/start.s), where that lies: blocks 2 to 5 of the first program; and their check byte
{ const [t0, s0] = find('ZSIRSARKANY'), places = []; let sum = 0, o = at(t0, s0); for (let k = 0; k < 4; k++) { places.push(d[o], d[o + 1]); o = at(d[o], d[o + 1]); for (let i = 2; i < 256; i++) sum ^= d[o + i]; }
  const [t, s] = find('FAST START'), b = d.subarray(at(t, s), at(t, s) + 256), p = b.indexOf('BLOCKS2-'), c = b.indexOf(Buffer.from([0xc9, 0, 0xd0, 3, 0x4c, 0, 2])); if (t !== 18 || s !== 2 || p < 0 || c < 0) throw new Error('zoneat.js: FAST START is not as it should be'); b.set(places, p); b[c + 1] = sum;
  console.log(`FAST START: our drive program lies in ${places}`); }
fs.writeFileSync(image, d);
