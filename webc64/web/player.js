/* The page around the machine: runs it at 50.12 frames a second, shows the picture, plays the sound, reads the controls. */
{
'use strict';
const $ = (id) => document.getElementById(id);
const FPS = 985248 / (312 * 63), W = 384, H = 272;
const TALL = { x: 24, y: 4, w: 336, h: 264 }, LOW = { x: 24, y: 11, w: 336, h: 246 };   // nothing but border outside of these; LOW: a phone on its side, only up to the score lines
let CROP = TALL;
const PIXEL = 0.9365;                            // width : height of a PAL pixel
const PALETTE = [0x000000, 0xffffff, 0x883932, 0x67b6bd, 0x8b3f96, 0x55a049, 0x40318d, 0xbfce72, 0x8b5429, 0x574200, 0xb86962, 0x505050, 0x787878, 0x94e089, 0x7869c4, 0x9f9f9f];
const LOUD = 1.7;
const UP = 1, DOWN = 2, LEFT = 4, RIGHT = 8, FIRE = 16;
const say = (text, ms = 5000) => { const n = $('note'); n.textContent = text; n.hidden = !text; clearTimeout(say.t); if (text && ms) say.t = setTimeout(() => { n.hidden = true; }, ms); };
const bytes64 = (id) => { const s = atob($(id).textContent.trim()), b = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) b[i] = s.charCodeAt(i); $(id).textContent = ''; return b; };

/* ---- the machine ---- */
let core, engine = '', heap, picture, start0;     // start0: memory of the machine at the moment to start from
async function loadCore() {
  const wasm = bytes64('wasm');
  try { core = (await WebAssembly.instantiate(wasm, {})).instance.exports; engine = 'wasm'; }
  catch (e) { core = coreAsJs(); engine = 'js'; } // a content security policy may forbid WebAssembly
  const p = bytes64('program'); if (p.length > core.image_capacity()) throw new Error('túl nagy program');
  heap = new Uint8Array(core.memory.buffer); heap.set(p, core.image_buffer());
  const e = core.boot(p.length); if (e) throw new Error('a program nem indítható (' + e + ')');
  const pal = new Uint32Array(core.memory.buffer, core.palette(), 16);
  PALETTE.forEach((c, i) => { pal[i] = 0xff000000 | (c & 255) << 16 | (c & 0xff00) | c >> 16; });
  picture = new Uint8ClampedArray(core.memory.buffer, core.picture(), W * H * 4); kept.open();
}
/* Runs ahead without a sound until something has been drawn, and starts from there later: a packed program unpacks first. */
async function findStart() {
  const p32 = new Uint32Array(core.memory.buffer, core.picture(), W * H); let some = null, at = 0, t = performance.now();
  start0 = heap.slice();
  for (let f = 1; f <= 500; f++) {
    core.run_frame(); core.audio_take();
    if (f % 4 === 0) { const seen = new Set(); for (let y = 40; y < 232; y += 3) for (let x = 36; x < 348; x += 3) seen.add(p32[y * W + x]);
      if (seen.size >= 5) { start0 = heap.slice(); return; }
      if (seen.size >= 2 && !some) { some = heap.slice(); at = f; } if (some && f >= at + 50) break; }   // a plain menu
    if (performance.now() - t > 30) { await new Promise((r) => setTimeout(r)); t = performance.now(); } }
  if (some) start0 = some;
  restore();
}
/* What the game saves on its disk (high score, own settings) goes into the browser's memory, if there is one. */
const kept = { key: 'zsirsarkany-c64-mentes', data: null, seen: 0,
  open() { try { const t = localStorage.getItem(this.key); if (t && t.length < 1400) { this.data = Uint8Array.from(atob(t), (c) => c.charCodeAt(0)); this.data[0] = 0x34; this.data[1] = 3; } }  /* older versions kept it elsewhere */ catch (e) { /* no storage here: it lasts until the page is closed */ } },
  apply() { if (this.data) { heap.set(this.data, core.kept_file()); core.kept_restore(this.data.length); } this.seen = core.kept_changes(); },
  look() { const n = core.kept_changes(); if (n === this.seen) return; this.seen = n; const a = core.kept_file(); this.data = heap.slice(a, a + core.kept_length());
    try { localStorage.setItem(this.key, btoa(String.fromCharCode(...this.data))); } catch (e) { /* as above */ } } };
function restore() { heap.set(start0); kept.apply(); core.audio_take(); if (sound.ctx) core.audio_rate(sound.ctx.sampleRate); }

/* ---- the picture ---- */
const screen = $('screen'), g = screen.getContext('2d', { alpha: false });
const small = document.createElement('canvas'), sg = small.getContext('2d', { alpha: false }); let frame;
function crop(c) { if (frame && c === CROP) return; CROP = c; small.width = c.w; small.height = c.h; frame = sg.createImageData(c.w, c.h); screen.width = 0; }
crop(TALL);
/* Whole-number enlargement with hard edges first, then the browser scales that to the exact size: pixels stay crisp and even. */
function draw() {
  for (let y = 0, d = frame.data; y < CROP.h; y++) { const o = ((y + CROP.y) * W + CROP.x) * 4; d.set(picture.subarray(o, o + CROP.w * 4), y * CROP.w * 4); }
  sg.putImageData(frame, 0, 0); g.imageSmoothingEnabled = false; g.drawImage(small, 0, 0, screen.width, screen.height);
}
function layout() {
  const cs = getComputedStyle(document.documentElement), px = (n) => parseFloat(cs.getPropertyValue(n)) || 0;
  const vw = innerWidth, vh = innerHeight, wide = vw > vh, touch = !document.body.classList.contains('notouch'), side_ = wide && touch;
  document.body.classList.toggle('side', side_); crop(side_ && vh < 560 ? LOW : TALL); const bar = $('bar').getBoundingClientRect();   // on its side: the picture takes the whole screen, the controls lie on it
  const safe = side_ ? { t: 0, b: 0, l: safeArea().l, r: safeArea().r } : safeArea(), top = side_ ? 0 : bar.bottom, ratio = CROP.w * PIXEL / CROP.h;
  let w = vw - (wide ? 0 : safe.l + safe.r), h = vh - top - safe.b; if (!wide && touch) h = Math.min(h, vh * .62);
  if (w / h > ratio) w = h * ratio; else h = w / ratio;
  const dpr = devicePixelRatio || 1, fitted = Math.floor(h * dpr / CROP.h) * CROP.h / dpr;
  if (!side_ && fitted > 0 && fitted / h > .94) { h = fitted; w = h * ratio; }               // close to whole pixels: take them
  const k = Math.max(1, Math.min(6, Math.ceil(h * dpr / CROP.h - .01)));
  if (screen.width !== CROP.w * k) { screen.width = CROP.w * k; screen.height = CROP.h * k; }
  Object.assign(screen.style, { width: w + 'px', height: h + 'px', left: (vw - w) / 2 + 'px', top: top + (wide || !touch ? (vh - top - safe.b - h) / 2 : Math.min(18, (vh - top - h) / 8)) + 'px' });
  const f = $('fire'), below = !wide && parseFloat(screen.style.top) + h, fy = wide ? vh * .62 : below + (vh - safe.b - below) * .5, side = wide ? Math.max(76 + safe.r, (vw - w) / 4 + safe.r / 2) : vw * .24;
  f.style.left = vw / 2 - side + 'px'; f.style.top = fy + 'px';
  { const b = $('bomb'), up = wide || vh - safe.b - below > 300; b.style.left = up ? vw / 2 - side + 34 + 'px' : '0px'; b.style.top = fy + (up ? -102 : -41) + 'px'; }
  { const wx = wide ? Math.max(84 + safe.l, (vw - w) / 4 + safe.l / 2) : vw * .26, u = $('turn'), up = wide || vh - safe.b - below > 300;       // the bomb's mirror image; beside the bar when that stands on the left; on a low screen both are in the middle
    u.style.left = (up ? wx + (wide ? 34 : -34) : vw / 2) + 'px'; u.style.top = fy + (up ? -102 : 41) + 'px'; }
  stick.home = { x: wide ? Math.max(84 + safe.l, (vw - w) / 4 + safe.l / 2) : vw * .26, y: fy }; if (!stick.id) stick.show(stick.home, 0, 0);
  board.layout(vw, vh, wide ? 0 : below, safe, wide);
  if (core) draw();
}
function safeArea() { const p = document.createElement('div'); p.style.cssText = 'position:fixed;visibility:hidden;padding:var(--t) var(--r) var(--b) var(--l)'; document.body.append(p);
  const s = getComputedStyle(p), r = { t: parseFloat(s.paddingTop), r: parseFloat(s.paddingRight), b: parseFloat(s.paddingBottom), l: parseFloat(s.paddingLeft) }; p.remove(); return r; }

/* ---- the sound ---- */
/* The queue: plays what comes, waits until there is enough again after it has run dry, and never clicks. */
const QUEUE = `(target) => { let list = [], at = 0, have = 0, last = 0, gain = 0, dry = true, gaps = 0;
  return { put(a) { list.push(a); have += a.length; while (have > target.n * 4 && list.length > 1) { have -= list[0].length - at; list.shift(); at = 0; } },
    clear() { list = []; at = have = 0; dry = true; }, state() { return { have, gaps, dry }; },
    take(out) { if (dry && have >= target.n) dry = false;
      for (let i = 0; i < out.length; i++) {
        if (!dry && have > 0) { last = list[0][at++]; have--; if (at >= list[0].length) { list.shift(); at = 0; } if (gain < 1) gain = Math.min(1, gain + 1 / 256); out[i] = last * gain; }
        else { if (!dry) { dry = true; gaps++; } gain *= .985; out[i] = last * gain; } } } }; }`;
const WORKLET = `const queue = ${QUEUE};
registerProcessor('c64-sound', class extends AudioWorkletProcessor {
  constructor() { super(); this.target = { n: sampleRate * .05 }; this.q = queue(this.target); this.k = 0;
    this.port.onmessage = (e) => { const d = e.data; if (d.target) this.target.n = d.target; else if (d.clear) this.q.clear(); else this.q.put(d); }; }
  process(_, outs) { this.q.take(outs[0][0]); for (let c = 1; c < outs[0].length; c++) outs[0][c].set(outs[0][0]);
    if (++this.k % 8 === 0) this.port.postMessage(this.q.state()); return true; } });`;
const sound = {
  ctx: null, out: null, kind: '', target: 0, state: { have: 0, gaps: 0, dry: true }, gaps: 0, muted: false,
  async open() {
    if (this.ctx) return;
    const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return;
    try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch (e) { /* older Safari */ }
    const ctx = this.ctx = new AC({ latencyHint: 'interactive' }); ctx.resume().catch(() => {});
    this.volume = ctx.createGain(); this.volume.gain.value = this.muted ? 0 : LOUD; this.volume.connect(ctx.destination);
    ctx.onstatechange = () => {                    // a phone call or another app has taken the sound: try again, else wait for a tap
      if (ctx.state === 'running' || !running) return;
      setTimeout(() => { if (ctx.state !== 'running' && running) ctx.resume().catch(() => {}); }, 300); setTimeout(() => { if (ctx.state !== 'running' && running) stop(); }, 1200); };
    this.target = ctx.sampleRate * .05; core.audio_rate(ctx.sampleRate);
    for (const url of [() => URL.createObjectURL(new Blob([WORKLET], { type: 'text/javascript' })), () => 'data:text/javascript,' + encodeURIComponent(WORKLET)]) {
      if (this.out || !ctx.audioWorklet) break;
      try { const u = url(); await ctx.audioWorklet.addModule(u);
        const n = this.out = new AudioWorkletNode(ctx, 'c64-sound', { numberOfInputs: 0, outputChannelCount: [2] }); this.kind = 'worklet';
        n.port.onmessage = (e) => { this.state = e.data; }; this.send = (a) => n.port.postMessage(a, a.buffer ? [a.buffer] : []); }
      catch (e) { this.out = null; } }
    if (!this.out) {                             // older browsers, or a policy that forbids the worklet
      const t = { n: this.target = ctx.sampleRate * .075 }, q = makeQueue(t), n = this.out = ctx.createScriptProcessor(1024, 0, 2); this.kind = 'script';
      n.onaudioprocess = (e) => { const a = e.outputBuffer.getChannelData(0); q.take(a); e.outputBuffer.getChannelData(1).set(a); this.state = q.state(); };
      this.send = (a) => { if (a.target) t.n = a.target; else if (a.clear) q.clear(); else q.put(a); }; }
    this.out.connect(this.volume);
  },
  send() {},
  push(n) {                                      // n values from the machine
    if (!this.out || this.ctx.state !== 'running') return;
    this.send(new Float32Array(core.memory.buffer, core.audio_buffer(), n).slice());
    if (this.state.gaps > this.gaps) { this.gaps = this.state.gaps; const s = this.ctx.sampleRate; if (++this.late > 1 && this.target < s * .12) { this.late = 0; this.send({ target: this.target += s * .015 }); } }
    const off = (this.target * 1.2 - this.state.have) / this.target;               // steer the length of the queue with the pitch, at most 0.6 %
    core.audio_rate(this.ctx.sampleRate * (1 + Math.max(-1, Math.min(1, off)) * .006));
  }, late: 0,
};
const makeQueue = @QUEUE@;

/* ---- running ---- */
let running = false, started = false, last = 0, owed = 0, raf = 0;
const stats = { frames: 0, ms: 0, draws: 0, draw: 0, skipped: 0 };   // for the tests
function step() {
  input(); const t = performance.now(); const reset = core.run_frame(); const n = core.audio_take();
  stats.ms += performance.now() - t; stats.frames++; kept.look();
  const columns = core.keys_scanned(); matrix.seen(columns); taps.next(columns); if (reset) restore(); else sound.push(n);
}
function loop(now) {
  if (!running) return;
  raf = requestAnimationFrame(loop);
  let dt = now - last; last = now; if (dt > 250) { stats.skipped++; dt = 20; }
  owed = Math.min(owed + dt * FPS / 1000, 5); let any = false;
  while (owed >= 1) { owed--; step(); any = true; }
  if (any) { const t = performance.now(); draw(); stats.draw += performance.now() - t; stats.draws++; }
}
function run(on) {
  if (on === running) return;
  running = on; cancelAnimationFrame(raf); pads.clear(); board.clear();
  if (on) { last = performance.now(); owed = 1; raf = requestAnimationFrame(loop); if (sound.ctx) sound.ctx.resume().catch(() => {}); }
  else if (sound.ctx) { sound.send({ clear: 1 }); sound.ctx.suspend().catch(() => {}); }
}
function cover(text) { if (core) able.look(true); $('go').textContent = text || ''; $('cover').hidden = !text; $('help').hidden = started; const p = $('pause'); p.setAttribute('aria-pressed', !!text && started); p.querySelector('span').textContent = text && started ? 'Folytatás' : 'Szünet'; }
async function go() {
  if (!core) return;
  const first = !started; started = true; cover('');
  const opened = sound.open();                   // inside the tap: iOS allows sound only there
  if (first) { await Promise.race([opened, new Promise((r) => setTimeout(r, 1500))]); if (document.hidden) { stop(); return; } }
  run(true);
}
function stop() { if (!started) return; run(false); cover('Folytatás'); }
$('go').onclick = go;
$('pause').onclick = () => { if (running) stop(); else if (started) go(); };
const tapKey = (k) => () => { if (!started) return; if (!running) go(); taps.add(k); };
$('menu').onclick = tapKey([7, 7]);   // the RUN/STOP key
$('best').onclick = tapKey([0, 3]);   // F7: the high scores, from the menu
$('again').onclick = () => { if (!started) return; sound.send({ clear: 1 }); pads.clear(); board.clear(); restore(); draw(); if (!running) go(); };
$('sound').onclick = (e) => { const m = sound.muted = !sound.muted; if (sound.volume) sound.volume.gain.value = m ? 0 : LOUD; const b = $('sound'); b.setAttribute('aria-pressed', m); b.querySelector('span').textContent = m ? 'Hang be' : 'Hang ki'; b.setAttribute('aria-label', m ? 'Hang bekapcsolása' : 'Hang kikapcsolása'); };
{ const d = document, el = d.documentElement, ask = el.requestFullscreen || el.webkitRequestFullscreen;
  if (ask && (d.fullscreenEnabled || d.webkitFullscreenEnabled)) { $('full').hidden = false;
    $('full').onclick = () => { if (d.fullscreenElement || d.webkitFullscreenElement) (d.exitFullscreen || d.webkitExitFullscreen).call(d);
      else { const r = ask.call(el); if (r && r.catch) r.catch(() => say('Itt nem lehet teljes képernyőre váltani.')); } }; } }
$('bar').addEventListener('click', () => { if (running) document.activeElement.blur(); });   // or the space bar would press the button again
document.addEventListener('visibilitychange', () => { if (document.hidden) stop(); });
addEventListener('pagehide', stop);

/* ---- controls: every source keeps its own bits, a port gets all of them together ---- */
const pads = { touch: 0, keys: [0, 0], clear() { this.touch = 0; this.keys = [0, 0]; held.clear(); taps.clear(); if (core) matrix.clear(); } };
/* Keys of the C64: any number of sources can hold the same one; a quick tap lasts until the program has looked at the keyboard twice (it does not
   while it unpacks a picture), but not for ever */
const matrix = { down: new Map(),
  set(k) { let on = 0; for (const e of this.down.values()) if (e.k[0] === k[0] && e.k[1] === k[1]) on = 1; core.set_key(k[0], k[1], on); },
  press(from, k) { if (!core || !started) return; this.drop(from); this.down.set(from, { k, t: performance.now(), looks: 0, up: false }); this.set(k); },
  drop(from) { const e = this.down.get(from); if (e) { this.down.delete(from); this.set(e.k); } },
  release(from) { const e = this.down.get(from); if (e) e.up = true; },
  seen(columns) { const t = performance.now(); for (const [from, e] of this.down) { if (columns >> e.k[0] & 1) e.looks++; if (e.up && (e.looks > 1 && t - e.t >= 40 || t - e.t > 3000)) this.drop(from); } },
  clear() { this.down.clear(); for (let a = 0; a < 8; a++) for (let b = 0; b < 8; b++) core.set_key(a, b, 0); } };
/* The buttons above the picture: one key after the other, each until the program has seen it, and then until it has seen that it is up again */
const taps = { list: [], now: null, rest: 0, add(k) { if (this.list.length < 2) this.list.push(k); }, clear() { this.list = []; this.now = null; this.rest = 0; },
  next(columns) { if (this.now) { if (matrix.down.get('bar') === this.now) return; columns = 0; this.up = this.now.k[0]; this.now = null; this.rest = 150; }
    if (this.rest) { this.rest = columns >> this.up & 1 ? 0 : this.rest - 1; if (this.rest) return; }
    if (this.list.length && /^(menu|settings)$/.test(where()) && (core.peek(PAGE_SLIDE) || core.peek(FADE) && !core.peek(FADE_OUT))) return;       // (the menu does not listen while it comes)
    const k = this.list.shift(); if (k) { matrix.press('bar', k); this.now = matrix.down.get('bar'); matrix.release('bar'); } } };
const LSHIFT = [1, 7], RSHIFT = [6, 4], BOMB = [[7, 6], [4, 5]], TURN = [LSHIFT, [5, 6]];   // bombs: Q and K; turning round: left shift and @ (see zsir64/src/game/input.s)
const two = () => core.peek(STATE) === 1 && core.peek(PLAYERS) === 2;      // two dragons in the air
/* Which screen is there: from the game's own memory. Each program has its own interrupts; "" = something is being loaded or unpacked, no key does anything */
const where = () => { const p = core.peek, irq = p(0xfffe) | p(0xffff) << 8;
  if (p(0x200) === 0x4c && p(0x203) === 0x78 && p(0x204) === 0x8e) return irq === FILM_IRQ || irq >> 8 === IRQ >> 8 ? '' : 'film';                    // (its way back into the game lies there: SLOWREADER in src/film/kernel.s)
  if (p(0xfc09) === 0x5a && p(0xfc0a) === 0x49) return 'intro' + (p(INTRO_PAGE) & 3);                                     // (src/introdef.inc)
  if (irq >> 8 === IRQ >> 8) return ['menu', 'play', '', p(SCENE) === 1 ? 'question' : 'result', 'picture', 'settings', p(NAMING) ? 'name' : p(TABLE_MODE) ? 'table' : 'table0', 'load'][p(STATE)] || '';   // game.s: S_TITLE ...
  return irq === SHOW_IRQ ? p(MODE) ? 'table' : 'table0' : irq === GLOBE_IRQ ? 'globe' : ''; };
const inMenu = () => { const w = where(); return w === 'menu' || w === 'settings'; };
const before = () => /^(intro|globe|table)/.test(where());   // there Return and the space bar are keys of their own, not the button
const SPACE = [7, 4];                            // opens and closes the settings there
/* What a key does: [port, line] of a joystick, or a key of the C64. Together on one keyboard everybody has a side of it. No Ctrl:
   with W it would close the page. */
const LEFT_SIDE = { KeyW: [0, UP], KeyS: [0, DOWN], KeyA: [0, LEFT], KeyD: [0, RIGHT], Space: [0, FIRE] };
const ALONE = { ...LEFT_SIDE, ArrowUp: [0, UP], ArrowDown: [0, DOWN], ArrowLeft: [0, LEFT], ArrowRight: [0, RIGHT], Enter: [0, FIRE],
  KeyZ: [0, LEFT], KeyX: [0, RIGHT], Semicolon: [0, UP], Quote: [0, UP], Slash: [0, DOWN],            // the keys of the C64 version, at the same places
  Numpad8: [0, UP], Numpad2: [0, DOWN], Numpad5: [0, DOWN], Numpad4: [0, LEFT], Numpad6: [0, RIGHT], Numpad0: [0, FIRE], NumpadEnter: [0, FIRE] };
const TOGETHER = { ...LEFT_SIDE, ArrowUp: [1, UP], ArrowDown: [1, DOWN], ArrowLeft: [1, LEFT], ArrowRight: [1, RIGHT], Enter: [1, FIRE],
  KeyI: [1, UP], KeyK: [1, DOWN], KeyJ: [1, LEFT], KeyL: [1, RIGHT],
  Numpad8: [1, UP], Numpad2: [1, DOWN], Numpad5: [1, DOWN], Numpad4: [1, LEFT], Numpad6: [1, RIGHT], Numpad0: [1, FIRE], NumpadEnter: [1, FIRE] };
const ALONE_KEYS = { KeyE: LSHIFT }, TOGETHER_KEYS = { KeyB: BOMB[0], KeyE: TURN[0], ShiftRight: TURN[1], KeyO: TURN[1], NumpadAdd: TURN[1], Slash: BOMB[1], Backspace: BOMB[1], KeyU: BOMB[1], NumpadDecimal: BOMB[1] };
const MATRIX = {};                               // letters and signs are keys of the C64 as well
('Backspace Enter - F7 F1 F3 F5 -|Digit3 KeyW KeyA Digit4 KeyZ KeyS KeyE ShiftLeft|Digit5 KeyR KeyD Digit6 KeyC KeyF KeyT KeyX|Digit7 KeyY KeyG Digit8 KeyB KeyH KeyU KeyV|Digit9 KeyI KeyJ Digit0 KeyM KeyK KeyO KeyN|Equal KeyP KeyL Minus Period Semicolon BracketLeft Comma|'
  + 'Backslash BracketRight Quote Home ShiftRight - - Slash|Digit1 Backquote Tab Digit2 Space AltLeft KeyQ Escape').split('|').forEach((row, a) => row.split(' ').forEach((k, b) => { MATRIX[k] = [a, b]; }));
/* A name for the table: letters are typed then, one after the other, so that none gets lost. By the letter on the key, not by its place. */
const typist = { on: false, queue: [], busy: false,
  key(k) { if (k) { this.queue.push(k); if (!this.busy) this.next(); } },
  next() { const k = this.queue.shift(); if (!k || !this.on) { this.queue = []; this.busy = false; return; } this.busy = true; matrix.press('typist', k); setTimeout(() => { matrix.drop('typist'); setTimeout(() => this.next(), 45); }, 65); },
  of(name) { const c = name.normalize('NFD')[0].toUpperCase(); return name === 'Enter' ? [0, 1] : name === 'Backspace' || name === 'Delete' ? [0, 0] : name === ' ' ? [7, 4] : name.normalize('NFD').replace(/[\u0300-\u036f]/g, '').length !== 1 ? null : /[A-Z]/.test(c) ? MATRIX['Key' + c] : /[0-9]/.test(c) ? MATRIX['Digit' + c] : null; },
  look() { const on = core.peek(NAMING) === 1; if (on === this.on) return; this.on = on; document.body.classList.toggle('naming', on); if (on) { pads.clear(); board.clear(); layout(); } } };
const held = new Map();                          // physical key -> the joystick line it holds since it went down, or null
function key(e, down) {
  const c = e.code; if (!started || (down && (e.metaKey || e.ctrlKey || e.altKey))) return;
  if (down && e.repeat && !(typist.on && c === 'Backspace')) { if (held.has(c) || typist.on) e.preventDefault(); return; }
  if (down && running && typist.on) { const k = typist.of(e.key); if (k) { e.preventDefault(); typist.key(k); return; } }
  if (down && !running) { if (c === 'Escape' || c === 'KeyP') go(); return; }
  if (down) { const t = two(), j = c === 'Space' && (inMenu() || before()) || c === 'Enter' && before() ? null : (t ? TOGETHER : ALONE)[c], m = j ? null : (t ? TOGETHER_KEYS : ALONE_KEYS)[c] || MATRIX[c]; if (!j && !m) return; held.set(c, j || null); if (m) matrix.press(c, m); }
  else { if (!held.has(c)) return; held.delete(c); matrix.release(c); }
  e.preventDefault(); pads.keys = [0, 0]; for (const j of held.values()) if (j) pads.keys[j[0]] |= j[1];
}
addEventListener('keydown', (e) => key(e, true)); addEventListener('keyup', (e) => key(e, false));
addEventListener('blur', () => pads.clear());
let extra = [];                                  // the pads' other buttons: 1 = bomb, 2 = turn
function gamepads() {
  const out = []; extra = []; let list = []; try { list = navigator.getGamepads ? navigator.getGamepads() : []; } catch (e) { /* forbidden here */ }
  for (const p of list) { if (!p || !p.connected) continue; const x = p.axes[0] || 0, y = p.axes[1] || 0, b = (i) => p.buttons[i] && p.buttons[i].pressed;
    out.push((y < -.45 || b(12) ? UP : 0) | (y > .45 || b(13) ? DOWN : 0) | (x < -.45 || b(14) ? LEFT : 0) | (x > .45 || b(15) ? RIGHT : 0) | ([0, 2, 7].some(b) ? FIRE : 0)); extra.push(([1, 6].some(b) ? 1 : 0) | ([3, 4, 5].some(b) ? 2 : 0)); }
  return out;
}
const buttons = [0, 0];                          // what they did in the last frame
/* What does something on the screen that is there now; the rest is grey. In words of page.html: menu = RUN/STOP, best = F7 */
const WORKS = { globe: 'fire stick', intro0: 'fire stick', intro: 'menu fire stick', menu: 'best fire stick bomb', settings: 'menu fire stick bomb', picture: 'menu best fire stick', table0: 'menu best fire stick',
  table: 'menu best fire', name: 'menu', play: 'menu fire stick bomb turn', load: 'menu', result: 'menu fire', question: 'menu fire stick', film: 'menu fire', '': '' };
const able = { at: null, next: null, n: 0,
  look(now) { const w = started ? where() : ''; if (w !== this.next) { this.next = w; this.n = 0; } if (w === this.at || (++this.n < 4 && !now)) return;       // (for a frame or two the KERNAL may have the memory, or a new screen is being made)
    this.at = w; const can = (WORKS[w] ?? WORKS.intro).split(' ');
    for (const n of ['menu', 'best']) { const b = $(n); b.disabled = !can.includes(n); b.setAttribute('aria-disabled', b.disabled); }
    for (const [n, what] of [['fire', 'fire'], ['bomb', 'bomb'], ['turn', 'turn'], ['stickzone', 'stick']]) { const b = $(n), off = started && !can.includes(what); b.classList.toggle('off', off); b.setAttribute('aria-disabled', off); }
    const m = w === 'menu' || w === 'settings'; $('bomb').textContent = m ? 'BE\u00c1LL.' : 'BOMBA'; $('bomb').setAttribute('aria-label', m ? 'Be\u00e1ll\u00edt\u00e1sok' : 'V\u00e1kuumbomba'); $('pause').disabled = $('again').disabled = !started;
    if (w !== 'play') board.locked = false; board.words(w); } };
function input() {
  typist.look(); able.look();
  const p = gamepads(), beside = p.length === 1 && touched;                  // a pad beside the touch screen is player 2
  core.set_joy(2, pads.touch | pads.keys[0] | (beside ? 0 : p[0] || 0)); core.set_joy(1, pads.keys[1] | (beside ? p[0] || 0 : p[1] || 0));
  const now = beside ? [0, extra[0]] : [extra[0] || 0, extra[1] || 0];
  for (let i = 0; i < 2; i++) { for (const [bit, k] of [[1, BOMB[i]], [2, TURN[i]]]) if ((now[i] ^ buttons[i]) & bit) { if (now[i] & bit) matrix.press('pad' + i + bit, k); else matrix.release('pad' + i + bit); } buttons[i] = now[i]; }
}
let touched = false;
const stick = {
  id: 0, at: null, home: null, R: 46, way: -1,      // way: direction 0-7 now, -1 = none
  show(c, dx, dy) { const b = $('base'), k = $('knob'); b.hidden = k.hidden = false; b.style.left = c.x + 'px'; b.style.top = c.y + 'px'; k.style.left = c.x + dx + 'px'; k.style.top = c.y + dy + 'px'; b.style.opacity = k.style.opacity = this.id ? 1 : .55; },
  move(x, y) {
    let dx = x - this.at.x, dy = y - this.at.y, r = Math.hypot(dx, dy);
    if (r > this.R) { const f = (r - this.R) / r; this.at.x += dx * f; this.at.y += dy * f; dx -= dx * f; dy -= dy * f; r = this.R; }   // the base comes along, so turning back is quick
    // A calm stick: straight directions are wider (54 degrees) than diagonal ones (36), a new direction needs 7 degrees
    // more than the old one, and it lets go later than it takes hold.
    if (r < (this.way < 0 ? 17 : 12)) this.way = -1;
    else { const a = Math.atan2(dy, dx) * 180 / Math.PI, off = (w) => { const d = Math.abs(((a - w * 45) % 360 + 540) % 360 - 180); return d - (w % 2 ? 18 : 27); };
      if (this.way < 0 || off(this.way) > 7) this.way = [0, 1, 2, 3, 4, 5, 6, 7].reduce((b, w) => off(w) < off(b) ? w : b); }
    const bits = [0, RIGHT, RIGHT | DOWN, DOWN, DOWN | LEFT, LEFT, LEFT | UP, UP, UP | RIGHT][this.way + 1];
    pads.touch = pads.touch & FIRE | bits; this.show(this.at, dx, dy); },
};
{ const z = $('stickzone'), f = $('firezone'), fires = new Set();
  z.addEventListener('pointerdown', (e) => { e.preventDefault(); if (stick.id || !running) return; touched = true; try { z.setPointerCapture(e.pointerId); } catch (x) { /* gone */ } stick.id = e.pointerId + 1; stick.at = { x: e.clientX, y: e.clientY }; stick.move(e.clientX, e.clientY); });
  z.addEventListener('pointermove', (e) => { if (e.pointerId + 1 === stick.id) stick.move(e.clientX, e.clientY); });
  const up = (e) => { if (e.pointerId + 1 !== stick.id) return; stick.id = 0; stick.way = -1; pads.touch &= FIRE; stick.show(stick.home, 0, 0); };
  for (const n of ['pointerup', 'pointercancel', 'lostpointercapture']) z.addEventListener(n, up);
  const fire = () => { pads.touch = pads.touch & ~FIRE | (fires.size ? FIRE : 0); $('fire').classList.toggle('on', fires.size > 0); };
  const onButton = (e) => { const r = $('fire').getBoundingClientRect(); return Math.hypot(e.clientX - r.left - r.width / 2, e.clientY - r.top - r.height / 2) <= r.width / 2 + 6; };
  /* (on a computer with a touch screen and a mouse: a click somewhere on the page, perhaps only to come back to it, is no fire; one on the button is) */
  f.addEventListener('pointerdown', (e) => { e.preventDefault(); if (!running || e.pointerType === 'mouse' && !onButton(e)) return; touched = true; try { f.setPointerCapture(e.pointerId); } catch (x) { /* gone */ } fires.add(e.pointerId); fire(); });
  for (const n of ['pointerup', 'pointercancel', 'lostpointercapture']) f.addEventListener(n, (e) => { fires.delete(e.pointerId); fire(); });
  const z2 = $('bomb'), z3 = $('turn');
  for (const [z, k] of [[z2, BOMB[0]], [z3, TURN[0]]]) {
    z.addEventListener('pointerdown', (e) => { e.preventDefault(); e.stopPropagation(); if (!running) return; touched = true; try { z.setPointerCapture(e.pointerId); } catch (x) { /* gone */ } z.classList.add('on'); if (z === z2 && inMenu()) taps.add(SPACE); else matrix.press(z.id, k); });
    for (const n of ['pointerup', 'pointercancel', 'lostpointercapture']) z.addEventListener(n, (e) => { e.stopPropagation(); z.classList.remove('on'); matrix.release(z.id); }); }
  /* Two fingers must never zoom, turn or close the page: the second one is always ours, wherever it is */
  for (const n of ['touchstart', 'touchmove']) window.addEventListener(n, (e) => { if (e.cancelable && e.touches.length > 1) e.preventDefault(); }, { passive: false, capture: true });
  /* Safari: no scrolling, zooming, magnifier or selection */
  for (const n of ['touchstart', 'touchmove', 'touchend']) for (const el of [z, f, z2, z3, $('keys'), $('abc')]) el.addEventListener(n, (e) => { if (e.cancelable) e.preventDefault(); }, { passive: false });
  for (const n of ['contextmenu', 'gesturestart', 'gesturechange', 'gestureend', 'dblclick', 'selectstart']) document.addEventListener(n, (e) => e.preventDefault(), { passive: false });
  document.addEventListener('touchmove', (e) => { if (e.cancelable) e.preventDefault(); }, { passive: false }); }

/* ---- the keys of the C64 on the touch screen, as they lie on the machine; those the game does not need are left out ---- */
const board = { on: false, fingers: new Map(), locked: false,
  // name, key of the C64, what it does on which screen (see "words"), left edge, row, width, in keys
  list: [['F7', [0, 3], 'best', 0, 0, 1.35], ['Q', [7, 6], 'bomb', 1.45, 0, 1], [':', [5, 5], 'up', 4.6, 0, 1], [';', [6, 2], 'up', 5.6, 0, 1], ['RETURN', [0, 1], 'go', 6.65, 0, 1.35],
    ['SHIFT', LSHIFT, 'turn', 0, 1, 1.35], ['Z', [1, 4], 'left', 1.4, 1, 1], ['X', [2, 7], 'right', 2.4, 1, 1], ['B', [3, 4], 'bomb', 3.5, 1, 1], ['/', [6, 7], 'down', 5.1, 1, 1], ['SHIFT', RSHIFT, 'turn', 6.65, 1, 1.35],
    ['RUN/STOP', [7, 7], 'stop', 0, 2, 1.35], ['SPACE', [7, 4], 'space', 1.4, 2, 4.4], ['CRSR', [0, 7], 'crsr', 5.85, 2, 1.05], ['CRSR', [0, 2], 'crsr', 6.95, 2, 1.05]],
  // what each kind of key does on this screen; not there: nothing, the key is dark. Two arrows: with SHIFT the second one
  words(w) { const ways = { up: '\u2191', down: '\u2193', left: '\u2190', right: '\u2192', crsr: '\u2193 \u2191|\u2192 \u2190', turn: ' ' }, on = 'tov\u00e1bb', back = 'vissza', away = { ...ways, go: on, space: on, stop: 'men\u00fc', best: 'men\u00fc' };
    const all = { globe: { ...ways, go: 'ind\u00edt', space: 'ind\u00edt' }, menu: { ...ways, go: 'ind\u00edt', space: 'be\u00e1ll.', best: 'toplista' }, settings: { ...ways, go: 'ind\u00edt', space: back, stop: back }, picture: { ...away, best: 'toplista' }, table0: away,
      table: { go: on, space: on, stop: 'men\u00fc', best: 'men\u00fc' }, play: { up: '\u2191', down: '\u2193', left: '\u2190', right: '\u2192', turn: 'fordul', bomb: 'bomba', space: 't\u0171z', stop: 'v\u00e9ge' }, load: { stop: 'men\u00fc' },
      result: { go: on, space: on, stop: 'men\u00fc' }, question: { ...ways, go: on, space: on, stop: 'men\u00fc' }, film: { space: on, stop: on } }, page = /^intro/.test(w) && +w[5];
    const has = page !== false ? { crsr: '|' + (page < 3 ? '\u2192 ' : '') + (page ? '\u2190' : ''), turn: ' ', go: 'ind\u00edt', ...(page < 3 && { space: on }), ...(page && { stop: back }) } : all[w] || {};
    for (const k of this.list) { let t = has[k[2]] || ''; if (k[2] === 'crsr') t = t.split('|')[k[1][1] === 2 ? 1 : 0] || ''; if (two() && w === 'play' && (k[0] === 'B' || k[1] === RSHIFT)) t = '';
      k.off = !t; k.el.classList.toggle('off', k.off); k.el.setAttribute('aria-disabled', k.off); k.el.lastChild.textContent = t; } },
  make() { const box = $('keys'); this.list.forEach((k, i) => { const d = document.createElement('div'); d.innerHTML = '<b></b><i></i>'; d.firstChild.textContent = k[0]; d.setAttribute('role', 'button'); d.setAttribute('aria-label', k[0]); if (k[0].length > 3) d.className = k[0].length > 6 ? 'w long' : 'w'; k.el = d; k.id = 'board' + i; box.append(d); });
    const at = (e) => this.list.find((k) => { const r = k.el.getBoundingClientRect(); return e.clientX >= r.left - 3 && e.clientX < r.right + 3 && e.clientY >= r.top - 4 && e.clientY < r.bottom + 4; });
    const put = (id, k) => { const old = this.fingers.get(id); if (old === k) return; if (k) this.fingers.set(id, k); else this.fingers.delete(id); for (const x of [old, k]) if (x) this.show(x); };
    box.addEventListener('pointerdown', (e) => { e.preventDefault(); if (!running) return; touched = true; try { box.setPointerCapture(e.pointerId); } catch (x) { /* gone */ } const k = at(e);
      if (k && k[0] === 'SPACE' && able.at === 'play') { const t = performance.now(); if (this.locked) this.locked = false; else if (t - (this.tapped || -1e4) < 300) this.locked = true; this.tapped = t; } put(e.pointerId, k); });
    box.addEventListener('pointermove', (e) => { if (e.buttons || e.pointerType === 'touch') { const k = at(e); if (this.fingers.has(e.pointerId) || k) put(e.pointerId, k); } });   // a finger may slide from key to key
    for (const n of ['pointerup', 'pointercancel', 'lostpointercapture']) box.addEventListener(n, (e) => put(e.pointerId, undefined)); },
  show(k) { const on = [...this.fingers.values()].includes(k) || (k[0] === 'SPACE' && this.locked); if (on === !!k.on) return; k.on = on; k.el.classList.toggle('on', on);
    if (!on) matrix.release(k.id); else matrix.press(k.id, k[1]); },
  clear() { this.fingers.clear(); this.locked = false; for (const k of this.list) { k.on = false; if (k.el) k.el.classList.remove('on'); } },
  layout(vw, vh, top, safe, wide) { const split = document.body.classList.contains('side'); $('abc').style.setProperty('--mid', $('screen').getBoundingClientRect().width * .5 + 'px');   // on its side: the table stays free in the middle
    const a = split ? Math.min(330, vh * .74) : wide ? Math.min(240, vh * .56) : Math.min(300, vh - top - safe.b - 12); Object.assign($('abc').style, { left: safe.l + 6 + 'px', right: safe.r + 6 + 'px', height: a + 'px', top: (wide ? vh - safe.b - a - 4 : top + (vh - safe.b - top - a) / 2) + 'px' });
    const room = vw - safe.l - safe.r - 12, u = Math.min(room / 8, wide ? 60 : 76), h = Math.min(wide ? 62 : 72, (vh - top - safe.b) / 3.4, u * 1.4), gap = 5, left = safe.l + 6 + (room - 8 * u) / 2;
    // on its side the two halves move apart, to where the thumbs are; the space bar joins them
    const apart = wide ? Math.max(0, (room - 8 * u) / 2) : 0, y0 = wide ? vh - safe.b - 3 * h - 6 : top + (vh - safe.b - top - 3 * h) / 2;
    for (const k of this.list) { const [, , , x, row, w] = k, lean = x < 4 ? -apart : apart, l = k[0] === 'SPACE' ? left + x * u - apart : left + x * u + lean, r = k[0] === 'SPACE' ? w * u + 2 * apart : w * u;
      Object.assign(k.el.style, { left: l + gap / 2 + 'px', width: r - gap + 'px', top: y0 + row * h + gap / 2 + 'px', height: h - gap + 'px' }); } },
  toggle() { this.on = !this.on; pads.clear(); this.clear(); document.body.classList.toggle('board', this.on); const b = $('mode'); b.querySelector('span').textContent = this.on ? 'Joystick' : 'Billenty\u0171k'; b.setAttribute('aria-label', this.on ? 'V\u00e1lt\u00e1s joystickra' : 'V\u00e1lt\u00e1s a C64 billenty\u0171ire'); layout(); } };
board.make();
{ const box = $('abc'); for (const row of ['1234567890', 'QWERTYUIOP', 'ASDFGHJKL<', 'ZXCVBNM _!']) { const r = document.createElement('div'); for (const c of row) { if (c === ' ') continue;
    const b = document.createElement('button'), n = { '<': 'Backspace', _: ' ', '!': 'Enter' }[c] || c; b.textContent = { '<': '\u232b', _: '\u2423', '!': 'K\u00c9SZ' }[c] || c; b.setAttribute('aria-label', { '<': 'T\u00f6rl\u00e9s', _: 'Sz\u00f3k\u00f6z', '!': 'K\u00e9sz' }[c] || c); if (c === '!') b.className = 'wide';
    b.addEventListener('pointerdown', (e) => { e.preventDefault(); touched = true; typist.key(typist.of(n)); b.classList.add('on'); setTimeout(() => b.classList.remove('on'), 120); }); r.append(b); if (r.children.length === 5) { const m = document.createElement('span'); m.className = 'mid'; r.append(m); } } box.append(r); } }
$('mode').onclick = () => board.toggle();
$('more').onclick = () => document.body.classList.toggle('open');
$('bar').addEventListener('click', (e) => { const b = e.target.closest('button'); if (b && b.id !== 'more') document.body.classList.remove('open'); });

/* A phone on its side: the whole screen, where the browser allows it. It wants a tap for that, so the next one does it. */
const whole = { ours: false, refused: false,
  look() { const d = document, el = d.documentElement, side = document.body.classList.contains('side'), now = d.fullscreenElement || d.webkitFullscreenElement;
    if (!side) { this.refused = false; if (this.ours && now) { this.ours = false; const r = (d.exitFullscreen || d.webkitExitFullscreen).call(d); if (r && r.catch) r.catch(() => {}); } return; }
    if (now || this.refused || !(d.fullscreenEnabled || d.webkitFullscreenEnabled)) return; const ask = el.requestFullscreen || el.webkitRequestFullscreen; if (!ask) return;
    this.refused = true; try { const r = ask.call(el, { navigationUI: 'hide' }); this.ours = true; if (r && r.catch) r.catch(() => { this.ours = false; }); } catch (e) { this.ours = false; } } };   // once for each time the phone is turned
for (const n of ['pointerup', 'touchend']) addEventListener(n, () => { if (running) whole.look(); }, true);
addEventListener('resize', () => { if (!document.body.classList.contains('side')) whole.look(); });

const touch = matchMedia('(any-pointer: coarse)').matches || navigator.maxTouchPoints > 0;
document.body.classList.toggle('notouch', !touch); $('touchhelp').hidden = !touch; $('keyhelp').hidden = touch && !matchMedia('(any-pointer: fine)').matches; $('hint').hidden = !/iPhone|iPad|iPod/.test(navigator.userAgent) && !(/Mac/.test(navigator.platform) && navigator.maxTouchPoints > 1);
addEventListener('resize', layout); addEventListener('orientationchange', () => setTimeout(layout, 250));
layout();
(async () => {
  try { await loadCore(); await findStart(); restore(); draw(); layout(); $('go').disabled = false; cover('Indítás'); able.look(true); window.c64 = { stats, sound, pads, core, where, able, taps, get engine() { return engine; }, get running() { return running; } }; }
  catch (e) { $('go').textContent = 'Nem indul'; say('Hiba: ' + (e && e.message || e), 0); }
})();
}
