/* The WebAssembly core and its JavaScript twin side by side: node engines.js GAME [frames] */
const fs = require('fs'), path = require('path'), root = path.join(__dirname, '..');
(async () => {
  let s = fs.readFileSync(root + '/build/core.wasm.js', 'utf8'); const names = []; s = s.replace(/^export var (\S+) = (.*);$/gm, (_, n, v) => { names.push(n + ': ' + v); return ''; });
  const js = new Function(s + '\nreturn { ' + names.join(', ') + ' };')(), wa = (await WebAssembly.instantiate(fs.readFileSync(root + '/build/core.wasm'))).instance.exports;
  const p = fs.readFileSync(process.argv[2]), n = +(process.argv[3] || 1500), time = [0, 0]; let pics = 0, worst = 0, count = 0;
  for (const c of [js, wa]) { new Uint8Array(c.memory.buffer).set(p, c.image_buffer()); c.boot(p.length); c.audio_rate(48000); }
  for (let f = 0; f < n; f++) { const joy = f % 97 < 5 ? 16 : f % 50 < 20 ? 1 << (f / 50 & 3) : 0, a = [];
    for (const [i, c] of [js, wa].entries()) { c.set_joy(2, joy); const t = performance.now(); c.run_frame(); time[i] += performance.now() - t; const k = c.audio_take(); a.push([Buffer.from(c.memory.buffer, c.picture(), 384 * 272 * 4), new Float32Array(c.memory.buffer, c.audio_buffer(), k)]); }
    if (!a[0][0].equals(a[1][0])) pics++; if (a[0][1].length !== a[1][1].length) count++; else a[0][1].forEach((v, i) => { worst = Math.max(worst, Math.abs(v - a[1][1][i])); }); }
  console.log(`${n} frames: pictures different ${pics}, sound: frames of other length ${count}, largest difference ${worst.toExponential(1)}; ms per frame: JavaScript ${(time[0] / n).toFixed(2)}, wasm ${(time[1] / n).toFixed(2)}`);
})();
