// The whole piece: joins the four parts in tools/song/ (notes, chords, sections, tempo are written there)
// and works out times, drums and arpeggios. The page, the MIDI, the SID data and the game all read this.
// The syntax of the bars is explained in song/common.js.
const PARTS = [
  { id: 'slow', sections: require('./song/1-slow.js') },
  { id: 'fast', sections: require('./song/2-fast.js') },
  { id: 'hole', sections: require('./song/3-hole.js') },
  { id: 'end', sections: require('./song/4-end.js') },
];
// The kinds of sections, in the order of the columns in src/music/instruments.s and src/game/level.s.
const FEELS = ['start', 'field', 'zig', 'field2', 'hole', 'horizon', 'void', 'over'];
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
  part.from = SONG.bars.length;
  for (const { name, rate, rateEnd, feel, fall, bars } of part.sections) {
    if (!FEELS.includes(feel)) throw Error(`section ${name}: unknown feel "${feel}"`);
    const from = SONG.bars.length, beats = bars.length * 4;
    if (rateEnd) for (let b = 0; b < beats; b++) SONG.rit[from * 4 + b] = rate + (rateEnd - rate) * b / (beats - 1);
    if (fall) { SWALLOW = from + bars.length - 1; fall.forEach((r, i) => { SONG.rit[SWALLOW * 4 + i] = r; }); }
    SONG.sections.push({ from, name, rate, feel }); SONG.scenes[from] = name; SONG.bars.push(...bars);
  }
}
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
    return (names[e.at] ? `"${names[e.at]}"` : '') + body + (e.len > 1 ? e.len : e.len < 1 ? '/' : '') + (beamed(e, ev[i + 1]) ? '' : ' ');
  }).join('').replace(/^/, scene ? `"^${scene}"` : '');
};
const songToAbc = (perLine) => {
  let out = 'X:1\nM:4/4\nL:1/8\n%%score {RH LH}\nK:Dm\nV:RH clef=treble\nV:LH clef=bass-8\n';
  const n = SONG.bars.length;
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
const drumHits = () => SONG.bars.flatMap((_, bar) => {
  const { feel, from } = sectionOf(bar), n = bar - from, b = bar * 4, hits = [], hit = (t, d, g = 1) => hits.push([b + t, d, g]);
  const each = (list, d, g) => list.forEach((t) => hit(t, d, g));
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
const arps = () => SONG.bars.flatMap((bar, i) => {
  const m = bar[0].match(/^([A-G][#b]?)(m|dim7|)@/), { feel } = sectionOf(i); if (!m || feel === 'over') return [];
  let r = parsePitch(m[1] + '4').midi; if (r > 67) r -= 12;
  const c = m[2] === 'm' ? [0, 3, 7] : m[2] ? [0, 3, 6] : [0, 4, 7], notes = [...c, 12, c[1] + 12, c[2] + 12, c[1] + 12, 12].map((x) => r + x);
  if (i === SWALLOW) return Array.from({ length: 12 }, (_, k) => ({ bar: i, start: i * 4 + 4 * (k / 12) ** 1.5, end: i * 4 + 4 * ((k + 1) / 12) ** 1.5, midi: notes[7 - k % 8] }));
  const step = feel === 'horizon' ? 0.125 : 0.25;
  return Array.from({ length: 4 / step }, (_, k) => ({ bar: i, start: i * 4 + k * step, end: i * 4 + (k + 1) * step, midi: notes[k % 8] }));
});
module.exports = { PARTS, FEELS, SWALLOW, SONG, parseVoice, parsePitch, accidentalTracker, beamed, songToAbc, songEvents, secAt, rateAt, sectionOf, drumHits, arps, GRID };
