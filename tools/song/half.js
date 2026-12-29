// For very fast stages: the theme and the dodging runs at half speed, so that no note is shorter than an eighth and the drums
// feel half as fast as the beat. Lists of [chord, melody of one bar].
const { up, slow, hop, play, THEME, ZIGZAG } = require('./common.js');
const S = THEME.map((t) => slow(t, 2)), CHORDS = [['Dm', 'F'], ['Bb', 'Bb'], ['C', 'C'], ['Am', 'Am'], ['Dm', 'F'], ['Bb', 'Bb'], ['Gm', 'C'], ['A', 'A']];
const theme = S.flatMap((bars, k) => bars.map((m, i) => [CHORDS[k][i], m])); // sixteen bars
const run = (...which) => which.flatMap((k) => slow(ZIGZAG[k][1], 2).map((m) => [ZIGZAG[k][0], m])); // two bars for each
const higher = (n) => ([c, m]) => [up(c.replace(/(m|dim7)?$/, '5$1'), n).replace(/\d/, ''), up(m, n)];
const drums = (running, i) => (running ? 'k-----k-s-------' : ['k---h---s---h---', 'k---h-k-s---h-h-'][i % 2]);
const bar = ([c, m], running, i) => play(hop, c, m, { arp: 'eighth', drums: drums(running, i) });
module.exports = { theme, run, higher, bar };
