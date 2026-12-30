// The file VORTEX, the last stage on the disk (src/game/vortex.s): its program around the packed picture of the second hole, which lies where it
// lies in HOLE, too: node tools/vortex.js OUT.prg
const fs = require('fs'), file = (n) => fs.readFileSync('build/' + n), at = (n) => parseInt(new RegExp(`^al (\\w+) \\.${n}$`, 'm').exec(fs.readFileSync('build/game.lbl', 'utf8'))[1], 16) - 0xe000;
const from = at('hole1_packed'), to = at('hole2_packed'), a = file('vortexa.bin'), b = file('vortexb.bin'); if (a.length !== from) throw new Error('vortex.js: VORTEXA does not end where the picture begins');
const all = Buffer.concat([Buffer.from([0, 0xe0]), a, file('hole.bin').subarray(from, to), b]); fs.writeFileSync(process.argv[2], all); console.log(`${process.argv[2]}: ${all.length} bytes, ${Math.ceil(all.length / 254)} blocks`);
