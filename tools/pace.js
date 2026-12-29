// How long does the film loader (src/film/kernel.s) need to unpack each block of a file? tools/d64.js lays the blocks out by that, so
// the disk does not have to turn once more and the C64 does not wait longer than it must.
//   pace(file, streams) -> milliseconds for each block of 254 bytes; streams: [[place in the file, sixteen widths], ...], the packed pieces
// Measured in VICE with a true 1541: 138 blocks of GAME, the formula is right to 1.3 ms (standard deviation), at worst 5 ms.
// It is only about speed: whatever comes out here, the file is loaded correctly.
'use strict';
const FIXED = 14.6, TOKEN = 0.0847, BIT = 0.0334, LITERAL = -0.0246, COPIED = 0.0174;
function pace(file, streams) {
  const out = Array.from({ length: Math.ceil(file.length / 254) }, () => FIXED);
  for (const [start, widths] of streams) {
    let p = start, left = 0, buffer = 0;
    const add = (ms) => { out[Math.min(out.length - 1, p / 254 | 0)] += ms; }, byte = () => file[p++], bit = () => { if (!left) { buffer = byte(); left = 8; } add(BIT); return buffer >> --left & 1; };
    const gamma = () => { let v = 1; while (bit()) if ((v = v * 2 + bit()) > 65535) return 0; return v; };
    for (;;) {                                  // the format: src/unpack.s
      if (!bit()) {
        add(TOKEN); for (let n = gamma(); n; n--) { add(LITERAL); byte(); }
        if (!bit()) { add(TOKEN); add(COPIED * gamma()); continue; }
      }
      add(TOKEN); const n = gamma(); if (!n) break;
      let k = 0; for (let j = 0; j < 3; j++) k = k * 2 + bit();
      const w = widths[k + (n === 1 ? 8 : 0)]; for (let j = 0; j < (w & 127); j++) bit(); if (w & 128) byte();
      add(COPIED * (n + 1));
    }
  }
  return out.map((v) => Math.round(v * 10) / 10);
}
module.exports = { pace };
