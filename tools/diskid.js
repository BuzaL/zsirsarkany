// The two letters of the disk's ID: node tools/diskid.js SIDE. Every version of the game gets its own ones, from the contents of build/game.prg: the game
// knows its disk by them, and must neither load from nor write to the disk of another version, where the same files lie in other places. (It sees only the
// two together, by exclusive or: src/game/disk.s.)
const fs = require('fs'), LETTERS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ', sum = require('crypto').createHash('sha256').update(fs.readFileSync('build/game.prg')).digest(), OLD = [0x32 ^ 0x36, 0x32 ^ 0x42]; // "26", "2B"
const all = []; for (const a of '0123456789') for (const b of LETTERS) all.push(a + b); const xor = (s) => s.charCodeAt(0) ^ s.charCodeAt(1), good = all.filter((s) => !OLD.includes(xor(s)));
const one = good[sum.readUInt32LE(0) % good.length], rest = good.filter((s) => xor(s) !== xor(one)), two = rest[sum.readUInt32LE(4) % rest.length];
console.log(process.argv[2] === '2' ? two : one);
