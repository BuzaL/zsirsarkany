// Survived! A fanfare: the theme as a march in D major; in the middle the call of the lead-in, in two voices.
// The first section is the shout at the moment of victory, the second goes round under the results.
const { march, play } = require('./common.js');
module.exports = [
  { name: 'Győzelem!', feel: 'win', rate: 0.85, bars: [
    ['Bb@0 C@4', 'Bb5:1 F5:.5 Bb5:.5 D6:2 C6:1 G5:.5 C6:.5 E6:2', 'Bb2:1 Bb2:.5 Bb2:.5 Bb2:2 C3:1 C3:.5 C3:.5 C3:2',
      { two: 'F5:1 D5:.5 F5:.5 Bb5:2 G5:1 E5:.5 G5:.5 C6:2', drums: 'k---s-s-k---s-s-' }],
    ['D@0', 'F#6:4 D6:3 r:1', 'D3:1 D3:.5 D3:.5 D3:1 A2:1 D3:3 r:1', { drums: 'k-k-k-s-k-----ss' }],
  ] },
  { name: 'Díszmenet', feel: 'win', rate: 0.85, loop: true, drums: ['k---s---k---s-s-', 'k---s---k-k-s---'], bars: [
    play(march, 'D', 'D5:1.5 A4:.5 D5:1 F#5:1 A5:3 F#5:1'),
    play(march, 'Bm', 'B5:1.5 A5:.5 G5:1 F#5:1 D5:1 E5:1 F#5:2'),
    play(march, 'G', 'G5:1.5 D5:.5 G5:1 B5:1 D6:3 B5:1'),
    play(march, 'A', 'C#6:1.5 B5:.5 A5:1 G#5:1 A5:3 r:1'),
    play(march, 'D', 'D5:1.5 A4:.5 D5:1 F#5:1 A5:3 F#5:1'),
    play(march, 'Bm', 'B5:1.5 C#6:.5 D6:1 F#6:1 D6:1 C#6:1 B5:2'),
    ['Em@0 A@4', 'G5:1 B5:.5 D6:.5 C#6:1 B5:1 A5:1 G5:1 F#5:1 E5:1', 'E3:2 E3:1 E3:1 A2:2 A2:2'],
    play(march, 'D', 'D6:1 A5:.5 A5:.5 F#5:1 A5:1 D6:3 r:1', { drums: 'k---s---k---ssss' }),
    play(march, 'Bb', 'D5:3 r:1 D5:1 E5:1 F5:2', { two: 'Bb4:3 r:1 Bb4:1 C5:1 D5:2' }),
    play(march, 'C', 'E5:3 r:1 E5:1 F5:1 G5:2', { two: 'C5:3 r:1 C5:1 D5:1 E5:2' }),
    play(march, 'Bb', 'F5:3 r:1 F5:1 G5:1 Bb5:2', { two: 'D5:3 r:1 D5:1 Eb5:1 F5:2' }),
    play(march, 'C', 'C6:1 G5:.5 G5:.5 C6:1 D6:1 E6:1 C6:1 G5:1 E5:1', { two: 'G5:1 E5:.5 E5:.5 G5:1 G5:1 G5:1 G5:1 E5:1 C5:1', drums: 'k---s---k-s-ssss' }),
  ] },
];
