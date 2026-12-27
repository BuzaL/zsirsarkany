// Reads and writes PNG pictures with nothing but Node's own zlib, and cuts the game's artwork
// sheets (gfx/sheets/*.png) into sprites and character pictures.
// Colours are matched by their red-green-blue value, so any paint program may save the file,
// with or without a palette. Not supported: interlaced PNG.
const fs = require('fs'), zlib = require('zlib');

// ---- PNG ------------------------------------------------------------------------
const SIGNATURE = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
const CHANNELS = { 0: 1, 2: 3, 3: 1, 4: 2, 6: 4 }; // colour type -> values per pixel

// -> { width, height, rgb } ; rgb = 3 bytes per pixel, transparent pixels become black
function read(file) {
  const png = fs.readFileSync(file); let at = 8, head, palette, alpha; const data = [];
  const fail = (why) => { throw new Error(`${file}: ${why}`); };
  if (!png.subarray(0, 8).equals(SIGNATURE)) fail('not a PNG file');
  while (at < png.length) {
    const size = png.readUInt32BE(at), type = png.toString('latin1', at + 4, at + 8), body = png.subarray(at + 8, at + 8 + size); at += size + 12;
    if (type === 'IHDR') head = { width: body.readUInt32BE(0), height: body.readUInt32BE(4), depth: body[8], type: body[9], interlace: body[12] };
    else if (type === 'PLTE') palette = body; else if (type === 'tRNS') alpha = body; else if (type === 'IDAT') data.push(body); else if (type === 'IEND') break;
  }
  const { width, height, depth, type } = head; if (head.interlace) fail('interlaced: please save it without interlacing');
  const values = CHANNELS[type], line = Math.ceil(width * values * depth / 8), step = Math.max(1, values * depth >> 3);
  const raw = zlib.inflateSync(Buffer.concat(data)), px = Buffer.alloc(line * height);
  for (let y = 0; y < height; y++) { // undo the line filters
    const filter = raw[y * (line + 1)], from = y * (line + 1) + 1, to = y * line;
    for (let i = 0; i < line; i++) {
      const a = i >= step ? px[to + i - step] : 0, b = y ? px[to + i - line] : 0, c = y && i >= step ? px[to + i - line - step] : 0, p = a + b - c;
      const pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c);
      px[to + i] = raw[from + i] + [0, a, b, (a + b) >> 1, pa <= pb && pa <= pc ? a : pb <= pc ? b : c][filter];
    }
  }
  const rgb = Buffer.alloc(width * height * 3), max = 2 ** depth - 1;
  const value = (x, y, k) => { if (depth >= 8) return px[y * line + (x * values + k) * (depth >> 3)]; const bit = x * depth; return (px[y * line + (bit >> 3)] >> (8 - depth - (bit & 7))) & max; };
  for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
    let c, opaque = 255;
    if (type === 3) { const i = value(x, y, 0); c = [palette[i * 3], palette[i * 3 + 1], palette[i * 3 + 2]]; if (alpha && i < alpha.length) opaque = alpha[i]; }
    else if (type === 0 || type === 4) { const v = depth < 8 ? value(x, y, 0) * 255 / max : value(x, y, 0); c = [v, v, v]; if (type === 4) opaque = value(x, y, 1); }
    else { c = [value(x, y, 0), value(x, y, 1), value(x, y, 2)]; if (type === 6) opaque = value(x, y, 3); }
    if (opaque >= 128) for (let k = 0; k < 3; k++) rgb[(y * width + x) * 3 + k] = c[k];
  }
  return { width, height, rgb };
}

const CRC = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
const crc = (b) => { let c = 0xffffffff; for (const v of b) c = CRC[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
// pixels = one palette index per pixel, palette = [[r, g, b], ...]
function write(file, width, height, pixels, palette) {
  const chunk = (type, body) => { const b = Buffer.concat([Buffer.from(type, 'latin1'), body]), n = Buffer.alloc(4), c = Buffer.alloc(4); n.writeUInt32BE(body.length); c.writeUInt32BE(crc(b)); return Buffer.concat([n, b, c]); };
  const head = Buffer.alloc(13); head.writeUInt32BE(width, 0); head.writeUInt32BE(height, 4); head[8] = 8; head[9] = 3;
  const raw = Buffer.alloc((width + 1) * height); for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) raw[y * (width + 1) + 1 + x] = pixels[y * width + x];
  fs.writeFileSync(file, Buffer.concat([SIGNATURE, chunk('IHDR', head), chunk('PLTE', Buffer.from(palette.flat())), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
}

// ---- sheets ------------------------------------------------------------------------
// The 16 colours of the C64 (Colodore palette) and the two colours of the grid.
const C64 = ['000000', 'ffffff', '96282e', '5bd6ce', '9f2dad', '41b936', '2724c4', 'eff347', '9f4815', '5e3500', 'da5f66', '474747', '787878', '91ff84', '6864ff', 'aeaeae'];
const PALETTE = [...C64, '460046', 'ff00ff'].map((h) => [0, 2, 4].map((i) => parseInt(h.slice(i, i + 2), 16)));

// All pictures of a sheet, left to right, top to bottom: arrays [y][x] of C64 colour numbers.
// Around every picture there is a grid line one pixel wide; what is drawn on the lines does not matter.
function sheet(file, w, h, count) {
  const { width, height, rgb } = read(file), known = new Map(), tiles = [];
  if ((width - 1) % (w + 1) || (height - 1) % (h + 1)) throw new Error(`${file} is ${width} x ${height}: the size no longer fits pictures of ${w} x ${h} with one line between them`);
  const colour = (x, y) => { const i = (y * width + x) * 3, key = rgb.readUIntBE(i, 3); if (!known.has(key)) {
    let best = 0, near = 1e9; PALETTE.forEach((p, n) => { const d = (p[0] - rgb[i]) ** 2 + (p[1] - rgb[i + 1]) ** 2 + (p[2] - rgb[i + 2]) ** 2; if (d < near) { near = d; best = n; } });
    if (best > 15 || near > 1200) throw new Error(`${file}: the pixel at ${x},${y} has a colour the C64 does not have (${key.toString(16).padStart(6, '0')})`); known.set(key, best); } return known.get(key); };
  for (let ty = 1; ty < height; ty += h + 1) for (let tx = 1; tx < width; tx += w + 1) { if (tiles.length === count) break;
    const t = Array.from({ length: h }, (_, y) => Array.from({ length: w }, (_, x) => colour(tx + x, ty + y))); t.at = [tx, ty]; tiles.push(t); }
  if (count && tiles.length < count) throw new Error(`${file}: ${tiles.length} pictures, ${count} needed`);
  return tiles;
}

// Multicolour sprites: 21 rows of 12 values: 0 empty (black), 1 dark grey, 2 the sprite's own colour (any other), 3 white.
// across, down: sprites per picture; they come in the order upper left, upper right, lower left, lower right.
function sprites(file, count, across = 1, down = 1) {
  const value = (c) => (c === 0 ? 0 : c === 11 ? 1 : c === 1 ? 3 : 2), out = [];
  for (const t of sheet(file, 24 * across, 21 * down, count)) for (let sy = 0; sy < down; sy++) for (let sx = 0; sx < across; sx++)
    out.push(Array.from({ length: 21 }, (_, y) => Array.from({ length: 12 }, (_, i) => { const r = t[sy * 21 + y], x = sx * 24 + i * 2;
      if (value(r[x]) !== value(r[x + 1])) throw new Error(`${file}: sprite pixels are two wide, but ${t.at[0] + x},${t.at[1] + sy * 21 + y} and its right neighbour differ`); return value(r[x]); })));
  return out;
}

// Pictures made of characters: w x h cells, one colour per cell on black, the same in all frames.
// -> { lit(x, y, frame), colour(cx, cy), row(cy) }   Empty cells get 'empty', the colour of a star that may shine there.
function cells(file, w, h, frames = 1, empty = 11) {
  const t = sheet(file, w * 8, h * 8, frames), col = [];
  for (let cy = 0; cy < h; cy++) for (let cx = 0; cx < w; cx++) { let c = 0;
    t.forEach((p, f) => { for (let y = cy * 8; y < cy * 8 + 8; y++) for (let x = cx * 8; x < cx * 8 + 8; x++) { const v = p[y][x]; if (v && c && v !== c) throw new Error(`${file}: two colours (${c} and ${v}) in one 8 x 8 cell, picture ${f + 1}, column ${cx + 1}, row ${cy + 1}`); c = c || v; } });
    col.push(c || empty); }
  const row = (cy) => { const used = [...new Set(t.flatMap((p) => p.slice(cy * 8, cy * 8 + 8).flat()))].filter((c) => c); // for pictures with one colour per row of cells
    if (used.length > 1) throw new Error(`${file}: colours ${used.join(', ')} in character row ${cy + 1}, only one is possible`); return used.length ? used[0] : empty; };
  return { lit: (x, y, f = 0) => t[f][y][x] !== 0, colour: (cx, cy) => col[cy * w + cx], row };
}
module.exports = { read, write, sheet, sprites, cells, PALETTE };
