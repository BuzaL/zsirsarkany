// Addresses inside the fast loader that the language menu needs: build/loader.lbl -> build/core.inc
const fs = require('fs'), L = Object.fromEntries(fs.readFileSync('build/loader.lbl', 'utf8').split('\n').filter((l) => l).map((l) => [l.split(' ')[2].slice(1), l.split(' ')[1]]));
fs.writeFileSync('build/core.inc', 'stage2 names load_from load_to find_to fast device first_t first_s blocks send_byte dots'.split(' ').map((n) => { if (!L[n]) throw new Error('no label ' + n); return `${n} = $${L[n].slice(2)}\n`; }).join('') + 'F_FLAGS = 4\n');
