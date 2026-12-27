/* 6510 with its port, all 256 opcodes, one bus access per cycle. */
static u8 A, X, Y, SP, fN, fV, fD, fI, fZ, fC;   /* fN: bit 7 counts; fZ: zero means Z set */
static u16 pc;
static u8 jammed, want_reset, keep_i, branch_quick;

static u16 cpu_at(void) { return pc; }
static inline void tick(void) {
  clk++;
  vic_tick();
  if (clk >= cia_next) cia_event();
  irq_d1 = irq_vic | irq_cia; nmi_d1 = nmi_edge;
}
/* the interrupt lines as the CPU has sampled them; a wait counts as one cycle, however long */
static inline void next_cycle(void) { irq_d2 = irq_d1; nmi_d2 = nmi_d1; }

static void port_update(void) {
  u8 v = port_val | ~port_dir;                   /* inputs are pulled up */
  u8 lo = v & 1, hi = v >> 1 & 1, ch = v >> 2 & 1;
  io_on = ch && (lo || hi);
  chars_on = !ch && (lo || hi);
  basic_on = lo && hi; kernal_on = hi;
}
static u8 port_read(void) { return (port_val & port_dir) | (~port_dir & 0x17); }

HOT u8 io_read(u16 a) {
  switch (a >> 8 & 15) {
    case 0: case 1: case 2: case 3: return vic_read(a & 63);
    case 4: case 5: case 6: case 7: return sid_read(a & 31);
    case 8: case 9: case 10: case 11: return colram[a & 1023] | (bus_vic & 0xf0);
    case 12: return cia_read(0, a & 15);
    case 13: return cia_read(1, a & 15);
    default: return bus_vic; }
}
HOT void io_write(u16 a, u8 v) {
  switch (a >> 8 & 15) {
    case 0: case 1: case 2: case 3: vic_write(a & 63, v); break;
    case 4: case 5: case 6: case 7: sid_write(a & 31, v); break;
    case 8: case 9: case 10: case 11: colram[a & 1023] = v & 15; break;
    case 12: cia_write(0, a & 15, v); break;
    case 13: cia_write(1, a & 15, v); break; }
}
static inline u8 bus_read(u16 a) {
  if (a >= 0xa000) {
    if (a >= 0xe000) { if (kernal_on) return kernal_rom(a); }
    else if (a >= 0xd000) { if (io_on) return io_read(a); if (chars_on) return char_rom[a & 2047]; }
    else if (a < 0xc000 && basic_on) return 0x60;
  } else if (a < 2) return a ? port_read() : port_dir;
  return ram[a];
}
static inline void bus_write(u16 a, u8 v) {
  if ((a & 0xf000) == 0xd000 && io_on) { io_write(a, v); return; }
  if (a < 2) { if (a) port_val = v; else port_dir = v; port_update(); v = bus_vic; }
  ram[a] = v;
}
/* The CPU stops at its first read while the VIC owns the bus; writes go on. */
HOT u8 rd(u16 a) {
  next_cycle(); tick();
  if (vic_ba) { u8 i, n; do { i = irq_d1; n = nmi_d1; tick(); } while (vic_ba); irq_d2 = i; nmi_d2 = n; }
  return bus_read(a);
}
HOT void wr(u16 a, u8 v) { next_cycle(); tick(); bus_write(a, v); }

#define FETCH() rd(pc++)
#define PUSH(v) wr(0x100 | SP--, (v))
#define PULL() rd(0x100 | ++SP)
#define NZ(v) (fN = fZ = (v))
static u8 get_p(void) { return (fN & 128) | (fV ? 64 : 0) | 32 | (fD ? 8 : 0) | (fI ? 4 : 0) | (fZ ? 0 : 2) | fC; }
static void set_p(u8 p) { fN = p & 128; fV = p & 64; fD = p & 8; fI = (p & 4) != 0; fZ = !(p & 2); fC = p & 1;
  if ((p & 130) == 130) { fN = 128; fZ = 0; } }  /* N and Z are kept apart, both may be set */

static void adc(u8 b) {
  u32 r = A + b + fC;
  if (fD) {
    u32 l = (A & 15) + (b & 15) + fC; if (l > 9) l = ((l + 6) & 15) + 16;
    u32 h = (A & 0xf0) + (b & 0xf0) + l;
    fZ = (u8)r; fN = h; fV = (~(A ^ b) & (A ^ h) & 128) != 0;
    if (h > 0x9f) h += 0x60;
    fC = h > 255; A = h; return; }
  fV = (~(A ^ b) & (A ^ r) & 128) != 0; fC = r > 255; A = r; NZ(A);
}
static void sbc(u8 b) {
  u32 r = A - b - !fC; u8 old = A;
  if (fD) {
    i32 l = (old & 15) - (b & 15) - !fC, h = (old & 0xf0) - (b & 0xf0);
    if (l < 0) { l = (l - 6) & 15; h -= 16; }
    if (h < 0) h -= 0x60;
    A = (u8)(h | (l & 15)); }
  else A = r;
  fV = ((old ^ b) & (old ^ r) & 128) != 0; fC = r < 256; fN = fZ = (u8)r;
}
static inline void cmp(u8 r, u8 b) { fC = r >= b; NZ((u8)(r - b)); }
static inline u8 asl(u8 v) { fC = v >> 7; v <<= 1; NZ(v); return v; }
static inline u8 lsr(u8 v) { fC = v & 1; v >>= 1; NZ(v); return v; }
static inline u8 rol(u8 v) { u8 c = fC; fC = v >> 7; v = v << 1 | c; NZ(v); return v; }
static inline u8 ror(u8 v) { u8 c = fC; fC = v & 1; v = v >> 1 | c << 7; NZ(v); return v; }
static inline u8 inc(u8 v) { v++; NZ(v); return v; }
static inline u8 dec(u8 v) { v--; NZ(v); return v; }
static inline u8 slo(u8 v) { v = asl(v); A |= v; NZ(A); return v; }
static inline u8 rla(u8 v) { v = rol(v); A &= v; NZ(A); return v; }
static inline u8 sre(u8 v) { v = lsr(v); A ^= v; NZ(A); return v; }
static inline u8 rra(u8 v) { v = ror(v); adc(v); return v; }
static inline u8 dcp(u8 v) { v--; cmp(A, v); return v; }
static inline u8 isc(u8 v) { v++; sbc(v); return v; }

/* addressing; _r skips the correction cycle when no page is crossed */
static u16 a_abs(void) { u16 a = FETCH(); return a | FETCH() << 8; }
static u16 a_zpi(u8 i) { u8 z = FETCH(); rd(z); return (u8)(z + i); }
static u16 a_abi_r(u8 i) { u16 a = a_abs(), b = a + i; if ((a ^ b) & 0xff00) rd((a & 0xff00) | (b & 255)); return b; }
static u16 a_abi_w(u8 i) { u16 a = a_abs(), b = a + i; rd((a & 0xff00) | (b & 255)); return b; }
static u16 a_inx(void) { u8 z = FETCH(); rd(z); z += X; u16 a = rd(z); return a | rd((u8)(z + 1)) << 8; }
static u16 a_iny_base(void) { u8 z = FETCH(); u16 a = rd(z); return a | rd((u8)(z + 1)) << 8; }
static u16 a_iny_r(void) { u16 a = a_iny_base(), b = a + Y; if ((a ^ b) & 0xff00) rd((a & 0xff00) | (b & 255)); return b; }
static u16 a_iny_w(void) { u16 a = a_iny_base(), b = a + Y; rd((a & 0xff00) | (b & 255)); return b; }

static void branch(int yes) {
  signed char o = FETCH(); u8 seen = 1 | irq_d2 << 1 | nmi_d2 << 2;
  if (!yes) return;
  u16 t = pc + o; rd(pc);
  if ((t ^ pc) & 0xff00) rd((pc & 0xff00) | (t & 255)); else branch_quick = seen;
  pc = t;
}
static void interrupt(u16 vec, u8 b) {           /* after the first two cycles */
  PUSH(pc >> 8); PUSH(pc & 255); PUSH(get_p() | b);
  if (nmi_edge && vec == 0xfffe) { vec = 0xfffa; nmi_edge = nmi_d1 = nmi_d2 = 0; }
  fI = 1; pc = rd(vec); pc |= rd(vec + 1) << 8;
}
static void unstable_store(u16 base, u8 i, u8 v) { /* SHA, SHX, SHY, TAS */
  u16 a = base + i; rd((base & 0xff00) | (a & 255)); v &= (base >> 8) + 1;
  if ((base ^ a) & 0xff00) a = (a & 255) | v << 8;
  wr(a, v);
}
static int kernal_trap(u16 a);

static void cpu_step(void) {
  if (jammed) { tick(); return; }
  u8 op = FETCH(); u16 a;
#define RD(op_, adr, act) case op_: { a = adr; u8 v = rd(a); act; } break;
#define ST(op_, adr, val) case op_: a = adr; wr(a, val); break;
#define RMW(op_, adr, f) case op_: { a = adr; u8 v = rd(a); wr(a, v); v = f(v); wr(a, v); } break;
#define IMP(op_, act) case op_: rd(pc); act; break;
#define ALU(o, act) \
  RD(o + 0x09, pc++, act) RD(o + 0x05, FETCH(), act) RD(o + 0x15, a_zpi(X), act) RD(o + 0x0d, a_abs(), act) \
  RD(o + 0x1d, a_abi_r(X), act) RD(o + 0x19, a_abi_r(Y), act) RD(o + 0x01, a_inx(), act) RD(o + 0x11, a_iny_r(), act)
#define SHF(o, f) RMW(o + 6, FETCH(), f) RMW(o + 0x16, a_zpi(X), f) RMW(o + 0x0e, a_abs(), f) RMW(o + 0x1e, a_abi_w(X), f)
#define ILL(o, f) RMW(o + 7, FETCH(), f) RMW(o + 0x17, a_zpi(X), f) RMW(o + 0x0f, a_abs(), f) RMW(o + 0x1f, a_abi_w(X), f) \
  RMW(o + 0x1b, a_abi_w(Y), f) RMW(o + 0x03, a_inx(), f) RMW(o + 0x13, a_iny_w(), f)
  switch (op) {
    ALU(0x00, (A |= v, NZ(A))) ALU(0x20, (A &= v, NZ(A))) ALU(0x40, (A ^= v, NZ(A))) ALU(0x60, adc(v))
    ALU(0xa0, (A = v, NZ(A))) ALU(0xc0, cmp(A, v)) ALU(0xe0, sbc(v)) RD(0xeb, pc++, sbc(v))
    SHF(0x00, asl) SHF(0x20, rol) SHF(0x40, lsr) SHF(0x60, ror) SHF(0xc0, dec) SHF(0xe0, inc)
    IMP(0x0a, A = asl(A)) IMP(0x2a, A = rol(A)) IMP(0x4a, A = lsr(A)) IMP(0x6a, A = ror(A))
    ST(0x85, FETCH(), A) ST(0x95, a_zpi(X), A) ST(0x8d, a_abs(), A) ST(0x9d, a_abi_w(X), A) ST(0x99, a_abi_w(Y), A)
    ST(0x81, a_inx(), A) ST(0x91, a_iny_w(), A)
    ST(0x86, FETCH(), X) ST(0x96, a_zpi(Y), X) ST(0x8e, a_abs(), X) ST(0x84, FETCH(), Y) ST(0x94, a_zpi(X), Y) ST(0x8c, a_abs(), Y)
    RD(0xa2, pc++, (X = v, NZ(X))) RD(0xa6, FETCH(), (X = v, NZ(X))) RD(0xb6, a_zpi(Y), (X = v, NZ(X))) RD(0xae, a_abs(), (X = v, NZ(X))) RD(0xbe, a_abi_r(Y), (X = v, NZ(X)))
    RD(0xa0, pc++, (Y = v, NZ(Y))) RD(0xa4, FETCH(), (Y = v, NZ(Y))) RD(0xb4, a_zpi(X), (Y = v, NZ(Y))) RD(0xac, a_abs(), (Y = v, NZ(Y))) RD(0xbc, a_abi_r(X), (Y = v, NZ(Y)))
    RD(0xe0, pc++, cmp(X, v)) RD(0xe4, FETCH(), cmp(X, v)) RD(0xec, a_abs(), cmp(X, v))
    RD(0xc0, pc++, cmp(Y, v)) RD(0xc4, FETCH(), cmp(Y, v)) RD(0xcc, a_abs(), cmp(Y, v))
    RD(0x24, FETCH(), (fN = v, fV = v & 64, fZ = v & A)) RD(0x2c, a_abs(), (fN = v, fV = v & 64, fZ = v & A))
    IMP(0xaa, (X = A, NZ(X))) IMP(0xa8, (Y = A, NZ(Y))) IMP(0x8a, (A = X, NZ(A))) IMP(0x98, (A = Y, NZ(A))) IMP(0xba, (X = SP, NZ(X))) IMP(0x9a, SP = X)
    IMP(0xe8, X = inc(X)) IMP(0xc8, Y = inc(Y)) IMP(0xca, X = dec(X)) IMP(0x88, Y = dec(Y))
    IMP(0x18, fC = 0) IMP(0x38, fC = 1) IMP(0xb8, fV = 0) IMP(0xd8, fD = 0) IMP(0xf8, fD = 1)
    IMP(0x58, (keep_i = 1 | fI << 1, fI = 0)) IMP(0x78, (keep_i = 1 | fI << 1, fI = 1))
    IMP(0x48, PUSH(A)) IMP(0x08, PUSH(get_p() | 16))
    IMP(0x68, (rd(0x100 | SP), A = PULL(), NZ(A))) IMP(0x28, (rd(0x100 | SP), keep_i = 1 | fI << 1, set_p(PULL())))
    case 0x10: branch(!(fN & 128)); break; case 0x30: branch(fN & 128); break; case 0x50: branch(!fV); break; case 0x70: branch(fV); break;
    case 0x90: branch(!fC); break; case 0xb0: branch(fC); break; case 0xd0: branch(fZ); break; case 0xf0: branch(!fZ); break;
    case 0x4c: a = FETCH(); pc = a | rd(pc) << 8; break;
    case 0x6c: a = a_abs(); { u8 l = rd(a); pc = l | rd((a & 0xff00) | ((a + 1) & 255)) << 8; } break;
    case 0x20: a = FETCH(); rd(0x100 | SP); PUSH(pc >> 8); PUSH(pc & 255); pc = a | rd(pc) << 8; break;
    case 0x60: rd(pc); rd(0x100 | SP); a = PULL(); pc = a | PULL() << 8; rd(pc++); break;
    case 0x40: rd(pc); rd(0x100 | SP); set_p(PULL()); a = PULL(); pc = a | PULL() << 8; break;
    case 0x00: FETCH(); interrupt(0xfffe, 16); break;
    case 0xea: case 0x1a: case 0x3a: case 0x5a: case 0x7a: case 0xda: case 0xfa: rd(pc); break;
    /* undocumented opcodes */
    ILL(0x00, slo) ILL(0x20, rla) ILL(0x40, sre) ILL(0x60, rra) ILL(0xc0, dcp) ILL(0xe0, isc)
    RD(0xa7, FETCH(), (A = X = v, NZ(A))) RD(0xb7, a_zpi(Y), (A = X = v, NZ(A))) RD(0xaf, a_abs(), (A = X = v, NZ(A)))
    RD(0xbf, a_abi_r(Y), (A = X = v, NZ(A))) RD(0xa3, a_inx(), (A = X = v, NZ(A))) RD(0xb3, a_iny_r(), (A = X = v, NZ(A)))
    ST(0x87, FETCH(), A & X) ST(0x97, a_zpi(Y), A & X) ST(0x8f, a_abs(), A & X) ST(0x83, a_inx(), A & X)
    RD(0x0b, pc++, (A &= v, NZ(A), fC = A >> 7)) RD(0x2b, pc++, (A &= v, NZ(A), fC = A >> 7)) RD(0x4b, pc++, (A &= v, A = lsr(A)))
    RD(0x6b, pc++, { u8 t = A & v; A = t >> 1 | fC << 7; NZ(A); fV = ((A >> 6 ^ A >> 5) & 1);
      if (fD) { if ((t & 15) + (t & 1) > 5) A = (A & 0xf0) | ((A + 6) & 15); fC = (t >> 4) + (t >> 4 & 1) > 5; if (fC) A += 0x60; } else fC = A >> 6 & 1; })
    RD(0xcb, pc++, { u8 t = A & X; fC = t >= v; X = t - v; NZ(X); }) RD(0x8b, pc++, (A = (A | 0xee) & X & v, NZ(A))) RD(0xab, pc++, (A = X = (A | 0xee) & v, NZ(A)))
    RD(0xbb, a_abi_r(Y), (A = X = SP = v & SP, NZ(A)))
    case 0x9f: a = a_abs(); unstable_store(a, Y, A & X); break; case 0x93: a = a_iny_base(); unstable_store(a, Y, A & X); break;
    case 0x9e: a = a_abs(); unstable_store(a, Y, X); break; case 0x9c: a = a_abs(); unstable_store(a, X, Y); break;
    case 0x9b: a = a_abs(); SP = A & X; unstable_store(a, Y, SP); break;
    case 0x80: case 0x82: case 0x89: case 0xc2: case 0xe2: FETCH(); break;
    case 0x04: case 0x44: case 0x64: rd(FETCH()); break;
    case 0x14: case 0x34: case 0x54: case 0x74: case 0xd4: case 0xf4: rd(a_zpi(X)); break;
    case 0x0c: rd(a_abs()); break;
    case 0x1c: case 0x3c: case 0x5c: case 0x7c: case 0xdc: case 0xfc: rd(a_abi_r(X)); break;
    default:                                     /* JAM: in our KERNAL it calls the host */
      if (kernal_on && pc > 0xe000 && kernal_trap(pc - 1)) break;
      jammed = 1; return; }
  /* interrupts are looked at in the last but one cycle; a branch that was taken within its page looks
     before it fetches the distance, and CLI, SEI and PLP still act with the old flag */
  u8 quick = branch_quick, i_flag = keep_i ? keep_i >> 1 : fI;
  branch_quick = keep_i = 0;
  if (quick ? quick & 4 : nmi_d2) { nmi_edge = nmi_d1 = nmi_d2 = 0; rd(pc); rd(pc); interrupt(0xfffa, 0); }
  else if ((quick ? quick & 2 : irq_d2) && !i_flag) { rd(pc); rd(pc); interrupt(0xfffe, 0); }
}
