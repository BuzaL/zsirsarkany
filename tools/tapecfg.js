// The memory map of the tape version: the black hole is in the program from the start, in the place of the opening picture.
// node tools/tapecfg.js cfg/game.cfg build/game-tape.cfg
const fs = require('fs'); let s = fs.readFileSync(process.argv[2], 'utf8');
const swap = (a, b) => { if (s.split(a).length !== 2) throw new Error('cannot find: ' + a); s = s.replace(a, b); };
swap('HOLES:    load = HOLEFILE, type = ro;', 'HOLES:    load = PACKED, run = PACKRUN, type = ro;'); swap('HOLECODE: load = HOLEFILE, type = ro;', 'HOLECODE: load = PACKED, run = PACKRUN, type = ro;'); swap(/  HOLEFILE:.*\n/.exec(s)[0], ''); s = s.replace(/  SHOWFILE\d: .*\n/g, '').replace(/  SHOW\w+: +(load|start).*\n/g, ''); fs.writeFileSync(process.argv[3], s);
