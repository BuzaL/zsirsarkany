// Letters of all writing systems, and how a line of text becomes characters of 8 x 8 pixels.
//   glyph(name)        -> 8 numbers, one per row
//   compose(lang, key, text) -> the pictures of the line as they stand on the screen from left to right, as strings "a,b,c,d,e,f,g,h"
//   assign(...)        -> which picture gets which code, see there
// gfx/font*.txt hold drawn letters; gfx/font-*.hex those of the scripts with very many ones ("4E00:" and 8 bytes a line).
const fs = require('fs'), dir = __dirname + '/../gfx/';
const BASE = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ.,:!?*-/', SLOTS = 19, EXTRA = 62, ROOM = 1020, SPARE = 'VFG,TWH'; // SPARE: what a language without the Latin letters may replace, in this order (not those of ROUND, L. and R., which every language shows)
const CENTRED = ['set_back', 'start', 'control1', 'control2', 'open', 'saving', 'turn', 'over', 'survived', 'continue']; // print_at puts the blanks in front of these,
const BLANKS = [];                                                                       // (these would bring their own)
const G = {}, order = [];
for (const f of ['font.txt', ...fs.readdirSync(dir).filter((n) => /^font-.*\.txt$/.test(n)).sort()]) {
  const all = fs.readFileSync(dir + f, 'utf8').split('\n'), L = all.filter((l) => l && l[0] !== '=' && (l[0] !== '#' || /^#+[.# ]{20}/.test(l) || /^[#.]{8}( [#.]{8})*$/.test(l)));
  for (let i = 0; i < L.length; i += 9) { const names = [...L[i].slice(1)], g = L.slice(i + 1, i + 9).map((r) => r.split(' ')); if (L[i][0] !== '@') throw new Error(`${f}: @ expected: ${L[i]}`);
    names.forEach((n, k) => { const r = g.map((x) => x[k]); if (r.length !== 8 || r.some((x) => !x || x.length !== 8)) throw new Error(`${f}: bad letter ${n}`); order.push(n); G[n] = r.map((x) => [...x].reduce((v, c) => v * 2 + (c === '#' ? 1 : 0), 0)); }); }
  for (const l of all) if (l[0] === '=') { const p = [...l.slice(1)]; for (let i = 0; i < p.length; i += 2) { if (!G[p[i]]) throw new Error(`${f}: = ${p[i]} is not drawn`); G[p[i + 1]] = G[p[i]]; } } }
const hexes = {}; const hex = (n) => hexes[n] = hexes[n] || (fs.existsSync(dir + `font-${n}.hex`) ? Object.fromEntries(fs.readFileSync(dir + `font-${n}.hex`, 'utf8').split('\n').filter((l) => /^[0-9A-F]+:/.test(l)).map((l) => { const [a, b] = l.split(':'); return [String.fromCodePoint(parseInt(a, 16)), b.match(/../g).map((x) => parseInt(x, 16))]; })) : {});
const HEX = { ja: 'ja', ko: 'ko', zh: 'zh', 'zh-tw': 'tw', am: 'am' }, RTL = { he: 1, ar: 1, fa: 1, ur: 1 }, JOINED = { ar: 1, fa: 1, ur: 1 }, HANGING = { hi: 1, mr: 1, bn: 1 };
const glyph = (c, lang) => { const h = HEX[lang] && hex(HEX[lang])[c]; const g = G[c] || h; if (!g) throw new Error(`no letter "${c}" (U+${c.codePointAt(0).toString(16)})`); return g; };

// ---- Arabic: the shape of a letter depends on its neighbours -----------------------
const FORMS = {}; // letter -> alone, end, beginning, middle; without the last two it never joins the next one
for (const [c, f] of Object.entries({ 'ء': 'ﺀ', 'آ': 'ﺁ', 'أ': 'ﺃﺄ', 'إ': 'ﺇ', 'ا': 'ﺍﺎ', 'ب': 'ﺏﺐﺑﺒ', 'ة': 'ﺓﺔ', 'ت': 'ﺕﺖﺗﺘ', 'ث': 'ﺙﺚﺛﺜ', 'ج': 'ﺝﺞﺟﺠ', 'ح': 'ﺡﺢﺣﺤ', 'خ': 'ﺥﺦﺧﺨ', 'د': 'ﺩﺪ', 'ذ': 'ﺫﺬ', 'ر': 'ﺭﺮ', 'ز': 'ﺯﺰ', 'س': 'ﺱﺲﺳﺴ',
  'ش': 'ﺵﺶﺷﺸ', 'ص': 'ﺹﺺﺻﺼ', 'ض': 'ﺽﺾﺿﻀ', 'ط': 'ﻁﻂﻃﻄ', 'ظ': 'ﻅﻆﻇﻈ', 'ع': 'ﻉﻊﻋﻌ', 'غ': 'ﻍﻎﻏﻐ', 'ف': 'ﻑﻒﻓﻔ', 'ق': 'ﻕﻖﻗﻘ', 'ك': 'ﻙﻚﻛﻜ', 'ل': 'ﻝﻞﻟﻠ', 'م': 'ﻡﻢﻣﻤ', 'ن': 'ﻥﻦﻧﻨ', 'ه': 'ﻩﻪﻫﻬ', 'و': 'ﻭﻮ', 'ى': 'ﻯﻰ', 'ي': 'ﻱﻲﻳﻴ', 'ئ': 'ﻯﻰﺋﺌ',
  'پ': 'ﭖﭗﭘﭙ', 'چ': 'ﭺﭻﭼﭽ', 'ژ': 'ﮊﮋ', 'ک': 'ﮎﮏﮐﮑ', 'گ': 'ﮒﮓﮔﮕ', 'ی': 'ﯼﯽﯾﯿ', 'ٹ': 'ﭦﭧﭨﭩ', 'ڈ': 'ﮈﮉ', 'ڑ': 'ﮌﮍ', 'ں': 'ﮞﮟ', 'ے': 'ﮮﮯ', 'ہ': 'ﮦﮧﮨﮩ', 'ھ': 'ﮪﮫﮬﮭ', 'ؤ': 'ﻭﻮ', '\u0001': 'ﻻﻼ' })) FORMS[c] = [...f];
const ZWNJ = '\u200c'; // Persian: ends a join inside a word, takes no room
const shape = (t) => { const s = [...t.replace(/لا/g, '\u0001')], o = []; for (let i = 0; i < s.length; i++) { const f = FORMS[s[i]]; if (s[i] === ZWNJ) continue; if (!f) { o.push(s[i]); continue; }
  const before = i > 0 && FORMS[s[i - 1]] && FORMS[s[i - 1]].length === 4 && f.length > 1, after = f.length === 4 && i + 1 < s.length && FORMS[s[i + 1]] && FORMS[s[i + 1]].length > 1; o.push(f[(before ? 1 : 0) + (after ? 2 : 0)]); } return o; };
const rtl = (c) => /[\u0590-\u08ff\ufb1d-\ufdff\ufe70-\ufeff\u0001\u200c]/.test(c);
// Written from right to left: the line is turned round, but numbers and Latin words in it are not. The four border lines
// (key ...line, ...title) have fixed places, there only every word group is turned round.
const visual = (key, t) => { const runs = []; for (const m of t.match(/[A-Z0-9]+(?:[ .:,/-][A-Z0-9]+)*|[^A-Z0-9]/g) || []) runs.push(m); const s = (r) => r.flatMap((x) => /^[A-Z0-9]/.test(x) ? [...x] : [x]);
  if (!/(line|title)$/.test(key)) return s(runs.reverse()); const o = []; for (let i = 0; i < runs.length;) { if (!rtl(runs[i])) { o.push(runs[i++]); continue; } let j = i; for (let k = i; k < runs.length && (rtl(runs[k]) || (runs[k] === ' ' && runs[k + 1] !== ' ')); k++) if (rtl(runs[k])) j = k + 1; o.push(...runs.slice(i, j).reverse()); i = j; } return s(o); };

// ---- Thai: vowels and tones above and below share the cell of their consonant ---------------
const UP = /[\u0e31\u0e34-\u0e37\u0e47-\u0e4e]/, LOW = /[\u0e38-\u0e3a]/;
const thai = (t) => { const o = []; for (const c of t) if (o.length && (UP.test(c) || LOW.test(c))) o[o.length - 1] += c; else o.push(c); return o; };
const thaiGlyph = (cl) => { const [b, ...m] = [...cl], low = m.some((c) => LOW.test(c)), tone = m.find((c) => /[\u0e48-\u0e4b]/.test(c)), vowel = m.find((c) => UP.test(c) && c !== tone), g = [...glyph(b)];
  if (low) { g.splice(0, 2); g.push(0, 0); }                                           // room below: two rows up
  const put = (c, d) => glyph(c).forEach((v, y) => { if (v) g[y + d] |= v; });
  if (tone && vowel) { put(vowel, 1); g[0] |= { '\u0e48': 4, '\u0e49': 14 }[tone] || 10; } else for (const c of m) if (UP.test(c)) put(c, 0); // a tone over a vowel has only one row left
  for (const c of m) if (LOW.test(c)) put(c, 0); return g; };

// ---- Hindi, Marathi, Bengali: one cell for a consonant with the signs above and below it, one for each sign beside it -------
// Without joined pairs of consonants: the first of two loses its vowel by the sign below it (virama). r before and after another
// consonant are signs of their own. A sign below makes the letter one row shorter (E000 + ..., E100 + ...).
const HANG = { dev: { from: 0x900, up: '\ue0f1', down: '\ue0f0', short: 0xe000, r: 'र', virama: '्', above: 'ेैंँॅ', below: 'ुूृ्', before: 'ि', parts: { 'ो': 'ाे', 'ौ': 'ाै', 'ॉ': 'ाॅ', 'ॲ': 'अॅ' } },
  ben: { from: 0x980, up: '\ue1f1', down: '\ue1f0', short: 0xe100, r: 'র', virama: '্', above: 'ঁ', below: 'ুূৃ্', before: 'িেৈ', around: { 'ো': 'ো', 'ৌ': 'ৌ' }, y: 'য', y2: '\ue1f2', parts: {} } };
const hanging = (lang, t) => { const S = lang === 'bn' ? HANG.ben : HANG.dev, s = [...t.normalize('NFC').replace(/ড\u09bc/g, '\u09dc').replace(/ঢ\u09bc/g, '\u09dd').replace(/য\u09bc/g, '\u09df').replace(/./gu, (c) => S.parts[c] || c)], o = []; const cons = (c) => c && c.length === 1 && c.charCodeAt(0) >= S.from + 0x15 && c.charCodeAt(0) <= S.from + 0x39 || /[\u0958-\u095f\u09dc-\u09df]/.test(c || '');
  for (let i = 0; i < s.length;) { if (!cons(s[i])) { const c = s[i++]; if (S.above.includes(c) && o.length) o[o.length - 1] += c; else o.push(c); continue; }
    const cells = []; let reph = false; if (s[i] === S.r && s[i + 1] === S.virama && cons(s[i + 2])) { reph = true; i += 2; }
    let cur = s[i++]; for (;;) { if (s[i] === S.virama && s[i + 1] === S.r) { cur += S.down; i += 2; } else if (s[i] === S.virama && S.y && s[i + 1] === S.y) { cells.push(cur); cur = S.y2; i += 2; } else if (s[i] === S.virama && cons(s[i + 1])) { cells.push(cur + S.virama); cur = s[i + 1]; i += 2; } else if (s[i] && (S.above + S.below).includes(s[i])) cur += s[i++]; else break; }
    if (reph) cur += S.up; cells.push(cur); if (s[i] && S.around && S.around[s[i]]) { const [l, r] = S.around[s[i++]]; cells.unshift(l); cells.push(r); } else if (s[i] && S.before.includes(s[i])) cells.unshift(s[i++]); o.push(...cells); } return o; };
const hangingGlyph = (lang, cl) => { const S = lang === 'bn' ? HANG.ben : HANG.dev, [b, ...m] = [...cl], low = m.some((c) => (S.below + S.down).includes(c)), short = String.fromCharCode(S.short + b.charCodeAt(0) - S.from), g = [...(low && G[short] ? G[short] : glyph(b))]; for (const c of m) glyph(c).forEach((v, y) => { g[y] |= v; }); return g; };

const base = (lang) => lang === 'zh-tw' ? lang : lang.split('-')[0], TONES = { 'Ẹ\u0301': '\ue200', 'Ẹ\u0300': '\ue201', 'Ọ\u0301': '\ue202', 'Ọ\u0300': '\ue203' }; // Yoruba: no single code
const names = (lang, key, text) => { const l = base(lang); if (JOINED[l]) return visual(key, text.split(/( )/).map((w) => shape(w).join('')).join('')); // shape in reading order first
  if (RTL[l]) return visual(key, text); if (l === 'th') return thai(text); if (HANGING[l]) return hanging(l, text); if (l === 'yo') text = text.normalize('NFC').replace(/[ẸỌ][\u0300\u0301]/g, (x) => TONES[x]); return [...text]; };
const picture = (lang, n) => n === ' ' ? '0,0,0,0,0,0,0,0' : ([...n].length > 1 ? (HANGING[base(lang)] ? hangingGlyph(base(lang), n) : thaiGlyph(n)) : glyph(n, base(lang))).join();
const compose = (lang, key, text) => { const l = names(lang, key, text).map((n) => picture(lang, n)); return key !== 'round' ? l : RTL[lang] ? ['', ''].map(() => picture('en', ' ')).concat(l) : l.concat([1, 2].map(() => picture('en', ' '))); }; // (room for its number, see print_round in hud.s)

// ---- codes --------------------------------------------------------------------------------------
// common: picture -> code of the letters that every language has. A language brings SLOTS more, which are always there, and up to
// EXTRA more that share their room with the pictures of a round (codes 1 to EXTRA in a text, see "letter" in screen.s): the
// texts of a round itself (DURING) must do without them. They travel behind the texts, with 7 rows each if none uses the top row.
// A few more can replace the letters of SPARE.
const DURING = ['hole', 'turn', 'lowline'];
const PAGE = ['best', 'saving'];                                                      // on the page where names are entered
const assign = (common, lines) => { const need = new Map(); for (const [k, line] of lines) for (const p of line) if (!(p in common)) { const n = need.get(p) || { p, during: false, tall: +p.split(',')[0] > 0, count: 0 }; n.count++; if (DURING.includes(k)) n.during = true; need.set(p, n); }
  const all = [...need.values()], first = all.filter((n) => n.during), few = all.length <= SLOTS, rest = all.filter((n) => !n.during).sort((a, b) => b.tall - a.tall || 0), slots = few ? all : [...first, ...rest].slice(0, SLOTS), extra = few ? [] : [...first, ...rest].slice(SLOTS);
  if (all.length > SLOTS + EXTRA) { const page = new Set(lines.filter(([k]) => PAGE.includes(k)).flatMap(([, l]) => l)); extra.sort((a, b) => page.has(b.p) - page.has(a.p)); } // these must not replace Latin letters
  const used = new Set(lines.flatMap(([, l]) => l)); let spare = 0; while (spare < SPARE.length && !used.has(glyph(SPARE[spare]).join())) spare++;
  return { slots: slots.map((n) => n.p), extra: extra.slice(0, EXTRA).map((n) => n.p), instead: extra.slice(EXTRA).map((n) => n.p), spare, latin: extra.slice(EXTRA).map((_, i) => glyph(SPARE[i]).join()), size: extra.some((n) => n.tall) || (extra.length > EXTRA && [...SPARE].some((c) => glyph(c)[0])) ? 8 : 7, during: first.length, count: all.length }; };
module.exports = { SPARE, CENTRED, BLANKS, order, BASE, SLOTS, EXTRA, ROOM, DURING, glyph, compose, names, picture, assign, G };
