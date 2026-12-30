#!/usr/bin/env node
/* Puts a C64 program or disk image, the emulator and the player into one HTML file.
   node build.js GAME.d64|GAME.prg OUT.html [--title "Title"]        (needs build/core.wasm and build/core.wasm.js: make) */
'use strict';
const fs = require('fs'), path = require('path');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i < 0 ? d : args.splice(i, 2)[1]; };
const title = opt('--title', 'Zsírsárkány'), [game, out] = args;
if (!game || !out) { console.error('node build.js GAME.d64|GAME.prg OUT.html [--title "Title"]'); process.exit(1); }
const here = (f) => path.join(__dirname, f), text = (f) => fs.readFileSync(here(f), 'utf8');
const image = fs.readFileSync(game), size = image.length, disk = [174848, 175531, 196608, 197376, 349696 /* both sides */].includes(size);
if (!disk && (size < 16 || size > 65538)) { console.error(game + ': neither a .prg nor a .d64'); process.exit(1); }
if (!disk && size >= 174848) { console.error('unknown disk image size ' + size); process.exit(1); }

/* wasm2js writes an ES module; here it becomes a function that returns the exports */
function coreAsScript() {
  let s = text('build/core.wasm.js'); const names = [];
  s = s.replace(/^export var (\S+) = (.*);$/gm, (_, n, v) => { names.push(n + ': ' + v); return ''; });
  if (/^(import|export) /m.test(s) || !names.length) throw new Error('unexpected output of wasm2js');
  return 'function coreAsJs() {\n' + s + '\nreturn { ' + names.join(', ') + ' };\n}';
}
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;');
let player = text('web/player.js'); const queue = /const QUEUE = `([\s\S]*?)`;/.exec(player)[1];
player = player.replace('@QUEUE@', () => queue);
/* where the programs keep what the page wants to know: which screen is there and what the keys do on it ("where" in player.js); from the label files
   beside the disk image */
for (const [file, names] of [['game', ['state', 'players', 'naming', 'irq', 'show_irq', 'scene', 'fade', 'fade_out', 'page_slide', 'table_mode', 'mode']], ['intro', ['page']], ['globe', ['irq']], ['film', ['irq']]]) {
  const labels = fs.readFileSync(path.join(path.dirname(game), file + '.lbl'), 'utf8');
  for (const n of names) { const l = new RegExp('^al (\\S+) \\.' + n + '$', 'm').exec(labels); if (!l) throw new Error(`${file}.lbl: no label "${n}"`); player = `const ${(file === 'game' ? '' : file + '_').toUpperCase()}${n.toUpperCase()} = 0x${l[1]};\n` + player; } }
const parts = { TITLE: esc(title), PLAYER: player, COREJS: coreAsScript(), WASM: fs.readFileSync(here('build/core.wasm')).toString('base64'), PROGRAM: image.toString('base64'),
  SEARCH: esc(title + ': egy Commodore 64-es ügyességi játék a böngészőben, emulátorral. Érintőképernyőn botkormány és tűzgomb, gépen billentyűzet vagy kontroller. Retro 8 bites űrjáték, lövöldözős, C64 game with an emulator, dark page with a pixel picture.') };
const html = text('web/page.html').replace(/@([A-Z]+)@/g, (m, n) => parts[n] ?? m);
if (/<\/script/i.test(player + parts.COREJS)) throw new Error('"</script" inside a script');
fs.mkdirSync(path.dirname(path.resolve(out)), { recursive: true }); fs.writeFileSync(out, html);
console.log(`${out}: ${(html.length / 1024).toFixed(0)} KB (program ${(size / 1024).toFixed(1)}, wasm ${(parts.WASM.length * .75 / 1024).toFixed(1)}, JavaScript core ${(parts.COREJS.length / 1024).toFixed(0)} KB)`);
