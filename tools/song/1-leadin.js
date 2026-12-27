// The lead-in: what is heard before the asteroid field. LEAD_IN in src/config.inc chooses one.
// All of them grow out of the first demo's four bars (D-E-F, then E and G) and end on a chord that wants to go to D minor.
const { FLAT, up, slow, row, long, usual, play, THEME } = require('./common.js');
const low = (s) => up(s, -24, FLAT); // the theme in the bass voice
const HALF = [...slow(THEME[0], 2), ...slow(THEME[1], 2)];
module.exports = {
  0: [ // the first demo
    { name: 'Rajt', feel: 'start', rate: 1, bars: [
      row('Dm', 'r:8'), row('Dm', 'r:8'), row('Bb', 'D5:3 r:1 D5:1 E5:1 F5:2'), row('C', 'E5:4 G5:2 r:2'),
    ] },
  ],
  1: [ // Awakening, 12 bars: one layer after the other, the same call climbs higher and higher
    { name: 'Ébredés', feel: 'start', rate: 1, bars: [
      play(long, 'Dm', 'r:8', { arp: 'none', drums: 'h---h---h---h---' }),
      play(long, 'Dm', 'r:6 A4:1 C5:1', { arp: 'none', drums: 'h---h---h---h---' }),
      play(long, 'Bb', 'D5:3 r:1 D5:1 E5:1 F5:2', { arp: 'eighth', drums: 'h---h---h---h---' }),
      play(long, 'C', 'E5:4 G5:2 r:2', { arp: 'eighth', drums: 'h---h---h---h-h-' }),
      play(usual, 'Dm', 'F5:3 r:1 F5:1 G5:1 A5:2', { drums: 'k-h---h-k-h---h-' }),
      play(usual, 'F', 'C6:4 A5:2 r:2', { drums: 'k-h---h-k-h---h-' }),
      play(usual, 'Gm', 'Bb5:3 r:1 Bb5:1 A5:1 G5:2', { drums: 'k-h---h-k-h---h-' }),
      play(usual, 'Am', 'A5:4 E5:2 r:2', { drums: 'k-h---h-k-h-s-s-' }),
      play(usual, 'Bb', 'D5:1 r:1 D5:1 r:1 D5:1 E5:1 F5:2', { drums: 'k-h-s-h-k-h-s-h-' }),
      play(usual, 'C', 'E5:1 r:1 E5:1 r:1 E5:1 F5:1 G5:2', { drums: 'k-h-s-h-k-h-s-h-' }),
      play(usual, 'Dm', 'F5:1 r:1 F5:1 r:1 F5:1 G5:1 A5:2', { drums: 'k-h-s-h-k-h-s-h-' }),
      play(usual, 'A', 'A5:1 E5:.5 A5:.5 C#6:1 A5:.5 C#6:.5 E6:4', { drums: 'k---s---k-s-ssss' }),
    ] },
  ],
  2: [ // Countdown, 8 bars: the theme hides in the bass, signals above it, and the engine speeds up
    { name: 'Visszaszámlálás', feel: 'start', rate: 0.75, rateEnd: 1.05, slide: false, bars: [
      ['Dm@0', 'A5:1 r:3 A5:1 r:3', low(THEME[0]), { arp: 'none', drums: '----h-------h---' }],
      ['Bb@0', 'F5:1 r:3 F5:1 r:3', low(THEME[1]), { arp: 'none', drums: '----h-------h---' }],
      ['C@0', 'G5:1 r:1 G5:1 r:1 G5:1 r:1 G5:1 r:1', low(THEME[2]), { arp: 'eighth', drums: '--h---h---h---h-' }],
      ['Am@0', 'A5:1 r:1 A5:1 r:1 A5:1 r:1 A5:1 r:1', 'A3:1 G3:.5 E3:.5 C3:1 E3:1 A2:1 A2:1 A2:.5 B2:.5 C3:1', { arp: 'eighth', drums: '--h---h---h-s-s-' }],
      play(usual, 'Bb', 'D5:3 r:1 D5:1 E5:1 F5:2', { drums: 'k-h---h-k-h---h-' }),
      play(usual, 'C', 'E5:4 G5:2 r:2', { drums: 'k-h---h-k-h-s-h-' }),
      play(usual, 'Gm', 'G5:1 r:1 G5:.5 A5:.5 Bb5:1 r:1 Bb5:1 C6:.5 D6:.5 Bb5:1', { drums: 'k-h-s-h-k-h-s-h-' }),
      play(usual, 'A', 'A5:.5 A5:.5 A5:1 C#6:.5 C#6:.5 C#6:1 E6:4', { drums: 'k-k-s-s-ssssssss' }),
    ] },
  ],
  3: [ // The long road, 16 bars: call, answer, the theme from far away at half speed, then the climb
    { name: 'Hosszú út', feel: 'start', rate: 1, bars: [
      play(usual, 'Dm', 'r:8', { drums: 'h---h---h---h---' }),
      play(usual, 'Dm', 'r:8', { drums: 'h---h---h---h---' }),
      play(usual, 'Bb', 'D5:3 r:1 D5:1 E5:1 F5:2', { drums: 'k-----h-k-----h-' }),
      play(usual, 'C', 'E5:4 G5:2 r:2', { drums: 'k-----h-k-----h-' }),
      play(usual, 'Dm', 'F5:3 r:1 F5:1 G5:1 A5:2', { drums: 'k-----h-k-----h-' }),
      play(usual, 'F', 'C6:4 A5:2 r:2', { drums: 'k-----h-k-----h-' }),
      play(usual, 'Bb', 'D6:3 r:1 D6:1 C6:1 Bb5:2', { drums: 'k-----h-k-----h-' }),
      play(usual, 'A', 'A5:4 E5:2 r:2', { drums: 'k-----h-k---s-s-' }),
      play(long, 'Dm', HALF[0], { arp: 'eighth', drums: 'k-------s-------' }),
      play(long, 'F', HALF[1], { arp: 'eighth', drums: 'k-------s-----h-' }),
      play(long, 'Bb', HALF[2], { arp: 'eighth', drums: 'k-------s-------' }),
      play(long, 'Bb', 'F5:6 r:2', { arp: 'eighth', drums: 'k-------s---s---' }),
      play(usual, 'Gm', 'G5:2 Bb5:1 D6:1 C6:2 Bb5:2', { drums: 'k-h-s-h-k-h-s-h-' }),
      play(usual, 'C', 'G5:2 C6:1 E6:1 D6:2 C6:2', { drums: 'k-h-s-h-k-h-s-h-' }),
      play(usual, 'A', 'A5:2 C#5:1 E5:1 A5:2 C#6:2', { drums: 'k-h-s-h-k-s-s-s-' }),
      play(usual, 'A', 'E6:6 r:2', { drums: 'k---s-s-ssssssss' }),
    ] },
  ],
};
