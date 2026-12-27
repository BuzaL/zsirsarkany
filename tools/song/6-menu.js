// The tune of the menu, round and round at one constant speed. MENU_TUNE in src/config.inc chooses one.
const { slow, sneak, long, usual, play, THEME } = require('./common.js');
const [T0a, T0b] = slow(THEME[0], 2), [T1a, T1b] = slow(THEME[1], 2), [T2a, T2b] = slow(THEME[2], 2);
module.exports = {
  1: [ // Starry road, 24 bars: the opening everybody knows, continued; then a calm bridge; then the theme at half speed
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
  ],
  2: [ // On tiptoe, 16 bars: little questions with pauses to listen; the theme's first notes again and again, never to the end
    { name: 'Lábujjhegyen', feel: 'menu', rate: 0.8, arp: 'off', slide: false, drums: ['k-----h---h---h-', 'k-----h---h-s---'], bars: [
      play(sneak, 'Dm', 'D5:1 A4:.5 D5:.5 F5:1 r:1 E5:.5 D5:.5 A4:1 r:2'),
      play(sneak, 'Dm', 'r:2 F5:.5 E5:.5 D5:1 A5:2 r:2'),
      play(sneak, 'Gm', 'Bb5:1 A5:.5 G5:.5 D5:1 r:1 G5:.5 F5:.5 D5:1 r:2'),
      play(sneak, 'Gm', 'r:2 Bb4:.5 C5:.5 D5:1 G5:2 r:2'),
      play(sneak, 'Dm', 'D5:1 A4:.5 D5:.5 F5:1 r:1 E5:.5 F5:.5 A5:1 r:2'),
      play(sneak, 'Bb', 'Bb5:1 C6:.5 D6:.5 F6:1 D6:1 Bb5:2 r:2'),
      play(sneak, 'Edim7', 'G5:1 Bb5:.5 C#6:.5 E6:1 C#6:1 Bb5:1 G5:1 E5:1 r:1'),
      play(sneak, 'A', 'A5:1 C#5:.5 E5:.5 A5:1 r:1 C#6:1 r:3'),
      play(sneak, 'F', 'A5:1 F5:.5 A5:.5 C6:1 Bb5:.5 A5:.5 F5:2 r:2'),
      play(sneak, 'C', 'G5:1 E5:.5 G5:.5 Bb5:1 A5:.5 G5:.5 E5:2 r:2'),
      play(sneak, 'Dm', 'F5:1 D5:.5 F5:.5 A5:1 G5:.5 F5:.5 D5:2 r:2'),
      play(sneak, 'Bb', 'D5:1 F5:.5 Bb5:.5 D6:1 C6:.5 Bb5:.5 F5:2 r:2'),
      play(sneak, 'Gm', THEME[6]),
      play(sneak, 'Dm', 'F5:1 E5:.5 D5:.5 A4:1 D5:1 F5:2 r:2'),
      play(sneak, 'Edim7', 'E5:1 G5:.5 Bb5:.5 C#6:2 Bb5:1 G5:1 E5:2'),
      play(sneak, 'A', 'A5:1 E5:.5 C#5:.5 A4:1 r:1 C#5:1 E5:1 r:2'),
    ] },
  ],
  3: [ // Musical box, 16 bars: the whole theme as a lullaby, then a wide, singing answer in F major
    { name: 'Zenedoboz', feel: 'menu', rate: 0.65, arp: 'box', drums: ['----------------'], bars: [
      ...['Dm', 'Bb', 'C', 'Am', 'Dm', 'Bb', 'Gm', 'A'].map((c, i) => play(long, c, THEME[i])),
      play(long, 'F', 'C6:3 A5:1 F5:2 A5:2'),
      play(long, 'C', 'G5:4 E5:2 G5:2'),
      play(long, 'Dm', 'A5:3 F5:1 D5:2 F5:2'),
      play(long, 'Am', 'E5:4 C5:2 E5:2'),
      play(long, 'Bb', 'D5:2 F5:1 Bb5:1 D6:2 Bb5:2'),
      play(long, 'F', 'C6:3 A5:1 F5:2 r:2'),
      play(long, 'Gm', 'Bb5:2 G5:1 D5:1 G5:2 A5:1 G5:1'),
      play(long, 'A', 'E5:3 C#5:1 A4:2 r:2'),
    ] },
  ],
};
