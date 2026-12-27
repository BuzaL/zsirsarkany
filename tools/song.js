// The whole piece: joins the four parts in tools/song/ (notes, chords, sections, tempo are written there)
// and works out times, drums and arpeggios. The page, the MIDI, the SID data and the game all read this.
// The syntax of the bars is explained in song/common.js.
//
// Which lead-in, win tune and menu tune are built in is chosen in src/config.inc (LEAD_IN, WIN_TUNE, MENU_TUNE).
// An environment variable of the same name wins over the file: that is how tools/variants.py builds them all.
const config = require('fs').readFileSync(require('path').join(__dirname, '../src/config.inc'), 'utf8');
const choose = (name, list) => {
  const n = +(process.env[name] ?? config.match(new RegExp(`^${name}\\s*=\\s*(\\d+)`, 'm'))?.[1]);
  if (!list[n]) throw Error(`${name} = ${n}: there are only ${Object.keys(list).join(', ')}`);
  return list[n];
};
const PARTS = [
  { id: 'slow', sections: [...choose('LEAD_IN', require('./song/1-leadin.js')), ...require('./song/1-slow.js')] },
  { id: 'fast', sections: require('./song/2-fast.js') },
  { id: 'hole', sections: require('./song/3-hole.js') },
  { id: 'end', sections: require('./song/4-end.js') },
  // Not played by the piece itself: the game starts these two on its own, and they go round.
  { id: 'win', extra: true, sections: choose('WIN_TUNE', require('./song/5-win.js')) },
  { id: 'menu', extra: true, sections: choose('MENU_TUNE', require('./song/6-menu.js')) },
];
// The kinds of sections, in the order of the columns in src/music/instruments.s and src/game/level.s.
const FEELS = ['start', 'field', 'zig', 'field2', 'hole', 'horizon', 'void', 'over', 'win', 'menu'];
const SONG = {
  title: 'Zsírsárkány',
  tempo: 160,
  sig: { B: -1 }, // D minor
  sections: [], // { from: first bar, name, rate, feel }
  bars: [],
  scenes: {}, // first bar -> name
  rit: {}, // beat -> rate, where the tempo changes inside a section
};
let SWALLOW; // the bar in which everything falls
for (const part of PARTS) {
  part.from = part.loop = SONG.bars.length; // loop: where it goes on after its last bar
  for (const { name, rate, rateEnd, feel, fall, bars, loop, slide, arp, drums } of part.sections) {
    if (!FEELS.includes(feel)) throw Error(`section ${name}: unknown feel "${feel}"`);
    const from = SONG.bars.length, beats = bars.length * 4;
    if (rateEnd) for (let b = 0; b < beats; b++) SONG.rit[from * 4 + b] = rate + (rateEnd - rate) * b / (beats - 1);
    if (fall) { SWALLOW = from + bars.length - 1; fall.forEach((r, i) => { SONG.rit[SWALLOW * 4 + i] = r; }); }
    if (loop) part.loop = from;
    SONG.sections.push({ from, name, rate, feel, slide, arp, drums }); SONG.scenes[from] = name; SONG.bars.push(...bars);
  }
  part.end = SONG.bars.length;
}
const MAIN_BARS = PARTS.filter((p) => !p.extra).at(-1).end; // the piece from beginning to end, without the extras
const sectionOf = (bar) => SONG.sections.filter((s) => s.from <= bar).pop();
const lastBar = (bar) => !SONG.bars[bar + 1] || SONG.scenes[bar + 1] !== undefined; // of its section
// Beats to seconds and back, since every section has its own speed.
const rateAt = (beat) => SONG.rit[beat] ?? sectionOf(Math.floor(beat / 4)).rate;
const GRID = [0]; // start of every beat in seconds, at the written tempo
for (let b = 0; b < SONG.bars.length * 4; b++) GRID.push(GRID[b] + 60 / (SONG.tempo * rateAt(b)));
const secAt = (beat) => {
  const i = Math.min(Math.floor(beat), GRID.length - 2);
  return GRID[i] + (beat - i) * (GRID[i + 1] - GRID[i]);
};
const beatAt = (sec) => {
  if (sec >= GRID.at(-1)) return GRID.length - 1;
  let i = 0; while (GRID[i + 1] <= sec) i++;
  return i + (sec - GRID[i]) / (GRID[i + 1] - GRID[i]);
};
const parseVoice = (s) => {
  let at = 0;
  return s.split(' ').map((t) => {
    const [p, d] = t.split(':');
    const e = { at, len: +d, notes: p === 'r' ? [] : p.split('+') };
    at += e.len;
    return e;
  });
};
const parsePitch = (n) => {
  const [, step, acc, oct] = n.match(/^([A-G])([#b]?)(\d)$/);
  const alter = acc === '#' ? 1 : acc === 'b' ? -1 : 0;
  const midi = 12 * (+oct + 1) + { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 }[step] + alter;
  return { step, alter, oct: +oct, midi };
};
// Which accidental must be printed, given the key and what the bar already showed.
const accidentalTracker = () => {
  const seen = {};
  return ({ step, alter, oct }) => {
    const k = step + oct, now = k in seen ? seen[k] : SONG.sig[step] || 0;
    seen[k] = alter;
    return now === alter ? null : alter;
  };
};
// Short notes share a beam: eighths inside half a bar, sixteenths inside a beat.
const beamed = (a, b) => !!(a && b && a.len <= 1 && b.len <= 1 && a.notes.length && b.notes.length &&
  Math.floor(a.at / (a.len < 1 || b.len < 1 ? 2 : 4)) === Math.floor(b.at / (a.len < 1 || b.len < 1 ? 2 : 4)));

const voiceToAbc = (s, chords, scene) => {
  const acc = accidentalTracker(), ev = parseVoice(s);
  const names = Object.fromEntries((chords || '').split(' ').filter(Boolean).map((c) => c.split('@').reverse()));
  return ev.map((e, i) => {
    const one = (n) => {
      const p = parsePitch(n), a = acc(p);
      const letter = p.oct >= 5 ? p.step.toLowerCase() + "'".repeat(p.oct - 5) : p.step + ','.repeat(4 - p.oct);
      return (a === null ? '' : { 1: '^', 0: '=', '-1': '_' }[a]) + letter;
    };
    const body = !e.notes.length ? 'z' : e.notes.length > 1 ? '[' + e.notes.map(one).join('') + ']' : one(e.notes[0]);
    return (names[e.at] ? `"${names[e.at]}"` : '') + body + (e.len > 1 ? (e.len % 1 ? e.len * 2 + '/2' : e.len) : e.len < 1 ? '/' : '') + (beamed(e, ev[i + 1]) ? '' : ' ');
  }).join('').replace(/^/, scene ? `"^${scene}"` : '');
};
const songToAbc = (perLine) => {
  let out = 'X:1\nM:4/4\nL:1/8\n%%score {RH LH}\nK:Dm\nV:RH clef=treble\nV:LH clef=bass-8\n';
  const n = MAIN_BARS;
  const dense = (i) => perLine === 2 && SONG.bars[i] && SONG.bars[i][1].split(':.5').length > 9; // on a phone, bars full of sixteenths get a line of their own
  for (let i = 0, count; i < n; i += count) {
    count = dense(i) || dense(i + 1) ? 1 : perLine;
    const row = SONG.bars.slice(i, i + count);
    const join = (f) => row.map((b, j) => {
      const k = i + j + 1;
      return f(b, i + j) + (k === n ? '|]' : SONG.scenes[k] ? '||' : '|');
    }).join(' ');
    out += `[V:RH] ${join((b, i) => voiceToAbc(b[1], b[0], SONG.scenes[i]))}\n[V:LH] ${join((b) => voiceToAbc(b[2]))}\n`;
  }
  return out;
};
// Straight eighths, except in the jazz ending where the off-beat lands late.
const swing = (x, bar) => (sectionOf(bar).feel === 'jazz' ? Math.floor(x / 2) + (x % 2 ? 2 / 3 : 0) : x / 2);
// Flat list of events with times in beats, one per printed note or rest.
const songEvents = (voice) => SONG.bars.flatMap((b, i) => parseVoice(b[voice + 1]).map((e) => ({
  bar: i, start: i * 4 + swing(e.at, i), end: i * 4 + swing(e.at + e.len, i), accent: e.at % 2,
  midi: e.notes.map((n) => parsePitch(n).midi - 12 * voice),
})));
// Drum part as [beat, drum, loudness].
const DRUM_KEYS = { k: 'kick', s: 'snare', h: 'hat', z: 'zap' };
const drumHits = () => SONG.bars.flatMap((row, bar) => {
  const { feel, from, drums } = sectionOf(bar), n = bar - from, b = bar * 4, hits = [], hit = (t, d, g = 1) => hits.push([b + t, d, g]);
  const each = (list, d, g) => list.forEach((t) => hit(t, d, g));
  const own = row[3]?.drums ?? drums?.[n % drums.length]; // written out: sixteen steps, see common.js
  if (own !== undefined) { if (own.length !== 16) throw Error('drums need 16 steps: ' + own); [...own].forEach((c, i) => { if (c !== '-') hit(i / 4, DRUM_KEYS[c]); }); return hits; }
  if (feel === 'start') { if (n < 2) each([0, 1, 2, 3], 'hat', 0.8); else { each([0, 1, 2, 3], 'kick'); each([0.5, 1.5, 2.5], 'hat'); if (lastBar(bar)) each([3, 3.25, 3.5, 3.75], 'snare', 0.8); } }
  else if (feel === 'field' || feel === 'field2' || feel === 'zig') {
    each(n % 2 ? [0, 1.5, 2.5] : [0, 2, 2.75], 'kick'); each([1, 3], 'snare'); each(feel === 'field' ? [0.5, 3.5] : [0.5, 2.25, 3.5], 'hat');
    if (feel !== 'zig' && n % 2) hit(3.5, 'zap');
    if (feel === 'zig' && n % 4 === 3) { each([0.5, 1.5], 'zap'); hit(3.5, 'snare', 0.9); }
  } else if (feel === 'hole') { // the beat keeps getting denser
    each([0, 1, 2, 3], 'kick'); each(n < 4 ? [1.5, 3.5] : [0.5, 1.5, 2.5, 3.5], 'snare', 0.8);
    each(n < 8 ? [0.75, 2.75] : [0.25, 0.75, 1.25, 1.75, 2.25, 2.75, 3.25, 3.75], 'hat', 0.9);
  } else if (feel === 'horizon' && bar !== SWALLOW) for (let t = 0; t < 4; t += 0.25) hit(t, t % 0.5 ? 'snare' : 'kick', n ? 0.75 + t / 16 : 0.7);
  else if (feel === 'over' && n < 4) { each(n === 3 ? [0, 1] : [0, 1, 2, 3], 'hat', 0.6); if (n === 3) hit(2, 'kick', 0.8); }
  return hits;
});
// The chip's third voice: broken chords in sixteenths, in thirty-seconds at the event horizon. Chord symbols show the notes.
// Other ways to break them, as [start, length, which of the eight notes], in 32nds of a bar:
const STYLES = {
  full: Array.from({ length: 16 }, (_, k) => [k * 2, 2, k % 8]),
  eighth: [0, 1, 2, 3, 4, 3, 2, 1].map((n, k) => [k * 4, 4, n]),
  off: [1, 2, 3, 2].flatMap((n, k) => [[k * 8 + 4, 2, n], [k * 8 + 6, 2, n + 1]]), // two sixteenths on every off-beat
  stab: [0, 1, 2, 3].flatMap((k) => [0, 1, 2, 3].map((n) => [k * 8 + 4 + n, 1, n])), // the whole chord, very fast, on the off-beats
  box: [3, 2, 4, 2, 5, 2, 4, 2].map((n, k) => [k * 4, 4, n]), // like a musical box
  none: [],
};
const chordNotes = (root, kind) => {
  let r = parsePitch(root + '4').midi; if (r > 67) r -= 12;
  const c = kind === 'm' ? [0, 3, 7] : kind === 'dim7' ? [0, 3, 6] : [0, 4, 7];
  return [...c, 12, c[1] + 12, c[2] + 12, c[1] + 12, 12].map((x) => r + x);
};
const chordsOf = (bar) => [...bar[0].matchAll(/([A-G][#b]?)(m|dim7|)@(\d)/g)].map((m) => ({ name: m[1] + m[2], at: m[3] / 2, notes: chordNotes(m[1], m[2]) }));
const arps = () => SONG.bars.flatMap((bar, i) => { // midi: null = a rest
  const { feel, arp } = sectionOf(i), style = bar[3]?.arp ?? arp, ev = (from, to, midi) => ({ bar: i, start: i * 4 + from, end: i * 4 + to, midi });
  if (bar[3]?.two) return parseVoice(bar[3].two).map((e) => ev(e.at / 2, (e.at + e.len) / 2, e.notes.length ? parsePitch(e.notes[0]).midi : null));
  const chords = chordsOf(bar); if (!chords.length || feel === 'over') return [];
  if (style) {
    const out = []; let at = 0;
    for (const [t, len, n] of [...STYLES[style], [32, 0, 0]]) {
      if (t > at) out.push(ev(at / 8, t / 8, null));
      if (len) out.push(ev(t / 8, (t + len) / 8, chords.filter((c) => c.at <= t / 8).pop().notes[n]));
      at = t + len;
    }
    return out;
  }
  const { notes } = chords[0];
  if (i === SWALLOW) return Array.from({ length: 12 }, (_, k) => ev(4 * (k / 12) ** 1.5, 4 * ((k + 1) / 12) ** 1.5, notes[7 - k % 8]));
  const step = feel === 'horizon' ? 0.125 : 0.25;
  return Array.from({ length: 4 / step }, (_, k) => ev(k * step, (k + 1) * step, notes[k % 8]));
});
module.exports = { PARTS, FEELS, SWALLOW, SONG, MAIN_BARS, chordsOf, parseVoice, parsePitch, accidentalTracker, beamed, songToAbc, songEvents, secAt, rateAt, sectionOf, drumHits, arps, GRID };
