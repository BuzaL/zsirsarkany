// The fifth stage: 40 bars, just under a minute, that get faster with every single beat, from 125 to 215 beats a minute.
// The theme from far away, the theme, the dodging runs, the theme a tone higher, then up and up by semitones; the last bar
// wants to go to D minor: there everything is swallowed (3-hole.js).
// Three sections, about 19 seconds each, only so that a game can go on from their beginnings.
const { FLAT, up, slow, long, hop, pump, usual, play, THEME, ZIGZAG } = require('./common.js');
const [T0a, T0b] = slow(THEME[0], 2), [T1a, T1b] = slow(THEME[1], 2), [T2a, T2b] = slow(THEME[2], 2);
const FROM = 125 / 160, TO = 215 / 160;
const bars = [
  ...[['Dm', T0a], ['F', T0b], ['Bb', T1a], ['Bb', T1b]].map(([c, lead]) => play(long, c, lead, { arp: 'eighth', drums: 'k-------h-------' })),
  ...[['C', T2a], ['Am', T2b], ['Gm', 'G5:2 Bb5:1 D6:1 C6:2 Bb5:2'], ['A', 'A5:3 G5:1 E5:2 C#5:2']].map(([c, lead]) => play(long, c, lead, { drums: 'k-------s-----h-' })),
  ...['Dm', 'Bb', 'C', 'Am'].map((c, i) => play(hop, c, THEME[i], { drums: 'k---h---k---h---' })),
  ...['Dm', 'Bb', 'Gm', 'A'].map((c, i) => play(hop, c, THEME[i + 4], { drums: 'k---s---k---s-h-' })),
  ...['Am', 'D', 'G', 'C', 'Am', 'F#dim7', 'B'].map((c, i) => play(pump, c, up(ZIGZAG[i][1], 2), { drums: i % 2 ? 'k---s-k---k-s---' : 'k---s---k---s-h-' })),
  play(pump, 'B', ZIGZAG[7][1], { drums: 'k---s---k-s-s-s-' }),
  ...['Em', 'C', 'D', 'Bm', 'Em', 'C', 'Am', 'B'].map((c, i) => play(usual, c, up(THEME[i], 2), { drums: 'k-s-k-s-k-s-k-s-' })),
  ...[['Fm', 3], ['Db', 3], ['F#m', 4], ['D', 4], ['Gm', 5], ['Eb', 5]].map(([c, n], i) => play(usual, c, up(THEME[i % 2], n, n === 4 ? undefined : FLAT), { arp: 'fast', drums: 'khshkhshkhshkhsh' })),
  play(usual, 'Edim7', ZIGZAG[5][1], { arp: 'fast', drums: 'khshkhshkhshkhsh' }),
  play(usual, 'A', 'A5:1 E5:.5 A5:.5 C#6:1 A5:.5 C#6:.5 E6:4', { drums: 'k---s---k-s-ssss' }),
];
const rate = (beat) => FROM + (TO - FROM) * beat / (bars.length * 4 - 1);
module.exports = [0, 12, 24].map((from, i, all) => { const to = all[i + 1] ?? bars.length;
  return { name: 'Örvény ' + (i + 1), feel: 'vortex', rate: rate(from * 4), rateEnd: rate(to * 4 - 1), bars: bars.slice(from, to) }; });
