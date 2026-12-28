/* The page around the machine: runs it at 50.12 frames a second, shows the picture, plays the sound, reads the controls. */
{
'use strict';
const $ = (id) => document.getElementById(id);
const FPS = 985248 / (312 * 63), W = 384, H = 272;
const CROP = { x: 24, y: 4, w: 336, h: 264 };    // nothing but border outside of this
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
  open() { try { const t = localStorage.getItem(this.key); if (t && t.length < 1400) this.data = Uint8Array.from(atob(t), (c) => c.charCodeAt(0)); } catch (e) { /* no storage here: it lasts until the page is closed */ } },
  apply() { if (this.data) { heap.set(this.data, core.kept_file()); core.kept_restore(this.data.length); } this.seen = core.kept_changes(); },
  look() { const n = core.kept_changes(); if (n === this.seen) return; this.seen = n; const a = core.kept_file(); this.data = heap.slice(a, a + core.kept_length());
    try { localStorage.setItem(this.key, btoa(String.fromCharCode(...this.data))); } catch (e) { /* as above */ } } };
function restore() { heap.set(start0); kept.apply(); core.audio_take(); if (sound.ctx) core.audio_rate(sound.ctx.sampleRate); }

/* ---- the picture ---- */
const screen = $('screen'), g = screen.getContext('2d', { alpha: false });
const small = document.createElement('canvas'); small.width = CROP.w; small.height = CROP.h;
const sg = small.getContext('2d', { alpha: false }), frame = sg.createImageData(CROP.w, CROP.h);
/* Whole-number enlargement with hard edges first, then the browser scales that to the exact size: pixels stay crisp and even. */
function draw() {
  for (let y = 0, d = frame.data; y < CROP.h; y++) { const o = ((y + CROP.y) * W + CROP.x) * 4; d.set(picture.subarray(o, o + CROP.w * 4), y * CROP.w * 4); }
  sg.putImageData(frame, 0, 0); g.imageSmoothingEnabled = false; g.drawImage(small, 0, 0, screen.width, screen.height);
}
function layout() {
  const cs = getComputedStyle(document.documentElement), px = (n) => parseFloat(cs.getPropertyValue(n)) || 0;
  const bar = $('bar').getBoundingClientRect(), vw = innerWidth, vh = innerHeight, wide = vw > vh, touch = !document.body.classList.contains('notouch');
  const safe = safeArea(), top = wide && vh <= 500 ? safe.t : bar.bottom, ratio = CROP.w * PIXEL / CROP.h;
  let w = vw - (wide ? 0 : safe.l + safe.r), h = vh - top - safe.b; if (!wide && touch) h = Math.min(h, vh * .62);
  if (w / h > ratio) w = h * ratio; else h = w / ratio;
  const dpr = devicePixelRatio || 1, fitted = Math.floor(h * dpr / CROP.h) * CROP.h / dpr;
  if (fitted > 0 && fitted / h > .94) { h = fitted; w = h * ratio; }               // close to whole pixels: take them
  const k = Math.max(1, Math.min(6, Math.ceil(h * dpr / CROP.h - .01)));
  if (screen.width !== CROP.w * k) { screen.width = CROP.w * k; screen.height = CROP.h * k; }
  Object.assign(screen.style, { width: w + 'px', height: h + 'px', left: (vw - w) / 2 + 'px', top: top + (wide || !touch ? (vh - top - safe.b - h) / 2 : Math.min(18, (vh - top - h) / 8)) + 'px' });
  const f = $('fire'), below = !wide && parseFloat(screen.style.top) + h, fy = wide ? vh * .62 : below + (vh - safe.b - below) * .5, side = wide ? Math.max(76, (vw - w) / 4 + safe.r / 2) : vw * .24;
  f.style.left = vw / 2 - side + 'px'; f.style.top = fy + 'px';
  { const b = $('bomb'), up = wide || vh - safe.b - below > 300; b.style.left = vw / 2 - side + (up ? 34 : -96) + 'px'; b.style.top = fy + (up ? -102 : -30) + 'px'; }
  stick.home = { x: wide ? Math.max(84, (vw - w) / 4 + safe.l / 2) : vw * .26, y: fy }; if (!stick.id) stick.show(stick.home, 0, 0);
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
  if (reset) restore(); else sound.push(n);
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
  running = on; cancelAnimationFrame(raf); pads.clear();
  if (on) { last = performance.now(); owed = 1; raf = requestAnimationFrame(loop); if (sound.ctx) sound.ctx.resume().catch(() => {}); }
  else if (sound.ctx) { sound.send({ clear: 1 }); sound.ctx.suspend().catch(() => {}); }
}
function cover(text) { $('go').textContent = text || ''; $('cover').hidden = !text; $('help').hidden = started; const p = $('pause'); p.setAttribute('aria-pressed', !!text && started); p.querySelector('span').textContent = text && started ? 'Folytatás' : 'Szünet'; }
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
$('menu').onclick = () => { if (!started) return; if (!running) go(); core.set_key(7, 7, 1); setTimeout(() => core.set_key(7, 7, 0), 150); };   // the RUN/STOP key
$('again').onclick = () => { if (!started) return; sound.send({ clear: 1 }); restore(); draw(); if (!running) go(); };
$('sound').onclick = (e) => { const m = sound.muted = !sound.muted; if (sound.volume) sound.volume.gain.value = m ? 0 : LOUD; const b = $('sound'); b.setAttribute('aria-pressed', m); b.querySelector('span').textContent = m ? 'Hang be' : 'Hang ki'; b.setAttribute('aria-label', m ? 'Hang bekapcsolása' : 'Hang kikapcsolása'); };
{ const d = document, el = d.documentElement, ask = el.requestFullscreen || el.webkitRequestFullscreen;
  if (ask && (d.fullscreenEnabled || d.webkitFullscreenEnabled)) { $('full').hidden = false;
    $('full').onclick = () => { if (d.fullscreenElement || d.webkitFullscreenElement) (d.exitFullscreen || d.webkitExitFullscreen).call(d);
      else { const r = ask.call(el); if (r && r.catch) r.catch(() => say('Itt nem lehet teljes képernyőre váltani.')); } }; } }
$('bar').addEventListener('click', () => { if (running) document.activeElement.blur(); });   // or the space bar would press the button again
document.addEventListener('visibilitychange', () => { if (document.hidden) stop(); });
addEventListener('pagehide', stop);

/* ---- controls: every source keeps its own bits, a port gets all of them together ---- */
const pads = { touch: 0, keys: [0, 0], clear() { this.touch = 0; this.keys = [0, 0]; held.clear(); if (core) for (let a = 0; a < 8; a++) for (let b = 0; b < 8; b++) core.set_key(a, b, 0); } };
const held = new Map();                          // physical key -> what it did when it went down
const JOY = { ArrowUp: [0, UP], ArrowDown: [0, DOWN], ArrowLeft: [0, LEFT], ArrowRight: [0, RIGHT], ControlLeft: [0, FIRE], ControlRight: [0, FIRE],
  KeyW: [0, UP], KeyS: [0, DOWN], KeyA: [0, LEFT], KeyD: [0, RIGHT], Space: [0, FIRE],
  KeyI: [1, UP], KeyK: [1, DOWN], KeyJ: [1, LEFT], KeyL: [1, RIGHT], ShiftRight: [1, FIRE],
  Numpad8: [1, UP], Numpad2: [1, DOWN], Numpad5: [1, DOWN], Numpad4: [1, LEFT], Numpad6: [1, RIGHT], Numpad7: [1, UP | LEFT], Numpad9: [1, UP | RIGHT], Numpad1: [1, DOWN | LEFT], Numpad3: [1, DOWN | RIGHT],
  Numpad0: [1, FIRE], NumpadEnter: [1, FIRE], NumpadAdd: [1, FIRE] };
const BOMB = [[7, 6], [4, 5]];                   // the C64 keys Q and K throw the bombs
const BOMB_KEYS = { KeyB: 0, Enter: 0, ShiftLeft: 0, KeyU: 1, KeyO: 1, NumpadDecimal: 1, NumpadMultiply: 1 };
const bomb = (who, down) => { if (core && started) core.set_key(BOMB[who][0], BOMB[who][1], down ? 1 : 0); };
const MATRIX = {};                               // letters and signs are keys of the C64 as well
('Backspace Enter - F7 F1 F3 F5 -|Digit3 KeyW KeyA Digit4 KeyZ KeyS KeyE ShiftLeft|Digit5 KeyR KeyD Digit6 KeyC KeyF KeyT KeyX|Digit7 KeyY KeyG Digit8 KeyB KeyH KeyU KeyV|Digit9 KeyI KeyJ Digit0 KeyM KeyK KeyO KeyN|Equal KeyP KeyL Minus Period Semicolon BracketLeft Comma|'
  + 'Backslash BracketRight Quote Home ShiftRight - - Slash|Digit1 Backquote Tab Digit2 Space AltLeft KeyQ Escape').split('|').forEach((row, a) => row.split(' ').forEach((k, b) => { MATRIX[k] = [a, b]; }));
function key(e, down) {
  if (!started || e.metaKey) return;
  if (down && e.repeat) { if (JOY[e.code] || MATRIX[e.code]) e.preventDefault(); return; }
  if (down && !running) { if (e.code === 'Escape' || e.code === 'KeyP') go(); return; }
  const j = JOY[e.code], b = BOMB_KEYS[e.code], m = j ? null : MATRIX[e.code]; if (!j && !m && b === undefined) return;
  e.preventDefault(); if (b !== undefined) bomb(b, down);
  if (down) held.set(e.code, 1); else held.delete(e.code);
  if (j) { pads.keys = [0, 0]; for (const k of held.keys()) if (JOY[k]) pads.keys[JOY[k][0]] |= JOY[k][1]; }
  if (m) core.set_key(m[0], m[1], down ? 1 : 0);
}
addEventListener('keydown', (e) => key(e, true)); addEventListener('keyup', (e) => key(e, false));
addEventListener('blur', () => pads.clear());
let bombs = [], thrown = [false, false];         // the pads' bomb buttons, now and before
function gamepads() {
  const out = []; bombs = []; let list = []; try { list = navigator.getGamepads ? navigator.getGamepads() : []; } catch (e) { /* forbidden here */ }
  for (const p of list) { if (!p || !p.connected) continue; const x = p.axes[0] || 0, y = p.axes[1] || 0, b = (i) => p.buttons[i] && p.buttons[i].pressed;
    out.push((y < -.45 || b(12) ? UP : 0) | (y > .45 || b(13) ? DOWN : 0) | (x < -.45 || b(14) ? LEFT : 0) | (x > .45 || b(15) ? RIGHT : 0) | ([0, 2, 5, 7].some(b) ? FIRE : 0)); bombs.push([1, 3, 4, 6].some(b)); }
  return out;
}
function input() {
  const p = gamepads(), two = pads.touch || !document.body.classList.contains('notouch') && p.length === 1 && touched;   // a pad beside the touch screen is player 2
  core.set_joy(2, pads.touch | pads.keys[0] | (two ? 0 : p[0] || 0)); core.set_joy(1, pads.keys[1] | (two ? p[0] || 0 : p[1] || 0));
  const now = two ? [false, bombs[0]] : bombs; for (let i = 0; i < 2; i++) if (!!now[i] !== thrown[i]) { thrown[i] = !!now[i]; bomb(i, thrown[i]); }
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
  f.addEventListener('pointerdown', (e) => { e.preventDefault(); if (!running) return; touched = true; try { f.setPointerCapture(e.pointerId); } catch (x) { /* gone */ } fires.add(e.pointerId); fire(); });
  for (const n of ['pointerup', 'pointercancel', 'lostpointercapture']) f.addEventListener(n, (e) => { fires.delete(e.pointerId); fire(); });
  const z2 = $('bomb'), hit = (on) => { clearTimeout(hit.t); z2.classList.toggle('on', on); if (on) bomb(0, true); else hit.t = setTimeout(() => bomb(0, false), 80); };   // a quick tap lasts for a few frames too
  z2.addEventListener('pointerdown', (e) => { e.preventDefault(); e.stopPropagation(); if (!running) return; touched = true; try { z2.setPointerCapture(e.pointerId); } catch (x) { /* gone */ } hit(true); });
  for (const n of ['pointerup', 'pointercancel', 'lostpointercapture']) z2.addEventListener(n, () => hit(false));
  /* Safari: no scrolling, zooming, magnifier or selection */
  for (const n of ['touchstart', 'touchmove', 'touchend']) for (const el of [z, f, z2]) el.addEventListener(n, (e) => { if (e.cancelable) e.preventDefault(); }, { passive: false });
  for (const n of ['contextmenu', 'gesturestart', 'gesturechange', 'dblclick', 'selectstart']) document.addEventListener(n, (e) => e.preventDefault());
  document.addEventListener('touchmove', (e) => { if (e.cancelable) e.preventDefault(); }, { passive: false }); }

const touch = matchMedia('(any-pointer: coarse)').matches || navigator.maxTouchPoints > 0;
document.body.classList.toggle('notouch', !touch); $('touchhelp').hidden = !touch; $('keyhelp').hidden = touch && !matchMedia('(any-pointer: fine)').matches; $('hint').hidden = !/iPhone|iPad|iPod/.test(navigator.userAgent) && !(/Mac/.test(navigator.platform) && navigator.maxTouchPoints > 1);
addEventListener('resize', layout); addEventListener('orientationchange', () => setTimeout(layout, 250));
layout();
(async () => {
  try { await loadCore(); await findStart(); restore(); draw(); layout(); $('go').disabled = false; cover('Indítás'); window.c64 = { stats, sound, pads, core, get engine() { return engine; }, get running() { return running; } }; }
  catch (e) { $('go').textContent = 'Nem indul'; say('Hiba: ' + (e && e.message || e), 0); }
})();
}
