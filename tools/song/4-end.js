// Part 4, the end: a merry tune for the blue screen.
const { oom } = require('./common.js');
module.exports = [
  { name: 'Játék vége', feel: 'over', rate: 1, bars: [
    ['D@0', 'D5:1 F#5:1 A5:1 r:1 A5:1 B5:1 A5:1 r:1', oom('D3', 'A3')], ['G@0', 'G5:1 B5:1 D6:1 r:1 D6:1 B5:1 G5:1 r:1', oom('G2', 'D3')],
    ['A@0', 'E5:.5 F#5:.5 G5:1 A5:1 C#6:1 E6:1 C#6:1 A5:2', oom('A2', 'E3')], ['D@0', 'D6:1 r:1 A5:1 r:1 D5:2 r:2', 'D3:1 r:1 A2:1 r:1 D3:2 r:2'],
    ['', 'r:8', 'r:8'], ['', 'r:4 A5:1 E6:2 r:1', 'r:8'],
  ] },
];
