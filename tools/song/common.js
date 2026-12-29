// Helpers and the shared theme for the parts of the song (1-leadin.js ... 7-vortex.js).
//
// A part is a list of sections. A section is
//   { name, feel, rate, bars: [...] }      feel: drums, instruments and level column (see FEELS in ../song.js)
//   rateEnd: 1.19                          optional: speeds up evenly, beat by beat, until the section's end
//   fall: [1, 0.9, 0.75, 0.6]              optional: in the last bar everything falls, with these speeds per beat
//   loop: true                             optional: the part goes round from here (win tune: after the first shout)
//   slide: false                           optional: no slides between touching notes
//   arp: 'off', drums: ['k---s---...', ..] optional: other broken chords (STYLES in ../song.js) and drums; bars take turns
// There are no bar numbers anywhere: insert or append bars and everything after them moves along.
//
// A bar is [chord, lead, bass, own]; row('Dm', lead) writes the chord and the usual bass for you.
// Chords: 'Dm@0', or two in a bar: 'Gm@0 C@4'. "own" may be left out; it changes things for this bar only:
//   { two: 'notes' }   a second melody instead of the broken chords        { arp: 'none' }   see above
//   { drums: 'k---s-s-k---ssss' }   sixteen sixteenths: k kick, s snare, h hat, z zap, - nothing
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
// More basses, for the lead-ins, the menu, the victory and the vortex. "fifth" is the one below the root.
const root = (chord) => { const r = chord.replace(/(m|dim7)$/, ''), lo = /^[C-F]/.test(r) ? 3 : 2; return { lo: r + lo, hi: r + (lo + 1), fifth: up(r + lo, chord.endsWith('dim7') ? -6 : -5, r.includes('b') || r === 'F' ? FLAT : SHARP) }; };
const march = (c) => { const { lo, fifth } = root(c); return `${lo}:2 ${lo}:1 ${lo}:1 ${fifth}:2 ${lo}:2`; };
const hop = (c) => { const { lo, hi } = root(c); return oom(lo, hi); };
const pump = (c) => { const { lo, hi } = root(c); return Array(4).fill(`${lo}:1 ${hi}:1`).join(' '); };
const long = (c) => { const { lo, fifth } = root(c); return `${lo}:4 ${fifth}:2 ${lo}:2`; };
const usual = (c) => bass(c.replace(/(m|dim7)$/, ''));
const play = (style, chord, lead, own) => [chord + '@0', lead, style(chord), ...(own ? [own] : [])]; // like row, with another bass
const THEME = [ // eight bars, used straight, transposed and slowed down
  'D5:1 A4:.5 D5:.5 F5:1 E5:.5 D5:.5 A5:2 F5:1 D5:1', 'Bb5:1 A5:.5 G5:.5 F5:1 D5:1 F5:3 r:1',
  'G5:1 C5:.5 E5:.5 G5:1 A5:.5 G5:.5 E5:2 C5:1 E5:1', 'A5:1 G5:.5 E5:.5 C5:1 E5:1 A4:3 r:1',
  'D5:1 A4:.5 D5:.5 F5:1 E5:.5 D5:.5 A5:2 F5:1 D5:1', 'Bb5:1 C6:.5 D6:.5 F6:1 D6:1 Bb5:3 r:1',
  'G5:1 Bb5:.5 D6:.5 C6:1 Bb5:1 A5:1 G5:1 F5:1 E5:1', 'A5:1 C#5:.5 E5:.5 A5:1 C#6:1 E6:2 r:2',
];
const ZIGZAG = [ // eight bars of running sixteenths: dodging
  ['Gm', same('G5 D5 Bb4 D5 G5 D5 A5 D5 Bb5 D5 A5 D5') + ' G5:1 D5:1'],
  ['C', same('G5 E5 C5 E5 G5 E5 A5 E5 C6 E5 A5 E5') + ' G5:1 E5:1'],
  ['F', same('A5 F5 C5 F5 A5 F5 Bb5 F5 C6 F5 Bb5 F5') + ' A5:1 F5:1'],
  ['Bb', 'D6:1 r:1 Bb5:1 r:1 F5:.5 G5:.5 A5:.5 Bb5:.5 D6:2'],
  ['Gm', same('G5 D5 Bb4 D5 G5 D5 A5 D5 Bb5 D5 A5 D5') + ' G5:1 D5:1'],
  ['Edim7', same('Bb5 G5 E5 G5 Bb5 G5 C#6 G5 E6 G5 C#6 G5') + ' Bb5:1 G5:1'],
  ['A', same('A5 C#6 E6 C#6 A5 E5 C#5 E5 A5 G#5 G5 F#5 F5 E5 D#5 D5')],
  ['B', 'D#5:1 r:1 F#5:1 r:1 B5:.5 C#6:.5 D#6:.5 F#6:.5 B5:2'],
];
module.exports = { FLAT, up, slow, row, march, hop, pump, long, usual, play, THEME, ZIGZAG };
