// Addresses inside the fast loader that the language menu needs: build/loader.lbl -> build/core.inc
const fs = require('fs'), L = Object.fromEntries(fs.readFileSync('build/loader.lbl', 'utf8').split('\n').filter((l) => l).map((l) => [l.split(' ')[2].slice(1), l.split(' ')[1]]));
fs.writeFileSync('build/core.inc', 'stage2 names load_from load_to fast device first_t first_s blocks send_byte dots give_up slow failed langs_todo language bar_all bar_one bar_dots hook intro_irq'.split(' ').map((n) => { if (!L[n]) throw new Error('no label ' + n); return `${n} = $${L[n].slice(2)}\n`; }).join('')
  + ['LANGS_SLOW', 'F_FLAGS', 'F_LANGS', 'F_INTRO'].map((n) => new RegExp(`^${n} = [$0-9a-f]+`, 'm').exec(fs.readFileSync('src/fastload.s', 'utf8'))[0] + '\n').join(''));
