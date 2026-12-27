// Part 2, fast: dodging, then the field again, denser and a whole tone higher.
const { up, same, row, THEME } = require('./common.js');
module.exports = [
  { name: 'Cikázás', feel: 'zig', rate: 1.1, bars: [
    row('Gm', same('G5 D5 Bb4 D5 G5 D5 A5 D5 Bb5 D5 A5 D5') + ' G5:1 D5:1'),
    row('C', same('G5 E5 C5 E5 G5 E5 A5 E5 C6 E5 A5 E5') + ' G5:1 E5:1'),
    row('F', same('A5 F5 C5 F5 A5 F5 Bb5 F5 C6 F5 Bb5 F5') + ' A5:1 F5:1'),
    row('Bb', 'D6:1 r:1 Bb5:1 r:1 F5:.5 G5:.5 A5:.5 Bb5:.5 D6:2'),
    row('Gm', same('G5 D5 Bb4 D5 G5 D5 A5 D5 Bb5 D5 A5 D5') + ' G5:1 D5:1'),
    row('Edim7', same('Bb5 G5 E5 G5 Bb5 G5 C#6 G5 E6 G5 C#6 G5') + ' Bb5:1 G5:1'),
    row('A', same('A5 C#6 E6 C#6 A5 E5 C#5 E5 A5 G#5 G5 F#5 F5 E5 D#5 D5')),
    row('B', 'D#5:1 r:1 F#5:1 r:1 B5:.5 C#6:.5 D#6:.5 F#6:.5 B5:2'),
  ] },
  { name: 'Egyre sűrűbb', feel: 'field2', rate: 1.125, bars: [
    ...['Em', 'C', 'D', 'Bm', 'Em', 'C', 'Am', 'B'].map((c, i) => row(c, up(THEME[i], 2))),
  ] },
];
