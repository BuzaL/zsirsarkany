// Helpers and the shared theme for the parts of the song (1-slow.js ... 4-end.js).
//
// A part is a list of sections. A section is
//   { name, feel, rate, bars: [...] }      feel: drums, instruments and level column (see FEELS in ../song.js)
//   rateEnd: 1.19                          optional: speeds up evenly, beat by beat, until the section's end
//   fall: [1, 0.9, 0.75, 0.6]              optional: in the last bar everything falls, with these speeds per beat
// There are no bar numbers anywhere: insert or append bars and everything after them moves along.
//
// A bar is [chord, lead, bass]; row('Dm', lead) writes the chord and the usual bass for you.
// Token = pitches joined with "+", then ":" and the length in eighth notes (.5 is a sixteenth). "r" is a rest.
// Bass notes are written an octave above where they sound (clef with a small 8 below).
const PC = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
const SHARP = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'], FLAT = ['C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B'];
// Transpose by n semitones.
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
const THEME = [ // eight bars, used straight, transposed and slowed down
  'D5:1 A4:.5 D5:.5 F5:1 E5:.5 D5:.5 A5:2 F5:1 D5:1', 'Bb5:1 A5:.5 G5:.5 F5:1 D5:1 F5:3 r:1',
  'G5:1 C5:.5 E5:.5 G5:1 A5:.5 G5:.5 E5:2 C5:1 E5:1', 'A5:1 G5:.5 E5:.5 C5:1 E5:1 A4:3 r:1',
  'D5:1 A4:.5 D5:.5 F5:1 E5:.5 D5:.5 A5:2 F5:1 D5:1', 'Bb5:1 C6:.5 D6:.5 F6:1 D6:1 Bb5:3 r:1',
  'G5:1 Bb5:.5 D6:.5 C6:1 Bb5:1 A5:1 G5:1 F5:1 E5:1', 'A5:1 C#5:.5 E5:.5 A5:1 C#6:1 E6:2 r:2',
];
module.exports = { SHARP, FLAT, up, slow, same, bass, oom, row, THEME };
