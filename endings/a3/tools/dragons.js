#!/usr/bin/env node
// All sprites of ending A3: the dragon of the game (gfx/ship.txt, gfx/sheets) and the two fat ones (rendered, see art/render.sh).
//   node endings/a3/tools/dragons.js WORKDIR     (in the project folder or with it as the grandparent of tools/)
// Writes sprites.json: { sets: { slim, one, two }, frames }. A fat dragon consists of a body (rows of 3 or 4 multicolour
// sprites) and a head (2 x 2 multicolour ones and 2 x 2 black ones of single dots in front), which moves by itself.
'use strict';
const { squeeze } = require('./squeeze.js'), { crunch } = require('../../../tools/pack.js'), fs = require('fs'), path = require('path'), { cut, sheet } = require('./sprites.js'); process.chdir(path.join(__dirname, '../../..'));
const W = process.argv[2], png = require(process.cwd() + '/tools/png.js'), ALL = ['burp', 'full'];
const set = () => { const list = [], at = new Map(); return { list, add: (d) => { if (!d) d = new Uint8Array(63); const k = [...d].join(); if (!at.has(k)) { at.set(k, list.length); list.push([...d]); } return at.get(k); } }; };
const out = { sets: {}, frames: {} }, see = [];
// only those that are used; and those that are alike lie behind each other: the packer finds the one before 64 bytes back
function sorted(list, f, users) {
  const alike = (a, b) => { let c = 0, before = false; for (let i = 0; i < 63; i++) { const same = a[i] === b[i]; c += same ? (before ? 8 : 0) : -1; before = same; } return c; }, used = new Set([...Object.values(f.body), f.wing, ...Object.values(f.head)].flat()), left = list.map((_, i) => i).slice(1).filter((i) => used.has(i)), o = [0];
  while (left.length) { const last = list[o[o.length - 1]], k = left.reduce((b, i, n) => { const c = alike(last, list[i]); return c > b[0] ? [c, n] : b; }, [-Infinity, 0])[1]; o.push(left.splice(k, 1)[0]); }
  const to = new Map(o.map((v, i) => [v, i])), all = o.map((i) => list[i]); list.splice(0, list.length, ...all); for (const l of [...Object.values(f.body), f.wing, ...Object.values(f.head)]) l.forEach((v, i) => { l[i] = to.get(v); }); for (const u of users.splice(0).filter((u) => to.has(u[0]) && to.has(u[1]))) { users.push(u); u[0] = to.get(u[0]); u[1] = to.get(u[1]); } }
// a dot that nobody misses may be what the packer likes better (squeeze.js); a sprite can have several users
function cheaper(list, users, pieces) {
  const PRICE = 0.0015, by = new Map(); for (const u of users) for (const id of new Set([u[0], u[1]])) if (id) { if (!by.has(id)) by.set(id, []); by.get(id).push(u); }
  const dots = (id, b, j) => list[id][b] >> (6 - 2 * j) & 3, cost = (u, b) => { let c = 0; for (let j = 0; j < 4; j++) { const v = dots(u[0], b, j), f = dots(u[1], b, j), C = u[2][(b / 3 | 0) * 12 + b % 3 * 4 + j]; c += C ? C[v * 4 + f] ?? 0.2 : v || f ? 0.1 : 0; } return c; };
  for (const [a, z] of pieces) squeeze(() => list.slice(a, z).flatMap((l) => [...l, 0]), (i, v) => { const id = a + (i >> 6), b = i & 63, l = by.get(id) || []; let c = 0; for (const u of l) c -= cost(u, b); list[id][b] = v; for (const u of l) c += cost(u, b); return c; }, { price: PRICE, passes: 14, locked: (i) => (i & 63) === 63 || !by.has(a + (i >> 6)), crunch }); }
for (const [name, k, across, down] of [['one', 1, 3, 2], ['two', 2, 4, 3]]) {
  const s = set(), f = { across, down, body: {}, head: {} }, line = [], heads = [], users = []; s.add(null); // users: which sprite shows what: [the multicolour one, the one in front of it, what every pair of dots costs]
  const B = (n) => { const c = cut(`${W}/b${k}-${n}.pam`, { across, down, shared: [11, 5], own: [1] }), y = cut(`${W}/b${k}-${n}.pam`, { across, down, shared: [11, 5], own: [7] }); line.push(c.see); return c.sprites.map((q, i) => { const w = i < 2 ? y : c, id = s.add(w.sprites[i]?.data); if (i > 1 || n === 'rest' || n === 'flap') users.push([id, 0, w.costs[i]]); return id; }); }; // the wing is yellow
  const flap = B('flap'); for (const n of ['rest', 'wide', 'tall', ...(k === 2 ? ['mid'] : [])]) { const b = B(n); f.body[n] = b; if (n === 'rest') f.wing = [b[0], b[1], flap[0], flap[1]]; else { f.body[n][0] = f.body.rest[0]; f.body[n][1] = f.body.rest[1]; } }
  for (const n of ['grin', 'open', 'ajar', 'chew', 'chew2', 'shut', 'wow', ...(k === 2 ? ALL : [])]) { const c = cut(`${W}/h${k}-${n}.pam`, { across: 2, down: 2, shared: [11, 5], own: [1], front: [0] }); heads.push(c.see); f.head[n] = [...c.front, ...c.sprites].map((q) => s.add(q?.data)); c.costs.forEach((t, i) => users.push([f.head[n][4 + i], f.head[n][i], t])); }
  sorted(s.list, f, users); cheaper(s.list, users, name === 'two' ? [[0, 48], [48, s.list.length]] : [[0, s.list.length]]);
  out.sets[name] = s.list; out.frames[name] = f; see.push(line, heads); console.log(`${name}: ${s.list.length} sprites`); }
{ const s = set(), BITS = { '.': 0, k: 1, g: 2, w: 3 }, blocks = {}; let cur; for (const l of fs.readFileSync('gfx/ship.txt', 'utf8').split('\n')) { if (l.startsWith('#')) continue; if (l[0] === '@') cur = blocks[l.slice(1).trim()] = []; else if (l.trim()) cur.push([...l.trim()].map((c) => BITS[c])); }
  const pack = (px) => { const b = []; for (let y = 0; y < 21; y++) for (let c = 0; c < 3; c++) { let v = 0; for (let i = 0; i < 4; i++) v = v * 4 + px[y][c * 4 + i]; b.push(v); } return b; }, mirror = (r) => [...r].reverse(), f = {};
  for (const [n, k] of [['tail', ['TAIL0', 'TAIL1', 'TAIL2']], ['head', ['HEAD0', 'HEAD1']]]) { f[n + 'R'] = k.map((q) => s.add(pack(blocks[q]))); f[n + 'L'] = k.map((q) => s.add(pack(blocks[q].map(mirror)))); }
  f.turn = png.sprites('gfx/sheets/dragon-turn.png', 5, 2, 1).slice(2, 8).map((p) => s.add(pack(p))); out.sets.slim = s.list; out.frames.slim = f; console.log(`slim: ${s.list.length} sprites`); }
sheet(see, W + '/sprites.ppm', 3); fs.writeFileSync(W + '/sprites.json', JSON.stringify(out));
