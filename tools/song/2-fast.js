// The field goes on: dodging, then the field again, denser and a whole tone higher.
const { up, row, THEME, ZIGZAG } = require('./common.js');
module.exports = [
  { name: 'Cikázás', feel: 'zig', rate: 1.1, bars: [
    ...ZIGZAG.map(([c, lead]) => row(c, lead)),
  ] },
  { name: 'Egyre sűrűbb', feel: 'field2', rate: 1.125, bars: [
    ...['Em', 'C', 'D', 'Bm', 'Em', 'C', 'Am', 'B'].map((c, i) => row(c, up(THEME[i], 2))),
  ] },
];
