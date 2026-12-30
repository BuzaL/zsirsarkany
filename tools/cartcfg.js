// The memory map of the cartridge version. As on tape the black hole is there from the start, but the ROM brings it: no place in the
// file for it or for the opening picture. One piece more: what unpacks a language (src/unlang.s), there only while it is needed.
// node tools/cartcfg.js cfg/game.cfg build/game-cart.cfg
const fs = require('fs'); let s = fs.readFileSync(process.argv[2], 'utf8');
const swap = (a, b) => { if (s.split(a).length !== 2) throw new Error('cannot find: ' + a); s = s.replace(a, b); };
{ const t = /  SOUNDTAB: load = LOW.*\n/.exec(s)[0], e = '  SOUND:    load = HIGH, type = rw;\n'; swap(t, ''); swap(e, e + '  SOUNDTAB: load = HIGH, type = ro;\n'); } // (LOW has no room for it here)
swap('file = "build/hole.bin";', 'file = "build/cart-hole.bin";\n  UNLANG:   start = $C800, size = $07C0, file = "build/cart-unlang.bin"; # the copy of the still picture');
swap(/  VORTEXA:  start.*\n/.exec(s)[0], ''); swap(/  VORTEXB:  start.*\n/.exec(s)[0], ''); swap(/  VORTEXA:  load.*\n/.exec(s)[0], ''); swap(/  VORTEXB:  load.*\n/.exec(s)[0], ''); swap(/  HOLEHEAD:.*\n/.exec(s)[0], ''); swap('file = "build/zone.bin";', 'file = "build/cart-zone.bin";'); swap('  HOLES:    load = HOLEFILE, type = ro;', '  HOLES:    load = HOLEFILE, type = ro;\n  UNLANG:   load = UNLANG, type = rw, define = yes;'); s = s.replace(/build\/show/g, 'build/cart-show'); fs.writeFileSync(process.argv[3], s);
