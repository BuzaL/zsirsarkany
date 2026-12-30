/* A stand-in for the KERNAL: no ROM code, only an interrupt path of our own and host versions
   of the calls a small loader needs. A JAM opcode at the entry point calls kernal_trap(). */
static int image_size, is_disk, side_at;         /* a disk may have two sides, one image behind the other */
enum { SIDE = 174848 };
enum { CURSOR_ROW = 0xd6, CURSOR_COL = 0xd3, LINE_PTR = 0xd1, COLOUR = 0x286, REVERSE = 0xc7, KEYS_N = 0xc6, KEY_BUF = 0x277 };

static u8 kernal_rom(u16 a) {
  static const u8 irq[] = { 0x48, 0x8a, 0x48, 0x98, 0x48, 0xba, 0xbd, 4, 1, 0x29, 0x10, 0xf0, 3, 0x6c, 0x16, 3, 0x6c, 0x14, 3 };
  static const u8 tail[] = { 0xad, 0x0d, 0xdc, 0x68, 0xa8, 0x68, 0xaa, 0x68, 0x40 };   /* LDA $DC0D, registers back, RTI */
  static const u8 vec[] = { 0x43, 0xfe, 0xe2, 0xfc, 0x48, 0xff };
  if (a >= 0xfffa) return vec[a - 0xfffa];
  if (a >= 0xff48 && a < 0xff48 + sizeof irq) return irq[a - 0xff48];
  if (a >= 0xff81 && a < 0xfff6) return (a - 0xff81) % 3 ? 0x60 : 0x02;
  if (a >= 0xea7e && a < 0xea7e + sizeof tail) return tail[a - 0xea7e];
  switch (a) {
    case 0xea31: return 0x02;                    /* clock and keyboard, then on to $ea7e */
    case 0xea32: return 0x4c; case 0xea33: return 0x7e; case 0xea34: return 0xea;
    case 0xfe43: return 0x6c; case 0xfe44: return 0x18; case 0xfe45: return 3; case 0xfe47: return 0x40;
    case 0xfce2: case 0xe5a0: return 0x02;       /* cold start; end of the program */
    case 0xe544: return 0x02;                    /* clear the screen */
    default: return 0x60; }
}

/* ---- screen ---- */
static void line_ptr(void) { u16 a = (ram[0x288] << 8) + ram[CURSOR_ROW] * 40; ram[LINE_PTR] = a; ram[LINE_PTR + 1] = a >> 8; }
static void put(int row, int col, u8 code, u8 colour) { int o = row * 40 + col; ram[((ram[0x288] << 8) + o) & 65535] = code; colram[o] = colour & 15; }
static void clear_screen(void) {
  for (int r = 0; r < 25; r++) for (int c = 0; c < 40; c++) put(r, c, 32, ram[COLOUR]);
  ram[CURSOR_ROW] = ram[CURSOR_COL] = 0; line_ptr();
}
static void new_line(void) {
  ram[CURSOR_COL] = 0; ram[REVERSE] = 0;
  if (++ram[CURSOR_ROW] > 24) { ram[CURSOR_ROW] = 24; u16 s = ram[0x288] << 8;
    for (int i = 0; i < 960; i++) { ram[(s + i) & 65535] = ram[(s + i + 40) & 65535]; colram[i] = colram[i + 40]; }
    for (int c = 0; c < 40; c++) put(24, c, 32, ram[COLOUR]); }
  line_ptr();
}
static void chrout(u8 c) {
  static const u8 colours[16] = { 144, 5, 28, 159, 156, 30, 31, 158, 129, 149, 150, 151, 152, 153, 154, 155 };
  int n = ram[CURSOR_ROW] * 40 + ram[CURSOR_COL];
  for (int i = 0; i < 16; i++) if (colours[i] == c) { ram[COLOUR] = i; return; }
  switch (c) {
    case 13: case 141: new_line(); return;
    case 147: clear_screen(); return;
    case 19: ram[CURSOR_ROW] = ram[CURSOR_COL] = 0; line_ptr(); return;
    case 18: ram[REVERSE] = 1; return; case 146: ram[REVERSE] = 0; return;
    case 14: vic_write(0x18, vreg[0x18] | 2); return; case 142: vic_write(0x18, vreg[0x18] & ~2); return;
    case 17: if (ram[CURSOR_ROW] < 24) ram[CURSOR_ROW]++; line_ptr(); return;
    case 145: if (ram[CURSOR_ROW]) ram[CURSOR_ROW]--; line_ptr(); return;
    case 29: if (n < 999) n++; break;
    case 157: if (n) n--; break;
    case 20: if (n) { n--; put(n / 40, n % 40, 32, ram[COLOUR]); } break;
    default: {
      if ((c & 127) < 32) return;
      u8 s = c >= 192 ? c - 128 : c;             /* PETSCII to screen code */
      s = s < 64 ? s : s < 96 ? s - 64 : s < 128 ? s - 32 : s - 64;
      if (c == 255) s = 94;
      put(n / 40, n % 40, s | (ram[REVERSE] ? 128 : 0), ram[COLOUR]);
      if (++ram[CURSOR_COL] > 39) { u8 r = ram[REVERSE]; new_line(); ram[REVERSE] = r; } return; } }
  ram[CURSOR_ROW] = n / 40; ram[CURSOR_COL] = n % 40; line_ptr();
}

/* ---- keyboard ---- */
static void scan_keys(void) {
  static const u8 plain[65] = "\x14\x0d\x1d\x88\x85\x86\x87\x11" "3WA4ZSE\1" "5RD6CFTX" "7YG8BHUV" "9IJ0MKON" "+PL-.:@,"
    "\x5c*;\x13\1=^/" "1\x5f\1" "2 \1Q\3";
  static const u8 shifted[65] = "\x94\x8d\x9d\x8c\x89\x8a\x8b\x91" "#\xd7\xc1$\xda\xd3\xc5\1" "%\xd2\xc4&\xc3\xc6\xd4\xd8" "'\xd9\xc7(\xc2\xc8\xd5\xd6"
    ")\xc9\xca" "0\xcd\xcb\xcf\xce" "\xdb\xd0\xcc\xdd>[\xba<" "\xa9\xc0]\x93\1=\xde?" "!\x5f\1\"\xa0\1\xd1\x83";
  u8 code = 64, shift = (keys[1] >> 7 & 1) | (keys[6] >> 4 & 1);
  for (int a = 0; a < 8; a++) for (int b = 0; b < 8; b++)
    if (keys[a] >> b & 1 && plain[a * 8 + b] != 1) code = a * 8 + b;
  ram[0x28d] = shift | (keys[7] >> 5 & 1) << 1 | (keys[7] >> 2 & 1) << 2;
  if (code != ram[0xcb] && code < 64 && ram[KEYS_N] < 10) ram[KEY_BUF + ram[KEYS_N]++] = shift ? shifted[code] : plain[code];
  ram[0xcb] = ram[0xc5] = code;
}

/* ---- disk ---- */
static int sector_at(int t, int s) {
  static const u8 per[] = { 21, 19, 18, 17 }; int o = 0;
  if (t < 1 || t > 40) return -1;
  for (int k = 1; k < t; k++) o += per[k < 18 ? 0 : k < 25 ? 1 : k < 31 ? 2 : 3];
  if (s >= per[t < 18 ? 0 : t < 25 ? 1 : t < 31 ? 2 : 3]) return -1;
  o = (o + s) * 256; return o + 256 <= (image_size == 2 * SIDE ? SIDE : image_size) ? side_at + o : -1;
}
static int find_on_side(const u8 *name, int len) {  /* sector offset of its first block, or -1; "NAME,S": a SEQ file */
  int o = sector_at(18, 1), type = 2;
  for (int i = 0; i + 1 < len; i++) if (name[i] == ',') { type = name[i + 1] == 'S' ? 1 : name[i + 1] == 'U' ? 3 : 2; len = i; }
  for (int guard = 0; o >= 0 && guard < 40; guard++) {
    for (int e = 0; e < 8; e++) { const u8 *d = image + o + e * 32;
      if ((d[2] & 7) != type || !(d[2] & 128)) continue;                    /* closed files only */
      int i = 0, ok = 1;
      for (; i < len && ok; i++) { if (name[i] == '*') { i = 16; break; } if (i >= 16 || (name[i] != '?' && name[i] != d[5 + i])) ok = 0; }
      if (ok && (i >= 16 || d[5 + i] == 0xa0)) return sector_at(d[3], d[4]); }
    if (!image[o]) break;
    o = sector_at(image[o], image[o + 1]); }
  return -1;
}
static int find_file(const u8 *name, int len) {  /* nobody has to turn this disk */
  side_at = 0; int o = find_on_side(name, len); if (o < 0 && image_size == 2 * SIDE) { side_at = SIDE; o = find_on_side(name, len); } return o;
}
static void store(u16 a, u8 x) { if ((a & 0xf000) == 0xd000 && io_on) io_write(a, x); else ram[a] = x; }
/* loads a file (or the plain .prg image) and returns the address after it, 0 = failed */
static int load_file(int o, int to, u16 *start) {
  int n = 0, a = 0;
  if (!is_disk) { a = to >= 0 ? to : image[0] | image[1] << 8; *start = a;
    for (n = 2; n < image_size; n++) store(a++, image[n]); return a; }
  for (int guard = 0; o >= 0 && guard < 900; guard++) {
    int more = image[o], end = more ? 256 : image[o + 1] + 1;
    for (int i = 2; i < end; i++, n++) {
      if (n == 0) a = image[o + i]; else if (n == 1) { a |= image[o + i] << 8; if (to >= 0) a = to; *start = a; }
      else store(a++, image[o + i]); }
    if (!more) return n > 2 ? a : 0;
    o = sector_at(more, image[o + 1]); }
  return 0;
}
/* SAVE keeps one file beside the disk image: the page puts it into the browser's memory and back (player.js). Its name without the type (",S") */
#define KEPT 512
static u8 kept[KEPT], kept_name[16]; static int kept_size, kept_len, kept_count;
static void do_save(void) {
  int len = ram[0xb7], at = ram[0xbb] | ram[0xbc] << 8, k = 0, from = ram[A] | ram[(u8)(A + 1)] << 8, end = X | Y << 8, n = 2;
  fC = 1; ram[0x90] = 0; if (ram[0xba] < 8 || !len) { A = ram[0xba] < 8 ? 9 : 8; return; }
  if (end - from <= 0 || end - from > KEPT - 2) { A = 7; return; }
  for (int i = 0; i < len && k < 16; i++) { u8 c = bus_read(at + i); if (c == ',') break; kept_name[k++] = c; if (c == ':') k = 0; }
  kept_len = k; kept[0] = from; kept[1] = from >> 8; while (from < end) kept[n++] = bus_read(from++);
  kept_size = n; kept_count++; A = 0; fC = 0;
}
static void do_load(void) {
  u8 name[24]; int len = ram[0xb7], at = ram[0xbb] | ram[0xbc] << 8, k = 0; u16 start;
  for (int i = 0; i < len && k < 20; i++) { name[k++] = bus_read(at + i); if (name[k - 1] == ':') k = 0; }
  fC = 1; ram[0x90] = 0;
  if (A) { ram[0x90] = 0x10; A = 28; return; }                              /* VERIFY: not here */
  if (!k) { A = 8; return; }
  if (kept_size && (k == kept_len || k > kept_len && name[kept_len] == ',') && !memcmp(name, kept_name, kept_len)) {          /* saved before: that one */
    int to = ram[0xb9] ? kept[0] | kept[1] << 8 : X | Y << 8, i = 2; while (i < kept_size) store(to++, kept[i++]);
    ram[0x90] = 0x40; ram[0xae] = X = to; ram[0xaf] = Y = to >> 8; A = 0; fC = 0; return; }
  int o = is_disk ? find_file(name, k) : -1; if (o < 0) { A = 4; return; }   /* file not found */
  int end = load_file(o, ram[0xb9] ? -1 : X | Y << 8, &start);
  if (!end) { A = 4; return; }
  ram[0x90] = 0x40; ram[0xae] = X = end; ram[0xaf] = Y = end >> 8; ram[0xc3] = start; ram[0xc4] = start >> 8; A = 0; fC = 0;
}

static void vectors(void) { ram[0x314] = 0x31; ram[0x315] = 0xea; ram[0x316] = 0xa0; ram[0x317] = 0xe5; ram[0x318] = 0x47; ram[0x319] = 0xfe; }
static void cia_defaults(void) {                 /* 60 interrupts a second from timer A of CIA 1 */
  cia_write(1, 13, 0x7f); cia_write(1, 0, 7); cia_write(1, 2, 0x3f); cia_write(0, 0, 0x7f); cia_write(0, 2, 0xff); cia_write(0, 3, 0);
  cia_write(0, 4, 0x25); cia_write(0, 5, 0x40); cia_write(0, 13, 0x7f); cia_write(0, 13, 0x81); cia_write(0, 14, 0x11);
}
static void vic_defaults(void) {
  static const u8 d[] = { 0x1b, 0, 0, 0, 0, 8, 0, 0x14, 0xff, 0, 0, 0, 0, 0, 0, 14, 6, 1, 2, 3, 4, 0, 1, 2, 3, 4, 5, 6, 7 };
  for (int i = 0; i < 17; i++) vic_write(i, 0);
  for (unsigned i = 0; i < sizeof d; i++) if (i != 13 && i != 14) vic_write(0x11 + i, d[i]);
  vic_write(0x12, 55); vic_write(0x11, 0x9b);
}
static int kernal_trap(u16 a) {
  switch (a) {
    case 0xea31: scan_keys(); /* fall through */
    case 0xffea: if (!++ram[0xa2] && !++ram[0xa1]) ram[0xa0]++; return 1;
    case 0xff9f: scan_keys(); return 1;
    case 0xffba: ram[0xb8] = A; ram[0xba] = X; ram[0xb9] = Y; return 1;     /* SETLFS */
    case 0xffbd: ram[0xb7] = A; ram[0xbb] = X; ram[0xbc] = Y; return 1;     /* SETNAM */
    case 0xffd5: do_load(); return 1;
    case 0xffd8: do_save(); return 1;
    case 0xffc0: fC = 0; return 1;               /* OPEN, only used to delete the old file */
    case 0xffb1: case 0xffb4: ram[0x90] |= 0x80; fC = 1; return 1;          /* LISTEN, TALK: no drive processor here, */
    case 0xffa5: ram[0x90] |= 0x42; A = 0; NZ(0); fC = 0; return 1;         /* "device not present"; ACPTR: nothing comes */
    case 0xffd2: chrout(A); fC = 0; return 1;
    case 0xffe4: case 0xffcf:                    /* GETIN; CHRIN does not wait either */
      A = 0; if (ram[KEYS_N]) { A = ram[KEY_BUF]; for (int i = 0; i < 9; i++) ram[KEY_BUF + i] = ram[KEY_BUF + 1 + i]; ram[KEYS_N]--; }
      NZ(A); fC = 0; return 1;
    case 0xffe1: { u8 k = !(keys[7] >> 7 & 1); fZ = k; return 1; }          /* STOP */
    case 0xffb7: A = ram[0x90]; NZ(A); return 1;
    case 0xfff0: if (fC) { X = ram[CURSOR_ROW]; Y = ram[CURSOR_COL]; } else { ram[CURSOR_ROW] = X; ram[CURSOR_COL] = Y; line_ptr(); } return 1;
    case 0xffde: A = ram[0xa2]; X = ram[0xa1]; Y = ram[0xa0]; return 1;
    case 0xffdb: ram[0xa2] = A; ram[0xa1] = X; ram[0xa0] = Y; return 1;
    case 0xe544: clear_screen(); return 1;
    case 0xff81: vic_defaults(); clear_screen(); return 1;
    case 0xff84: cia_defaults(); return 1;
    case 0xff8a: vectors(); return 1;
    case 0xfce2: want_reset = 1; return 0;       /* the page starts the machine again */
    case 0xe5a0: pc = a; tick(); return 1;       /* the program is over: wait here, interrupts go on */
    default: return a >= 0xff81; }               /* other calls do nothing */
}

/* ---- power on ---- */
static int machine_boot(int size) {
  image_size = size; is_disk = size >= 174848;
  if (size < 16 || size > (int)sizeof image) return 1;
  clk = 0; irq_d1 = irq_d2 = irq_vic = irq_cia = 0; nmi_line = nmi_edge = nmi_d1 = nmi_d2 = 0;
  for (int i = 0; i < 65536; i++) ram[i] = (i + 2) & 4 ? 0 : 255;   /* as VICE does */
  memset(ram, 0, 0x400); memset(colram, 0, sizeof colram);
  port_dir = 0x2f; port_val = 0x37; port_update();
  jammed = want_reset = keep_i = branch_quick = 0;
  cia_reset(); vic_reset(); sid_reset(); vectors(); cia_defaults();
  ram[0x286] = 14; ram[0x288] = 4; ram[0xba] = 8; ram[0xcb] = ram[0xc5] = 64; vic_defaults(); clear_screen();
  ram[0x2b] = 1; ram[0x2c] = 8;
  int o = 0; u16 start = 0;
  if (is_disk && (o = find_file((const u8 *)"*", 1)) < 0) return 2;
  int end = load_file(o, -1, &start); if (!end) return 3;
  ram[0x2d] = ram[0xae] = end; ram[0x2e] = ram[0xaf] = end >> 8;
  int entry = start;                             /* the number after SYS in the BASIC line, else the load address */
  if (start == 0x801) for (int a = 0x805; a < 0x850; a++) if (ram[a] == 0x9e) {
    entry = 0; for (a++; ram[a] == ' ' || ram[a] == '('; a++);
    for (; ram[a] >= '0' && ram[a] <= '9'; a++) entry = entry * 10 + ram[a] - '0';
    break; }
  if (start == 0x801 && entry == 0x801) return 4;
  A = X = Y = fN = fV = fD = fI = fC = 0; fZ = 1; SP = 0xf6; pc = entry;
  ram[0x1f7] = 0x9f; ram[0x1f8] = 0xe5;          /* RTS ends in the waiting loop */
  return 0;
}
