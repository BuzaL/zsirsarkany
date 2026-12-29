// The six concepts. make() prepares one run and gives back a function that draws picture number t (50 a second).
const SEEDS = { kozapor: 3, lebego: 1, tuziras: 1 }; // chosen by concepts/check.js: never more than eight sprites on a line

// ================================================================ A1: the other side
concepts.tuloldal = { frames: 1420, still: 1290, make() {
  const VX = 236, VY = 100, field = [], pattern = new Map(), S = 16;
  const ringOf = (r) => r < 64 ? r / 8 : r < 160 ? 8 + (r - 64) / 16 : 14 + (r - 160) / 32;
  for (let cy = 0; cy < 25; cy++) for (let cx = 0; cx < 40; cx++) { const dx = cx * 8 + 4 - VX, dy = cy * 8 + 4 - VY, r = Math.hypot(dx, dy); field.push({ cx, cy, r, u: ringOf(r), dir: Math.round(Math.atan2(dy, dx) / Math.PI * S / 2 + S) % S, zone: r < 64 ? 0 : r < 160 ? 1 : 2 }); }
  const line = (dir, ph, zone) => { const k = dir * 100 + ph * 4 + zone; if (!pattern.has(k)) { const a = dir / S * 2 * Math.PI, P = [8, 16, 32][zone], g = new Uint8Array(8); for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) { let f = ph / 8 + ((x - 3.5) * Math.cos(a) + (y - 3.5) * Math.sin(a)) / P; f -= Math.floor(f); if (f < 0.5 && (f < 0.34 || (x + y) & 1)) g[y] |= 128 >> x; } pattern.set(k, g); } return pattern.get(k); };
  const WARM = [1, 1, 7, 7, 7, 10, 8, 8, 8, 9, 9, 9], COLD = [1, 1, 13, 3, 3, 3, 14, 14, 14, 6, 6, 6]; let T = 0;
  // the new sky: 60 lines of characters, seen through a window that moves down
  const world = new Map(), r = rng(12), put = (cx, cy, g, c) => { if (cx >= 0 && cx < 40) world.set(cy * 40 + cx, [g, c]); }, W = { bits: null };
  for (let i = 0; i < 75; i++) { const g = new Uint8Array(8), y = r() * 7 | 0, x = r() * 7 | 0; g[y] = 128 >> x; if (i % 9 === 0 && x > 0 && y > 0) { g[y] = 448 >> x & 255; g[y - 1] = g[y + 1] = 128 >> x; } { const sx = r() * 40 | 0, sy = r() * 60 | 0; if (sx > 24 || sy < 24 || sy > 52) put(sx, sy, g, [1, 3, 14, 15, 13][i % 5]); } }
  { const PX = 238, PY = 420, R = 62, bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5], tilt = -0.3, light = [[14, 0.40], [3, 0.70], [13, 0.93], [1, 1.02]];
    const ring = (x, y) => { const dx = x - PX, dy = y - PY, a = dx * Math.cos(tilt) + dy * Math.sin(tilt), b = (-dx * Math.sin(tilt) + dy * Math.cos(tilt)) / 0.24, q = Math.hypot(a, b); return { q, front: b > 0 }; }, inDisc = (x, y) => Math.hypot(x - PX, y - PY) < R;
    const lum = (x, y) => { const nx = (x - PX) / R, ny = (y - PY) / R, nz = Math.sqrt(Math.max(0, 1 - nx * nx - ny * ny)), l = -0.55 * nx - 0.55 * ny + 0.62 * nz, band = Math.sin((ny * Math.cos(tilt) - nx * Math.sin(tilt)) * 15 + 1.2 * Math.sin(nx * 4)) * 0.16; return clamp(l * (0.92 + band), 0, 1); };
    for (let cy = 40; cy < 60; cy++) for (let cx = 0; cx < 40; cx++) { const g = new Uint8Array(8); let ringed = false; const isRing = (x, y) => { const k = ring(x, y); return k.q > 82 && k.q < 114 && !(k.q > 101 && k.q < 105) && (k.front || !inDisc(x, y)); };
      for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) if (isRing(cx * 8 + x, cy * 8 + y)) { const k = ring(cx * 8 + x, cy * 8 + y).q; ringed = true; if (k < 101 || (x + y) & 1) g[y] |= 128 >> x; }
      if (ringed) { put(cx, cy, g, cx < 22 ? 1 : cx < 33 ? 7 : 8); continue; }
      let m = 0; for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) if (inDisc(cx * 8 + x, cy * 8 + y)) m = Math.max(m, lum(cx * 8 + x, cy * 8 + y)); if (!m) continue; const [c, top] = light.find((l) => m <= l[1]) || light[3];
      for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) { const X = cx * 8 + x, Y = cy * 8 + y; if (inDisc(X, Y) && Math.round(lum(X, Y) / top * 5) / 5 * 16 > bayer[(y & 3) * 4 + (x & 3)] + 0.5) g[y] |= 128 >> x; } put(cx, cy, g, c); } }
  const text = (cx, cy, s, c) => [...s].forEach((ch, i) => { if (ch !== ' ') put(cx + i, cy, FONT[ch], c); }), big = (cx, cy, s, c1, c2) => [...s].forEach((ch, i) => { if (ch === ' ') return; for (let q = 0; q < 4; q++) { const g = new Uint8Array(8); for (let y = 0; y < 8; y++) g[y] = q & 1 ? BIG[ch][(q >> 1) * 8 + y] & 255 : BIG[ch][(q >> 1) * 8 + y] >> 8; put(cx + i * 2 + (q & 1), cy + (q >> 1), g, q > 1 ? c2 : c1); } });
  big(3, 25, 'ZSÍRSÁRKÁNY', 13, 13); text(3, 30, 'TÖRTÉNET ÉS ÖTLETEK', 3); text(3, 32, 'BLZ', 1); text(3, 35, 'PROGRAM, ZENE, RAJZ', 3); text(3, 37, 'CLAUDE', 1); text(3, 40, 'TESZTPILÓTA', 3); text(3, 42, 'BLZ', 1);
  big(2, 46, 'ODAÁT IS', 1, 1); big(2, 49, 'VAN ZSÍR', 7, 7);
  return (V, t) => {
    const flap = t / 7, y1 = 62 + Math.sin(t / 23) * 16, y2 = 116 + Math.sin(t / 19 + 2) * 14;
    if (t < 372) { // the tunnel: 128 characters for every zone's rings, the colours move with them
      if (t % (t < 90 ? 2 : 1) === 0) T++; const core = t < 290 ? 13 + Math.sin(t / 6) * 2 : 13 + ((t - 290) / 80) ** 2.6 * 330;
      for (const f of field) { const pos = f.u - T / 8, id = Math.floor(pos + 0.25), ph = ((Math.round(pos * 8) % 8) + 8) % 8; if (f.r < core - 6) { V.cell(f.cx, f.cy, SOLID, 1); continue; }
        const cold = id < -17, k = Math.min(11, (f.u * 0.66 | 0) + ((id & 1) ? 1 : 0)); let g = line(f.dir, ph, f.zone); if (((f.dir + id * 3) & 7) < 2 && f.zone) g = EMPTY; if (f.r < core + 6) { g = Uint8Array.from(g); for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) if (Math.hypot(f.cx * 8 + x - VX, f.cy * 8 + y - VY) < core) g[y] |= 128 >> x; V.cell(f.cx, f.cy, g, 1); } else if (g !== EMPTY) V.cell(f.cx, f.cy, g, (cold ? COLD : WARM)[k]); }
      const push = t < 300 ? 0 : (t - 300) ** 2 / 28; V.dragon(54 + Math.sin(t / 31) * 14 + push, y1, { flap, open: t % 90 > 70 }); V.dragon(28 + Math.sin(t / 27 + 1) * 14 + push, y2, { flap: flap + 1, c: 8 }); return; }
    const s = t - 372, B = [1, 1, 13, 3, 3, 14, 14][Math.min(6, s / 6 | 0)]; if (s < 42) { V.bg.fill(B); return; }
    V.bg.fill(6); V.rows24 = true; const top = 280, sc = clamp(Math.floor((s - 60) / 2), 0, top), row = sc >> 3; V.ys = sc & 7;
    for (let cy = 0; cy < 25; cy++) for (let cx = 0; cx < 40; cx++) { const w = world.get((cy + row) * 40 + cx); if (w) V.cell(cx, cy, w[0], w[1]); }
    // the dragons come out of the light, at the end they fly to the new planet and get smaller
    const out = s - 760, a = ease(s / 60), X = lerp(330, 236, a) + Math.sin(t / 40) * 22, Y = 34 + Math.sin(t / 27) * 12;
    if (out < 0) { V.dragon(Math.min(X, 258), Y, { flap, left: s < 60 }); V.dragon(Math.min(X - 34, 250), Y + 40 + Math.sin(t / 21) * 6, { flap: flap + 1, c: 8, left: s < 60 }); }
    else for (const [k, c, d] of [[0, 5, 0], [1, 8, 34]]) { const q = clamp((out - k * 22) / 130, 0, 1), sx = Math.min(236 + Math.sin(1132 / 40) * 22, 258) - d, sy = k ? 74 + Math.sin(1132 / 21) * 6 + Math.sin(1132 / 27) * 12 : 34 + Math.sin(1132 / 27) * 12, x = lerp(sx, 214 + k * 14, ease(q)) - Math.sin(q * Math.PI) * 26, y = lerp(sy, 118, q * q);
      if (q < 0.16) V.dragon(x, y, { flap: flap + k, c }); else if (q < 1) V.sprite(x + 12, y, SPR.mini[Math.min(3, (q - 0.16) * 4.76 | 0)], c); else if (out - k * 22 - 130 < 24) V.sprite(x, y - 4, SPR.boom[Math.min(5, (out - k * 22 - 130) / 4 | 0)], 7); }
  }; } };
const SOLID = new Uint8Array(8).fill(255), EMPTY = new Uint8Array(8);

// ================================================================ A2: home again
concepts.hazateres = { frames: 1420, still: 1000, make() {
  const stars = new Stars(26, 5), HORIZON = 152, splash = [];
  // the sunset: the background colour changes per line, between two bands characters mix them
  const BANDS = [[0, 0], [72, 6], [92, 4], [112, 2], [128, 8], [144, 10]], bandAt = (y) => { let b = 0; BANDS.forEach((q, i) => { if (y >= q[0]) b = i; }); return b; };
  const hill = (x) => HORIZON + 6 + Math.sin(x / 31) * 4 + Math.sin(x / 13 + 1) * 2.2 - 12 * Math.exp(-(((x - 246) / 30) ** 2)), hut = (x, y) => { const d = Math.hypot((x - 246) / 25, (y - 154) / 27); return d < 1 || (x > 257 && x < 264 && y > 118 && y < 140); }, door = (cx, cy) => (cx === 30 && (cy === 18 || cy === 19)) || (cx === 32 && cy === 17); // two whole fields and a window: there is one colour per field
  const land = new Array(1000).fill(null), sun = (x, y) => Math.hypot(x - 150, (y - 154)) < 30;
  const arc = (x, y) => { const dx = x - 210, dy = (y - 176) / 0.62, q = Math.hypot(dx, dy); return (q > 150 && q < 159) || (q > 163 && q < 166) || (q > 170 && q < 180 && (x + y) & 1); };
  for (let cy = 8; cy < 25; cy++) for (let cx = 0; cx < 40; cx++) { const g = [0, 1, 2, 3, 4].map(() => new Uint8Array(8)), n = [0, 0, 0, 0, 0];
    for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) { const X = cx * 8 + x, Y = cy * 8 + y, set = (k) => { g[k][y] |= 128 >> x; n[k]++; }; if (hut(X, Y) && Y < hill(X) + 6) set(2); else if (Y >= hill(X)) set(4); if (sun(X, Y)) set(1); if (arc(X, Y)) set(0); }
    if (door(cx, cy)) land[cy * 40 + cx] = [SOLID, 7]; else if (cy < 21 && n[2] > n[4]) land[cy * 40 + cx] = [or(g[2], g[4]), 0]; else if (n[4] && cy * 8 < 168) land[cy * 40 + cx] = [g[4], 9]; else if (cy * 8 < 168 && n[1]) land[cy * 40 + cx] = [g[1], 1]; else if (cy * 8 < 144 && n[0] > ([8, 10, 13, 15, 16].includes(cy) ? 14 : 0)) land[cy * 40 + cx] = [g[0], 15]; }
  const DITHER = [0x88, 0x22, 0x88, 0x22, 0xaa, 0x55, 0xee, 0xbb]; // from thin to dense
  const pebble = [0x00, 0x18, 0x3c, 0x7e, 0x7e, 0x00, 0x00, 0x00], grass = [0, 0, 0x20, 0x24, 0x54, 0x54, 0, 0];
  const FADE = [0, 0, 11, 11, 12, 12]; const medals = [[56, 'KŐTÖRŐ', 1284, ' KŐ', 7], [160, 'TÚLÉLŐ', 3, ' HALÁL', 15], [264, 'ZSÍRMESTER', 92, ' CSEPP', 8]];
  return (V, t) => {
    const flap = t / 7;
    if (t < 330) { // in space: the planet comes nearer
      stars.draw(V, t < 230 ? 1 : 0.4); const px = Math.round(lerp(330, 212, ease(t / 200))), c = px >> 3; V.pic('planet', c, 9); const s = px & 7; for (let y = 9; y < 14; y++) V.xs[y] = s;
      for (const [k, col] of [[0, 5], [1, 3]]) { const q = clamp((t - 210 - k * 18) / 95, 0, 1), sx = 60 - k * 26 + Math.sin(t / 25 + k) * 12, sy = 54 + k * 54 + Math.sin(t / 19 + k * 2) * 10, x = lerp(sx, 238, ease(q)), y = lerp(sy, 82, ease(q)); if (q < 0.2) V.dragon(x, y, { flap: flap + k, c: col }); else if (q < 1) V.sprite(x + 12 * (1 - q), y, SPR.mini[Math.min(3, (q - 0.2) * 5 | 0)], col); }
      if (t > 318) { const n = t - 318; V.bits.fill(0); if (n < 6) V.bg.fill([12, 15, 1][n >> 1]); else V.bg.fill([15, 12, 11][(n - 6) >> 1]); V.sprites = []; } return; }
    const s = t - 330, on = ramp([0, 1, 2, 3, 4, 5, 6], s / 50), dim = (c, k) => on >= 6 ? c : [0, 0, 11, 11, 12, c, c][clamp(on + 1 - (k || 0), 0, 6)];
    for (let y = 0; y < 200; y++) V.bg[y] = y < HORIZON + 8 ? dim(BANDS[bandAt(y)][1]) : 9;
    for (let y = HORIZON + 8; y < 200; y++) V.bg[y] = on < 3 ? 0 : on < 5 ? 11 : 9;
    for (let b = 1; b < BANDS.length; b++) { const cy = (BANDS[b][0] >> 3) - 1, g = Uint8Array.from(DITHER); for (let cx = 0; cx < 40; cx++) if (on > 4) V.cell(cx, cy, g, BANDS[b][1]); for (let y = cy * 8; y < cy * 8 + 8; y++) V.bg[y] = dim(BANDS[b - 1][1]); for (let y = cy * 8 + 8; y < BANDS[b][0]; y++) V.bg[y] = dim(BANDS[b][1]); }
    if (on > 2) for (let i = 0; i < 1000; i++) if (land[i]) { const [g, c] = land[i]; V.cell(i % 40, i / 40 | 0, g, on < 5 && c ? 11 : c); }
    for (let i = 0; i < 9; i++) V.cell((i * 13 + 3) % 40, 21 + i % 4, i % 3 ? grass : pebble, i % 3 ? 5 : 8);
    for (let i = 0; i < 14; i++) { const x = (i * 71 + 9) % 320, y = (i * 29 + 3) % 62; V.dot(x, y, (t >> 4) + i & 7 ? 12 : 1, true); }
    // landing
    const land1 = (k, X, start) => { const q = clamp((s - start) / 120, 0, 1), x = lerp(-60, X, 1 - (1 - q) ** 1.7), y = lerp(66, 150, ease(q)) - Math.sin(q * Math.PI) * 8, c = k ? 3 : 5, d = s - start - 120; if (s < start) return;
      if (d < 0) V.dragon(x, y, { flap: flap + k, c }); else if (d < 8) V.turned(X, 151, 0, c); else { const beat = (s + k * 12) % 96; V.turned(X, 151 - (beat < 10 ? Math.sin(beat / 10 * Math.PI) * 7 : 0), beat > 60 && beat < 72 ? 0 : beat > 76 && beat < 88 ? 2 : 1, c); } };
    land1(0, 96, 50); land1(1, 30, 84);
    if (s > 230) { const q = clamp((s - 230) / 90, 0, 1), x = lerp(236, 172, q), hop = Math.abs(Math.sin(s / 7)) * (q < 1 ? 7 : 4); V.sprite(x, 149 - hop, SPR.kid[0], 13); }
    // it rains grease: three columns of two drops, a sprite is used again as soon as its drop has landed
    if (s > 190) for (let k = 0; k < 6; k++) { const c = k % 3, run = s * 2.6 + c * 67 + (k > 2 ? 96 : 0) - 520, n = Math.floor(run / 192), y = run - n * 192 - 24, x = 12 + c * 104 + ((n * 37 + k * 29) % 76 + 76) % 76; if (n < 0) continue; if (y > 160 && y <= 162.6) splash.push({ x: x + 11, y: y + 14, t: 0 }); if (y < 162 && !(s > 320 && y < 40)) V.sprite(x, y, SPR.grease[0], 7); }
    for (const p of splash) { p.t++; for (let i = 0; i < 5; i++) { const a = (i - 2) * 0.6; V.dot(p.x + a * p.t * 1.4, p.y - 5 * Math.sin(p.t / 14 * Math.PI) * (1.3 - Math.abs(a)), 7); } } while (splash.length && splash[0].t > 13) splash.shift();
    // medals: they come down on their ribbons
    medals.forEach(([x, name, n, unit, c], k) => { const q = s - 320 - k * 95; if (q < 0) return; const drop = q < 26 ? -40 + (q / 26) ** 2 * 48 : 8 + Math.round(Math.abs(Math.sin((q - 26) / 7)) * 7 * Math.exp(-(q - 26) / 16)); V.sprite(x - 24, drop - 6, SPR.medal[0], c, { ex: true, ey: true });
      if (q > 34) { const w = name.length; V.text((x >> 3) - (w >> 1), 5, name, c); const v = Math.min(n, Math.ceil((q - 34) / 46 * n)) + unit; V.text((x >> 3) - (v.length >> 1), 7, v, 1); } });
    if (s > 640) V.text(10, 23, 'OTTHON, ÉDES OTTHON!', (i) => s - 640 > i * 3 ? 7 : 9);
  }; } };
const or = (...g) => { const o = new Uint8Array(8); for (const a of g) for (let i = 0; i < 8; i++) o[i] |= a[i]; return o; };

// ================================================================ A3: Gargantua, eaten
concepts.megebedelve = { frames: 1580, still: 1500, make() {
  const HX = 200, HY = 44, stars = new Stars(24, 9), eaten = new Uint8Array(112 * 112), crumbs = [], r = rng(8), P = PICS.hole, flying = [], order = Array.from({ length: 1000 }, (_, i) => i).sort((a, b) => (Math.sin(a * 91.7) * 9999 % 1) - (Math.sin(b * 91.7) * 9999 % 1)), at = new Uint16Array(1000); order.forEach((c, i) => { at[c] = i; });
  const BITES = [[12, 52], [28, 36], [26, 74], [46, 26], [44, 54], [46, 86], [64, 34], [66, 66], [66, 90], [84, 36], [86, 62], [100, 50], [98, 78]], EACH = 42, GO = 236, DONE = GO + BITES.length * EACH;
  const lit = (x, y) => P.bits[((y >> 3) * 14 + (x >> 3)) * 8 + (y & 7)] >> (7 - (x & 7)) & 1;
  const bite = ([bx, by], R, all) => { for (let y = 0; y < 112; y++) for (let x = 0; x < 112; x++) { const dx = x - bx, dy = y - by, a = Math.atan2(dy, dx); if ((all || Math.hypot(dx, dy) < R + 2.4 * Math.abs(Math.sin(a * 5))) && !eaten[y * 112 + x]) { eaten[y * 112 + x] = 1; if (lit(x, y) && r() < 0.035) crumbs.push({ x: HX + x, y: HY - 4 + y, vx: 1 + r() * 2, vy: r() * 4 - 2, c: P.col[(y >> 3) * 14 + (x >> 3)] || 8, t: 0 }); } } };
  const wait = { x: 128, y: 96 }, DARK = [0, 12, 0, 12, 0, 11, 0, 8, 9, 0, 9, 0, 11, 5, 0, 12], mouthOf = [[45, 13], [60, 18], [84, 27]];
  const close = new Uint8Array(32000), fixed = new Uint8Array(32000); let shake = 0;
  const letter = (cx, cy, ch) => { for (let y = 0; y < 16; y++) for (let x = 0; x < 8; x++) if (FONT[ch][y >> 1] >> (7 - x) & 1) fixed[(cy * 8 + y) * 160 + cx * 4 + x] = y < 5 ? 1 : y < 10 ? 7 : 8; };
  return (V, t) => {
    const flap = t / 7;
    if (t < DONE + 150) {
      stars.draw(V, t < 150 ? 1 : 0.15);
      // being pulled in, looking back, turning round
      const eating = clamp(Math.floor((t - GO) / EACH), -1, BITES.length), k = (t - GO) - eating * EACH, stage = eating < 4 ? 0 : eating < 8 ? 1 : 2;
      if (eating >= 0 && eating < BITES.length && k === 11) { bite(BITES[eating], 16 + stage, eating === BITES.length - 1); shake = 9; }
      if (shake) shake--; if (t < DONE) { const j = shake ? [0, 4, 1, 3, 0, 2, 0, 1, 0][shake % 9] : 0; for (let y = 5; y < 19; y++) V.xs[y] = j; V.pic('hole', HX >> 3, 5, t / 6 & 3, (i, g) => { const o = new Uint8Array(8), cx = i % 14, cy = i / 14 | 0; for (let y = 0; y < 8; y++) { let m = 0; for (let x = 0; x < 8; x++) if (!eaten[(cy * 8 + y) * 112 + cx * 8 + x]) m |= 128 >> x; o[y] = g[y] & m; } return o; }); }
      let mx, my, open = false; const M = mouthOf[stage];
      if (t < 150) { const x = 84 - Math.sin(t / 22) * 10 + (t / 150) * 44, y = 84 + Math.sin(t / 9) * 3; V.dragon(x, y, { left: true, flap: t / 3 }); if (t > 40) for (let i = 0; i < 3; i++) { const n = (t * 3 + i * 23) % 60; V.dot(x + 52 + n, y + 6 + i * 5, 5, true); } return; }
      if (t < 216) { const n = t - 150; if (n < 34) { V.dragon(128, 84, { left: true, flap }); if (n > 6) V.big(18, 7, '?', 1); } else if (n < 49) V.turned(128, 84, 2 - ((n - 34) / 5 | 0)); else { V.dragon(128, 84, { flap }); V.big(18, 7, '!', 7); } return; }
      if (t < DONE) { const b = BITES[Math.max(0, eating)], tx = HX + b[0] + 6, ty = HY + b[1], hx = wait.x + 45 + Math.min(66, Math.max(0, eating) * 5), hy = 97 + (b[1] - 52) * 0.4, q = k < 0 ? 0 : k < 11 ? ease(k / 11) : k < 24 ? 1 - ease((k - 11) / 13) : 0; mx = lerp(hx, tx, q); my = lerp(hy, ty, q); open = k < 0 ? t % 16 < 8 : k < 11 || (k > 17 && (k >> 2) & 1); }
      else { const n = t - DONE; mx = lerp(239, 190, ease(n / 40)); my = lerp(107, 106, ease(n / 40)) + Math.sin(t / 11) * 2; open = n > 70 && n < 116; if (n === 72) for (let i = 0; i < 4; i++) flying.push({ x: mx - 6, y: my - 8, vx: 1.7 + i * 0.3, vy: (i - 1.5) * 0.7 - 0.3, c: [7, 1, 3, 10][i], t: 0 }); if (n > 74 && n < 120) V.big(27, 5, 'BÖFF!', n & 4 ? 7 : 1); }
      const X = mx - M[0], Y = my - M[1], f = [[0, 0], [0, 1]]; if (stage === 0) V.dragon(X, Y, { flap, open }); else V.block(X, Y + Math.sin(t / 8) * 1.5, SPR[stage === 1 ? 'fat1' : 'fat2'].slice(open ? (stage === 1 ? 6 : 8) : 0).slice(0, stage === 1 ? 6 : 8), stage === 1 ? 3 : 4, 5);
      for (let i = crumbs.length - 1; i >= 0; i--) { const c = crumbs[i]; c.t++; if (c.t > 9) { const dx = mx - 6 - c.x, dy = my - c.y, d = Math.hypot(dx, dy); c.vx = c.vx * 0.8 + dx / d * 1.6; c.vy = c.vy * 0.8 + dy / d * 1.6; if (d < 9) { crumbs.splice(i, 1); continue; } } c.x += c.vx; c.y += c.vy; V.dot(c.x, c.y, c.c); if (c.t & 4) V.dot(c.x + 1, c.y, c.c); }
      for (const p of flying) { p.x += p.vx; p.y += p.vy; p.t++; V.sprite(p.x, p.y, SPR.star[p.t >> 3 & 1], p.c, { hi: true }); } return; }
    // the big picture: it comes field by field, first dark
    const n = t - DONE - 150; if (n === 0) flying.length = 0; const burps = [110, 230, 350], b = burps.findIndex((x) => n >= x && n < x + 46), now = b >= 0 && n > burps[b] + 5 ? KOALA.burp : KOALA.calm;
    if (b >= 0 && n - burps[b] >= 8 && (n - burps[b]) % 8 === 0 && n - burps[b] <= 24) { const i = (n - burps[b]) / 8; const goal = [[[208, 40], [236, 18], [288, 30]], [[262, 52], [214, 76], [296, 70]], [[246, 86], [276, 96], [306, 108]]][b][i - 1]; flying.push({ x: 176, y: 58, gx: goal[0], gy: goal[1], c: [7, 1, 3, 13, 10, 7, 1, 14, 7][b * 3 + i - 1], t: 0 }); }
    [...'VÉGE?'].forEach((ch, i) => { if (n === 440 + i * 9) letter(27 + i * 2, 17, ch); });
    for (let c = 0; c < 1000; c++) { const k = at[c], x0 = (c % 40) * 4, y0 = (c / 40 | 0) * 8, st = n * 14 < k ? 0 : (n - 14) * 14 < k ? 1 : 2; for (let y = 0; y < 8; y++) for (let x = 0; x < 4; x++) { const i = (y0 + y) * 160 + x0 + x, v = fixed[i] || now[i]; close[i] = st === 0 ? 0 : st === 1 ? DARK[v] : v; } }
    // the hole goes on turning in the belly: only colours change
    for (let y = 96; y < 168; y++) for (let x = 52; x < 84; x++) { const i = y * 160 + x; if (close[i] === 7) { const cell = (y >> 3) * 3 + (x >> 2); close[i] = [7, 7, 1, 7][(cell - (t >> 3)) & 3]; } }
    V.mc = close;
    for (let i = flying.length - 1; i >= 0; i--) { const p = flying[i]; p.t++; const q = ease(p.t / 60), x = lerp(p.x, p.gx, q), y = lerp(p.y, p.gy, q) - Math.sin(q * Math.PI) * 16; if (p.t < 60) V.sprite(x - 11, y - 10, SPR.star[p.t >> 2 & 1], p.c, { hi: true }); else { const cx = p.gx >> 1, cy = p.gy; for (const [a, b2] of [[0, 0], [0, -1], [0, 1], [-1, 0], [1, 0], [0, -2], [0, 2]]) fixed[(cy + b2) * 160 + cx + a] = p.c; flying.splice(i, 1); } }
  }; } };

// ================================================================ B: rocks that fly through a table
class Rock { constructor(kind, x, y, vx, vy, c, r) { Object.assign(this, { kind, x, y, vx, vy, c, f: r() * 8 | 0, spin: r() < 0.5 ? 1 : -1, step: 4 + (r() * 5 | 0), t: 0 }); this.set = kind === 'small' ? SPR.small : kind === 'med1' ? SPR.med1 : SPR.med2; this.R = kind === 'small' ? 5 : 8; }
  move() { this.x += this.vx; this.y += this.vy; if (++this.t % this.step === 0) this.f = (this.f + this.spin + this.set.length) % this.set.length; }
  get gone() { return this.x < -30 || this.x > 350 || this.y < -30 || this.y > 230; }
  draw(V, o) { const d = this.set[this.f], b = outline(this.set[0]); V.sprite(this.x - b.cx, this.y - b.cy, d, this.c, o); } }
const ROCKCOLOURS = [12, 15, 8, 12, 10]; const KINDS = ['small', 'med1', 'small', 'med2'];
const LX = 4, NX = 7, SX = 23; // columns of place, name and score (letters are two wide)
// one line of the table, x moves it by single dots (the chip's fine scroll does the rest)
const tableRow = (V, i, cy, dx, o = {}) => { const [name, n] = ROWS[i], c = Math.floor(dx / 8), own = i === OWN, first = i === 0; V.xs[cy] = V.xs[cy + 1] = ((dx % 8) + 8) % 8; if (o.text === false) return;
  const col = (a) => o.colour ? (x, y) => o.colour(a + x, y) : null, [c1, c2] = o.tint || [15, 12], base = own ? 13 : c1; V.big(LX + c, cy, String(i + 1), col(0) || (first ? 7 : own ? 5 : c2)); if (!o.noName) V.big(NX + c, cy, name, col(NX - LX) || (first ? gold(o.t) : base)); V.big(SX + c, cy, digits(n), col(SX - LX) || (first ? 7 : own ? 5 : c2)); };

// ================================================================ B1: shower of rocks
concepts.kozapor = { frames: 1500, still: 470, make() {
  const r = rng(SEEDS.kozapor), stars = new Stars(22, 21, 0.5), Y = (i) => 40 + i * 32, rocks = [], jolt = [0, 0, 0, 0, 0], glow = [0, 0, 0, 0, 0], dust = []; let next = 10, letters = null, rest = 0, count = 0;
  const boxes = ROWS.map((q, i) => [[LX * 8, Y(i) + 1, NX * 8 + q[0].length * 16 - 3, Y(i) + 15, i], [SX * 8, Y(i) + 1, SX * 8 + 93, Y(i) + 15, i]]).flat(); boxes.push([64, 9, 256, 23, -1]);
  const spawn = () => { count++; const own = count % 7 === 1, kind = own ? 'small' : KINDS[r() * 4 | 0], side = own ? (r() < 0.5 ? 0 : 1) : r() * 3 | 0, v = 1.1 + r() * 1.1; let x, y, tx, ty; if (side === 2) { x = 20 + r() * 280; y = -16; tx = 40 + r() * 240; ty = 90; } else { x = side ? 338 : -18; tx = side ? 268 : 60; ty = own ? Y(OWN) + 8 : 40 + r() * 130; y = own ? ty + (r() - 0.5) * 50 : r() * 170 + 10; } const d = Math.hypot(tx - x, ty - y); rocks.push(new Rock(kind, x, y, (tx - x) / d * v, (ty - y) / d * v, ROCKCOLOURS[r() * 5 | 0], r)); };
  return (V, t) => {
    stars.draw(V); if (--next < 0 && t < 1330 && rocks.length < (letters ? 5 : 9)) { spawn(); next = 16 + r() * 16; } if (rest) rest--;
    for (let k = rocks.length - 1; k >= 0; k--) { const a = rocks[k]; a.move(); if (a.gone) { rocks.splice(k, 1); continue; }
      for (const [x0, y0, x1, y1, i] of boxes) { if (letters && i === OWN && x0 === LX * 8) continue; const nx = clamp(a.x, x0, x1), ny = clamp(a.y, y0, y1), dx = a.x - nx, dy = a.y - ny, d = Math.hypot(dx, dy); if (d >= a.R) continue;
        const ux = d ? dx / d : 0, uy = d ? dy / d : a.vy > 0 ? -1 : 1, vn = a.vx * ux + a.vy * uy; a.x = nx + ux * a.R; a.y = ny + uy * a.R; if (vn >= 0) continue; a.vx -= 2 * vn * ux; a.vy -= 2 * vn * uy; a.vx += (r() - 0.5) * 0.3; a.vy += (r() - 0.5) * 0.3; a.spin = -a.spin;
        for (let q = 0; q < 6; q++) dust.push({ x: nx, y: ny, vx: ux * r() * 2 + (r() - 0.5) * 2, vy: uy * r() * 2 + (r() - 0.5) * 2, t: 0 }); if (i < 0) continue; jolt[i] = ux ? -Math.sign(ux) * 5 : 3; glow[i] = 7;
        if (i === OWN && !letters && !rest) letters = { t: 0, l: [...ROWS[OWN][0]].map((ch, n) => { const lx = NX * 8 + n * 16, a2 = Math.atan2(Y(OWN) + 8 - ny + (n % 2 ? 9 : -9), lx + 8 - nx + 0.1) + (r() - 0.5) * 0.5, v = 1.9 + r() * 1.5; return { ch, x: lx, y: Y(OWN), hx: lx, vx: Math.cos(a2) * v * 0.8, vy: (n % 2 ? 1 : -1) * (0.9 + r() * 1.3) }; }) }; } }
    for (let k = dust.length - 1; k >= 0; k--) { const p = dust[k]; p.x += p.vx; p.y += p.vy; if (++p.t > 16) dust.splice(k, 1); else V.dot(p.x, p.y, ramp([1, 7, 8, 9], p.t / 17), true); }
    V.big(8, 1, 'AZ 5 LEGJOBB', (x, y) => y ? 14 : 3);
    for (let i = 0; i < 5; i++) { const j = Math.round(jolt[i] * Math.cos(t * 1.3)); jolt[i] *= 0.86; if (Math.abs(jolt[i]) < 0.5) jolt[i] = 0; if (glow[i]) glow[i]--; tableRow(V, i, Y(i) >> 3, j, { t, noName: i === OWN && letters, colour: glow[i] > 3 ? () => 1 : null }); }
    if (letters) { const n = ++letters.t; for (const l of letters.l) { if (n < 78) { l.x += l.vx; l.y += l.vy; l.vx *= 0.985; l.vy *= 0.985; if (l.x < 2 || l.x > 300) l.vx = -l.vx; if (l.y < 26 || l.y > 182) l.vy = -l.vy; l.fx = l.x; l.fy = l.y; } else { const q = ease((n - 78) / 48); l.x = lerp(l.fx, l.hx, q) + Math.sin(q * Math.PI) * 14; l.y = lerp(l.fy, Y(OWN), q); } V.sprite(l.x, l.y, BIGSPR[l.ch], n < 6 ? 1 : n > 118 ? 1 : 13, { hi: true }); } if (n >= 126) { letters = null; rest = 60; glow[OWN] = 8; } }
    for (const a of rocks) a.draw(V);
  }; } };

// ================================================================ B2: floating rocks
concepts.lebego = { frames: 1500, still: 700, make() {
  const r = rng(SEEDS.lebego), stars = new Stars(20, 33, 0.3), CY = [3, 7, 11, 15, 19], fliers = []; let next = 60, wasGold = false;
  const rows = CY.map((cy, i) => ({ cy, phase: i * 1.35, speed: 44 + (i * 17) % 13, rocks: Array.from({ length: 6 }, (_, k) => ({ set: k % 2 ? SPR.med1 : SPR.med2, f: r() * 8 | 0, dx: (r() - 0.5) * 6, dy: (r() * 4 | 0), c: [12, 12, 15][k % 3], step: 9 + (r() * 9 | 0), spin: r() < 0.5 ? 1 : -1 })) }));
  const grains = []; [...ROWS[OWN][0]].forEach((ch, n) => { for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) if (FONT[ch][y] >> (7 - x) & 1) { const a = r() * 6.28; grains.push({ x: n * 16 + x * 2, y: y * 2, ox: Math.cos(a) * (14 + r() * 26) + (n - 2.5) * 5, oy: 8 + Math.sin(a) * 13, d: r() * 0.35, w: r() * 6.28 }); } });
  return (V, t) => {
    stars.draw(V); V.text(14, 1, 'AZ 5 LEGJOBB', (i) => (i + (t >> 4)) % 12 === 0 ? 1 : 14);
    const cycle = t % 300, away = cycle < 90 ? 0 : cycle < 150 ? (cycle - 90) / 60 : cycle < 200 ? 1 : cycle < 270 ? 1 - (cycle - 200) / 70 : 0;
    rows.forEach((q, i) => { const dx = Math.round(Math.sin(t / q.speed + q.phase) * 13), y = q.cy * 8; q.dx = dx;
      tableRow(V, i, q.cy, dx, { t, tint: [1, 3], noName: i === OWN && away > 0 });
      if (i === 0) { for (let l = y + 14; l < Math.min(200, y + 34); l++) { V.mcA[l] = 9; V.mcB[l] = 7; } V.block(76 + dx, y + 15, SPR.gold, 7, 8, { back: true }); if (t % 60 < 12) V.dot(90 + dx + (t / 60 | 0) * 53 % 140, y + 21, 1); }
      else q.rocks.forEach((a, k) => { if (t % a.step === 0) a.f = (a.f + a.spin + a.set.length) % a.set.length; V.sprite(30 + k * 45 + a.dx + dx, y + 12 + a.dy, a.set[a.f], a.c, { back: true }); });
      if (i === OWN && away > 0) { const s = V.xs[q.cy]; for (const g of grains) { const p = ease(clamp((away - g.d * 0.7) / 0.72, 0, 1)), x = NX * 8 + dx + g.x + g.ox * p + Math.sin(t / 17 + g.w) * 5 * p, yy = y + g.y + g.oy * p + Math.cos(t / 13 + g.w) * 3 * p, X = Math.round(x), Y2 = Math.round(yy), c = p < 0.15 ? 13 : p < 0.6 ? 5 : 11; const plot = (a, b) => { if (a < 54 + dx) return; const inRow = (b >> 3) === q.cy || (b >> 3) === q.cy + 1; V.dot(a - (inRow ? s : 0), b, p > 0.8 && (g.w * 10 & 3) === 0 ? 15 : c); }; plot(X, Y2); if (p < 0.5) { plot(X + 1, Y2); plot(X, Y2 + 1); plot(X + 1, Y2 + 1); } } } });
    if (--next < 0 && t < 1360 && fliers.length < 2) { const left = r() < 0.5; fliers.push(new Rock(KINDS[r() * 4 | 0], left ? -20 : 340, 40 + r() * 130, (left ? 1 : -1) * (1.1 + r() * 0.9), (r() - 0.5) * 0.9, ROCKCOLOURS[r() * 5 | 0], r)); next = 50 + r() * 50; }
    for (let k = fliers.length - 1; k >= 0; k--) { fliers[k].move(); if (fliers[k].gone) fliers.splice(k, 1); else fliers[k].draw(V); }
  }; } };

// ================================================================ B3: written with fire
concepts.tuziras = { frames: 1560, still: 640, make() {
  const r = rng(SEEDS.tuziras), stars = new Stars(22, 14, 0.6), CY = [5, 9, 13, 17, 21], LONG = 78, END = 5 * LONG + 20, lit = ROWS.map(() => new Int16Array(40).fill(-1)), embers = [], rocks = []; let next = 30;
  const HEAT = [1, 1, 1, 7, 7, 7, 8, 8, 8, 2, 2, 9]; const COOL = [12, 11, 9, 0];
  const way = (s) => [152 + 138 * Math.cos(s), 96 + 62 * Math.sin(2 * s)]; // the wave the letters circle on
  return (V, t) => {
    stars.draw(V); V.big(8, 1, 'AZ 5 LEGJOBB', (x, y) => y ? 8 : 7);
    const line = Math.floor(t / LONG), k = t % LONG, end = t - 1470; let D = null;
    if (line < 5) { const left = line % 2 === 1, x = left ? 330 - k * 5.4 : -58 + k * 5.4, y = CY[line] * 8 - 3 + Math.sin(k / 5) * 1.5, tip = left ? x - 30 : x + 78; D = { x, y, left, tip };
      for (let c = 0; c < 40; c++) if (lit[line][c] < 0 && (left ? c * 8 + 8 > tip : c * 8 < tip)) { lit[line][c] = t; if (c > 3 && c < 36 && r() < 0.7) embers.push({ x: c * 8 + 4, y: CY[line] * 8 + 12, vx: (r() - 0.5) * 0.8, vy: 0.3 + r() * 0.8, t: 0 }); } }
    const cyc = t - END, turn = cyc < 0 ? 0 : cyc % 350, out = cyc > 0 && end < 0 && turn > 50 && turn < 330;
    for (let i = 0; i < 5; i++) tableRow(V, i, CY[i], 0, { t, noName: i === OWN && out, colour: (x, y) => { const c = x + LX, a = lit[i][c]; if (a < 0) return 0; const h = (t - a) / 3.4 | 0; if (end > i * 6) return ramp(COOL, (end - i * 6) / 30); if (h < HEAT.length) return HEAT[h]; if (i === OWN && turn >= 330 && turn < 340 && cyc > 0) return 1; const name = x >= NX - LX && x < NX - LX + 12; return i === 0 ? (name ? gold(t)(x - 3, y) : 7) : i === OWN ? (name ? 13 : 5) : name ? 15 : 12; } });
    for (let i = 0; i < 5; i++) for (let cy = CY[i]; cy < CY[i] + 2; cy++) for (let cx = 0; cx < 40; cx++) if (lit[i][cx] < 0 && cx >= LX && cx < 36) V.bits.fill(0, (cy * 40 + cx) * 8, (cy * 40 + cx) * 8 + 8);
    for (let n = embers.length - 1; n >= 0; n--) { const e = embers[n]; e.x += e.vx; e.y += e.vy; if (++e.t > 34) embers.splice(n, 1); else V.dot(e.x, e.y, ramp([1, 7, 8, 2, 9], e.t / 35), true); }
    if (D) { V.dragon(D.x, D.y, { left: D.left, open: true, flap: t / 5 }); V.sprite(D.left ? D.x - 46 : D.x + 46, D.y + 2, (D.left ? SPR.fireL : SPR.fireR)[(t >> 1) % 3], [7, 1, 8, 7, 10][(t >> 1) % 5], { hi: true, ex: true }); }
    if (out) [...ROWS[OWN][0]].forEach((ch, n) => { const hx = NX * 8 + n * 16, hy = CY[OWN] * 8, a = ease((turn - 50 - n * 5) / 45) * (1 - ease((turn - 255 - n * 5) / 45)), [wx, wy] = way(turn / 38 - n * 0.27 + 1.2); V.sprite(lerp(hx, wx, a), lerp(hy, wy, a), BIGSPR[ch], a > 0.02 && a < 0.98 ? 1 : a ? [13, 13, 7, 13][(turn >> 3) + n & 3] : 13, { hi: true }); });
    if (--next < 0 && t < 1400 && rocks.length < 3) { const s = r() < 0.5; rocks.push(new Rock(KINDS[r() * 4 | 0], s ? -20 : 340, 20 + r() * 160, (s ? 1 : -1) * (0.8 + r()), (r() - 0.5) * 1.2, ROCKCOLOURS[r() * 5 | 0], r)); next = 40 + r() * 40; }
    for (let n = rocks.length - 1; n >= 0; n--) { const a = rocks[n]; a.move(); if (a.gone) { rocks.splice(n, 1); continue; }
      if (D && Math.abs(a.y - D.y - 12) < 14 && (D.left ? a.x > D.tip - 6 && a.x < D.x : a.x < D.tip + 6 && a.x > D.x + 40)) { a.boom = a.boom || 1; } if (a.boom) { a.vx *= 0.8; a.vy *= 0.8; const f = a.boom++ >> 2; if (f > 5) { rocks.splice(n, 1); continue; } V.sprite(a.x - 12, a.y - 11, SPR.boom[f], 7); } else a.draw(V, { back: true }); }
  }; } };
