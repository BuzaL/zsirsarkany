/* Two 6526: ports with keyboard matrix and joysticks, timers A and B, interrupts. */
static u8 scan;                                  /* columns of the keyboard that the program has looked at, see keys_scanned */
static u8 joy[2], keys[8];                       /* joy[0] = port 1; keys[port A bit] = port B bits; 1 = pressed */
typedef struct { u8 pra, prb, ddra, ddrb, icr, mask, cra, crb, sdr, tod[4]; u16 la, lb; u16 ca, cb; u64 zero_a, zero_b; } cia_t;
static cia_t cia[2];
static u64 cia_next;                             /* clock of the next timer underflow */
#define NEVER (~(u64)0)

static void cia_lines(void) {
  irq_cia = (cia[0].icr & cia[0].mask & 31) != 0;
  u8 n = (cia[1].icr & cia[1].mask & 31) != 0;
  if (n && !nmi_line) nmi_edge = 1;
  nmi_line = n;
}
static void cia_plan(void) {
  cia_next = NEVER;
  for (int i = 0; i < 2; i++) {
    if (cia[i].cra & 1 && cia[i].zero_a < cia_next) cia_next = cia[i].zero_a;
    if ((cia[i].crb & 0x61) == 1 && cia[i].zero_b < cia_next) cia_next = cia[i].zero_b; }
}
HOT void cia_event(void) {
  for (int i = 0; i < 2; i++) { cia_t *c = &cia[i]; int b = 0;
    if (c->cra & 1 && c->zero_a <= clk) {
      c->icr |= 1; if (c->cra & 8) { c->cra &= ~1; c->ca = c->la; } else c->zero_a = clk + c->la + 1;
      if ((c->crb & 0x41) == 0x41) { if (!c->cb--) b = 1; } }
    if ((c->crb & 0x61) == 1 && c->zero_b <= clk) b = 1;
    if (b) { c->icr |= 2; c->cb = c->lb; if (c->crb & 8) c->crb &= ~1; else c->zero_b = clk + c->lb + 1; } }
  cia_lines(); cia_plan();
}
static u16 timer_a(cia_t *c) { return c->cra & 1 ? (u16)(c->zero_a - clk) : c->ca; }
static u16 timer_b(cia_t *c) { return (c->crb & 0x61) == 1 ? (u16)(c->zero_b - clk) : c->cb; }

static u8 cia_read(int i, int r) {
  cia_t *c = &cia[i];
  switch (r) {
    case 0: if (!i) {                            /* lines pulled low by joystick 2 and by keys towards port B */
        u8 v = (c->pra | ~c->ddra) & ~joy[1], b = (c->prb | ~c->ddrb) & ~joy[0];
        for (int k = 0; k < 8; k++) if (keys[k] & ~b) v &= ~(1 << k);
        return v; }
      return ((c->pra | ~c->ddra) & 0x3f) | 0xc0;
    case 1: if (!i) {
        u8 v = (c->prb | ~c->ddrb) & ~joy[0], a = (c->pra | ~c->ddra) & ~joy[1]; scan |= ~(c->pra | ~c->ddra);
        for (int k = 0; k < 8; k++) if (!(a >> k & 1)) v &= ~keys[k];
        return v; }
      return c->prb | ~c->ddrb;
    case 2: return c->ddra; case 3: return c->ddrb;
    case 4: return timer_a(c); case 5: return timer_a(c) >> 8; case 6: return timer_b(c); case 7: return timer_b(c) >> 8;
    case 8: case 9: case 10: case 11: return c->tod[r - 8];
    case 12: return c->sdr;
    case 13: { u8 v = c->icr | (c->icr & c->mask & 31 ? 128 : 0); c->icr = 0; cia_lines(); return v; }
    case 14: return c->cra; default: return c->crb; }
}
static void cia_write(int i, int r, u8 v) {
  cia_t *c = &cia[i];
  switch (r) {
    case 0: c->pra = v; break; case 1: c->prb = v; break;
    case 2: c->ddra = v; break; case 3: c->ddrb = v; break;
    case 4: c->la = (c->la & 0xff00) | v; break;
    case 5: c->la = (c->la & 255) | v << 8; if (!(c->cra & 1)) c->ca = c->la; break;
    case 6: c->lb = (c->lb & 0xff00) | v; break;
    case 7: c->lb = (c->lb & 255) | v << 8; if (!(c->crb & 1)) c->cb = c->lb; break;
    case 8: case 9: case 10: case 11: c->tod[r - 8] = v; break;
    case 12: c->sdr = v; break;
    case 13: if (v & 128) c->mask |= v & 31; else c->mask &= ~v; cia_lines(); break;
    case 14: { u16 t = v & 16 ? c->la : timer_a(c); c->cra = v & ~16; c->ca = t; c->zero_a = clk + t + 2; cia_plan(); } break;
    case 15: { u16 t = v & 16 ? c->lb : timer_b(c); c->crb = v & ~16; c->cb = t; c->zero_b = clk + t + 2; cia_plan(); } break; }
  if (i && (r == 0 || r == 2)) vic_bank = (u16)((~(c->pra | ~c->ddra) & 3) << 14);
}
static void cia_reset(void) {
  memset(cia, 0, sizeof cia); cia_next = NEVER;
  cia[0].la = cia[0].lb = cia[1].la = cia[1].lb = 0xffff;
}
