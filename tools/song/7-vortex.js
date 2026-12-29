// The fifth stage: 60 bars, just under a minute, that get faster with every single beat, from 195 to 352 beats a minute, with
// everything at half speed: eight bars of dodging runs and eight of the theme take turns, then once more a tone higher. The last
// bar wants to go to D minor: there everything is swallowed (3-hole.js).
// Only the first 32 bars are stored, the others are the same ones again: FOLD, see song2sid.js and tick in player.s.
// Three sections, about 18 seconds each, only so that a game can go on from their beginnings. Three of these bars are two of the
// game's (which_bar in src/game/stages.s).
const { theme, run, higher, bar } = require('./half.js');
const FROM = 195 / 160, TO = 352.5 / 160;
const FOLD = [{ from: 32, back: 32, up: 2 }, { from: 48, back: 28, up: 0 }];
const list = [...run(0, 1, 2, 3), ...theme.slice(0, 8), ...run(4, 5, 6), ...theme.slice(14), ...theme.slice(8)].map((x, i) => [x, i % 16 < 8, i]);
for (let b = 32; b < 60; b++) { const f = FOLD[b < FOLD[1].from ? 0 : 1], [x, running, i] = list[b - f.back]; list.push([f.up ? higher(f.up)(x) : x, running, i]); }
const bars = list.map(([x, running, i]) => bar(x, running, i));
const rate = (beat) => FROM + (TO - FROM) * beat / (bars.length * 4 - 1);
module.exports = [0, 20, 40].map((from, i, all) => { const to = all[i + 1] ?? bars.length;
  return { name: 'Örvény ' + (i + 1), feel: 'vortex', rate: rate(from * 4), rateEnd: rate(to * 4 - 1), bars: bars.slice(from, to) }; });
module.exports.FOLD = FOLD;
