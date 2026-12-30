/* 6569 (PAL VIC-II), one call per cycle, eight pixels per call.
   Cycles are numbered 1..63 as in the usual descriptions. The cell of cycle n starts at
   sprite coordinate X = (n - 13) * 8, so cycle 16 holds the first cell of the 40 columns. The visible
   picture is 384 x 272: cycles 12..59, lines 16..287.
   Pixels are drawn as colour sources first (0-15 a colour, above that a register) and turned into
   colours a few pixels later, which gives writes to colour registers their real position. */
enum { W = 384, H = 272, TOP_LINE = 16, FIRST_CELL = 12 };
enum { C_BG0 = 16, C_BORDER = 20, C_MC0 = 21, C_MC1 = 22, C_SPR = 24 };
static u8 pixels[W * H]; static u32 rgba[W * H], rgb_of[16];
static u8 vreg[64], src_col[32];
static u16 vic_bank;
static int vic_line, vic_cyc;
static u8 vic_ba;                                /* 1 = the CPU may not read */
typedef struct { u8 g, c, m, none; } gfx_t;      /* bits, colour RAM, character */
static struct {
  u8 bad, allow_bad, idle, vborder, vclose, border, rc, vmli, xs;
  u16 vc, vcbase, vm, cb, line_reg; int raster_cmp; u8 raster_hit, irq;
  u8 chars[40], cols[40], g, gc, gm;             /* video matrix line; graphics of this cell */
  u8 spr_dma, spr_disp, spr_flop, spr_ptr[8], mc[8], mcbase[8]; u32 spr_data[8];
  u8 spr_armed, spr_run, spr_off[8], spr_pos[8], spr_len[8]; u8 hi[8][8], lo[8][8];
  gfx_t pipe[4]; u8 coll_ss, coll_sb, ba_len;
} v;
static u32 mask4[16];                            /* four bits to four byte masks, leftmost pixel in the lowest byte */
static u8 ba_spr[64], ptr_at[64], data_at[64];
static u8 *out_row, old_col[32], col_changed;    /* the colours of the cycle before */

static inline u32 load32(const u8 *p) { u32 r; __builtin_memcpy(&r, p, 4); return r; }
static inline void store32(u8 *p, u32 x) { __builtin_memcpy(p, &x, 4); }
#define REP(c) ((u32)(c) * 0x01010101u)

static const u8 char_rom[2048] = {              /* letters for programs that bring none, made by chars.js */
#include "chars.inc"
};
static u16 cpu_at(void);
static inline u8 vic_mem(u16 a) {                /* 14-bit address */
  if ((a & 0x7000) == 0x1000 && !(vic_bank & 0x4000)) return bus_vic = char_rom[a & 2047];
  return bus_vic = ram[vic_bank | a];
}
static void vic_irq(void) { irq_vic = (v.irq & vreg[0x1a] & 15) != 0; }
static inline void raster_check(void) {
  u8 hit = v.line_reg == v.raster_cmp;
  if (hit && !v.raster_hit) { v.irq |= 1; vic_irq(); }
  v.raster_hit = hit;
}
static inline void bad_check(void) {
  if (vic_line == 0x30 && vreg[0x11] & 16) v.allow_bad = 1;
  v.bad = v.allow_bad && vic_line >= 0x30 && vic_line <= 0xf7 && (vic_line & 7) == (vreg[0x11] & 7);
  if (v.bad) v.idle = 0;
}

static void g_access(void) {
  u8 d11 = vreg[0x11]; u16 a;
  if (v.idle) { v.g = vic_mem(d11 & 64 ? 0x39ff : 0x3fff); v.gm = 0; v.gc = 0; return; }
  u8 c = v.chars[v.vmli];
  a = d11 & 32 ? (v.cb & 0x2000) | v.vc << 3 | v.rc : v.cb | c << 3 | v.rc;
  if (d11 & 64) a &= 0x39ff;
  v.g = vic_mem(a); v.gm = c; v.gc = v.cols[v.vmli];
  v.vc = (v.vc + 1) & 1023; v.vmli++;
}
/* eight pixels of graphics as colour sources, their foreground mask, and what an empty shifter shows after them */
static void decode(const gfx_t *d, u8 mode, u32 *cb, u32 *fb, u32 *empty) {
  u8 g = d->g, c = d->c, m = d->m;
  u32 c0, c1, c2, c3;
  switch (mode) {
    case 0: case 1: c0 = C_BG0; c1 = C_BG0 + 1; c2 = C_BG0 + 2; c3 = c; if (mode && !(c & 8)) mode = 0; else c3 = mode ? c & 7 : c; break;
    case 2: c0 = m & 15; c3 = m >> 4; c1 = c2 = 0; break;
    case 3: c0 = C_BG0; c1 = m >> 4; c2 = m & 15; c3 = c; break;
    case 4: c0 = C_BG0 + (m >> 6); c3 = c; c1 = c2 = 0; break;
    default: c0 = c1 = c2 = c3 = 0; if (mode == 5 && !(c & 8)) mode = 0; }
  *empty = REP(c0);
  if (mode & 1) {
    u8 h = g & 0xaa, l = g & 0x55; h |= h >> 1; l |= l << 1;
    for (int i = 0; i < 2; i++) {
      u32 mh = mask4[i ? h & 15 : h >> 4], ml = mask4[i ? l & 15 : l >> 4];
      cb[i] = (~mh & ((~ml & REP(c0)) | (ml & REP(c1)))) | (mh & ((~ml & REP(c2)) | (ml & REP(c3)))); fb[i] = mh; }
  } else {
    u32 a = mask4[g >> 4], b = mask4[g & 15];
    cb[0] = (~a & REP(c0)) | (a & REP(c3)); cb[1] = (~b & REP(c0)) | (b & REP(c3)); fb[0] = a; fb[1] = b; }
}
/* A change of the mode bits in the middle of a line, pixel by pixel: colours change at pixel 4 (bits of $d011
   that are switched off: at 6), the pairing of bits at pixel 6, where the first new pair is only half there. */
static void decode_change(u8 old, u8 mode, int xs, int last_xs, u32 *cell, u32 *fg) {
  int pair = 0;
  for (int i = 0; i < 8; i++) {
    const gfx_t *d = &v.pipe[i < xs ? 3 : 2]; int at = i < xs ? 8 - last_xs + i : i - xs;
    u8 m = i < 4 ? old : i < 6 ? ((old | mode) & 6) | (mode & 1) : mode, e = i < 6 ? old : mode;
    u8 text = !(m & 2), multi = e & 1 && (!text || d->c & 8), val = 0;
    if (at < 8) { val = d->g >> (7 - at) << 1 & 2; if (multi) { val = d->g >> (6 - (at & ~1)) & 3; if (i >= 6 && !(old & 1)) val = i == 6 ? pair = val & 2 : pair; } }
    if (!(m & 1 && (!text || d->c & 8))) val = val & 2 ? 3 : 0;
    u8 c = 0;
    switch (m) { case 0: c = val ? d->c : C_BG0; break; case 1: c = val == 3 ? (d->c & 8 ? d->c & 7 : d->c) : C_BG0 + val; break;
      case 2: c = val ? d->m >> 4 : d->m & 15; break; case 3: c = val == 0 ? C_BG0 : val == 1 ? d->m >> 4 : val == 2 ? d->m & 15 : d->c; break;
      case 4: c = val ? d->c : C_BG0 + (d->m >> 6); break; }
    ((u8 *)cell)[i] = c; ((u8 *)fg)[i] = val & 2 ? 255 : 0; }
}
/* At cycle t the cell of cycle t - 2 leaves the chip. Its shifter was loaded a cycle ago, with the scroll
   value of that time. */
static inline void draw_graphics(u32 *cell, u32 *fg) {
  static u8 xs, last_xs, mode_was;
  u8 mode = (vreg[0x11] >> 4 & 6) | (vreg[0x16] >> 4 & 1); u32 e;
  if (mode == mode_was && !xs && mode < 2 && !v.pipe[2].g) { cell[0] = cell[1] = REP(C_BG0); fg[0] = fg[1] = 0; }   /* the most common case */
  else if (mode != mode_was) decode_change(mode_was, mode, xs, last_xs, cell, fg);
  else if (!xs) decode(&v.pipe[2], mode, cell, fg, &e);
  else {                                         /* the rest of the cell before, then the new one */
    u32 b[2], f[2], ob[4], of[4]; decode(&v.pipe[2], mode, b, f, &e); decode(&v.pipe[3], mode, ob, of, &e); ob[2] = ob[3] = e; of[2] = of[3] = 0;
    u8 *o = (u8 *)ob + 8 - last_xs, *g = (u8 *)of + 8 - last_xs, *to = (u8 *)cell, *tf = (u8 *)fg;
    for (int i = 0; i < 8; i++) { to[i] = i < xs ? o[i] : ((u8 *)b)[i - xs]; tf[i] = i < xs ? g[i] : ((u8 *)f)[i - xs]; } }
  mode_was = mode; last_xs = xs; xs = vreg[0x16] & 7;
}
static void sprite_start(int i, int off) {       /* spread the 24 bits over up to 48 pixels, two bit planes */
  u32 d = v.spr_data[i], h, l; int wide = vreg[0x1d] >> i & 1, n = wide ? 6 : 3;
  if (vreg[0x1c] >> i & 1) { h = d & 0xaaaaaa; l = d & 0x555555; h |= h >> 1; l |= l << 1; } else { h = d; l = 0; }
  v.hi[i][0] = v.lo[i][0] = 0;
  for (int k = 0; k < n; k++) {
    if (wide) { static const u8 x2[16] = {0, 3, 12, 15, 48, 51, 60, 63, 192, 195, 204, 207, 240, 243, 252, 255};
      v.hi[i][k + 1] = x2[h >> (20 - 4 * k) & 15]; v.lo[i][k + 1] = x2[l >> (20 - 4 * k) & 15]; }
    else { v.hi[i][k + 1] = h >> (16 - 8 * k); v.lo[i][k + 1] = l >> (16 - 8 * k); } }
  v.hi[i][n + 1] = v.lo[i][n + 1] = 0;
  v.spr_off[i] = off; v.spr_pos[i] = 0; v.spr_len[i] = n + (off != 0);
  v.spr_armed &= ~(1 << i); v.spr_run |= 1 << i;
}
static inline void draw_sprites(int cell_x, u32 *gfx, const u32 *fg) {
  if (v.spr_armed) for (int i = 0; i < 8; i++) if (v.spr_armed >> i & 1) {
    int x = vreg[i * 2] | (vreg[0x10] >> i & 1) << 8;
    if ((x & ~7) == cell_x) sprite_start(i, x & 7); }
  if (!v.spr_run) return;
  u32 col[2] = {0, 0}, any[2] = {0, 0}, behind[2] = {0, 0}, m[8][2]; u8 run = v.spr_run, clash = 0;
  for (int i = 7; i >= 0; i--) if (run >> i & 1) {
    int p = v.spr_pos[i], o = v.spr_off[i];
    u8 h = (v.hi[i][p] << 8 | v.hi[i][p + 1]) >> o, l = (v.lo[i][p] << 8 | v.lo[i][p + 1]) >> o;
    if (++v.spr_pos[i] >= v.spr_len[i]) v.spr_run &= ~(1 << i);
    int multi = vreg[0x1c] >> i & 1; u32 pr = vreg[0x1b] >> i & 1 ? ~0u : 0;
    for (int k = 0; k < 2; k++) {
      u32 mh = mask4[k ? h & 15 : h >> 4], ml = mask4[k ? l & 15 : l >> 4], on = mh | ml;
      u32 c = multi ? (mh & ~ml & REP(C_SPR + i)) | (~mh & ml & REP(C_MC0)) | (mh & ml & REP(C_MC1)) : mh & REP(C_SPR + i);
      if (on & any[k]) clash = 1;
      if (on & fg[k]) { if (!v.coll_sb) { v.irq |= 2; vic_irq(); } v.coll_sb |= 1 << i; }
      any[k] |= on; m[i][k] = on; col[k] = (col[k] & ~on) | c; behind[k] = (behind[k] & ~on) | (pr & on); } }
  if (clash) { u8 hit = 0;
    for (int i = 0; i < 8; i++) if (run >> i & 1) for (int j = 0; j < i; j++) if (run >> j & 1)
      if ((m[i][0] & m[j][0]) | (m[i][1] & m[j][1])) hit |= 1 << i | 1 << j;
    if (hit && !v.coll_ss) { v.irq |= 4; vic_irq(); }
    v.coll_ss |= hit; }
  for (int k = 0; k < 2; k++) { u32 use = any[k] & ~(behind[k] & fg[k]); gfx[k] = (gfx[k] & ~use) | (col[k] & use); }
}
static inline void border_unit(int cyc, u32 *cell) {
  int wide = vreg[0x16] & 8, rows25 = vreg[0x11] & 8;
  if (vic_line == (rows25 ? 51 : 55)) { if (vreg[0x11] & 16) v.vborder = v.vclose = 0; }
  if (vic_line == (rows25 ? 251 : 247)) v.vclose = 1;
  if (cyc == 1) v.vborder = v.vclose;
  u8 before = v.border;
  if (cyc == (wide ? 17 : 18)) { v.vborder |= v.vclose; if (!v.vborder) v.border = 0; }
  else if (cyc == (wide ? 57 : 56)) v.border = 1;
  if (before) { cell[0] = REP(C_BORDER); cell[1] = (cell[1] & 0xff000000u) | (C_BORDER * 0x010101u); }
  if (wide ? before : v.border) cell[1] = (cell[1] & 0xffffff) | (u32)C_BORDER << 24;   /* 38 columns: one pixel earlier */
}
#ifdef CORE_TEST                                 /* for test/ends.py: the picture without its sprites, colours and where they come from (C_...) */
static u8 bare[W * H], bare_from[W * H];
#endif
static inline void render(int cyc) {
  int n = cyc > 2 ? cyc - 2 : cyc + 61, x = (n - 13) * 8; if (x < 0) x += 504;
  u32 cell[2], fg[2]; draw_graphics(cell, fg);
  if (v.vborder) { cell[0] = cell[1] = REP(C_BG0); fg[0] = fg[1] = 0; }
#ifdef CORE_TEST
  u32 plain[2] = {cell[0], cell[1]};
#endif
  if (v.spr_armed | v.spr_run) draw_sprites(x, cell, fg);
#ifdef CORE_TEST
  { u8 b = v.border; border_unit(cyc, plain); v.border = b;
    if (out_row && n >= FIRST_CELL && n < FIRST_CELL + W / 8) { int o = (int)(out_row - pixels) + (n - FIRST_CELL) * 8; const u8 *s = (const u8 *)plain;
      for (int i = 0; i < 8; i++) { bare_from[o + i] = s[i]; bare[o + i] = i ? src_col[s[i]] : old_col[s[0]]; } } }
#endif
  border_unit(cyc, cell);
  if (out_row && n >= FIRST_CELL && n < FIRST_CELL + W / 8) {   /* colour registers: from the second pixel on */
    u8 *to = out_row + (n - FIRST_CELL) * 8; const u8 *s = (const u8 *)cell;
    to[0] = old_col[s[0]]; for (int i = 1; i < 8; i++) to[i] = src_col[s[i]]; }
  if (col_changed) { col_changed = 0; memcpy(old_col, src_col, 32); }
}
static void frame_to_rgba(void) { for (int i = 0; i < W * H; i++) rgba[i] = rgb_of[pixels[i]]; }

HOT void vic_tick(void) {
  int n = vic_cyc + 1;
  if (n == 64) {
    n = 1;
    if (++vic_line == 312) { vic_line = 0; v.allow_bad = 0; v.vcbase = 0; }
    if (vic_line) v.line_reg = vic_line;
    if (vic_line == 288) frame_to_rgba();
    out_row = vic_line >= TOP_LINE && vic_line < TOP_LINE + H ? pixels + (vic_line - TOP_LINE) * W : 0; }
  vic_cyc = n;
  if (n == 2) v.line_reg = vic_line;
  if (n <= 2) raster_check();
  bad_check();
  v.pipe[3] = v.pipe[2]; v.pipe[2] = v.pipe[1]; v.pipe[1] = v.pipe[0];
  if (n >= 16 && n <= 55) { g_access(); v.pipe[0] = (gfx_t){ v.g, v.gc, v.gm, 0 }; } else v.pipe[0] = (gfx_t){ 0, v.gc, v.gm, 0 };
  switch (n) {
    case 14: v.vc = v.vcbase; v.vmli = 0; if (v.bad) v.rc = 0; break;
    case 58:
      if (v.rc == 7) { v.vcbase = v.vc; if (!v.bad) v.idle = 1; }
      if (!v.idle) v.rc = (v.rc + 1) & 7;
      for (int i = 0; i < 8; i++) { u8 b = 1 << i;
        if (v.spr_dma & b) { v.mc[i] = v.mcbase[i]; if (vreg[0x15] & b && vreg[i * 2 + 1] == (vic_line & 255)) v.spr_disp |= b; }
        else v.spr_disp &= ~b; }
      break; }
  if (n == 16 && v.spr_dma) for (int i = 0; i < 8; i++) if (v.spr_dma & v.spr_flop & 1 << i) {
    v.mcbase[i] = v.mc[i]; if (v.mcbase[i] == 63) v.spr_dma &= ~(1 << i); }
  if (n == 55 || n == 56) {
    if (n == 55) v.spr_flop ^= vreg[0x17];
    u8 want = vreg[0x15] & ~v.spr_dma;
    if (want) for (int i = 0; i < 8; i++) if (want >> i & 1 && vreg[i * 2 + 1] == (vic_line & 255)) {
      v.spr_dma |= 1 << i; v.mcbase[i] = 0; if (vreg[0x17] >> i & 1) v.spr_flop &= ~(1 << i); else v.spr_flop |= 1 << i; } }
  if (v.spr_dma | v.spr_disp) {
    int i = ptr_at[n];
    if (i < 8) v.spr_ptr[i] = vic_mem(v.vm | 0x3f8 | i);
    if ((i = data_at[n]) < 8) { u8 b = 1 << i;
      if (v.spr_dma & b) { u16 a = v.spr_ptr[i] << 6; u8 m = v.mc[i];
        v.spr_data[i] = vic_mem(a | m) << 16 | vic_mem(a | ((m + 1) & 63)) << 8 | vic_mem(a | ((m + 2) & 63)); v.mc[i] = (m + 3) & 63;
        if (v.spr_disp & b) { v.spr_armed |= b; v.spr_run &= ~b; } }
      else v.spr_armed &= ~b; } }
  if (out_row || v.spr_armed | v.spr_run) render(n);
  else border_unit(n, (u32[2]){ 0, 0 });
  /* the bus: BA goes low three cycles before the first stolen one */
  u8 ba = (v.spr_dma & ba_spr[n]) != 0 || (v.bad && n >= 12 && n <= 54);
  v.ba_len = ba ? v.ba_len + (v.ba_len < 9) : 0;
  vic_ba = ba;
  if (v.bad && n >= 15 && n <= 54) {             /* c-access, second half of the cycle */
    int k = v.vmli;
    if (v.ba_len > 3) { v.chars[k] = vic_mem(v.vm | v.vc); v.cols[k] = colram[v.vc]; }
    else { v.chars[k] = 255; v.cols[k] = ram[cpu_at()] & 15; } }
}

static u8 vic_read(int r) {
  switch (r) {
    case 0x11: return (vreg[0x11] & 127) | (v.line_reg >> 1 & 128);
    case 0x12: return v.line_reg;
    case 0x13: case 0x14: return 0;
    case 0x16: return vreg[r] | 0xc0;
    case 0x18: return vreg[r] | 1;
    case 0x19: return v.irq | 0x70 | (irq_vic ? 128 : 0);
    case 0x1a: return vreg[r] | 0xf0;
    case 0x1e: { u8 c = v.coll_ss; v.coll_ss = 0; return c; }
    case 0x1f: { u8 c = v.coll_sb; v.coll_sb = 0; return c; }
    default: return r > 0x2e ? 255 : r >= 0x20 ? vreg[r] | 0xf0 : vreg[r]; }
}
static void vic_write(int r, u8 x) {
  if (r > 0x2e || r == 0x1e || r == 0x1f) return;
  if (r == 0x19) { v.irq &= ~x; vic_irq(); return; }
  vreg[r] = x; if (r >= 0x20) col_changed = 1;
  switch (r) {
    case 0x11: case 0x12: v.raster_cmp = vreg[0x12] | (vreg[0x11] & 128) << 1; raster_check(); break;
    case 0x17: v.spr_flop |= ~x; break;
    case 0x18: v.vm = (x & 0xf0) << 6; v.cb = (x & 14) << 10; break;
    case 0x1a: vic_irq(); break;
    default:
      if (r >= 0x21 && r <= 0x24) src_col[C_BG0 + r - 0x21] = x & 15;
      else if (r == 0x20) src_col[C_BORDER] = x & 15;
      else if (r == 0x25 || r == 0x26) src_col[C_MC0 + r - 0x25] = x & 15;
      else if (r >= 0x27) src_col[C_SPR + r - 0x27] = x & 15; }
}
static void vic_reset(void) {
  memset(&v, 0, sizeof v); memset(vreg, 0, sizeof vreg); memset(pixels, 0, sizeof pixels);
  v.idle = v.vborder = v.vclose = v.border = 1; v.spr_flop = 255;
  vic_line = 311; vic_cyc = 63; vic_ba = 0; vic_bank = 0; out_row = 0;
  for (int i = 0; i < 32; i++) src_col[i] = i & 15;
  for (int i = 16; i < 32; i++) src_col[i] = 0;
  for (int i = 0; i < 16; i++) mask4[i] = (i & 8 ? 0xffu : 0) | (i & 4 ? 0xff00u : 0) | (i & 2 ? 0xff0000u : 0) | (i & 1 ? 0xff000000u : 0);
  for (int n = 0; n < 64; n++) { ba_spr[n] = 0; ptr_at[n] = data_at[n] = 8; }
  for (int i = 0; i < 8; i++) {
    for (int k = -3; k < 2; k++) ba_spr[(58 + 2 * i + k - 1) % 63 + 1] |= 1 << i;
    ptr_at[(57 + 2 * i) % 63 + 1] = i; data_at[(58 + 2 * i) % 63 + 1] = i; }
}
