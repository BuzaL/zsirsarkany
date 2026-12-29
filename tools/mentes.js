// The file in which the game keeps the best scores and the player's own settings, as it is on a new disk. See src/game/save.s
const fs = require('fs'), SETTINGS = 12, letters = require('./letters.js');
const BEST = [['BLZ', 100], ['CLAUDE', 80], ['LILLA', 60], ['PETI', 50], ['VILI', 40]];   // thousands of points
const CH_0 = +/^CH_0 = (\d+)$/m.exec(fs.readFileSync(__dirname + '/../build/gfx.inc', 'utf8'))[1], code = (c) => c === ' ' ? 0 : c.charCodeAt(0) - 65 + CH_0 - 26;
const sum = (b) => { let a = 0xa5, c = 0; for (let i = b.length - 1; i >= 0; i--) { a ^= b[i]; const n = a >> 7; a = (a << 1 | c) & 255; c = n; } return a; }; // save_sum; its carry is 0 at the start
const points = (p) => [4, 2, 0].map((i) => parseInt(String(p * 1000).padStart(6, '0').substr(i, 2), 16));   // decimal digits, the last two first
const b = [0xff /* no language chosen yet, see src/intro.s */, 0x53, SETTINGS, ...points(BEST[0][1]), ...new Array(SETTINGS).fill(2)]; b.push(sum(b));
for (const [n, p] of BEST) b.push(...[...n.padEnd(6)].map(code), ...points(p)); b.push(sum(b));
fs.writeFileSync(process.argv[2], Buffer.from([0x34, 0x03, ...b]));
