// Single source of truth for the piece: the page, MIDI and MusicXML all read this.
// Token = pitches joined with "+", then ":" and the length in eighth notes (.5 is a sixteenth). "r" is a rest.
// Bass notes are written an octave above where they sound (clef with a small 8 below).
const PC = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
const SHARP = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'], FLAT = ['C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B'];
const up = (s, n, names = SHARP) => s.replace(/([A-G])([#b]?)(\d)/g, (_, l, a, o) => { const m = 12 * +o + PC[l] + (a === '#' ? 1 : a === 'b' ? -1 : 0) + n; return names[m % 12] + Math.floor(m / 12); });
const slow = (s, k) => { // time dilation: every note k times longer, cut back into bars
  const bars = [[]]; let at = 0;
  for (const t of s.split(' ')) { const [p, d] = t.split(':'); if (at === 8) { bars.push([]); at = 0; } bars.at(-1).push(`${p}:${d * k}`); at += d * k; }
  return bars.map((b) => b.join(' '));
};
const same = (list) => list.split(' ').map((n) => n + ':.5').join(' '); // a run of sixteenths
const bass = (root) => { const n = up(root + '2', 0, root.includes('b') ? FLAT : SHARP), lo = 'CD'.includes(root[0]) || root === 'Eb' ? root + '3' : n, hi = lo.slice(0, -1) + (+lo.at(-1) + 1); return Array(2).fill(`${lo}:1 ${lo}:.5 ${lo}:.5 ${hi}:1 ${lo}:1`).join(' '); };
const oom = (a, b) => `${a}:1 r:1 ${b}:1 r:1 ${a}:1 r:1 ${b}:1 r:1`;
const row = (chord, lead) => [chord + '@0', lead, bass(chord.replace(/(m|dim7)$/, ''))];
const T = [
  'D5:1 A4:.5 D5:.5 F5:1 E5:.5 D5:.5 A5:2 F5:1 D5:1', 'Bb5:1 A5:.5 G5:.5 F5:1 D5:1 F5:3 r:1',
  'G5:1 C5:.5 E5:.5 G5:1 A5:.5 G5:.5 E5:2 C5:1 E5:1', 'A5:1 G5:.5 E5:.5 C5:1 E5:1 A4:3 r:1',
  'D5:1 A4:.5 D5:.5 F5:1 E5:.5 D5:.5 A5:2 F5:1 D5:1', 'Bb5:1 C6:.5 D6:.5 F6:1 D6:1 Bb5:3 r:1',
  'G5:1 Bb5:.5 D6:.5 C6:1 Bb5:1 A5:1 G5:1 F5:1 E5:1', 'A5:1 C#5:.5 E5:.5 A5:1 C#6:1 E6:2 r:2',
];
const HALF = [...slow(up(T[0], 4), 2), ...slow(up(T[1], 4), 2)], QUARTER = [...slow(up(T[0], 5, FLAT), 4), ...slow(up(T[1], 5, FLAT), 4)];
const SONG = {
  title: 'Zsírsárkány',
  tempo: 160,
  sig: { B: -1 }, // D minor
  sections: [
    { from: 0, name: 'Rajt', rate: 1, feel: 'start' },
    { from: 4, name: 'Aszteroidamező', rate: 1.05, feel: 'field' },
    { from: 12, name: 'Cikázás', rate: 1.1, feel: 'zig' },
    { from: 20, name: 'Egyre sűrűbb', rate: 1.125, feel: 'field2' },
    { from: 28, name: 'Fekete lyuk!', rate: 1.125, feel: 'hole' },
    { from: 40, name: 'Eseményhorizont', rate: 1.1875, feel: 'horizon' },
    { from: 43, name: 'Csend', rate: 1, feel: 'void' },
    { from: 44, name: 'Játék vége', rate: 1, feel: 'over' },
  ],
  bars: [
    row('Dm', 'r:8'), row('Dm', 'r:8'), row('Bb', 'D5:3 r:1 D5:1 E5:1 F5:2'), row('C', 'E5:4 G5:2 r:2'),

    ...['Dm', 'Bb', 'C', 'Am', 'Dm', 'Bb', 'Gm', 'A'].map((c, i) => row(c, T[i])),

    row('Gm', same('G5 D5 Bb4 D5 G5 D5 A5 D5 Bb5 D5 A5 D5') + ' G5:1 D5:1'),
    row('C', same('G5 E5 C5 E5 G5 E5 A5 E5 C6 E5 A5 E5') + ' G5:1 E5:1'),
    row('F', same('A5 F5 C5 F5 A5 F5 Bb5 F5 C6 F5 Bb5 F5') + ' A5:1 F5:1'),
    row('Bb', 'D6:1 r:1 Bb5:1 r:1 F5:.5 G5:.5 A5:.5 Bb5:.5 D6:2'),
    row('Gm', same('G5 D5 Bb4 D5 G5 D5 A5 D5 Bb5 D5 A5 D5') + ' G5:1 D5:1'),
    row('Edim7', same('Bb5 G5 E5 G5 Bb5 G5 C#6 G5 E6 G5 C#6 G5') + ' Bb5:1 G5:1'),
    row('A', same('A5 C#6 E6 C#6 A5 E5 C#5 E5 A5 G#5 G5 F#5 F5 E5 D#5 D5')),
    row('B', 'D#5:1 r:1 F#5:1 r:1 B5:.5 C#6:.5 D#6:.5 F#6:.5 B5:2'),

    ...['Em', 'C', 'D', 'Bm', 'Em', 'C', 'Am', 'B'].map((c, i) => row(c, up(T[i], 2))),

    row('Fm', up(T[0], 3, FLAT)), row('Db', up(T[1], 3, FLAT)),
    row('F#m', HALF[0]), row('F#m', HALF[1]), row('D', HALF[2]), row('D', HALF[3]),
    row('Gm', QUARTER[0]), row('Gm', QUARTER[1]), row('Gm', QUARTER[2]), row('Gm', QUARTER[3]), row('Eb', QUARTER[4]), row('Eb', QUARTER[5]),

    row('G#m', 'G#5:8'), row('G#m', 'D#5:4 G#5:4'), ['Dm@0', 'D6:8', 'D3:8'],
    ['', 'r:8', 'r:8'],

    ['D@0', 'D5:1 F#5:1 A5:1 r:1 A5:1 B5:1 A5:1 r:1', oom('D3', 'A3')], ['G@0', 'G5:1 B5:1 D6:1 r:1 D6:1 B5:1 G5:1 r:1', oom('G2', 'D3')],
    ['A@0', 'E5:.5 F#5:.5 G5:1 A5:1 C#6:1 E6:1 C#6:1 A5:2', oom('A2', 'E3')], ['D@0', 'D6:1 r:1 A5:1 r:1 D5:2 r:2', 'D3:1 r:1 A2:1 r:1 D3:2 r:2'],
    ['', 'r:8', 'r:8'], ['', 'r:4 A5:1 E6:2 r:1', 'r:8'],
  ],
};
SONG.scenes = Object.fromEntries(SONG.sections.map((s) => [s.from, s.name]));
SONG.rit = {}; // the black hole: speeds up beat by beat from 180 to 190; the swallowing bar is outside time
for (let b = 0; b < 48; b++) SONG.rit[112 + b] = 1.125 + 0.0625 * b / 47;
[1, 0.9, 0.75, 0.6].forEach((r, i) => { SONG.rit[168 + i] = r; });
const sectionOf = (bar) => SONG.sections.filter((s) => s.from <= bar).pop();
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
  if (feel === 'start') { if (n < 2) each([0, 1, 2, 3], 'hat', 0.8); else { each([0, 1, 2, 3], 'kick'); each([0.5, 1.5, 2.5], 'hat'); if (n === 3) each([3, 3.25, 3.5, 3.75], 'snare', 0.8); } }
  else if (feel === 'field' || feel === 'field2' || feel === 'zig') {
    each(n % 2 ? [0, 1.5, 2.5] : [0, 2, 2.75], 'kick'); each([1, 3], 'snare'); each(feel === 'field' ? [0.5, 3.5] : [0.5, 2.25, 3.5], 'hat');
    if (feel !== 'zig' && n % 2) hit(3.5, 'zap');
    if (feel === 'zig' && n % 4 === 3) { each([0.5, 1.5], 'zap'); hit(3.5, 'snare', 0.9); }
  } else if (feel === 'hole') { // the beat keeps getting denser
    each([0, 1, 2, 3], 'kick'); each(n < 4 ? [1.5, 3.5] : [0.5, 1.5, 2.5, 3.5], 'snare', 0.8);
    each(n < 8 ? [0.75, 2.75] : [0.25, 0.75, 1.25, 1.75, 2.25, 2.75, 3.25, 3.75], 'hat', 0.9);
  } else if (feel === 'horizon' && n < 2) for (let t = 0; t < 4; t += 0.25) hit(t, t % 0.5 ? 'snare' : 'kick', n ? 0.75 + t / 16 : 0.7);
  else if (feel === 'over' && n < 4) { each(n === 3 ? [0, 1] : [0, 1, 2, 3], 'hat', 0.6); if (n === 3) hit(2, 'kick', 0.8); }
  return hits;
});
// The chip's third voice: broken chords in sixteenths, in thirty-seconds at the event horizon. Chord symbols show the notes.
const arps = () => SONG.bars.flatMap((bar, i) => {
  const m = bar[0].match(/^([A-G][#b]?)(m|dim7|)@/), { feel } = sectionOf(i); if (!m || feel === 'over') return [];
  let r = parsePitch(m[1] + '4').midi; if (r > 67) r -= 12;
  const c = m[2] === 'm' ? [0, 3, 7] : m[2] ? [0, 3, 6] : [0, 4, 7], notes = [...c, 12, c[1] + 12, c[2] + 12, c[1] + 12, 12].map((x) => r + x);
  if (i === 42) return Array.from({ length: 12 }, (_, k) => ({ bar: i, start: i * 4 + 4 * (k / 12) ** 1.5, end: i * 4 + 4 * ((k + 1) / 12) ** 1.5, midi: notes[7 - k % 8] }));
  const step = feel === 'horizon' ? 0.125 : 0.25;
  return Array.from({ length: 4 / step }, (_, k) => ({ bar: i, start: i * 4 + k * step, end: i * 4 + (k + 1) * step, midi: notes[k % 8] }));
});
if (typeof module !== 'undefined') module.exports = { SONG, parseVoice, parsePitch, accidentalTracker, beamed, songToAbc, songEvents, secAt, rateAt, sectionOf, drumHits, arps, GRID };
