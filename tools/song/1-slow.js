// Part 1, slow: the asteroid field. The bars before it are in 1-leadin.js.
const { row, THEME } = require('./common.js');
module.exports = [
  { name: 'Aszteroidamező', feel: 'field', rate: 1.05, bars: [
    ...['Dm', 'Bb', 'C', 'Am', 'Dm', 'Bb', 'Gm', 'A'].map((c, i) => row(c, THEME[i])),
  ] },
];
