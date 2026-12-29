// All dragons are dead: slow and soft, under the statistics and the countdown. The theme at half speed over a bass that
// falls step by step, an octave higher than usual, like a cello, then the call of the lead-in upside down: a sigh, three times. No drums.
const { slow, THEME } = require('./common.js');
const [T0a, T0b] = slow(THEME[0], 2), [T1a] = slow(THEME[1], 2);
module.exports = [
  { name: 'Búcsú', feel: 'sad', rate: 0.475, arp: 'eighth', drums: ['----------------'], bars: [
    ['Dm', 'D4', T0a], ['Dm', 'C4', T0b], ['Bb', 'Bb3', T1a], ['A', 'A3', 'E5:4 C#5:2 r:2'],
    ['Gm', 'G3', 'Bb4:3 r:1 Bb4:1 A4:1 G4:2'], ['Dm', 'F3', 'F5:3 r:1 F5:1 E5:1 D5:2'], ['Edim7', 'E3', 'Bb5:3 r:1 Bb5:1 A5:1 G5:2'], ['A', 'A3', 'A5:4 E5:2 r:2'],
    ['Bb', 'Bb3', 'D5:3 r:1 D5:1 E5:1 F5:2'], ['F', 'A3', 'C5:4 A4:2 r:2'], ['Gm', 'G3', 'Bb4:3 r:1 Bb4:1 A4:1 G4:2'], ['A', 'A3', 'A4:6 r:2'],
  ].map(([chord, low, lead]) => [chord + '@0', lead, `${low}:6 ${low}:2`]) },
];
