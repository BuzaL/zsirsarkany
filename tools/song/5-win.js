// Survived! WIN_TUNE in src/config.inc chooses one. The first section is the shout at the moment of victory,
// the second goes round under the results. D minor turns into D major, or into F major, which shares its notes.
const { up, march, hop, long, play, THEME } = require('./common.js');
module.exports = {
  1: [ // Fanfare: the theme as a march in D major; in the middle the call of the lead-in, in two voices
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
  ],
  2: [ // Dance: the theme jumps about on short notes; in the middle the zigzag run comes back, happy this time
    { name: 'Győzelem!', feel: 'win', rate: 1.1, slide: false, arp: 'stab', bars: [
      play(hop, 'D', 'D5:.5 F#5:.5 A5:.5 D6:.5 F#6:1 r:1 F#6:.5 E6:.5 D6:.5 A5:.5 D6:1 r:1', { drums: 'k-k-s---k-k-s---' }),
      play(hop, 'A', 'C#6:1 r:1 E6:1 r:1 A5:.5 B5:.5 C#6:.5 D6:.5 E6:1 r:1', { drums: 'k---s---ssssk---' }),
    ] },
    { name: 'Örömtánc', feel: 'win', rate: 1.1, slide: false, arp: 'stab', loop: true, drums: ['k---s---k-k-s---', 'k---s---k---s-s-'], bars: [
      play(hop, 'D', 'D5:1 A4:.5 D5:.5 F#5:1 E5:.5 D5:.5 A5:1 r:.5 A5:.5 F#5:1 D5:1'),
      play(hop, 'G', 'B5:1 A5:.5 G5:.5 D5:1 G5:1 B5:1 r:.5 B5:.5 G5:1 r:1'),
      play(hop, 'A', 'G5:1 C#5:.5 E5:.5 G5:1 A5:.5 G5:.5 E5:1 r:.5 E5:.5 C#5:1 E5:1'),
      play(hop, 'D', 'F#5:.5 G5:.5 A5:.5 F#5:.5 D5:1 r:1 A5:.5 A5:.5 F#5:1 D5:1 r:1'),
      play(hop, 'Bm', up(THEME[0], 9)),
      play(hop, 'G', 'B5:1 C#6:.5 D6:.5 G6:1 D6:1 B5:1 r:.5 B5:.5 G5:1 r:1'),
      ['Em@0 A@4', 'G5:.5 B5:.5 D6:.5 B5:.5 E6:1 B5:1 C#6:.5 A5:.5 G5:.5 E5:.5 C#5:1 E5:1', 'E3:1 r:1 E4:1 r:1 A2:1 r:1 A3:1 r:1'],
      play(hop, 'D', 'D5:.5 F#5:.5 A5:.5 D6:.5 F#6:1 D6:1 A5:1 r:.5 A5:.5 D6:1 r:1'),
      play(hop, 'Bb', 'Bb5:1 r:.5 Bb5:.5 F5:1 D5:1 Bb5:1 C6:.5 Bb5:.5 F5:1 r:1'),
      play(hop, 'C', 'C6:1 r:.5 C6:.5 G5:1 E5:1 C6:1 D6:.5 C6:.5 G5:1 r:1'),
      play(hop, 'D', 'D6:.5 A5:.5 F#5:.5 A5:.5 D6:.5 A5:.5 E6:.5 A5:.5 F#6:.5 A5:.5 E6:.5 A5:.5 D6:1 A5:1'),
      play(hop, 'A', 'C#6:.5 A5:.5 E5:.5 A5:.5 C#6:.5 A5:.5 D6:.5 A5:.5 E6:.5 A5:.5 D6:.5 A5:.5 C#6:1 E5:1', { drums: 'k---s---k-s-ssss' }),
    ] },
  ],
  3: [ // Homecoming: slow and warm in F major; the question of the lead-in (D-E-F, E-G) is answered at last
    { name: 'Győzelem!', feel: 'win', rate: 0.7, bars: [
      play(long, 'Bb', 'D5:1 F5:.5 Bb5:.5 D6:3 C6:1 Bb5:2', { drums: 'k-----------h---' }),
      play(long, 'C', 'C6:2 G5:1 C6:1 E6:3 r:1', { drums: 'k-------k---h-h-' }),
    ] },
    { name: 'Hazatérés', feel: 'win', rate: 0.7, loop: true, arp: 'eighth', drums: ['k-----h-k-----h-'], bars: [
      play(long, 'F', 'F5:1 C5:.5 F5:.5 A5:1 G5:.5 F5:.5 C6:2 A5:1 F5:1'),
      play(long, 'Dm', 'D6:1 C6:.5 Bb5:.5 A5:1 F5:1 A5:3 r:1'),
      play(long, 'Bb', 'D5:1 F5:.5 G5:.5 Bb5:1 A5:.5 G5:.5 F5:2 D5:1 F5:1'),
      play(long, 'C', 'G5:1 C5:.5 E5:.5 G5:1 A5:.5 G5:.5 E5:2 C5:2'),
      play(long, 'F', 'F5:1 C5:.5 F5:.5 A5:1 G5:.5 F5:.5 C6:2 A5:1 F5:1'),
      play(long, 'Dm', 'D6:1 E6:.5 F6:.5 E6:1 D6:1 A5:3 r:1'),
      ['Gm@0 C@4', 'Bb5:1 A5:.5 G5:.5 D6:1 Bb5:1 C6:1 Bb5:1 G5:1 E5:1', 'G2:2 D3:2 C3:2 G2:2'],
      play(long, 'F', 'F5:2 A4:1 C5:1 F5:3 r:1'),
      play(long, 'Bb', 'D5:3 r:1 D5:1 E5:1 F5:2', { arp: 'full' }),
      play(long, 'C', 'E5:4 G5:2 r:2', { arp: 'full' }),
      play(long, 'Dm', 'F5:3 r:1 F5:1 G5:1 A5:2', { arp: 'full' }),
      play(long, 'C', 'G5:3 r:1 G5:1 A5:1 Bb5:1 G5:1', { arp: 'full' }),
    ] },
  ],
};
