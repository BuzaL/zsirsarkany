#!/usr/bin/env node
// PRG cruncher: packs a C64 program into a self-extracting one.
//
//   node tools/pack.js in.prg out.prg ENTRYHEX [TOP [WEIGHT [TAIL.prg [intro]]]]
//
// TOP: packed data and decruncher work below this address, $FFFA if not given.
// WEIGHT: 0 = smallest file, more = fewer tokens, so it is unpacked faster (1 if not given).
// TAIL.prg: a file whose bytes are a part of the image. It becomes the end of the output as it is and begins there with a
//   new block of the disk, so that the directory can show it as a file of its own (tools/d64.js). "-": none.
// intro: the pages of src/intro.s may be on the screen; they stay there until their reader is through.
//
// The input may cover any range inside $0801-$CFFF. The output loads at $0801,
// starts with RUN, unpacks the image to its original addresses and jumps to
// ENTRY with $01 = $37 and interrupts disabled. The data format is described
// in src/unpack.s, which holds the decruncher; it is assembled here with
// ca65/ld65. Working files go to build/pack-<name>.*
'use strict';
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');
const { createHash } = require('crypto');

const ROOT = path.join(__dirname, '..');
const BUILD = path.join(ROOT, 'build');
const STUB_SOURCE = path.join(ROOT, 'src', 'unpack.s');

const INTRO = process.argv[8] === 'intro';
const RAM_START = 0x0801;       // lowest and highest address an image may use
const RAM_END = 0xd000;
const LOADER_ROOM = 0x280;      // more than the decruncher needs
const BLOCK = 254;              // bytes of a file in one block of the disk
const PACKED_TOP = parseInt(process.argv[5] || 'fffa', 16); // everything lies below that while unpacking (TOP)

const EARLY = 0x300;            // with a tail and the introduction: so much of the tail goes to its place before anything is unpacked, see src/unpack.s

const LONG_BITS = 3;            // offset class number, matches of 3+ bytes
const SHORT_BITS = 3;           // the same for matches of 2 bytes

const SLOTS = 8;                // parser: best paths kept per position
const EVERY_LENGTH = 24;        // parser: match lengths tried one by one
const PASSES = 8;               // parser: limit for refining the offset classes
const FIRST_LONG = [3, 5, 6, 7, 8, 10, 12, 15];         // class widths of the
const FIRST_SHORT = [3, 4, 5, 6, 7, 8, 9, 10];          // first pass

const LONGEST = 256;            // match the decruncher of whole programs can copy
const WEIGHT = +(process.argv[6] || 1); // of a token, in bits. A bit takes 20 us to load, a token 250 us to unpack

const REPAIR_PENALTY = 1;       // match finder: cost of a differing byte
const NO_CLASS = 255;           // cost of an offset that has no class

const hex = (n) => '$' + n.toString(16).toUpperCase().padStart(4, '0');

// ---------------------------------------------------------------- bit costs

const GAMMA_BITS = new Uint8Array(65536);
for (let v = 1; v < 65536; v++) GAMMA_BITS[v] = 2 * (31 - Math.clz32(v)) + 1;

// A set of offset classes. Class k covers 2^width[k] offsets, right after
// those of class k-1; the first offset is 1.
function makeClasses(bits, widths) {
  const set = { bits, widths, bases: [], cost: new Uint8Array(65537).fill(NO_CLASS) };
  let base = 1;
  for (const w of widths) {
    set.bases.push(base);
    const end = Math.min(65537, base + 2 ** w);
    if (base < end) set.cost.fill(bits + w, base, end);
    base += 2 ** w;
  }
  return set;
}

function classOf(set, offset) {
  let k = set.widths.length - 1;
  while (set.bases[k] > offset) k--;
  return k;
}

// The cheapest widths for a histogram of offsets. Widths never decrease, so
// a nearer offset never costs more, which the parser relies on. "limit" is
// the largest offset that must stay reachable.
function bestClasses(bits, histogram, limit) {
  const count = 1 << bits;
  const sum = new Float64Array(limit + 2);              // offsets below i
  for (let i = 1; i <= limit; i++) sum[i + 1] = sum[i] + histogram[i];
  const memo = new Map();
  const solve = (k, minWidth, base) => {
    if (base > limit) return { cost: 0, width: 0, next: null };
    if (k === count) return null;
    const key = (base * 17 + minWidth) * 32 + k;
    if (memo.has(key)) return memo.get(key);
    let best = null;
    for (let w = minWidth; w <= 15; w++) {
      const end = Math.min(limit + 1, base + 2 ** w);
      const rest = solve(k + 1, w, base + 2 ** w);
      if (rest) {
        const cost = (sum[end] - sum[base]) * (bits + w) + rest.cost;
        if (!best || cost < best.cost) best = { cost, width: w, next: rest };
      }
      if (end > limit) break;
    }
    memo.set(key, best);
    return best;
  };
  const widths = [];
  for (let s = solve(0, 0, 1); s && s.next; s = s.next) widths.push(s.width);
  while (widths.length < count) widths.push(widths.length ? widths[widths.length - 1] : 0);
  return makeClasses(bits, widths);
}

// ------------------------------------------------------------- match finder

// For every position: the nearest offset for each reachable length (lengths
// strictly rising with the offset), found by exhaustive comparison. Also one
// "repair" candidate: the offset that keeps matching longest if single
// differing bytes are allowed, as it pays off through the last-offset token.
function findMatches(data) {
  const n = data.length;
  const run = new Uint16Array(n + 1);           // match length at i, by offset
  const score = new Int32Array(n + 1);          // the same, forgiving
  const first = new Int32Array(n + 1);
  const count = new Int32Array(n + 1);
  const repair = new Int32Array(n + 1);
  let offs = new Int32Array(1 << 18), lens = new Int32Array(1 << 18), used = 0;
  for (let i = n - 1; i > 0; i--) {
    const byte = data[i];
    let longest = 1, bestScore = 0, bestOffset = 0;
    first[i] = used;
    for (let o = 1; o <= i; o++) {
      if (data[i - o] === byte) {
        const length = ++run[o];
        const s = ++score[o];
        if (length > longest) {
          longest = length;
          if (used === offs.length) {
            const a = new Int32Array(used * 2), b = new Int32Array(used * 2);
            a.set(offs); b.set(lens);
            offs = a; lens = b;
          }
          offs[used] = o; lens[used++] = length;
        }
        if (s > bestScore && length > 1) { bestScore = s; bestOffset = o; }
      } else {
        run[o] = 0;
        const s = score[o] - REPAIR_PENALTY;
        score[o] = s > 0 ? s : 0;
      }
    }
    count[i] = used - first[i];
    repair[i] = bestOffset;
  }
  return { first, count, offs, lens, repair };
}

// ------------------------------------------------------------------- parser

// Shortest path through the image. Each position keeps the SLOTS cheapest
// ways to get there per state (after a match / after a literal run), all with
// different last offsets, because a dearer path may own a better one.
// "longest": of a match, "weight": what a token costs besides its bits. "begin": only from there on, what lies before is known already
// avoid: { from, to, since }: tokens that begin at "since" or later must not read [from, to)
function parse(data, matches, long, short, longest, weight, begin = 0, avoid = null) {
  const cut = (i, o, max) => { if (!avoid || i < avoid.since) return max; const s = i - o; return s >= avoid.to ? max : s >= avoid.from ? 0 : Math.min(max, avoid.from - s); };
  const n = data.length;
  const K = SLOTS;
  const make = () => ({
    cost: new Int32Array((n + 1) * K).fill(0x7fffffff),
    offset: new Int32Array((n + 1) * K),
    from: new Int32Array((n + 1) * K),          // slot index the token starts at
    size: new Int32Array((n + 1) * K),          // length of the token
    repeat: new Uint8Array((n + 1) * K),        // token uses the last offset
  });
  const afterMatch = make(), afterLiteral = make();

  const put = (table, pos, cost, offset, from, size, repeat) => {
    const { cost: costs, offset: offsets } = table;
    const start = pos * K, end = start + K;
    let worst = start, worstCost = -1;
    for (let s = start; s < end; s++) {
      if (offsets[s] === offset && costs[s] !== 0x7fffffff) {
        if (costs[s] <= cost) return;
        worst = s; worstCost = costs[s];
        break;
      }
      if (costs[s] > worstCost) { worst = s; worstCost = costs[s]; }
    }
    if (cost >= worstCost) return;
    costs[worst] = cost; offsets[worst] = offset;
    table.from[worst] = from; table.size[worst] = size; table.repeat[worst] = repeat;
  };

  // Match length for any offset. Remembering where the last comparison at an
  // offset ended keeps this linear.
  const seenFrom = new Int32Array(n + 1).fill(-1), seenTo = new Int32Array(n + 1);
  const matchLength = (i, o) => {
    if (seenFrom[o] < 0 || i > seenTo[o] || i < seenFrom[o]) {
      let e = i;
      while (e < n && data[e] === data[e - o]) e++;
      seenFrom[o] = i; seenTo[o] = e;
    }
    return seenTo[o] - i;
  };

  // Lengths worth trying: all short ones, the largest of each gamma size, and
  // the full length.
  const nextLength = (l, max, bias) => {
    if (l < EVERY_LENGTH) return l + 1;
    const jump = 2 ** (32 - Math.clz32(l - bias + 1)) - 1 + bias;
    return l < max && jump > max ? max : jump;
  };

  afterMatch.cost.fill(0, begin * K, begin * K + 1);
  for (let i = begin; i < n; i++) {
    let cheapest = 0x7fffffff, cheapestFrom = 0;
    for (let s = i * K; s < (i + 1) * K; s++) {
      const m = afterMatch.cost[s];
      if (m !== 0x7fffffff) {
        if (m < cheapest) { cheapest = m; cheapestFrom = s; }
        put(afterLiteral, i + 1, m + 1 + 1 + 8 + weight, afterMatch.offset[s], s, 1, 0);
      }
      const c = afterLiteral.cost[s];
      if (c === 0x7fffffff) continue;
      if (c < cheapest) { cheapest = c; cheapestFrom = ~s; }
      const size = afterLiteral.size[s], o = afterLiteral.offset[s];
      put(afterLiteral, i + 1, c + 8 + GAMMA_BITS[size + 1] - GAMMA_BITS[size],
        o, afterLiteral.from[s], size + 1, 0);
      if (o) {
        const max = cut(i, o, matchLength(i, o));
        for (let l = 1; l <= max; l = nextLength(l, max, 0)) {
          put(afterMatch, i + l, c + 1 + GAMMA_BITS[l] + weight, o, ~s, l, 1);
        }
      }
    }
    if (!i) continue;
    const tryNew = (o, min, max) => {
      if (max > longest) max = longest;
      max = cut(i, o, max);
      if (max < 2) return;
      if (min <= 2 && short.cost[o] !== NO_CLASS) {
        put(afterMatch, i + 2, cheapest + 2 + weight + short.cost[o], o, cheapestFrom, 2, 0);
      }
      if (long.cost[o] === NO_CLASS) return;
      const base = cheapest + 1 + weight + long.cost[o];
      for (let l = Math.max(min, 3); l <= max; l = nextLength(l, max, 1)) {
        put(afterMatch, i + l, base + GAMMA_BITS[l - 1], o, cheapestFrom, l, 0);
      }
    };
    let min = 2;
    const e = matches.first[i] + matches.count[i];
    for (let m = matches.first[i]; m < e; m++) {
      tryNew(matches.offs[m], min, Math.min(matches.lens[m], n - i));
      min = matches.lens[m] + 1;
    }
    const o = matches.repair[i];
    if (o) tryNew(o, 2, matchLength(i, o));
  }

  // Walk back from the cheapest end.
  let table = afterMatch, slot = n * K;
  for (let s = n * K; s < (n + 1) * K; s++) {
    if (afterMatch.cost[s] < table.cost[slot]) { table = afterMatch; slot = s; }
    if (afterLiteral.cost[s] < table.cost[slot]) { table = afterLiteral; slot = s; }
  }
  const bits = table.cost[slot];
  const tokens = [];
  while (slot >= (begin + 1) * K) {
    const size = table.size[slot], from = table.from[slot];
    const pos = Math.floor(slot / K) - size;
    if (table === afterLiteral) {
      tokens.push({ type: 'literals', pos, size });
      table = afterMatch; slot = from;          // literals only follow matches
    } else {
      const offset = table.offset[slot];
      tokens.push({ type: table.repeat[slot] ? 'repeat' : 'match', pos, size, offset });
      table = from < 0 ? afterLiteral : afterMatch;
      slot = from < 0 ? ~from : from;
    }
  }
  return { bits, tokens: tokens.reverse() };
}

// The search takes seconds, so the results are kept in build/cache, by the contents of everything they depend on.
const CACHE = path.join(BUILD, 'cache'), CACHE_FROM = 4096, CACHE_FILES = 60;
function crunch(data, options = {}) {
  if (data.length < CACHE_FROM) return search(data, options);
  const key = createHash('sha256').update(fs.readFileSync(__filename)).update(JSON.stringify(options)).update('|').update(data).digest('hex').slice(0, 32);
  const file = path.join(CACHE, key + '.json');
  try {
    const { bits, long, short, tokens } = JSON.parse(fs.readFileSync(file, 'utf8'));
    return { bits, long: makeClasses(LONG_BITS, long), short: makeClasses(SHORT_BITS, short), tokens: tokens.map(([type, pos, size, offset]) => ({ type, pos, size, offset })) };
  } catch (e) { /* not there */ }
  const r = search(data, options);
  fs.mkdirSync(CACHE, { recursive: true });
  fs.writeFileSync(file + process.pid, JSON.stringify({ bits: r.bits, long: r.long.widths, short: r.short.widths, tokens: r.tokens.map((t) => [t.type, t.pos, t.size, t.offset]) }));
  fs.renameSync(file + process.pid, file);
  const age = (f) => { try { return fs.statSync(path.join(CACHE, f)).mtimeMs; } catch (e) { return 0; } };
  fs.readdirSync(CACHE).map((f) => [age(f), f]).sort((a, b) => b[0] - a[0]).slice(CACHE_FILES).forEach(([, f]) => fs.rmSync(path.join(CACHE, f), { force: true }));
  return r;
}

// Parse and fit the offset classes to the result in turn, until it is stable.
function search(data, { longest = 65535, weight = 0, avoid = null } = {}) {
  const n = data.length;
  const matches = findMatches(data);
  let long = makeClasses(LONG_BITS, FIRST_LONG);
  let short = makeClasses(SHORT_BITS, FIRST_SHORT);
  let best = null;
  for (let pass = 0; pass < PASSES; pass++) {
    const { bits, tokens } = parse(data, matches, long, short, longest, weight, 0, avoid);
    if (best && bits >= best.bits) break;
    best = { bits, tokens, long, short };
    const longSeen = new Float64Array(n + 1), shortSeen = new Float64Array(n + 1);
    let shortMax = 1;
    for (const t of tokens) {
      if (t.type !== 'match') continue;
      if (t.size > 2) longSeen[t.offset]++;
      else { shortSeen[t.offset]++; shortMax = Math.max(shortMax, t.offset); }
    }
    long = bestClasses(LONG_BITS, longSeen, Math.max(1, n - 1));
    short = bestClasses(SHORT_BITS, shortSeen, shortMax);
  }
  return best;
}

// ------------------------------------------------------------------- output

// Packed stream. A byte for bits is reserved when its first bit is written,
// which is just when the decruncher fetches it.
class Writer {
  constructor() { this.bytes = []; this.bitPos = -1; this.free = 0; }
  bit(b) {
    if (!this.free) { this.bitPos = this.bytes.push(0) - 1; this.free = 8; }
    this.free--;
    if (b) this.bytes[this.bitPos] |= 1 << this.free;
  }
  bits(value, count) { for (let k = count - 1; k >= 0; k--) this.bit((value >> k) & 1); }
  gamma(value) {
    for (let k = 30 - Math.clz32(value); k >= 0; k--) { this.bit(1); this.bit((value >> k) & 1); }
    this.bit(0);
  }
}

function encode(data, { tokens, long, short }, out = new Writer()) {
  for (const t of tokens) {
    if (t.type === 'literals') {
      out.bit(0);
      out.gamma(t.size);
      for (let k = 0; k < t.size; k++) out.bytes.push(data[t.pos + k]);
    } else if (t.type === 'repeat') {
      out.bit(0);
      out.gamma(t.size);
    } else {
      const set = t.size === 2 ? short : long;
      out.bit(1);
      out.gamma(t.size - 1);
      const k = classOf(set, t.offset);
      const value = t.offset - set.bases[k], width = set.widths[k];
      out.bits(k, set.bits);
      if (width >= 8) { out.bits(value >> 8, width - 8); out.bytes.push(value & 255); }
      else out.bits(value, width);
    }
  }
  out.bit(1);                                   // end: gamma beyond 16 bits
  for (let k = 0; k < 16; k++) { out.bit(1); out.bit(0); }
  return Buffer.from(out.bytes);
}

// Unpack in a model of the C64's memory just like the 6502 code does, with
// packed data and image overlapping. Throws if the result differs or if a
// write would hit packed data not yet read. Returns the smallest distance
// between the two pointers.
function verify(data, start, packed, { long, short }, TOP, tail) {
  const ram = new Uint8Array(65536);
  ram.set(packed, TOP - packed.length);
  let src = TOP - packed.length, dst = start, buffer = 0, left = 0, offset = 0;
  let margin = src - dst;
  const byte = () => ram[src++];
  const bit = () => {
    if (!left) { buffer = byte(); left = 8; }
    return (buffer >> --left) & 1;
  };
  const gamma = (most) => {
    let v = 1;
    while (bit()) if ((v = v * 2 + bit()) > most) return 0;
    return v;
  };
  // the first part of the tail: it lies in its place until the image comes there, then aside until the image is behind it (src/unpack.s)
  if (tail && TOP - packed.length < tail.at + tail.early) throw new Error('the packed data lies over the tail');
  const write = (value) => {
    ram[dst++] = value;
    if (tail && dst === tail.at && src < tail.aside + tail.early) throw new Error('no room to put the tail aside');
    if (tail && dst === tail.behind) ram.fill(0x55, tail.at, tail.at + tail.early); // it comes back
    if (src - dst < margin) margin = src - dst;
    if (src < dst) {
      throw new Error(`cannot unpack in place: the image would overwrite packed data at ${hex(dst - 1)}`);
    }
  };
  const copy = (n) => { for (; n; n--) write(ram[dst - offset]); };
  for (let literals = true; ; literals = true) {
    let isMatch = bit();
    if (!isMatch) {
      for (let n = gamma(65535); n; n--) write(byte());
      isMatch = bit();
      if (!isMatch) { copy(gamma(65535)); continue; }
    }
    const n = gamma(255);
    if (!n) break;
    const set = n === 1 ? short : long;
    let k = 0, v = 0;
    for (let j = 0; j < set.bits; j++) k = k * 2 + bit();
    const width = set.widths[k];
    for (let j = width >= 8 ? 8 : 0; j < width; j++) v = v * 2 + bit();
    if (width >= 8) v = v * 256 + byte();
    offset = v + set.bases[k];
    copy(n + 1);
  }
  for (let k = 0; k < 8; k++) { bit(); bit(); }   // the rest of the end mark is not read
  if (src !== TOP) throw new Error('internal error: packed data not used up');
  if (tail) ram.fill(0, tail.at, tail.at + tail.early);
  if (dst !== start + data.length || Buffer.compare(Buffer.from(ram.subarray(start, dst)), data)) {
    throw new Error('internal error: unpacked image differs');
  }
  return margin;
}

// ----------------------------------------------------------------- assembly

const run = (tool, args) => {
  try {
    execFileSync(tool, args, { stdio: ['ignore', 'pipe', 'pipe'] });
  } catch (e) {
    throw new Error(`${tool} failed: ${e.stderr ? String(e.stderr).trim() : e.message}`);
  }
};

function assemble(name, packed, start, entry, { long, short }, tail) {
  fs.mkdirSync(BUILD, { recursive: true });
  const file = (extension) => path.join(BUILD, `pack-${name}.${extension}`);
  // as many bits as follow a marker bit; what has to be added to them (all inverted), if the carry is set, is the negative offset
  const both = [long, short];
  const markers = both.flatMap((c) => c.widths.map((w) => 0x80 >> (w >= 8 ? w - 8 : w)));
  const minus = both.flatMap((c) => c.widths.map((w, k) => -(c.bases[k] + (w < 8 ? 256 : 0)) & 0xffff));
  const widths = both.flatMap((c) => c.widths.map((w) => (w >= 8 ? 0x80 | (w - 8) : w)));
  const bases = both.flatMap((c) => c.bases.map((b) => b & 0xffff));    // unused classes may exceed 64 KB
  const raw = (c) => c.widths.filter((w) => w < 8).length;      // widths never decrease
  const tailSize = tail ? tail.file.length : 0, early = tail ? tail.early : 0;
  fs.writeFileSync(file('bin'), packed);
  if (tail) fs.writeFileSync(file('tail'), tail.file);
  // size: of the decruncher, which has to end where the tail begins; only the linker knows it
  const make = (size, padding) => {
    fs.writeFileSync(file('s'), `; Generated by tools/pack.js
ENTRY       = ${hex(entry)}
IMAGE_START = ${hex(start)}
PACKED_SIZE = ${packed.length}
TOP         = ${hex(PACKED_TOP)}
RAW_LONG    = ${raw(long)}
RAW_SHORT   = ${raw(short)}
INTRO       = ${INTRO ? 1 : 0}
TAIL_SIZE   = ${tail ? tailSize - 2 : 0}
TAIL_AT     = ${hex(tail ? tail.at : 0)}
EARLY       = ${early}
ASIDE       = ${hex(tail ? tail.aside : 0)}
.macro offset_tables
offset_bits:  .byte ${markers.join(', ')}
minus_lo:     .lobytes ${minus.join(', ')}
minus_hi:     .hibytes ${minus.join(', ')}
.endmacro
.macro class_tables
offset_width: .byte ${widths.join(', ')}
offset_lo:    .lobytes ${bases.join(', ')}
offset_hi:    .hibytes ${bases.join(', ')}
.endmacro
.include "${path.basename(STUB_SOURCE)}"
.segment "PACKED"
        .incbin "${path.basename(file('bin'))}"
.segment "SUBS"
        .res ${padding}                 ; (here it does not have to be moved)
.segment "TAIL"
${tail ? `        .incbin "${path.basename(file('tail'))}"` : ''}
`);
    fs.writeFileSync(file('cfg'), `# Generated by tools/pack.js
MEMORY {
  ZP:   start = $0057, size = $000C;
  CODE: start = ${hex(PACKED_TOP - tailSize + early - size)}, size = ${hex(size)};
  LOAD: start = $07FF, size = ${hex(RAM_END - 0x07ff)}, file = %O;
}
SEGMENTS {
  ZP:     load = ZP, type = zp;
  HEADER: load = LOAD, type = ro;
  SUBS:   load = LOAD, type = ro, define = yes;
  PACKED: load = LOAD, type = ro, define = yes;
  CODE:   load = LOAD, run = CODE, type = rw, define = yes;
  TAIL:   load = LOAD, type = ro, define = yes;
}
`);
    run('ca65', ['-g', '-I', path.dirname(STUB_SOURCE), '--bin-include-dir', BUILD, '-o', file('o'), file('s')]);
    run('ld65', ['-C', file('cfg'), '-o', file('prg'), '-m', file('map'), '-Ln', file('lbl'), file('o')]);
    return parseInt(/^al ([0-9A-F]+) \.__CODE_SIZE__$/m.exec(fs.readFileSync(file('lbl'), 'utf8'))[1], 16);
  };
  const size = make(LOADER_ROOM, 0), alone = fs.statSync(file('prg')).size - tailSize;
  if (tail) console.log(`${name}: ${alone} bytes without the tail, ${alone / BLOCK} blocks`);
  const padding = tail ? (BLOCK - alone % BLOCK) % BLOCK : 0;
  if (make(size, padding) !== size) throw new Error('internal error: the size of the decruncher changes');
  return { prg: fs.readFileSync(file('prg')), top: PACKED_TOP - tailSize + early - size };
}

// --------------------------------------------------------------------- main

function pack(input, entry, name, tailFile) {
  if (input.length < 3) throw new Error('input is not a PRG file');
  const start = input.readUInt16LE(0);
  const data = Buffer.from(input.subarray(2));
  let tail = null;
  if (tailFile) {                               // the image is packed with zeros in its place
    const bytes = tailFile.subarray(2), at = data.indexOf(bytes);
    if (at < 0) throw new Error('the tail is not a part of the image');
    const early = INTRO ? EARLY : 0, behind = (start + at + bytes.length + 255) & 0xff00;
    if (early && start + at & 255) throw new Error('the tail must begin with a page');
    tail = { file: tailFile, at: start + at, early, behind, aside: behind + 0x100 };
    for (const page = (a) => a >> 8; early && [0, 1, 2].some((i) => ((page(tail.at) + i) ^ (page(tail.aside) + i)) !== (page(tail.at) ^ page(tail.aside)));) tail.aside += 0x100;  // (unpack.s changes the one into the other with one EOR)
    data.fill(0, at, at + bytes.length);
  }
  const end = start + data.length;
  if (start < RAM_START || end > RAM_END) {
    throw new Error(`image ${hex(start)}-${hex(end - 1)} is not inside ${hex(RAM_START)}-${hex(RAM_END - 1)}`);
  }
  if (!(entry >= start && entry < end)) throw new Error('ENTRY is outside the image');
  if (entry >= 0xa000 && entry < 0xc000) throw new Error('ENTRY is hidden by the BASIC ROM ($A000-$BFFF)');
  const plan = crunch(data, { longest: LONGEST, weight: WEIGHT, ...(tail && tail.early ? { avoid: { from: tail.at - start, to: tail.at - start + tail.early, since: tail.behind - start } } : {}) });
  const packed = encode(data, plan);
  const { prg, top } = assemble(name, packed, start, entry, plan, tail);
  const margin = verify(data, start, packed, plan, top, tail && tail.early ? tail : null);
  if (tail && end > top) throw new Error('the image would overwrite the tail');
  // how far down the whole file may end while it is being unpacked, for tools/film.js
  fs.writeFileSync(path.join(BUILD, `pack-${name}.margin`), `${PACKED_TOP + (tail ? tail.early : 0) - margin}\n`);
  return { prg, start, end, packed, margin };
}

if (require.main === module) {
  const [inFile, outFile, entryText, , , tailFile] = process.argv.slice(2);
  if (!outFile || !/^(\$|0x)?[0-9a-f]{1,4}$/i.test(entryText || '')) {
    console.error('usage: node tools/pack.js in.prg out.prg ENTRYHEX [TOP [WEIGHT]]');
    process.exit(2);
  }
  try {
    const input = fs.readFileSync(inFile);
    const entry = parseInt(entryText.replace(/^(\$|0x)/i, ''), 16);
    const r = pack(input, entry, path.parse(outFile).name, tailFile && tailFile !== '-' ? fs.readFileSync(tailFile) : null);
    fs.writeFileSync(outFile, r.prg);
    console.log(`${outFile}: ${hex(r.start)}-${hex(r.end - 1)}, ${input.length} -> ${r.prg.length} bytes ` +
      `(${(100 * r.prg.length / input.length).toFixed(1)} %), ` +
      `loads to ${hex(0x0801 + r.prg.length - 3)}, safety margin ${r.margin} bytes`);
  } catch (e) {
    console.error(`pack.js: ${e.message}`);
    process.exit(1);
  }
}

// Several short pieces with the same offset classes, each packed for itself: { long, short, packed: [...] }
function crunchTogether(list) {
  const data = list.map((d) => Buffer.from(d)), matches = data.map(findMatches), limit = Math.max(...data.map((d) => d.length));
  let long = makeClasses(LONG_BITS, FIRST_LONG), short = makeClasses(SHORT_BITS, FIRST_SHORT), best = null;
  for (let pass = 0; pass < PASSES; pass++) {
    const plans = data.map((d, i) => ({ ...parse(d, matches[i], long, short, 65535, 0), long, short })), packed = plans.map((p, i) => encode(data[i], p)), size = packed.reduce((a, b) => a + b.length, 0);
    if (best && size >= best.size) break;
    best = { long, short, packed, size };
    const longSeen = new Float64Array(limit + 1), shortSeen = new Float64Array(limit + 1);
    let shortMax = 1;
    for (const p of plans) for (const t of p.tokens) if (t.type === 'match') { if (t.size > 2) longSeen[t.offset]++; else { shortSeen[t.offset]++; shortMax = Math.max(shortMax, t.offset); } }
    long = bestClasses(LONG_BITS, longSeen, Math.max(1, limit - 1)); short = bestClasses(SHORT_BITS, shortSeen, shortMax);
  }
  return best;
}
// Several pieces behind each other: each may point back into all that were unpacked before it, and has its own end mark; the bits go on without a
// gap. So the first k of them can be unpacked without the rest. -> { long, short, packed, ends: [bytes that the first 1, 2 ... need] }
function crunchChain(list) {
  const data = Buffer.concat(list.map((d) => Buffer.from(d))), matches = findMatches(data), stops = []; let at = 0;
  for (const d of list) stops.push([at, at += d.length]);
  let long = makeClasses(LONG_BITS, FIRST_LONG), short = makeClasses(SHORT_BITS, FIRST_SHORT), best = null;
  for (let pass = 0; pass < PASSES; pass++) {
    const plans = stops.map(([a, b]) => parse(data.subarray(0, b), matches, long, short, 65535, 0, a)), out = new Writer(), ends = plans.map((p) => (encode(data, { ...p, long, short }, out), out.bytes.length));
    if (best && out.bytes.length >= best.packed.length) break;
    best = { long, short, packed: Buffer.from(out.bytes), ends };
    const longSeen = new Float64Array(data.length + 1), shortSeen = new Float64Array(data.length + 1);
    let shortMax = 1;
    for (const p of plans) for (const t of p.tokens) if (t.type === 'match') { if (t.size > 2) longSeen[t.offset]++; else { shortSeen[t.offset]++; shortMax = Math.max(shortMax, t.offset); } }
    long = bestClasses(LONG_BITS, longSeen, Math.max(1, data.length - 1)); short = bestClasses(SHORT_BITS, shortSeen, shortMax);
  }
  return best;
}
// The offset classes as src/decrunch.inc wants them, 48 bytes
const classBytes = ({ long, short }) => { const c = [long, short], b = c.flatMap((x) => x.bases.map((v) => v & 0xffff)); return [...c.flatMap((x) => x.widths.map((w) => (w >= 8 ? 0x80 | (w - 8) : w))), ...b.map((v) => v & 255), ...b.map((v) => v >> 8)]; };

module.exports = { pack, crunch, encode, crunchTogether, crunchChain, classBytes };
