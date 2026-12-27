/* A small 6502 (documented opcodes, decimal mode, exact NMOS cycles, no bus stealing).
   Built and driven by bench.py. Reads of $d011/$d012/$dc00/$dc01 come from io[]. */
#include <stdint.h>
typedef struct { uint8_t m[65536]; uint8_t mark[65536]; uint8_t a, x, y, s, p; uint16_t pc;
  uint64_t cyc; uint8_t d011, d012, dc00, dc01; int bad; int log_n; uint16_t log[4096]; } C;
#define N 128
#define V 64
#define D 8
#define I 4
#define Z 2
#define CY 1
static inline uint8_t rd(C *c, uint16_t a) {
  if ((a & 0xf000) == 0xd000) switch (a) { case 0xd011: return c->d011; case 0xd012: return c->d012; case 0xdc00: return c->dc00; case 0xdc01: return c->dc01; }
  return c->m[a]; }
static inline void wr(C *c, uint16_t a, uint8_t v) { c->m[a] = v;
  if (a >= 0xd400 && a < 0xd419 && c->log_n < 4096) c->log[c->log_n++] = (a - 0xd400) << 8 | v; }
#define NZ(v) (c->p = (c->p & ~(N|Z)) | ((v) & N) | ((v) ? 0 : Z))
static void adc(C *c, uint8_t b) { int a = c->a, k = c->p & CY, r = a + b + k;
  if (c->p & D) { int l = (a & 15) + (b & 15) + k, h = (a >> 4) + (b >> 4); if (l > 9) { l += 6; h++; }
    c->p &= ~(N|V|Z|CY); if (!(r & 255)) c->p |= Z; if (h & 8) c->p |= N; if (~(a ^ b) & (a ^ (h << 4)) & 128) c->p |= V;
    if (h > 9) h += 6; if (h > 15) c->p |= CY; c->a = h << 4 | (l & 15); return; }
  c->p &= ~(V|CY); if (~(a ^ b) & (a ^ r) & 128) c->p |= V; if (r > 255) c->p |= CY; c->a = r; NZ(c->a); }
static void sbc(C *c, uint8_t b) { if (c->p & D) c->bad = 2; adc(c, b ^ 255); }
static void cmp(C *c, uint8_t r, uint8_t b) { c->p = (c->p & ~CY) | (r >= b ? CY : 0); uint8_t t = r - b; NZ(t); }
static const uint8_t cy[256] = {
7,6,0,0,0,3,5,0,3,2,2,0,0,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0, 6,6,0,0,3,3,5,0,4,2,2,0,4,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0,
6,6,0,0,0,3,5,0,3,2,2,0,3,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0, 6,6,0,0,0,3,5,0,4,2,2,0,5,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0,
0,6,0,0,3,3,3,0,2,0,2,0,4,4,4,0, 2,6,0,0,4,4,4,0,2,5,2,0,0,5,0,0, 2,6,2,0,3,3,3,0,2,2,2,0,4,4,4,0, 2,5,0,0,4,4,4,0,2,4,2,0,4,4,4,0,
2,6,0,0,3,3,5,0,2,2,2,0,4,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0, 2,6,0,0,3,3,5,0,2,2,2,0,4,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0};
/* runs until an address with mark[] set is about to be executed (after at least one step) */
int run(C *c, uint64_t limit) {
  uint64_t end = c->cyc + limit; int first = 1;
  for (;; first = 0) {
    if (!first && c->mark[c->pc]) return 0;
    if (c->cyc >= end) return 1;
    uint8_t op = rd(c, c->pc++), b; uint16_t a = 0; int pg = 0;
    if (!cy[op]) { c->bad = 1; c->pc--; return 2; }
    c->cyc += cy[op];
    #define W() (a = rd(c, c->pc) | rd(c, c->pc + 1) << 8, c->pc += 2)
    #define IX(r) (pg = ((a & 255) + (r)) >> 8, a += (r))
    int mode = op & 31, grp = op & 3;
    /* addressing */
    if (op == 0x20 || op == 0x4c || op == 0x6c) W();
    else switch (mode) {
      case 0x01: { uint8_t z = rd(c, c->pc++) + c->x; a = c->m[z] | c->m[(uint8_t)(z + 1)] << 8; } break;
      case 0x11: { uint8_t z = rd(c, c->pc++); a = c->m[z] | c->m[(uint8_t)(z + 1)] << 8; IX(c->y); } break;
      case 0x04: case 0x05: case 0x06: a = rd(c, c->pc++); break;
      case 0x14: case 0x15: a = (uint8_t)(rd(c, c->pc++) + c->x); break;
      case 0x16: a = (uint8_t)(rd(c, c->pc++) + ((op == 0x96 || op == 0xb6) ? c->y : c->x)); break;
      case 0x0c: case 0x0d: case 0x0e: W(); break;
      case 0x1c: case 0x1d: W(); IX(c->x); break;
      case 0x1e: W(); IX(op == 0xbe ? c->y : c->x); break;
      case 0x19: W(); IX(c->y); break;
      case 0x09: a = c->pc++; break;
      case 0x00: case 0x02: if (op >= 0x80) a = c->pc++; break;
    }
    /* one more cycle for reads across a page */
    if (pg && (op >> 5) != 4 && (grp == 1 || op == 0xbc || op == 0xbe)) c->cyc++;
    if (grp == 1) { switch (op >> 5) {
      case 0: c->a |= rd(c, a); NZ(c->a); break; case 1: c->a &= rd(c, a); NZ(c->a); break;
      case 2: c->a ^= rd(c, a); NZ(c->a); break; case 3: adc(c, rd(c, a)); break;
      case 4: wr(c, a, c->a); break; case 5: c->a = rd(c, a); NZ(c->a); break;
      case 6: cmp(c, c->a, rd(c, a)); break; case 7: sbc(c, rd(c, a)); break; } continue; }
    if (mode == 0x10) { static const uint8_t f[4] = {N, V, CY, Z}; int8_t o = rd(c, c->pc++);
      if (!!(c->p & f[op >> 6]) == (op >> 5 & 1)) { uint16_t t = c->pc + o; c->cyc += 1 + ((t ^ c->pc) >> 8 != 0); c->pc = t; } continue; }
    if (grp == 2 && op != 0x8a && op != 0x9a && op != 0xaa && op != 0xba && op != 0xca && op != 0xea && op != 0xa2 && (op >> 5) != 4 && (op >> 5) != 5) {
      int acc = mode == 0x0a, k = c->p & CY; b = acc ? c->a : rd(c, a);
      switch (op >> 5) {
        case 0: c->p = (c->p & ~CY) | b >> 7; b <<= 1; break; case 1: c->p = (c->p & ~CY) | b >> 7; b = b << 1 | k; break;
        case 2: c->p = (c->p & ~CY) | (b & 1); b >>= 1; break; case 3: c->p = (c->p & ~CY) | (b & 1); b = b >> 1 | k << 7; break;
        case 6: b--; break; case 7: b++; break; }
      NZ(b); if (acc) c->a = b; else wr(c, a, b); continue; }
    #define PUSH(v) (c->m[0x100 + c->s--] = (v))
    #define PULL() (c->m[0x100 + ++c->s])
    switch (op) {
      case 0x20: { uint16_t r = c->pc - 1; PUSH(r >> 8); PUSH(r & 255); c->pc = a; } break;
      case 0x4c: c->pc = a; break;
      case 0x6c: c->pc = rd(c, a) | rd(c, (a & 0xff00) | ((a + 1) & 255)) << 8; break;
      case 0x60: c->pc = PULL(); c->pc |= PULL() << 8; c->pc++; break;
      case 0x40: c->p = PULL(); c->pc = PULL(); c->pc |= PULL() << 8; break;
      case 0x08: PUSH(c->p | 0x30); break; case 0x28: c->p = PULL(); break;
      case 0x48: PUSH(c->a); break; case 0x68: c->a = PULL(); NZ(c->a); break;
      case 0x18: c->p &= ~CY; break; case 0x38: c->p |= CY; break; case 0x58: c->p &= ~I; break; case 0x78: c->p |= I; break;
      case 0xb8: c->p &= ~V; break; case 0xd8: c->p &= ~D; break; case 0xf8: c->p |= D; break;
      case 0x24: case 0x2c: b = rd(c, a); c->p = (c->p & ~(N|V|Z)) | (b & (N|V)) | (b & c->a ? 0 : Z); break;
      case 0x84: case 0x94: case 0x8c: wr(c, a, c->y); break;
      case 0x86: case 0x96: case 0x8e: wr(c, a, c->x); break;
      case 0xa0: case 0xa4: case 0xb4: case 0xac: case 0xbc: c->y = rd(c, a); NZ(c->y); break;
      case 0xa2: case 0xa6: case 0xb6: case 0xae: case 0xbe: c->x = rd(c, a); NZ(c->x); break;
      case 0xc0: case 0xc4: case 0xcc: cmp(c, c->y, rd(c, a)); break;
      case 0xe0: case 0xe4: case 0xec: cmp(c, c->x, rd(c, a)); break;
      case 0x88: c->y--; NZ(c->y); break; case 0xc8: c->y++; NZ(c->y); break;
      case 0xca: c->x--; NZ(c->x); break; case 0xe8: c->x++; NZ(c->x); break;
      case 0x8a: c->a = c->x; NZ(c->a); break; case 0x98: c->a = c->y; NZ(c->a); break;
      case 0xaa: c->x = c->a; NZ(c->x); break; case 0xa8: c->y = c->a; NZ(c->y); break;
      case 0xba: c->x = c->s; NZ(c->x); break; case 0x9a: c->s = c->x; break; case 0xea: break;
      default: c->bad = 1; c->pc--; return 2; } } }
