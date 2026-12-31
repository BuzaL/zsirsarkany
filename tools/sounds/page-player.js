/* The page around the demo: the emulated machine (webc64/core) runs build/sounds.prg; the buttons put their orders into the program's variables
   ("remote", "touch") and show what stands there. AT: addresses, DATA: names, both from tools/sounds/page.js */
{
'use strict';
const $ = (id) => document.getElementById(id), FPS = 985248 / (312 * 63), W = 384, CROP = { x: 28, y: 34, w: 328, h: 204 };
const PALETTE = [0x000000, 0xffffff, 0x883932, 0x67b6bd, 0x8b3f96, 0x55a049, 0x40318d, 0xbfce72, 0x8b5429, 0x574200, 0xb86962, 0x505050, 0x787878, 0x94e089, 0x7869c4, 0x9f9f9f];
const SAY = [
  { fire: 'TŰZ', fire2: '2. sárkány', mark: ['★<br>jelölöm', '★<br>kedvenc'], all: 'Mind sorban', music: 'Zene', tune: 'Dal: ', parts: ['Dallam', 'Akkord', 'Basszus+dob', 'Lövés'], solo: 'csak ez', mute: 'néma', a: '<b>A</b>most a játékban', b: '<b>B</b>az én beállításom', loop: '2 mp lövés,<br>2 mp zene', idle: 'nem hat', lock: 'Folyamatos<br>tűz', tabs: ['Változatok', 'Keverés'], names: ['Zene', 'Akkordok', 'Lövés', 'Részarány', 'Csak ez a fegyver'], flags: ['Basszus hátralép', 'Hangolt', 'Ütemre'], presets: ['Most', 'Hangosabb', 'Belemászik'], reset: 'Alaphelyzet',
    short: ['zene', 'akkordok', 'lövés', 'részarány', 'hátralép', 'hangolt', 'ütemre'], yes: ['ki', 'be'], global: 'KÖZÖS', lang: 'English', show: 'Kedvenceim listája', title: 'Kedvenceim', copy: 'Másolás', copied: 'Kimásolva', close: 'Vissza', now: 'mostani', go: 'Indítás', on: 'Folytatás',
    help: 'Válassz fegyvert, aztán a 0–3 gombbal változatot. 0 = ami most a játékban van. A TŰZ nyomva tartva a fegyver valódi ütemében lő, és melegszik is. A töltöttnél tartsd nyomva, aztán engedd el. A ★ megjelöli a kedvencet, a lista alul van. A „Keverés” lapon minden hangerő állítható, közben is lőhetsz; az A és B gomb egy pillanat alatt vált a mostani játék és a te beállításod között.<br><br>Ha iPhone-on nincs hang, kapcsold ki a néma módot.' },
  { fire: 'FIRE', fire2: 'dragon 2', mark: ['★<br>mark it', '★<br>favourite'], all: 'All in turn', music: 'Music', tune: 'Tune: ', parts: ['Melody', 'Chords', 'Bass+drums', 'Shot'], solo: 'only this', mute: 'mute', a: '<b>A</b>the game now', b: '<b>B</b>my setting', loop: '2 s shots,<br>2 s music', idle: 'no effect', lock: 'Fire all<br>the time', tabs: ['Versions', 'Mixer'], names: ['Music', 'Chords', 'Shot', 'Share', 'Only this weapon'], flags: ['Bass ducks', 'Tuned', 'On the beat'], presets: ['Now', 'Louder', 'Climbs in'], reset: 'Reset',
    short: ['music', 'chords', 'shot', 'share', 'duck', 'tuned', 'on beat'], yes: ['off', 'on'], global: 'GLOBAL', lang: 'Magyar', show: 'List of my favourites', title: 'My favourites', copy: 'Copy', copied: 'Copied', close: 'Back', now: 'as it is now', go: 'Start', on: 'Go on',
    help: 'Choose a weapon, then a version with 0–3. 0 = what the game has now. Hold FIRE: it shoots in the weapon\'s real rhythm and gets hot. The charge shot: hold, then let go. ★ marks a favourite, the list is at the bottom. On the page “Mixer” you set how loud everything is, also while you shoot; A and B switch at once between the game as it is now and your setting.<br><br>No sound on an iPhone? Switch off its silent mode.' }];
const bytes64 = (id) => Uint8Array.from(atob($(id).textContent.trim()), (c) => c.charCodeAt(0));
let core, heap, picture, running = false, started = false, last = 0, owed = 0, raf = 0;
const peek = (n, i = 0) => core.peek(AT[n] + i), poke = (n, v, i = 0) => core.poke(AT[n] + i, v), ready = () => started && core.peek(0xfffe) === (AT.irq & 255) && core.peek(0xffff) === AT.irq >> 8;
async function load() {
  try { core = (await WebAssembly.instantiate(bytes64('wasm'), {})).instance.exports; } catch (e) { core = coreAsJs(); }     // (a content security policy may forbid WebAssembly)
  const p = bytes64('program'); heap = new Uint8Array(core.memory.buffer); heap.set(p, core.image_buffer()); if (core.boot(p.length)) throw new Error('boot');
  const pal = new Uint32Array(core.memory.buffer, core.palette(), 16); PALETTE.forEach((c, i) => { pal[i] = 0xff000000 | (c & 255) << 16 | (c & 0xff00) | c >> 16; });
  picture = new Uint8ClampedArray(core.memory.buffer, core.picture(), W * 272 * 4); for (let f = 0; f < 400 && !(core.peek(0xfffe) === (AT.irq & 255) && core.peek(0xffff) === AT.irq >> 8); f++) core.run_frame(); core.run_frame(); core.run_frame(); core.audio_take();
}
const g = $('screen').getContext('2d', { alpha: false }), frame = g.createImageData(CROP.w, CROP.h);
function draw() { for (let y = 0; y < CROP.h; y++) { const o = ((y + CROP.y) * W + CROP.x) * 4; frame.data.set(picture.subarray(o, o + CROP.w * 4), y * CROP.w * 4); } g.putImageData(frame, 0, 0); }
/* the sound: as in webc64/web/player.js */
const makeQueue = @QUEUE@;
const WORKLET = `const queue = ${makeQueue.toString()}; registerProcessor('c64-sound', class extends AudioWorkletProcessor { constructor() { super(); this.t = { n: sampleRate * .05 }; this.q = queue(this.t); this.k = 0; this.port.onmessage = (e) => { if (e.data.clear) this.q.clear(); else this.q.put(e.data); }; }
  process(_, o) { this.q.take(o[0][0]); for (let c = 1; c < o[0].length; c++) o[0][c].set(o[0][0]); if (++this.k % 8 === 0) this.port.postMessage(this.q.state()); return true; } });`;
const sound = { ctx: null, out: null, state: { have: 0 }, send() {},
  async open() { if (this.ctx) return; const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return; try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch (e) { /* older Safari */ }
    const c = this.ctx = new AC({ latencyHint: 'interactive' }); c.resume().catch(() => {}); core.audio_rate(c.sampleRate); this.target = c.sampleRate * .05; const v = this.volume = c.createGain(); v.gain.value = 1.7; v.connect(c.destination);
    for (const url of [() => URL.createObjectURL(new Blob([WORKLET], { type: 'text/javascript' })), () => 'data:text/javascript,' + encodeURIComponent(WORKLET)]) { if (this.out || !c.audioWorklet) break;
      try { await c.audioWorklet.addModule(url()); const n = this.out = new AudioWorkletNode(c, 'c64-sound', { numberOfInputs: 0, outputChannelCount: [2] }); n.port.onmessage = (e) => { this.state = e.data; }; this.send = (a) => n.port.postMessage(a, a.buffer ? [a.buffer] : []); } catch (e) { this.out = null; } }
    if (!this.out) { const t = { n: this.target = c.sampleRate * .075 }, q = makeQueue(t), n = this.out = c.createScriptProcessor(1024, 0, 2); n.onaudioprocess = (e) => { const a = e.outputBuffer.getChannelData(0); q.take(a); e.outputBuffer.getChannelData(1).set(a); this.state = q.state(); }; this.send = (a) => { if (a.clear) q.clear(); else q.put(a); }; }
    this.out.connect(v); },
  push(n) { if (!this.out || this.ctx.state !== 'running') return; this.send(new Float32Array(core.memory.buffer, core.audio_buffer(), n).slice()); const off = (this.target * 1.2 - this.state.have) / this.target; core.audio_rate(this.ctx.sampleRate * (1 + Math.max(-1, Math.min(1, off)) * .006)); } };

/* ---- orders ---- */
const orders = [], fires = [new Set(), new Set()], least = [0, 0];
const order = (name, value = 0) => { if (started) orders.push([DATA.DO.indexOf(name) + 1, value]); if (started && !running) go(); };
function step() {
  if (ready()) { if (orders.length && !peek('remote')) { const [n, v] = orders.shift(); poke('remote_value', v); poke('remote', n); } for (let i = 0; i < 2; i++) { if (least[i]) least[i]--; poke('touch', fires[i].size || least[i] ? 1 : 0, i); } }
  core.run_frame(); meter(); sound.push(core.audio_take());
}
function loop(now) { if (!running) return; raf = requestAnimationFrame(loop); let dt = now - last; last = now; if (dt > 250) dt = 20; owed = Math.min(owed + dt * FPS / 1000, 5); let any = false; while (owed >= 1) { owed--; step(); any = true; } if (any) { draw(); look(); bars(); } }
function run(on) { if (on === running) return; running = on; cancelAnimationFrame(raf); if (on) { last = performance.now(); owed = 1; raf = requestAnimationFrame(loop); if (sound.ctx) sound.ctx.resume().catch(() => {}); } else { fires.forEach((f) => f.clear()); if (sound.ctx) { sound.send({ clear: 1 }); sound.ctx.suspend().catch(() => {}); } } }
async function go() { const first = !started; started = true; $('cover').hidden = true; const o = sound.open(); if (first) { await Promise.race([o, new Promise((r) => setTimeout(r, 1500))]); keep.put(); } run(true); }
function stop() { if (!started) return; run(false); $('go').textContent = say().on; $('cover').hidden = false; }

/* ---- what is there ---- */
const TOP = [16, 16, 16, 5, 2, 2, 2], many = (n, k) => Array.from({ length: k }, (_, i) => peek(n, i)); let savedMix = '';
const keep = { key: 'zsirsarkany-fegyverhangok', put() { try { const a = JSON.parse(localStorage.getItem(this.key)); this.mix(); if (Array.isArray(a) && a.length === 12) a.forEach((v, i) => { if (v >= 0 && v < 4) { poke('favourite', v, i); poke('version', v, i); } }); order('page'); order('page'); order('page'); order('weapon', peek('line')); } catch (e) { /* no storage here */ } },
  mix() { const m = JSON.parse(localStorage.getItem(this.key + '-mix3')); if (!m || m.mixer.length !== 7 || m.own.length !== 12) return; m.own.forEach((v, i) => { if (v >= 0 && v < 17) poke('own_level', v, i); }); m.mixer.forEach((v, i) => { if (v >= 0 && v < TOP[i]) poke('mixer', v, i); }); poke('preset', m.preset & 3); },
  saveMix(m) { try { localStorage.setItem(this.key + '-mix3', JSON.stringify(m)); } catch (e) { /* the same */ } },
  save(a) { try { localStorage.setItem(this.key, JSON.stringify(a)); } catch (e) { /* the same */ } } };
let shown = '', saved = ''; const lang = () => (core && peek('language') ? 1 : 0), say = () => SAY[lang()];
const marks = () => Array.from({ length: 12 }, (_, i) => peek('favourite', i));
function look(always) {
  const L = lang(), line = peek('line'), v = peek('version', line), m = marks(), now = [L, line, v, m, peek('muted'), peek('song'), many('mixer', 7), many('own_level', 12), peek('preset'), peek('compare'), peek('looping'), soloed, muted, peek('all_on'), fires[0].has('lock')].join(); if (now === shown && !always) return; shown = now; const s = SAY[L];
  if (saved && saved !== m.join()) keep.save(m.map((x) => (x < 4 ? x : -1))); saved = m.join();
  const w = $('weapon'); if (w.dataset.l !== '' + L) { w.dataset.l = L; w.innerHTML = DATA.weapons[L].map((n, i) => `<option value="${i}">${n}</option>`).join(''); document.documentElement.lang = L ? 'en' : 'hu'; }
  w.value = line; const c = PALETTE[DATA.colours[line]].toString(16).padStart(6, '0'); w.style.color = { '40318d': '#8f86ff', '883932': '#e0776e', '8b3f96': '#cf7fdb', '8b5429': '#d9935a' }[c] || '#' + c;
  $('versions').querySelectorAll('button').forEach((b, i) => { b.setAttribute('aria-pressed', i === v); b.children[0].textContent = i; b.children[1].textContent = DATA.versions[L][line][i].toLowerCase(); b.children[2].textContent = m[line] === i ? '★' : ''; });
  $('fire').textContent = s.fire; $('fire2').textContent = s.fire2; $('mark').innerHTML = s.mark[m[line] === v ? 1 : 0]; $('mark').setAttribute('aria-pressed', m[line] === v); $('all').textContent = s.all; $('all').setAttribute('aria-pressed', !!peek('all_on'));
  $('music').textContent = s.music; $('music').setAttribute('aria-pressed', !peek('muted')); $('tune').textContent = s.tune + DATA.tunes[L][peek('song')].toLowerCase(); $('lang').textContent = s.lang; $('show').textContent = `${s.show} (${m.filter((x) => x < 4).length}/12)`;
  const x = many('mixer', 7), own = many('own_level', 12), pre = peek('preset'), mixed = JSON.stringify({ mixer: x, own, preset: pre }); if (savedMix && savedMix !== mixed) keep.saveMix({ mixer: x, own, preset: pre }); savedMix = mixed;
  const both = x[0] && x[1], idle = [0, !x[0], 0, !x[2] || !both, !x[2]], now_ = !!peek('compare');
  sliders.forEach((e, i) => { const n = i < 4 ? x[i] : own[line]; e.label.className = idle[i] || now_ ? 'off' : ''; e.name.textContent = s.names[i]; if (document.activeElement !== e.input || !dragging) e.input.value = n; e.out.textContent = idle[i] ? s.idle : i === 3 ? DATA.shares[L][n].replace('PREMIX ', '').toLowerCase() : i === 4 ? signed(n) : n; });
  flags.forEach((b, i) => { b.textContent = s.flags[i]; b.setAttribute('aria-pressed', !!x[4 + i]); }); presets.forEach((b, i) => { b.textContent = s.presets[i]; b.setAttribute('aria-pressed', pre === i); }); reset.textContent = s.reset; lock.innerHTML = s.lock; loop_.innerHTML = s.loop; loop_.setAttribute('aria-pressed', !!peek('looping')); $('a').innerHTML = s.a; $('b').innerHTML = s.b; $('a').setAttribute('aria-pressed', now_); $('b').setAttribute('aria-pressed', !now_); flags.forEach((b) => { b.style.opacity = x[2] && !now_ ? 1 : .4; });
  parts.forEach((q, i) => { q.name.textContent = s.parts[i]; q.solo.textContent = s.solo; q.mute.textContent = s.mute; q.solo.setAttribute('aria-pressed', soloed === i); q.mute.setAttribute('aria-pressed', muted[i]); q.box.className = heard(i) ? '' : 'off'; }); lock.setAttribute('aria-pressed', fires[0].has('lock'));
  [0, 1].forEach((i) => { const b = $('tab' + i); b.textContent = s.tabs[i]; b.setAttribute('aria-pressed', document.body.classList.contains('mixing') === !!i); }); $('how').textContent = DATA.how[L][told].toLowerCase().replace(/(^|\. )\p{L}/gu, (c) => c.toUpperCase());
  $('help').innerHTML = s.help; $('close').textContent = s.close; $('copy').textContent = s.copy;
}
function list() { const L = lang(), m = marks(), own = many('own_level', 12), s = say(); $('list').querySelector('h1').textContent = s.title;
  $('list').querySelector('table').innerHTML = m.map((x, i) => `<tr><td>${DATA.weapons[L][i]}</td><td>${x < 4 ? x : '–'}</td><td>${x < 4 ? DATA.versions[L][i][x].toLowerCase() : ''}${own[i] === 8 ? '' : ' ' + signed(own[i])}</td></tr>`).join('');
  $('text').value = m.map((x, i) => `${DATA.weapons[L][i]} ${x < 4 ? x : '-'}${own[i] === 8 ? '' : ' ' + signed(own[i])}`).join(', ');
  $('text').value = `${s.global}: ${many('mixer', 7).map((v, i) => `${s.short[i]} ${i < 3 ? v : i === 3 ? DATA.shares[L][v].replace('PREMIX ', '').toLowerCase() : s.yes[v]}`).join(', ')}${peek('preset') < 3 ? ` (${s.presets[peek('preset')]})` : ''}; ${$('text').value}\n${settings()}`; $('list').hidden = false; }

/* his settings as one line for a program: tools/sounds/table.py says what it means */
function settings() { const m = marks(), x = many('mixer', 7), own = many('own_level', 12), names = DATA.keys, by = names.map((_, w) => DATA.order.indexOf(w)), left = names.filter((_, w) => m[by[w]] > 3);
  return JSON.stringify({ zs: 'weapon-sounds', v: 3, versions: Object.fromEntries(names.map((n, w) => [n, m[by[w]] < 4 ? m[by[w]] : peek('version', by[w])])), ...(left.length ? { unmarked: left } : {}), own: Object.fromEntries(names.map((n, w) => [n, own[by[w]] - 8]).filter(([, v]) => v)), music: x[0], chords: x[1], shot: x[2], share: x[3], duck: x[4], tuned: x[5], grid: x[6] }); }
/* the parts of the sound, from the emulated chip itself: how loud each one is, and which are heard */
let soloed = -1; const muted = [false, false, false, false], heard = (i) => (soloed >= 0 ? soloed === i : !muted[i]), bar = [0, 0, 0, 0], switches = () => { for (let i = 0; i < 4; i++) core.part_heard(i, heard(i) ? 1 : 0); };
function meter() { const v = new Float32Array(core.memory.buffer, core.parts(), 4); for (let i = 0; i < 4; i++) bar[i] = Math.max(bar[i] * .9, v[i]); }
function bars() { if (document.body.classList.contains('mixing')) parts.forEach((q, i) => { q.bar.style.transform = `scaleX(${Math.max(0, Math.min(1, 1 + Math.log10(bar[i] / .42 + 1e-6) / 1.6)).toFixed(3)})`; }); }     // 32 dB

/* the mixer: every value goes into the program at once; "set" takes number of the line * 32 + value */
const signed = (n) => (n < 8 ? '\u2212' + (8 - n) : '+' + (n - 8)), box = $('mixer'), el = (n, to, id) => { const e = document.createElement(n); if (id) e.id = id; to.append(e); return e; }; let told = 2, dragging = false;
const set = (i, v) => { const k = orders.findIndex((o) => o.set === i); if (k >= 0) orders.splice(k, 1); order('set', i << 5 | v); if (orders.length) orders[orders.length - 1].set = i; };
const parts_ = el('div', box, 'parts'), parts = [0, 1, 2, 3].map((i) => { const b = el('div', parts_), name = el('span', b), t = el('div', b), solo = el('button', b), mute = el('button', b); t.className = 'bar'; mute.className = 'mute'; solo.onclick = () => { soloed = soloed === i ? -1 : i; switches(); look(); }; mute.onclick = () => { muted[i] = !muted[i]; soloed = -1; switches(); look(); }; return { box: b, name, bar: el('i', t), solo, mute }; });
const pre_ = el('div', box, 'presets'); pre_.className = 'row'; const presets = [0, 1, 2].map((i) => { const b = el('button', pre_); b.onclick = () => order('preset', i); return b; });
const sliders = [15, 15, 15, 4, 16].map((max, i) => { const label = el('label', box), l = label, name = el('span', l), input = el('input', l), out = el('output', l); Object.assign(input, { type: 'range', min: 0, max, step: 1 }); input.oninput = () => { told = i < 4 ? i : 7; set(i < 4 ? i : 7, +input.value); };
  input.addEventListener('pointerdown', () => { dragging = true; }); for (const k of ['pointerup', 'pointercancel']) input.addEventListener(k, () => { dragging = false; input.blur(); }); return { label, name, input, out }; });
const row_ = el('div', box); row_.className = 'row'; const flags = [0, 1, 2].map((i) => { const b = el('button', row_); b.onclick = () => { told = 4 + i; set(4 + i, peek('mixer', 4 + i) ^ 1); }; return b; });
el('p', box, 'how'); const last_ = el('div', box); last_.className = 'row'; const loop_ = el('button', last_, 'loop'), lock = el('button', last_, 'lock'), reset = el('button', last_, 'reset'); lock.onclick = () => { if (!fires[0].delete('lock')) { fires[0].add('lock'); if (started && !running) go(); } }; reset.onclick = () => { soloed = -1; muted.fill(false); switches(); order('reset'); }; loop_.onclick = () => order('loop');
const ab = (v) => { if (!!peek('compare') !== v && !orders.some((o) => o[0] === DATA.DO.indexOf('compare') + 1)) order('compare'); }; $('a').onclick = () => ab(true); $('b').onclick = () => ab(false);
[0, 1].forEach((i) => { $('tab' + i).onclick = () => { document.body.classList.toggle('mixing', !!i); if (!i) { fires[0].delete('lock'); ab(false); if (peek('looping')) order('loop'); soloed = -1; muted.fill(false); switches(); } look(true); }; });
for (let i = 0; i < 4; i++) { const b = document.createElement('button'); b.innerHTML = '<b></b><span></span><i></i>'; b.onclick = () => { order('version', i); least[0] = DATA.order[peek('line')] === 10 ? 45 : 4; }; $('versions').append(b); }        // (a tap also fires once)
$('prev').onclick = () => order('cursor', 255); $('next').onclick = () => order('cursor', 1); $('weapon').onchange = (e) => { order('weapon', +e.target.value); e.target.blur(); };
$('mark').onclick = () => order('mark'); $('all').onclick = () => order('all'); $('music').onclick = () => order('mute'); $('tune').onclick = () => order('tune'); $('lang').onclick = () => order('language');
$('show').onclick = list; $('close').onclick = () => { $('list').hidden = true; }; $('go').onclick = go;
$('copy').onclick = async () => { const t = $('text'); let ok = false; try { await navigator.clipboard.writeText(t.value); ok = true; } catch (e) { t.focus(); t.select(); try { ok = document.execCommand('copy'); } catch (x) { /* he can select it himself */ } } if (ok) { $('copy').textContent = say().copied; setTimeout(() => { $('copy').textContent = say().copy; }, 1500); } };
['fire', 'fire2'].forEach((n, i) => { const b = $(n), off = (e) => { fires[i].delete(e.pointerId); b.classList.toggle('on', fires[i].size > 0); };
  b.addEventListener('pointerdown', (e) => { e.preventDefault(); if (started && !running) go(); try { b.setPointerCapture(e.pointerId); } catch (x) { /* gone */ } fires[i].add(e.pointerId); least[i] = 3; b.classList.add('on'); }); for (const k of ['pointerup', 'pointercancel', 'lostpointercapture']) b.addEventListener(k, off);
  for (const k of ['touchstart', 'touchmove', 'touchend']) b.addEventListener(k, (e) => { if (e.cancelable) e.preventDefault(); }, { passive: false }); });
for (const k of ['contextmenu', 'gesturestart', 'dblclick']) document.addEventListener(k, (e) => { if (e.target.id !== 'text') e.preventDefault(); }, { passive: false });
/* a computer's keyboard: the keys of the C64 */
const KEYS = { Digit0: ['version', 0], Digit1: ['version', 1], Digit2: ['version', 2], Digit3: ['version', 3], ArrowDown: ['cursor', 1], ArrowUp: ['cursor', 255], KeyF: ['mark'], KeyA: ['all'], KeyT: ['tune'], KeyM: ['mute'], KeyC: ['mix'], KeyL: ['language'], KeyR: ['reset'], KeyB: ['compare'], KeyO: ['loop'], F1: ['preset', 0], F3: ['preset', 1], NumpadAdd: ['own', 1], NumpadSubtract: ['own', 255], Equal: ['own', 1], Minus: ['own', 255] };
addEventListener('keydown', (e) => { if (!started || !running || !$('list').hidden || e.ctrlKey || e.metaKey || e.altKey) return; const i = { Space: 0, Enter: 1 }[e.code]; if (i !== undefined) { e.preventDefault(); if (!e.repeat) { fires[i].add(e.code); least[i] = 3; } } else if (KEYS[e.code] && !e.repeat) { e.preventDefault(); order(...KEYS[e.code]); } });
addEventListener('keyup', (e) => { fires.forEach((f) => f.delete(e.code)); if (e.code === 'Space') e.preventDefault(); }); document.querySelectorAll('main button').forEach((b) => b.addEventListener('click', () => b.blur()));
addEventListener('blur', () => fires.forEach((f) => f.clear())); document.addEventListener('visibilitychange', () => { if (document.hidden) stop(); }); addEventListener('pagehide', stop);
load().then(() => { draw(); look(true); $('go').textContent = say().go; $('go').disabled = false; window.demo = { peek, get running() { return running; }, sound, core }; }, (e) => { $('go').textContent = 'Hiba: ' + (e && e.message || e); });
}
