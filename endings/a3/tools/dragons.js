#!/usr/bin/env node
// All sprites of ending A3: the dragon of the game (gfx/ship.txt, gfx/sheets) and the two fat ones (rendered, see art/render.sh).
//   node endings/a3/tools/dragons.js WORKDIR     (in the project folder or with it as the grandparent of tools/)
// Writes sprites.json: { sets: { slim, one, two }, frames }. A fat dragon consists of a body (rows of 3 or 4 multicolour
// sprites) and a head (2 x 2 multicolour ones and 2 x 2 black ones of single dots in front), which moves by itself.
'use strict';
const fs = require('fs'), path = require('path'), { cut, sheet } = require('./sprites.js'); process.chdir(path.join(__dirname, '../../..'));
const W = process.argv[2], png = require(process.cwd() + '/tools/png.js'), ALL = ['burp', 'full'];
const set = () => { const list = [], at = new Map(); return { list, add: (d) => { if (!d) d = new Uint8Array(63); const k = [...d].join(); if (!at.has(k)) { at.set(k, list.length); list.push([...d]); } return at.get(k); } }; };
const out = { sets: {}, frames: {} }, see = [];
for (const [name, k, across, down] of [['one', 1, 3, 2], ['two', 2, 4, 3]]) {
  const s = set(), f = { across, down, body: {}, head: {} }, line = [], heads = []; s.add(null);
  const B = (n) => { const c = cut(`${W}/b${k}-${n}.pam`, { across, down, shared: [11, 5], own: [1] }), y = cut(`${W}/b${k}-${n}.pam`, { across, down, shared: [11, 5], own: [7] }); line.push(c.see); return c.sprites.map((q, i) => (i < 2 ? y : c).sprites[i]?.data); }; // the wing is yellow
  const flap = B('flap'); for (const n of ['rest', 'wide', 'tall', ...(k === 2 ? ['mid'] : [])]) { const b = B(n); f.body[n] = b.map(s.add); if (n === 'rest') f.wing = [b[0], b[1], flap[0], flap[1]].map(s.add); else { f.body[n][0] = f.body.rest[0]; f.body[n][1] = f.body.rest[1]; } }
  for (const n of ['grin', 'open', 'ajar', 'chew', 'chew2', 'shut', 'wow', ...(k === 2 ? ALL : [])]) { const c = cut(`${W}/h${k}-${n}.pam`, { across: 2, down: 2, shared: [11, 5], own: [1], front: [0] }); heads.push(c.see); f.head[n] = [...c.front, ...c.sprites].map((q) => s.add(q?.data)); }
  out.sets[name] = s.list; out.frames[name] = f; see.push(line, heads); console.log(`${name}: ${s.list.length} sprites`); }
{ const s = set(), BITS = { '.': 0, k: 1, g: 2, w: 3 }, blocks = {}; let cur; for (const l of fs.readFileSync('gfx/ship.txt', 'utf8').split('\n')) { if (l.startsWith('#')) continue; if (l[0] === '@') cur = blocks[l.slice(1).trim()] = []; else if (l.trim()) cur.push([...l.trim()].map((c) => BITS[c])); }
  const pack = (px) => { const b = []; for (let y = 0; y < 21; y++) for (let c = 0; c < 3; c++) { let v = 0; for (let i = 0; i < 4; i++) v = v * 4 + px[y][c * 4 + i]; b.push(v); } return b; }, mirror = (r) => [...r].reverse(), f = {};
  for (const [n, k] of [['tail', ['TAIL0', 'TAIL1', 'TAIL2']], ['head', ['HEAD0', 'HEAD1']]]) { f[n + 'R'] = k.map((q) => s.add(pack(blocks[q]))); f[n + 'L'] = k.map((q) => s.add(pack(blocks[q].map(mirror)))); }
  f.turn = png.sprites('gfx/sheets/dragon-turn.png', 5, 2, 1).slice(2, 8).map((p) => s.add(pack(p))); out.sets.slim = s.list; out.frames.slim = f; console.log(`slim: ${s.list.length} sprites`); }
sheet(see, W + '/sprites.ppm', 3); fs.writeFileSync(W + '/sprites.json', JSON.stringify(out));
