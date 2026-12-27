// Part 1, slow: the start and the asteroid field.
const { row, THEME } = require('./common.js');
module.exports = [
  { name: 'Rajt', feel: 'start', rate: 1, bars: [
    row('Dm', 'r:8'), row('Dm', 'r:8'), row('Bb', 'D5:3 r:1 D5:1 E5:1 F5:2'), row('C', 'E5:4 G5:2 r:2'),
  ] },
  { name: 'Aszteroidamező', feel: 'field', rate: 1.05, bars: [
    ...['Dm', 'Bb', 'C', 'Am', 'Dm', 'Bb', 'Gm', 'A'].map((c, i) => row(c, THEME[i])),
  ] },
];
