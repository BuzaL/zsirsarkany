// The small dragon of END1 out of gfx/ship.txt and gfx/sheets/dragon-turn.png into endings/a3/gfx/sprites.json (its fat ones need the big rendering, art/render.sh; this one does not).   node slim.js   (in the project folder)
const fs = require('fs'), png = require(process.cwd() + '/tools/png.js'), F = 'endings/a3/gfx/sprites.json', o = JSON.parse(fs.readFileSync(F)), B = { '.': 0, k: 1, g: 2, w: 3 }, b = {}; let cur;
for (const l of fs.readFileSync('gfx/ship.txt', 'utf8').split('\n')) { if (l.startsWith('#')) continue; if (l[0] === '@') cur = b[l.slice(1).trim()] = []; else if (l.trim()) cur.push([...l.trim()].map((c) => B[c])); }
const pack = (p) => { const r = []; for (let y = 0; y < 21; y++) for (let c = 0; c < 3; c++) r.push(p[y].slice(c * 4, c * 4 + 4).reduce((v, x) => v * 4 + x, 0)); return r; }, mir = (p) => p.map((r) => [...r].reverse());
const list = [], at = new Map(), add = (d) => { const k = d.join(); if (!at.has(k)) { at.set(k, list.length); list.push(d); } return at.get(k); }, f = {};
for (const [n, k] of [['tail', ['TAIL0', 'TAIL1', 'TAIL2']], ['head', ['HEAD0', 'HEAD1']]]) { f[n + 'R'] = k.map((q) => add(pack(b[q]))); f[n + 'L'] = k.map((q) => add(pack(mir(b[q])))); }
f.turn = png.sprites('gfx/sheets/dragon-turn.png', 5, 2, 1).slice(2, 8).map((p) => add(pack(p)));
if (JSON.stringify(f) !== JSON.stringify(o.frames.slim)) throw new Error('other numbers of sprites than before: art/render.sh is needed'); o.sets.slim = list; fs.writeFileSync(F, JSON.stringify(o));
