#!/usr/bin/env node
// Makes a tape image: node tools/tap.js build/tape.prg build/tape2.prg build/game-tape.prg out.tap
// First the small loader in the KERNAL's own format, then the picture and the game in the faster one that src/tape.s reads. The game comes in
// parts: in the pauses between them the introduction appears and shows its next page (src/tape2.s).
'use strict';
const fs = require('fs');
const [boot, picture, game, out] = process.argv.slice(2);
const pulses = [];                                                        // lengths in units of 8 cycles
const put = (p, n = 1) => { for (; n; n--) pulses.push(p); };
const pause = (seconds) => { const c = Math.round(seconds * 985248); pulses.push(0, c & 255, c >> 8 & 255, c >> 16 & 255); };
// --- the KERNAL's format: every bit is a pair of pulses, every block is written twice ---
const S = 0x30, M = 0x42, L = 0x56;
const byte = (v) => { put(L); put(M); let parity = 1; for (let i = 0; i < 8; i++) { const b = v >> i & 1; parity ^= b; put(b ? M : S); put(b ? S : M); } put(parity ? M : S); put(parity ? S : M); };
const block = (data, lead) => { const sum = data.reduce((a, b) => a ^ b, 0);
  for (const copy of [0x80, 0]) { put(S, copy ? lead : 0x4f); for (let i = 9; i; i--) byte(copy | i); data.forEach(byte); byte(sum); put(L); put(S); } put(S, 0x4e); };
const b = fs.readFileSync(boot), start = b.readUInt16LE(0), body = [...b.subarray(2)], end = start + body.length;
const header = new Array(192).fill(0x20); header.splice(0, 5, 1, start & 255, start >> 8, end & 255, end >> 8); [...'ZSIRSARKANY'].forEach((c, i) => { header[5 + i] = c.charCodeAt(0); });
block(header, 0x4800); pause(0.4); block(body, 0x1a00); pause(1.5);
// --- the fast format: one pulse is one bit, highest bit first ---
const SHORT = 224 / 8, LONG = 408 / 8, STEPS = 24, fast = (v) => { for (let i = 7; i >= 0; i--) put(v >> i & 1 ? LONG : SHORT); };
const KEEP = parseInt(/^TAPE_KEEP = \$(\w+)/m.exec(fs.readFileSync('src/tape.inc', 'utf8'))[1], 16), PARTS = 4;    // the first part ends at KEEP, the others are equal: one for each page
const blocks = [picture, game].flatMap((f, k) => { const g = fs.readFileSync(f), from = g.readUInt16LE(0), data = [...g.subarray(2)]; if (!k) return [{ from, data, to: from + data.length }];
  const cuts = [from, KEEP]; for (let i = 1; i < PARTS; i++) cuts.push(KEEP + (Math.round((from + data.length - KEEP) * i / PARTS))); cuts.push(from + data.length); return cuts.slice(1).map((to, i) => ({ from: cuts[i], to, data: data.slice(cuts[i] - from, to - from) })); });
const pages = blocks.reduce((a, b) => a + (b.to >> 8) - (b.from >> 8), 0), rate = Math.ceil(STEPS * 256 / pages);     // one bar for both
if (Math.floor(rate * pages / 256) > STEPS) throw new Error('the bar would become too long');
blocks.forEach(({ from, to, data }, k) => { const last = k === blocks.length - 1;                                      // the pilot tones give time: to unpack the picture, to begin the introduction, to draw a page.
  for (let i = 0; i < ([700, 850, 800][k] || 270); i++)    // (two milliseconds each; measured: 1.03, 0.90 and at most 0.35 s)
    fast(2); for (let i = 9; i; i--) fast(i);
  [from & 255, from >> 8, to & 255, to >> 8, rate, last ? 128 : 0, ...data, data.reduce((a, c) => a ^ c, 0)].forEach(fast); put(SHORT, 50); });
put(SHORT, 200); pause(1);
const head = Buffer.alloc(20); head.write('C64-TAPE-RAW', 0, 'latin1'); head[12] = 1; head.writeUInt32LE(pulses.length, 16);
fs.writeFileSync(out, Buffer.concat([head, Buffer.from(pulses)]));
let t = 0; for (let i = 0; i < pulses.length; i++) if (pulses[i]) t += pulses[i] * 8; else { t += pulses[i + 1] | pulses[i + 2] << 8 | pulses[i + 3] << 16; i += 3; }
console.log(`${out}: ${Math.round(t / 985248)} seconds of tape, ${blocks.map((b) => b.data.length).join(' + ')} bytes in the fast format`);
