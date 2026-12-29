// Addresses inside the fast loader that the language menu needs: build/loader.lbl -> build/core.inc
const fs = require('fs'), side = process.argv[2] === 'side', L = Object.fromEntries(fs.readFileSync(side ? 'build/globe.lbl' : 'build/loader.lbl', 'utf8').split('\n').filter((l) => l).map((l) => [l.split(' ')[2].slice(1), l.split(' ')[1]]));
const list = (names) => names.split(' ').map((n) => { if (!L[n]) throw new Error('no label ' + n); return `${n} = $${L[n].slice(2)}\n`; }).join('');
if (side) fs.writeFileSync('build/langcore.inc', list('langs_fail idle_ langs_errors langs_number langs_ready langs_to_slow langs_names name_ready name_all name_side find_file read_pieces unpack_it langs_sector kernal_load langs_t langs_s track_want sector_want'));
else fs.writeFileSync('build/core.inc', 'stage2 names load_from load_to fast device first_t first_s blocks send_byte dots give_up slow failed langs_todo language bar_all bar_one bar_dots hook intro_irq'.split(' ').map((n) => { if (!L[n]) throw new Error('no label ' + n); return `${n} = $${L[n].slice(2)}\n`; }).join('')
  + ['LANGS_SLOW', 'F_MENU', 'F_SAVE', 'F_GAME', 'F_FLAGS', 'F_INTRO'].map((n) => new RegExp(`^${n} = [$0-9a-f]+`, 'm').exec(fs.readFileSync('src/fastload.s', 'utf8'))[0] + '\n').join(''));
// ... and those inside the language loader (src/langload.s) that src/side.s needs: node tools/core.js side -> build/langcore.inc
