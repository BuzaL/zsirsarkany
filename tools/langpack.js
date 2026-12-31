// All languages packed together: node tools/langpack.js
//   build/lang-*.prg, build/gfx.inc, build/chars.bin -> build/languages.bin, build/unlang.inc (for src/unlang.s)
//
// languages.bin: where each piece begins (two bytes each, one entry more than there are pieces: the size follows from the next entry),
// then the pieces: the languages in the order of the Makefile; the tables; the lists of pictures. The cartridge takes them one by one
// (tools/cart.js); a loader for the disk could read just the blocks it needs.
//
// What a language file holds is taken apart: the letters' pictures lie in one list for each group of scripts, every picture
// once; the texts are written with the numbers of that list, so related languages have the same words in the same numbers.
// A text is packed with the texts of a similar language in front of it (its "parent", which may have a parent too): copies
// of earlier letters, and single letters, all as Huffman codes from tables that many languages share. What can be computed is
// left out: which letter gets which character, blanks around centred lines. src/unlang.s unpacks it; "unpack" below does
// the same steps in the same order, and the result must be the language file, byte for byte.
//
// Numbers of letters: 0 blank, 1-44 the letters every language has (character 64 + n), END the end of a text, then the group's own
// ones. Codes: these, NEW = the next own letter that has never been used, ESC = 8 plain bits, LEN + 0...10 = a copy:
//   length 2-9 | 10 + 3 bits | 18 + 4 bits | 34 + 7 bits, then the distance: 0-15 = 2^k + k bits, SAME = as the last time,
//   NEAR = 3 bits, 0-3 = 4-1 less, 4-7 = 1-4 more than the last time. At the start of a text the "last" distance is the one to the
//   same text of the parent.
// A table is chosen by the letter in front (CLASSES): two bytes for each length of a code: how many there are, and where the symbol of the first
// one stands in the table; behind them the symbols, short codes first.
const fs = require('fs'), letters = require('./letters.js'), OUT = 'build/';
const GROUPS = ['ru uk bg mk be kk mn', 'el', 'th', 'am', 'ka', 'hy', 'bn', 'hi mr', 'zh zh-tw', 'ko', 'vi', 'ja', 'ar fa ur', 'he'];     // scripts that share a list of pictures; all others: the first list
const MODELS = [/^(?!)/, /^(ru|uk|bg|mk|be|kk|mn|el|ka|hy)$/, /^(he|ar|fa|ur)$/, /^(ja|ko|zh|zh-tw|th|hi|mr|bn|am)$/]; // where the search for the best tables begins
const CLASSES = ['_$-', '15F9LP', '', 'RSV,*:TW!/?', '#'];                          // _ blank, $ end, # own letters; all others: the third class
const DEPTH = 1, WINDOW = 0xd00;   // parents, but no parents of parents: then a language needs two pieces at most; places in src/unlang.s
const inc = fs.readFileSync(OUT + 'gfx.inc', 'utf8'), C = (n) => +new RegExp('^' + n + ' = (\\d+)', 'm').exec(inc)[1];
const SLOT = C('CH_SLOT'), SLOTS = C('LETTER_SLOTS'), COUNT = C('TEXT_COUNT'), EXTRA = C('EXTRA_LETTERS'), CENTRED = C('CENTRED'), BYTES = C('TEXT_BYTES');
const LANGS = /^LANGS = (.*)/m.exec(fs.readFileSync('Makefile', 'utf8'))[1].trim().split(' ');
const names = [...fs.readFileSync(`src/texts/${LANGS[0]}.txt`, 'utf8').matchAll(/^(\w+)\s*=\s"/gm)].map((m) => m[1]);
if (names.length !== COUNT + 2 || names.slice(-2).join() !== 'name,best') throw new Error('langpack.js: "name" and "best" must be the last two texts');
const MESSAGES = COUNT + 2, END = SLOT - 64, OWN = END + 1, NEW = 243, ESC = 244, LEN = 245, SAME = 16, NEAR = 17, NEAR_BITS = 3;
const chars = [...fs.readFileSync(OUT + 'chars.bin')], charAt = (c) => chars.slice(c * 8, c * 8 + 8), blank = new Array(8).fill(0).join();
const spare = [...letters.SPARE].map((c) => { const g = letters.glyph(c).join(); for (let i = 65; i < SLOT; i++) if (charAt(i).join() === g) return i; });
if (spare.some((c) => !c || charAt(c)[0])) throw new Error('langpack.js: a spare letter uses its top row');
const lenSym = (l) => l < 10 ? l - 2 : l < 18 ? 8 : l < 34 ? 9 : 10, LEN_FROM = [2, 3, 4, 5, 6, 7, 8, 9, 10, 18, 34], LEN_BITS = [0, 0, 0, 0, 0, 0, 0, 0, 3, 4, 7], LEN_MAX = 161;
const symbolOf = (c) => c === '_' ? 0 : c === '$' ? END : c === '#' ? OWN : /[A-Z]/.test(c) ? c.charCodeAt(0) - 64 : (() => { const g = letters.glyph(c).join(); for (let i = 65; i < SLOT; i++) if (charAt(i).join() === g) return i - 64; throw new Error('class of ' + c); })();
const classOf = new Array(OWN + 1).fill(2); CLASSES.forEach((t, i) => [...t].forEach((c) => { classOf[symbolOf(c)] = i; })); const NC = CLASSES.length, cls = (b) => classOf[Math.min(b, OWN)];

// ---- the language files, taken apart -------------------------------------------------------------------------------------------
function plain(l) { // the three parts of a file, as the game unpacks them
  const b = [...fs.readFileSync(`${OUT}lang-${l}.prg`)].slice(6), parts = []; let p = 0;
  for (let k = 0; k < 3; k++) { const o = []; let t; while ((t = b[p++])) { if (t < 0x40) for (; t; t--) o.push(b[p++]); else { const d = b[p++]; for (let i = t - 0x7d; i; i--) o.push(o[o.length - d]); } } parts.push(o); } return parts; }
const RAW = Object.fromEntries(LANGS.map((l) => [l, plain(l)])), PICS = {};
for (const l of LANGS) { const [front, block, title] = RAW[l], pic = { 0: blank }; for (let i = 65; i < SLOT; i++) pic[i] = charAt(i).join();
  for (let i = 0; i < SLOTS; i++) pic[SLOT + i] = front.slice(i * 8, i * 8 + 8).join();
  const size = block[BYTES - 1] & 15, instead = block[BYTES - 1] >> 4, tail = (i) => { const q = BYTES - 1 - size * (i + 1), g = block.slice(q, q + size); if (size < 8) g.unshift(0); return g.join(); };
  for (let i = 0; i < EXTRA && BYTES - 1 - size * (i + 1) >= 0; i++) pic[EXTRA - i] = tail(i); for (let i = 0; i < instead; i++) pic[spare[i]] = tail(EXTRA + i);
  const m = []; let p = 0; while (m.length < COUNT) { const t = []; for (;;) { const v = block[p++]; if (v === CENTRED) { p++; continue; } t.push(pic[v & 127]); if (v & 128) break; } m.push(t); }
  for (const t of [title.slice(0, 24), title.slice(24)]) { const x = t.map((v) => v & 127); let a = 0, e = 24; while (e && !x[e - 1]) e--; while (a < e && !x[a]) a++; m.push(x.slice(a, e).map((v) => pic[v])); }
  PICS[l] = m; }

// ---- lists of pictures -------------------------------------------------------------------------------------------------------------
const baseOf = new Map([[blank, 0]]); for (let i = 65; i < SLOT; i++) baseOf.set(charAt(i).join(), i - 64);
const grouped = new Set(GROUPS.flatMap((g) => g.split(' '))), lists = [LANGS.filter((l) => !grouped.has(l)), ...GROUPS.map((g) => g.split(' ').filter((l) => LANGS.includes(l)))].filter((g) => g.length), listOf = {}; lists.forEach((g, i) => g.forEach((l) => { listOf[l] = i; }));
// Numbers in the order in which they are first needed when parents come before their children.
function number(par) { const map = lists.map(() => new Map()), codes = {}, fresh = {}, first = {}, kids = {}; for (const l of LANGS) (kids[par[l]] = kids[par[l]] || []).push(l);
  const go = (l) => { const m = map[listOf[l]], out = [], f = new Set(); first[l] = OWN + m.size; for (const t of PICS[l]) { for (const g of t) { if (baseOf.has(g)) out.push(baseOf.get(g)); else { if (!m.has(g)) { m.set(g, OWN + m.size); f.add(out.length); } out.push(m.get(g)); } } out.push(END); }
    if (OWN + m.size > NEW) throw new Error(`langpack.js: ${m.size} different letters in the list of ${l}: move a language to another one (GROUPS)`); codes[l] = out; fresh[l] = f; for (const k of kids[l] || []) go(k); };
  for (const l of kids[''] || []) go(l); return { codes, fresh, first, map }; }

if (lists.length > 16) throw new Error('langpack.js: 16 lists of pictures are the most');

// ---- Huffman tables -------------------------------------------------------------------------------------------------------------------
function lengths(counts) { const e = [...counts].filter(([, v]) => v > 0); if (!e.length) return new Map(); if (e.length === 1) return new Map([[e[0][0], 1]]); const L = new Map(e.map(([k]) => [k, 0])), h = e.map(([k, v]) => ({ v, k: [k] }));
  while (h.length > 1) { h.sort((a, b) => b.v - a.v || b.k[0] - a.k[0]); const a = h.pop(), b = h.pop(), k = [...a.k, ...b.k]; for (const s of k) L.set(s, L.get(s) + 1); h.push({ v: a.v + b.v, k }); } return L; }
function table(counts, escape = true) { let direct = new Map(counts), escapes = 0; direct.delete(ESC);
  for (let r = 0; escape && r < 3; r++) { const m = new Map(direct); if (escapes) m.set(ESC, escapes); const L = lengths(m), e = L.get(ESC) || 9, d = new Map(); let n = 0; // what is rare costs less without a place in the table
    for (const [k, v] of counts) { if (k === ESC) continue; const l = direct.has(k) ? L.get(k) : 20; if (k >= NEW || v >= 3 || v * (e + 8 - Math.min(l, e + 8)) > 8) d.set(k, v); else n += v; } direct = d; escapes = n; }
  if (escape) direct.set(ESC, Math.max(1, escapes)); const L = lengths(direct), max = Math.max(1, ...L.values()), list = [...L].sort((a, b) => a[1] - b[1] || a[0] - b[0]), n = new Array(max).fill(0); for (const [, l] of list) n[l - 1]++;
  const code = new Map(); let c = 0, before = 0; for (const [s, l] of list) { c <<= l - before; before = l; code.set(s, [c++, l]); } return { L, code, esc: L.get(ESC), bytes: [...n.flatMap((v, i) => [v, 2 * max + n.slice(0, i).reduce((x, y) => x + y, 0)]), ...list.map(([s]) => s)] }; }
const literal = (t, s) => { const v = t.L.get(s); return v === undefined ? (s >= NEW ? 1000 : t.esc + 8) : v; };
const flat = () => ({ T: Array.from({ length: NC }, () => ({ L: { get: (s) => s >= LEN ? 5 : s === END || s === NEW ? 4 : s < OWN ? 5.2 : 8 }, esc: 9 })), D: [0, 1].map(() => new Array(18).fill(3.5)) });
const none = () => ({ lit: Array.from({ length: NC }, () => new Map()), d: [0, 1].map(() => new Array(18).fill(0)) });
const train = (st) => { const T = st.lit.map((m) => table(m)), Dt = st.d.map((a) => table(new Map(a.map((v, i) => [i, v + .01])), false)); return { T, Dt, D: Dt.map((t) => Array.from({ length: 18 }, (_, i) => t.L.get(i))) }; };

// ---- the cheapest way to write a sequence: "seq" behind "win"; starts = where the texts begin in both ----------------------------------
function parse(win, seq, starts, parent, fresh, M, contexts, st) {
  const buf = [...win, ...seq], w = win.length, n = seq.length, text = new Int32Array(buf.length + 1).fill(-1); starts.forEach((v, i) => { text[v] = i; }); const last = (p, d) => parent && text[p] >= 0 && text[p] < parent.length ? p - parent[text[p]] : d;
  const cost = new Float64Array(n + 1).fill(Infinity), from = new Array(n + 1), rep = new Int32Array(n + 1), places = new Map(); cost[0] = 0; rep[0] = last(w, 0);
  const add = (i) => { const k = buf[i] * 256 + buf[i + 1]; let a = places.get(k); if (!a) places.set(k, a = []); a.push(i); }; for (let i = 0; i + 1 < w; i++) add(i); const near = 1 << NEAR_BITS - 1;
  for (let i = 0; i < n; i++) { const p = w + i, c = cost[i], k = contexts ? cls(i ? buf[p - 1] : END) : 0, t = M.T[k], R = rep[i], at = text[p] >= 0 ? 1 : 0;
    { const s = fresh && fresh.has(i) ? NEW : buf[p], v = c + literal(t, s); if (v < cost[i + 1]) { cost[i + 1] = v; from[i + 1] = [0, s, k]; rep[i + 1] = last(p + 1, R); } }
    const a = i + 1 < n && places.get(buf[p] * 256 + buf[p + 1]);
    if (a) { const best = new Map(); for (let j = a.length - 1; j >= 0; j--) { const q = a[j], d = p - q; let m = 2; while (p + m < buf.length && m < LEN_MAX && buf[q + m] === buf[p + m]) m++;
        let ds, dc; if (d === R) { ds = SAME; dc = M.D[at][SAME]; } else { ds = 31 - Math.clz32(d); dc = M.D[at][ds] + ds; const e = d - R; if (R && e >= -near && e <= near && M.D[at][NEAR] + NEAR_BITS < dc) { ds = NEAR; dc = M.D[at][NEAR] + NEAR_BITS; } }
        for (let x = m; x >= 2; x--) { const b = best.get(x); if (b !== undefined && b[0] <= dc) break; best.set(x, [dc, ds, d]); } }
      for (const [m, [dc, ds, d]] of best) { const y = lenSym(m), v = c + dc + literal(t, LEN + y) + LEN_BITS[y]; if (v < cost[i + m]) { cost[i + m] = v; from[i + m] = [m, d, k, ds, at, R]; rep[i + m] = last(p + m, d); } } }
    if (p > 0) add(p - 1); }
  const tokens = []; for (let i = n; i; i -= from[i][0] || 1) tokens.push(from[i]); tokens.reverse();
  if (st) for (const f of tokens) { const m = st.lit[f[2]], s = f[0] ? LEN + lenSym(f[0]) : f[1]; m.set(s, (m.get(s) || 0) + 1); if (f[0]) st.d[f[4]][f[3]]++; }
  return { bits: cost[n], tokens }; }
const chainOf = (par, l) => { const o = []; for (let q = par[l]; q; q = par[q]) o.unshift(q); return o; }, beginnings = (seq, at) => { const o = [at]; seq.forEach((s, i) => { if (s === END) o.push(at + i + 1); }); return o; };
function text(l, chain, N, M, st) { const win = []; let parent = null; for (const a of chain) { parent = beginnings(N.codes[a], win.length); win.push(...N.codes[a]); } return parse(win, N.codes[l], beginnings(N.codes[l], win.length), parent, N.fresh[l], M, true, st); }

// ---- who is whose parent: the cheapest tree that is not too deep (simulated annealing, always the same numbers) ----------------------------
function tree(cost, depth) { const n = LANGS.length, par = new Int32Array(n).fill(-1), table = LANGS.map((l) => LANGS.map((p) => cost[l][p] === undefined ? Infinity : cost[l][p])), alone = LANGS.map((l) => cost[l]['']), price = (l, p) => p < 0 ? alone[l] : table[l][p];
  let now = alone.reduce((a, b) => a + b, 0), best = par.slice(), least = now, seed = 1; const rnd = () => (seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff;
  for (let i = 0; depth && i < 300000; i++) { const T = 480 * 0.99995 ** i + 2, l = rnd() * n | 0, p = rnd() < .1 ? -1 : rnd() * n | 0; if (p === par[l] || p === l || price(l, p) === Infinity) continue; const d = price(l, p) - price(l, par[l]); if (d > 0 && rnd() >= Math.exp(-d / T)) continue;
    if (p >= 0) { let deep = 1, high = 0, q = p; while (par[q] >= 0 && q !== l) { q = par[q]; deep++; } if (q === l) continue; for (let k = 0; k < n; k++) { let h = 0; q = k; while (q >= 0 && q !== l) { q = par[q]; h++; } if (q === l && h > high) high = h; } if (deep + high > depth) continue; }
    par[l] = p; now += d; if (now < least - 1e-6) { least = now; best = par.slice(); } }
  return Object.fromEntries(LANGS.map((l, i) => [l, best[i] < 0 ? '' : LANGS[best[i]]])); }
function fit(par, models, rounds, given, free = true) { const N = number(par); let Ms = given || models.map(flat), of = {}, bits; for (const l of LANGS) of[l] = Math.max(0, models.findIndex((m) => m.test(l)));
  for (let r = 0; r < rounds; r++) { const st = models.map(none); bits = 0; for (const l of LANGS) { const c = chainOf(par, l); if (free && r > 1 && models.length > 1) { let b = null; Ms.forEach((M, k) => { const v = text(l, c, N, M).bits; if (!b || v < b[0]) b = [v, k]; }); of[l] = b[1]; } bits += text(l, c, N, Ms[of[l]], st[of[l]]).bits; }
    Ms = st.map(train); }
  return { par, N, Ms, of, bits }; }
function pairs({ N, Ms: M, of }) { const cost = {};
  for (const l of LANGS) { cost[l] = { '': text(l, [], N, M[of[l]]).bits }; for (const p of lists[listOf[l]]) if (p !== l) cost[l][p] = text(l, [p], N, M[of[l]]).bits; } return cost; }

// ---- pictures: the same way of writing. A row is turned and changed so that the numbers from NEW on stay free ------------------------------------
const turn = (v) => (v >> 1) | ((v & 1) << 7), back = (v) => ((v << 1) & 255) | (v >> 7);
function pictures(N) { const rows = N.map.map((m) => [...m.keys()].flatMap((g) => g.split(',').map(Number))), base = Array.from({ length: SLOT - 65 }, (_, i) => charAt(i + 65)).flat(), used = new Set([...base, ...rows.flat()].map(turn)); let key = -1;
  for (let k = 0; k < 256 && key < 0; k++) if (Array.from({ length: 256 - NEW }, (_, i) => (NEW + i) ^ k).every((v) => !used.has(v))) key = k; if (key < 0) throw new Error('langpack.js: no way to write the rows of the pictures');
  const code = (a) => a.map((v) => turn(v) ^ key), win = code(base), seqs = rows.map(code); let M = flat(), bits = 0, tokens; for (let r = 0; r < 5; r++) { const st = none(); tokens = seqs.map((s) => parse(win, s, [], null, null, M, false, st).tokens); M = train({ lit: st.lit, d: st.d }); }
  return { key, seqs, M, tokens: seqs.map((s) => parse(win, s, [], null, null, M, false).tokens), win }; }

// ---- bits -------------------------------------------------------------------------------------------------------------------------------------------
class Bits { constructor() { this.a = []; this.n = 0; } put(v, n) { while (n--) { if (!(this.n & 7)) this.a.push(0); if (v >> n & 1) this.a[this.a.length - 1] |= 128 >> (this.n & 7); this.n++; } } }
function write(head, tokens, M) { const b = new Bits(); for (const [m, x, k, ds, at, R] of tokens) { const t = M.T[k]; if (!m) { const c = t.code.get(x); if (c) b.put(...c); else { b.put(...t.code.get(ESC)); b.put(x, 8); } continue; }
    const y = lenSym(m); b.put(...t.code.get(LEN + y)); b.put(m - LEN_FROM[y], LEN_BITS[y]); b.put(...M.Dt[at].code.get(ds)); if (ds < SAME) b.put(x - (1 << ds), ds); else if (ds === NEAR) b.put(x - R < 0 ? x - R + 4 : x - R + 3, NEAR_BITS); }
  return [...head, ...b.a]; }
const modelBytes = (M, one) => { const T = [...M.T.map((t) => one ? M.T[0] : t), ...M.Dt], o = new Array(T.length * 2).fill(0); T.forEach((t, i) => { if (one && i && i < NC) { o[i] = o[0]; o[i + T.length] = o[T.length]; return; } const a = o.length; o[i] = a & 255; o[i + T.length] = a >> 8; o.push(...t.bytes); }); return o; }; // addresses of the tables, low bytes first

// ---- the other way round, as src/unlang.s does it --------------------------------------------------------------------------------------------------
const messageFlags = names.map((n) => (letters.DURING.includes(n) ? 1 : 0) | (['best', 'saving'].includes(n) ? 4 : 0) | (letters.CENTRED.includes(n) ? 8 : 0));
function reader(data) { let p = 2, buf = 0, n = 0; const bit = () => { if (!n) { buf = data[p++]; n = 8; } return buf >> --n & 1; }; return { bit, bits: (k) => { let v = 0; while (k--) v = v * 2 + bit(); return v; } }; }
function unpack(P, l) { const item = P.items, win = [], chain = [l]; while (P.parent[chain[0]] !== 255) chain.unshift(P.parent[chain[0]]);
  const run = (data, contexts, limit, parent) => { const M = item[P.models + (data[0] & 15)], r = reader(data), begin = win.length; let fresh = data[1], own = [win.length], rep = 0, at = 0, before = END, count = 0;
    const symbol = (i) => { let y = M[i] + (M[i + NC + 2] << 8), c = 0; const start = y; for (;;) { c = c * 2 + r.bit(); if (c < M[y]) return M[start + M[y + 1] + c]; c -= M[y]; y += 2; if (y - start > 40) throw new Error('langpack.js: lost'); } };
    const begins = () => { at = 1; if (parent) rep = win.length - parent[count]; }; if (contexts) begins(); const put = (v) => { win.push(v); before = v; at = 0; if (contexts && v === END) { own.push(win.length); count++; begins(); } };
    while (contexts ? count < MESSAGES : win.length - begin < limit) { const s = symbol(contexts ? cls(before) : 0); if (s < NEW) put(s); else if (s === NEW) put(fresh++); else if (s === ESC) put(r.bits(8)); else { let m = LEN_FROM[s - LEN] + r.bits(LEN_BITS[s - LEN]); const d = symbol(NC + at); if (d < SAME) rep = (1 << d) + r.bits(d); else if (d === NEAR) { const e = r.bits(NEAR_BITS); rep += e < 4 ? e - 4 : e - 3; } const q = rep; while (m--) put(win[win.length - q]); if (!at) rep = q; } }
    if (win.length > WINDOW) throw new Error('langpack.js: window too small'); return own; };
  let own = null; for (const a of chain) own = run(item[a], true, 0, own); const seq = win.slice(own[0]), list = item[l][0] >> 4; win.length = 0; win.push(...P.base); const size = P.sizes[list]; run(item[P.pictures + list], false, size, null);
  const row = (id, y) => back(win[P.base.length + (id - OWN) * 8 + y] ^ P.key), flag = {}, order = []; let m = 0; for (const s of seq) { if (s === END) m++; else if (s >= OWN) { if (!(s in flag)) { flag[s] = row(s, 0) ? 2 : 0; order.push(s); } flag[s] |= messageFlags[m] & 5; } }
  const pass = (from, mask, value) => from.filter((s) => (flag[s] & mask) === value); let o = order; if (o.length > SLOTS) o = [...pass(o, 1, 1), ...pass(o, 3, 2), ...pass(o, 3, 0)]; if (o.length > SLOTS + EXTRA) { const x = o.slice(SLOTS); o = [...o.slice(0, SLOTS), ...pass(x, 4, 4), ...pass(x, 4, 0)]; }
  const code = {}; o.forEach((s, i) => { code[s] = i < SLOTS ? SLOT + i : i < SLOTS + EXTRA ? EXTRA + SLOTS - i : spare[i - SLOTS - EXTRA]; }); const front = o.slice(0, SLOTS).flatMap((s) => Array.from({ length: 8 }, (_, y) => row(s, y))); while (front.length < SLOTS * 8) front.push(0);
  const texts = []; { let t = []; for (const s of seq) if (s === END) { texts.push(t); t = []; } else t.push(s >= OWN ? code[s] : s ? s + 64 : 0); } const block = [], title = [];
  texts.forEach((t, i) => { if (i < COUNT) { const left = (40 - t.length) >> 1; if (messageFlags[i] & 8 && left) block.push(CENTRED, left); block.push(...t.slice(0, -1), t.at(-1) | 128); } else { const x = [...new Array((24 - t.length) >> 1).fill(0), ...t]; while (x.length < 24) x.push(0); x[23] |= 128; title.push(...x); } });
  while (block.length < BYTES) block.push(0); const rest = o.slice(SLOTS), instead = Math.max(0, rest.length - EXTRA), tall = rest.some((s) => flag[s] & 2) ? 8 : 7; block[BYTES - 1] = tall + 16 * instead; let p = BYTES - 1;
  for (const g of [...rest.map((s) => Array.from({ length: 8 }, (_, y) => row(s, y))), ...spare.slice(0, instead).map(charAt)]) { p -= tall; g.slice(8 - tall).forEach((v, i) => { block[p + i] = v; }); } return [front, block, title]; }

// ---- all of it ------------------------------------------------------------------------------------------------------------------------------------------
function pack(depth = DEPTH, models = MODELS, quiet) {
  const alone = Object.fromEntries(LANGS.map((l) => [l, ''])), start = fit(alone, models, 4), first = fit(tree(pairs(start), depth), models, 4), best = fit(tree(pairs(first), depth), models, 6, first.Ms), { par, N, Ms, of } = best, Pi = pictures(N);
  const P = { models: LANGS.length, pictures: LANGS.length + models.length + 1, key: Pi.key, sizes: Pi.seqs.map((s) => s.length), base: Pi.win, parent: LANGS.map((l) => par[l] ? LANGS.indexOf(par[l]) : 255) };
  const words = LANGS.map((l) => write([of[l] | listOf[l] << 4, N.first[l]], text(l, chainOf(par, l), N, Ms[of[l]]).tokens, Ms[of[l]])), tables = [...Ms.map((M) => modelBytes(M)), modelBytes(Pi.M, true)], pics = Pi.tokens.map((t) => write([models.length, 0], t, Pi.M)); P.items = [...words, ...tables, ...pics];
  LANGS.forEach((l, i) => { const got = unpack(P, i); got.forEach((part, k) => { const bad = part.findIndex((v, j) => v !== RAW[l][k][j]); if (bad >= 0 || part.length !== RAW[l][k].length) throw new Error(`langpack.js: ${l} does not unpack to the same (part ${k}, byte ${bad})`); }); });
  const sum = (a) => a.reduce((t, x) => t + x.length, 0); P.parts = { texts: sum(words), tables: sum(tables), pictures: sum(pics), directory: LANGS.length }; P.total = sum(P.items) + LANGS.length; P.longest = Math.max(...words.map((w) => w.length), ...pics.map((w) => w.length)); P.par = par; P.of = of;
  P.model = Math.max(...tables.map((t) => t.length)); if (Math.max(...LANGS.map((l) => N.codes[l].length)) > 0x480) throw new Error('langpack.js: a text is too long for its place in src/unlang.s'); return P; }
module.exports = { pack, unpack, LANGS, RAW, fit, tree, pairs, number, pictures, PICS, lists, listOf, table, MODELS, flat, END, OWN };
// node tools/langpack.js --compare: other ways, in bytes for all languages together (takes a minute)
function compare() {
  const { crunch, encode } = require('./pack.js'), lz = require('./lz.js'), xz = (b) => require('child_process').execFileSync('xz', ['-9e', '-c', '--format=raw', '--lzma2=preset=9e,lc=0,pb=0'], { input: Buffer.from(b) }).length, bits = (b) => { const d = Buffer.from(b); return encode(d, crunch(d)).length; }, sum = (f) => LANGS.reduce((t, l) => t + f(l), 0), out = (n, v) => console.log(String(v).padStart(7), (v / single * 100).toFixed(1).padStart(6) + ' %  ' + n);
  const single = sum((l) => fs.statSync(`${OUT}lang-${l}.prg`).size), alone = Object.fromEntries(LANGS.map((l) => [l, ''])), N = number(alone), pics = pictures(N), picBytes = pics.tokens.reduce((t, x) => t + write([0, 0], x, pics.M).length, 0) + modelBytes(pics.M, true).length;
  out('single files, tools/lz.js (today)', single); out('single files, the bitwise packer of tools/pack.js', sum((l) => bits(RAW[l].flat()) + 22));
  out('every picture of a letter once, texts by tools/lz.js', sum((l) => lz.pack([N.codes[l]]).length + 2) + picBytes); out('the same, texts by the bitwise packer', sum((l) => bits(N.codes[l]) + 20) + picBytes);
  { const count = new Map(); for (const l of LANGS) for (const c of N.codes[l]) count.set(c, (count.get(c) || 0) + 1); const t = table(count, false); out('the same, one Huffman table and no copies', Math.round(sum((l) => N.codes[l].reduce((a, c) => a + t.L.get(c), 0) / 8 + 2.5)) + t.bytes.length + picBytes); }
  for (const d of [0, 1, 2]) { const P = pack(d); out(d ? `this packer, up to ${d} parent${d > 1 ? 's' : ''}${d === DEPTH ? ' (chosen)' : ''}` : 'this packer without parents', P.total - LANGS.length + 2 * P.items.length + 2); }
  out('xz, scripts as solid blocks (for comparison)', lists.reduce((t, g) => t + xz(g.flatMap((l) => RAW[l].flat())), 0)); out('xz, everything one solid block (for comparison)', xz(LANGS.flatMap((l) => RAW[l].flat()))); }
if (require.main === module) {
  if (process.argv.includes('--compare')) { compare(); return; }
  const P = pack(), hex = (a) => a.join(','), rows = (n, a) => `${n}:\n${Array.from({ length: Math.ceil(a.length / 24) }, (_, i) => '        .byte ' + a.slice(i * 24, i * 24 + 24).join(',') + '\n').join('')}`;
  // the short list of F3, F5 and F6 (QUICK in the Makefile): file, flag (which country's name, gfx/languages.txt)
  const SHORT = [['hu', 'hu'], ['ur', 'pk'], ['en', 'gb'], ['de', 'de'], ['fr', 'fr'], ['es', 'es'], ['pl', 'pl'], ['zh', 'cn'], ['ru', 'ru']], menu = []; let cont = -1, line = 0;
  for (const l of fs.readFileSync('gfx/languages.txt', 'utf8').split('\n')) { if (!l.trim() || l[0] === '#') continue; if (l[0] === '@') { cont++; line = 0; continue; } const [own, f, g, country] = l.replace(/^>\s*/, '').split('|').map((s) => s.trim()); menu.push({ own, f, g, country, cont, line: line++ }); }
  const chosen = SHORT.map(([f, g]) => { const m = menu.find((x) => x.f === f && x.g === g); if (!m) throw new Error(`langpack.js: ${f}, ${g} is not in gfx/languages.txt`); return m; });
  if (SHORT.map(([f]) => f).join(' ') !== /^QUICK = (.*)/m.exec(fs.readFileSync('Makefile', 'utf8'))[1].trim()) throw new Error('langpack.js: SHORT and QUICK (Makefile) are different');
  const fresh = [], ownNames = chosen.map((m) => letters.compose(m.f, 'name', m.own).map((g) => { if (baseOf.has(g)) return g === blank ? 0 : baseOf.get(g) + 64; let i = fresh.indexOf(g); if (i < 0) i = fresh.push(g) - 1; return SLOT + i; })); if (fresh.length > SLOTS) throw new Error(`langpack.js: ${fresh.length} letters for the names of the short list`);
  let s = `; generated by tools/langpack.js\nCL_MESSAGES = ${MESSAGES}\nCL_END = ${END}\nCL_OWN = ${OWN}\nCL_NEW = ${NEW}\nCL_ESC = ${ESC}\nCL_LEN = ${LEN}\nCL_CLASSES = ${NC}\nCL_KEY = ${P.key}\nCL_LANGUAGES = ${LANGS.length}\nCL_MODELS = ${P.models}\nCL_PICTURES = ${P.pictures}\nCL_ITEMS = ${P.items.length}\nCL_BASE = ${P.base.length}\nCL_MODEL_SIZE = ${P.model}\nCL_STREAM_SIZE = ${P.longest}\n.define CL_SPARE ${spare.join(', ')}\n`;
  s += `.macro cl_tables\n${rows('cl_flags', messageFlags)}${rows('cl_class', classOf)}${rows('cl_parent', P.parent)}.endmacro\n`;
  s += `SHORT_COUNT = ${chosen.length}\n.macro short_list\nshort_language: .byte ${chosen.map((m) => LANGS.indexOf(m.f))}\nshort_continent: .byte ${chosen.map((m) => m.cont)}\nshort_line: .byte ${chosen.map((m) => m.line)}\nshort_names: .byte ${chosen.map((m) => `"${m.country.slice(0, -1)}", '${m.country.at(-1)}' | $80`).join(', ')}\n.endmacro\nOWN_LETTERS = ${fresh.length}\n.macro own_list                          ; the same languages as they call themselves, and the letters for that\nown_names: .byte ${ownNames.flatMap((n) => n.map((c, i) => (i === n.length - 1 ? c | 128 : c)))}\nown_letters: .byte ${fresh.join(',')}\n.endmacro\n`;
  const list = `HOME_ITEM = ${menu.findIndex((m) => LANGS.indexOf(m.f) === 0)}      ; the first language\n.macro menu_languages\n${rows('item_language', menu.map((m) => LANGS.indexOf(m.f)))}.endmacro\n`; s += list; fs.writeFileSync(OUT + 'menu-languages.inc', list); fs.writeFileSync(OUT + 'unlang.inc', s);
  let at = (P.items.length + 1) * 2; const index = [...P.items.map((a) => { const x = at; at += a.length; return x; }), at]; const all = Buffer.from([...index.flatMap((v) => [v & 255, v >> 8]), ...P.items.flat()]); fs.writeFileSync(OUT + 'languages.bin', all);
  // for the disk: the same with an address in front, the letters that every language has, and the mark of the texts (src/langload.s)
  { // the first two languages, and an empty place for another one, ready to be copied: LANG.1, LANG.2, LANG.3 (src/langload.s: "spread")
    const mark = [...fs.readFileSync(OUT + 'reserve.bin')].slice(0, 4), ready = (n, l) => { const [front, block, title] = RAW[l], b = [n, ...mark, ...front.slice(136), ...front.slice(0, 136), ...block, ...title]; return Buffer.from([0x00, 0x20, ...b, b.reduce((a, v) => a ^ v, 0x5a)]); };
    LANGS.slice(0, 2).forEach((l, i) => fs.writeFileSync(`${OUT}lang.${i + 1}.prg`, ready(i, l))); const none = ready(255, LANGS[0]); none.fill(0, 3); none[none.length - 1] = 0; fs.writeFileSync(OUT + 'lang.3.prg', none); }
  fs.writeFileSync(OUT + 'languages.prg', Buffer.concat([Buffer.from([0, 4]), all])); fs.writeFileSync(OUT + 'langs-font.bin', Buffer.from(chars.slice(65 * 8, SLOT * 8)));
  fs.appendFileSync(OUT + 'unlang.inc', `LANGS_BYTES = ${all.length}\nLANGS_BLOCKS = ${Math.ceil((all.length + 2) / 254)}\n.define LANGS_MARK ${[...fs.readFileSync(OUT + 'reserve.bin')].slice(0, 4)}\nLANGS_TABLES_AT = ${index[P.pictures - 1]}\nLANGS_TABLES_SIZE = ${index[P.pictures] - index[P.pictures - 1]}\n.define LANGS_KIND ${P.items.slice(0, LANGS.length).map((a) => a[0])}\n`);
  const single = LANGS.reduce((t, l) => t + fs.statSync(`${OUT}lang-${l}.prg`).size, 0), own = P.items.slice(0, LANGS.length).map((a) => a.length), code = messageFlags.length + classOf.length + LANGS.length;
  console.log(`${LANGS.length} languages: ${single} bytes as single files, ${at} together (${(at / single * 100).toFixed(1)} %): index ${index.length * 2}, texts ${P.parts.texts}, tables ${P.parts.tables}, pictures ${P.parts.pictures}`);
  console.log(`one language: ${Math.round(P.parts.texts / LANGS.length)} bytes on average, ${Math.max(...own)} at most, and once more for its parent; tables up to ${P.model}, pictures up to ${Math.max(...P.items.slice(P.pictures).map((a) => a.length))}; ${code} bytes of small tables with the program`);
}
