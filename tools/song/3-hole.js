// Part 3, the black hole and death: the theme gets slower and slower while the beat speeds up.
const { FLAT, up, slow, row, THEME } = require('./common.js');
const HALF = [...slow(up(THEME[0], 4), 2), ...slow(up(THEME[1], 4), 2)];
const QUARTER = [...slow(up(THEME[0], 5, FLAT), 4), ...slow(up(THEME[1], 5, FLAT), 4)];
module.exports = [
  { name: 'Fekete lyuk!', feel: 'hole', rate: 1.125, rateEnd: 1.1875, bars: [ // from 180 to 190 beats a minute
    row('Fm', up(THEME[0], 3, FLAT)), row('Db', up(THEME[1], 3, FLAT)),
    row('F#m', HALF[0]), row('F#m', HALF[1]), row('D', HALF[2]), row('D', HALF[3]),
    row('Gm', QUARTER[0]), row('Gm', QUARTER[1]), row('Gm', QUARTER[2]), row('Gm', QUARTER[3]), row('Eb', QUARTER[4]), row('Eb', QUARTER[5]),
  ] },
  { name: 'Eseményhorizont', feel: 'horizon', rate: 1.1875, fall: [1, 0.9, 0.75, 0.6], bars: [
    row('G#m', 'G#5:8'), row('G#m', 'D#5:4 G#5:4'),
    ['Dm@0', 'D6:8', 'D3:8'], // swallowed: outside time, everything falls
  ] },
  { name: 'Csend', feel: 'void', rate: 1, bars: [
    ['', 'r:8', 'r:8'],
  ] },
];
