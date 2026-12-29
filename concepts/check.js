// Runs the concepts without a browser and checks them against the limits of the machine.
//   node concepts/check.js                      every picture of all six
//   node concepts/check.js seeds                looks for seeds without a ninth sprite on a line
//   node concepts/check.js sheet NAME OUT.png FRAME,FRAME,...   a contact sheet, three across
const fs = require('fs'), vm = require('vm'), png = require('../tools/png.js');
const html = fs.readFileSync(__dirname + '/koncepciok.html', 'utf8'), code = html.match(/<script>([\s\S]*?)\/\* page \*\//)[1];
const { concepts, Vic, SEEDS } = vm.runInNewContext(code + ';({ concepts, Vic, SEEDS })', { atob, console, Uint8Array, Uint16Array, Uint32Array, Int16Array });
const run = (name, each, stop) => { const c = concepts[name], V = new Vic(), draw = c.make(); let over = 0; for (let t = 0; t < c.frames; t++) { V.clear(); draw(V, t); V.lost = []; V.render(); if (each) each(V, t); over += V.lost.length; if (over && stop) return over; } return over; };
const [what, name, out, list] = process.argv.slice(2);
if (what === 'seeds') { for (const n of Object.keys(SEEDS)) { let s = 1; for (; s < 4000; s++) { SEEDS[n] = s; if (!run(n, null, true)) break; } console.log(n, s); } }
else if (what === 'sheet') { const want = list.split(',').map(Number), W = 3 * 324, H = Math.ceil(want.length / 3) * 204, px = new Uint8Array(W * H).fill(4); run(name, (V, t) => want.forEach((w, i) => { if (w === t) for (let y = 0; y < 200; y++) for (let x = 0; x < 320; x++) px[((i / 3 | 0) * 204 + y) * W + (i % 3) * 324 + x] = V.out[y * 320 + x]; })); png.write(out, W, H, px, png.PALETTE); }
else for (const n of Object.keys(concepts)) { let over = 0, chars = 0, crowd = 0, most = 0, first = []; const t0 = Date.now(); run(n, (V, t) => { if (V.lost.length) { over++; if (first.length < 5) first.push(t); } chars = Math.max(chars, V.chars()); if (t % 10 === 0) crowd = Math.max(crowd, V.crowded()); most = Math.max(most, V.sprites.length); }); console.log(`${n}: frames with a lost sprite ${over} ${first}, most characters ${chars}, fields with too many colours ${crowd}, most sprites ${most}, ${Date.now() - t0} ms`); }
