#!/usr/bin/env node
// Prepares the opening picture for the program image: gfx/title/*.bin -> build/title-*.bin
//
//   node tools/titlepic.js
//
// The input is a multicolour picture as tools/title.js writes it: bitmap.bin (8000 bytes), screen.bin and
// colour.bin (1000 each), background black. The picture on the screen does not change, but
//   1. the three colours of every cell get a fixed order (dark to bright), and places a cell does not need
//      repeat what the cell to the left has there: neighbouring cells look alike, which packs better;
//   2. the bitmap is written column by column; picture_start (src/game/picture.s) turns it back.
'use strict';
const fs = require('fs');
const read = (name, size) => { const b = fs.readFileSync(`gfx/title/${name}.bin`); if (b.length !== size) throw new Error(`${name}.bin: ${b.length} bytes instead of ${size}`); return b; };
const bitmap = read('bitmap', 8000), screen = read('screen', 1000), colour = read('colour', 1000);
const W = 40, H = 25;
const BRIGHTNESS = [0, 16, 5, 11, 6, 8, 3, 13, 7, 2, 9, 4, 7.5, 12, 6.5, 10];   // rank of the 16 colours

// New places for the colours in use; places nobody needs keep what the cell before had.
function arrange(used, before) {
  if (used.length === 3) return used;
  const keep = [null, null, null], homeless = [];
  for (const c of used) { const k = before.indexOf(c); if (k >= 0) keep[k] = c; else homeless.push(c); }
  for (const c of homeless) keep[keep.indexOf(null)] = c;
  const result = keep.map((c, k) => (c === null ? before[k] : c));
  const inOrder = used.every((c, k) => !k || result.indexOf(c) > result.indexOf(used[k - 1]));
  return inOrder ? result : [used[0], used[1], before[2]];
}

const cells = [], newScreen = [], newColour = [];
let places = [0, 0, 0];
for (let at = 0; at < W * H; at++) {
  const old = [0, screen[at] >> 4, screen[at] & 15, colour[at] & 15];
  const pixels = Array.from({ length: 32 }, (_, i) => old[(bitmap[at * 8 + (i >> 2)] >> (6 - 2 * (i & 3))) & 3]);
  const used = [...new Set(pixels)].filter((c) => c).sort((a, b) => BRIGHTNESS[a] - BRIGHTNESS[b]);
  places = arrange(used, places);
  const code = pixels.map((c) => (c ? places.indexOf(c) + 1 : 0));
  if (code.some((v, i) => [0, ...places][v] !== pixels[i])) throw new Error('internal error: the picture has changed');
  cells.push(Array.from({ length: 8 }, (_, y) => code[y * 4] << 6 | code[y * 4 + 1] << 4 | code[y * 4 + 2] << 2 | code[y * 4 + 3]));
  newScreen.push(places[0] << 4 | places[1]);
  newColour.push(places[2]);
}
const columns = Array.from({ length: W * H }, (_, i) => cells[(i % H) * W + Math.floor(i / H)]);
fs.writeFileSync('build/title-bitmap.bin', Buffer.from(columns.flat()));
fs.writeFileSync('build/title-screen.bin', Buffer.from(newScreen));
fs.writeFileSync('build/title-colour.bin', Buffer.from(newColour));
