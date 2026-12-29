// The menu, 24 bars, round and round at one constant speed: the opening everybody knows, continued; then a calm bridge;
// then the theme at half speed.
const { slow, long, usual, play, THEME } = require('./common.js');
const [T0a, T0b] = slow(THEME[0], 2), [T1a, T1b] = slow(THEME[1], 2), [T2a, T2b] = slow(THEME[2], 2);
module.exports = [
  { name: 'Csillagos út', feel: 'menu', rate: 0.9, drums: ['h---h---h---h---'], bars: [
    play(usual, 'Dm', 'D5:4 r:4'),
    play(usual, 'Dm', 'r:4 A4:1 D5:1 E5:2'),
    play(usual, 'Bb', 'D5:3 r:1 D5:1 E5:1 F5:2'),
    play(usual, 'C', 'E5:4 G5:2 r:2'),
    play(usual, 'Dm', 'F5:3 r:1 F5:1 G5:1 A5:2'),
    play(usual, 'Am', 'E5:4 C5:2 r:2'),
    play(usual, 'Bb', 'D5:3 r:1 F5:1 Bb5:1 A5:1 G5:1'),
    play(usual, 'A', 'A5:4 E5:2 r:2'),
    ...[
      ['Bb', 'D5:3 r:1 D5:1 F5:1 Bb5:2'], ['F', 'A5:4 F5:2 r:2'], ['Gm', 'G5:3 r:1 G5:1 A5:1 Bb5:2'], ['Dm', 'A5:4 D5:2 r:2'],
      ['Bb', 'D6:3 r:1 D6:1 C6:1 Bb5:2'], ['F', 'A5:3 G5:1 F5:2 C5:2'], ['Edim7', 'E5:2 G5:2 Bb5:2 G5:2'], ['A', 'A5:2 E5:1 C#5:1 E5:3 r:1'],
    ].map(([c, lead]) => play(long, c, lead, { arp: 'eighth', drums: '--------h-------' })),
    ...[
      ['Dm', T0a], ['F', T0b], ['Bb', T1a], ['Bb', T1b], ['C', T2a], ['Am', T2b],
      ['Gm', 'G5:2 Bb5:1 D6:1 C6:2 Bb5:2'], ['A', 'A5:3 G5:1 E5:2 C#5:2'],
    ].map(([c, lead]) => play(usual, c, lead, { drums: 'k---h---k---h---' })),
  ] },
];
