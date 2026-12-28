// The file in which the game keeps the high score and the player's own settings, as it is on a new disk. See src/game/save.s
const fs = require('fs'), SETTINGS = 12, b = [0x5a, 0x53, SETTINGS, 0x00, 0x05, 0x00, ...new Array(SETTINGS).fill(2)];
let a = 0xa5, c = 0; for (let i = b.length - 1; i >= 0; i--) { a ^= b[i]; const n = a >> 7; a = (a << 1 | c) & 255; c = n; } // save_sum; its carry is 0 at the start
fs.writeFileSync(process.argv[2], Buffer.from([0x34, 0x03, ...b, a]));
