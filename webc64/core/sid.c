/* 6581: three voices, envelopes, the filter with its bent cutoff curve, and a resampler.
   Oscillators, noise and envelopes follow the chip cycle by cycle. The analogue part is a
   model with a few measured numbers (sid_p); test/sidfit.py says where they come from. */
typedef struct {
  u32 acc, freq, noise; u16 pw, wave; u8 ctrl, ad, sr, env, state, exp_n, exp_per, zero, msb_up;
  u16 rate_n, rate_per; u32 test_len; } voice_t;
enum { ATTACK, DECAY, RELEASE };
static voice_t vo[3];
static u8 sreg[32], sid_bus; static u64 sid_clk;
static u8 filt_mask, filt_mode, v3off; static u16 fc_reg;
static float f_q, f_vol, f_bp, f_lp, ext_lp, ext_hp;
static float dac12[4096], dac8[256];

/* The numbers of the analogue part, fitted to measurements by test/sidfit.py:
   ZERO, VDC   level of a waveform at which a voice is silent, and the voice's own offset
   FDC, KAPPA  offset at the filter input; 1 / gain of the integrators' amplifiers
   GR, IS, PHI, VG0, VG1, BODY   the transistor that sets the cutoff: a resistor in parallel, its
               strength, voltage scale, gate voltage from the 11-bit converter, effect of the signal on the gate
   Q0-Q2       damping as a function of the resonance register
   S2, S3      curvature of the summing amplifier; M2, M3 of the output mixer
   GLP-GHP     how loud each filter output is; DCMIX, OUT  offset and scale of the output */
enum { P_ZERO, P_VDC, P_FDC, P_KAPPA, P_GR, P_IS, P_PHI, P_VG0, P_VG1, P_BODY, P_Q0, P_Q1, P_Q2, P_S2, P_S3, P_M2, P_M3,
  P_GLP, P_GBP, P_GHP, P_DCMIX, P_OUT, P_LPC, P_HPC, P_N };
static float sid_p[P_N];
enum { VT = 512 }; static const float VR = 4.f;  /* the transistor's current for inputs of -VR..VR */
static float vcr[VT + 2], dac11[2048]; static int vcr_fc;
static float *sid_trace;   /* tests */
#ifndef __wasm__
static u32 *sid_log;       /* tests: clock, register << 8 | value */
#endif

/* output: one value per cycle -> mean of 8 -> windowed-sinc interpolation to the wanted rate */
enum { OUT_MAX = 8192, DEC = 8, TAPS = 48, PHASES = 64, RING = 128 };
static f32 sid_out[OUT_MAX]; static int sid_out_n;
static float fir[(PHASES + 1) * TAPS], ring[RING * 2]; static int ring_at, dec_n; static float dec_sum;
static double out_step, out_pos;

static double sine(double x) {                   /* x in turns */
  x -= (i32)x; if (x < 0) x += 1; if (x > .5) return -sine(x - .5); if (x > .25) x = .5 - x;
  x *= 6.283185307179586; double t = x, s = x; for (int k = 1; k < 9; k++) { t *= -x * x / ((2 * k) * (2 * k + 1)); s += t; } return s; }
static void sid_set_rate(float hz) {
  out_step = 985248.0 / DEC / hz;
  double cut = hz * .5 * .92 / (985248.0 / DEC);  /* of the ring's rate */
  if (fir[TAPS / 2] != 0) { static float made; if (made > hz * .97f && made < hz * 1.03f) return; made = hz; }
  for (int p = 0; p <= PHASES; p++) { double sum = 0;
    for (int t = 0; t < TAPS; t++) { double x = t - TAPS / 2 + 1 - (double)p / PHASES, u = (x + TAPS / 2) / TAPS;
      double s = x == 0 ? 2 * cut : sine(cut * x) / (3.141592653589793 * x);
      double w = u <= 0 || u >= 1 ? 0 : .42 - .5 * sine(u + .25) + .08 * sine(2 * u + .25);
      sum += fir[p * TAPS + t] = s * w; }
    for (int t = 0; t < TAPS; t++) fir[p * TAPS + t] /= sum; }
}
static void sample(float s) {
  dec_sum += s; if (++dec_n < DEC) return;
  ring_at = (ring_at + 1) & (RING - 1); ring[ring_at] = ring[ring_at + RING] = dec_sum * (1.f / DEC); dec_sum = 0; dec_n = 0;
  for (out_pos -= 1; out_pos < 0; out_pos += out_step) {
    float ph = (float)(1 + out_pos) * PHASES; int p = (int)ph; float fr = ph - p, a = 0;
    const float *r = ring + ring_at + RING - TAPS + 1, *f = fir + p * TAPS;
    for (int t = 0; t < TAPS; t++) a += r[t] * (f[t] + fr * (f[t + TAPS] - f[t]));
    if (sid_out_n < OUT_MAX) sid_out[sid_out_n++] = a; }
}

/* the chip's resistor ladders: 2R/R is 2.2 and there is no termination */
static void ladder(float *to, int bits) {
  double w[12], full = 0;
  for (int b = 0; b < bits; b++) { double u = 0, r = 1e30;
    for (int j = 0; j < bits; j++) { if (j) r += 1; double e = j == b; u = (u * 2.2 + e * r) / (r + 2.2); r = r * 2.2 / (r + 2.2); }
    w[b] = u; full += u; }
  for (int i = 0; i < 1 << bits; i++) { double s = 0; for (int b = 0; b < bits; b++) if (i >> b & 1) s += w[b]; to[i] = s / full; }
}
static double exp_(double x) { int k = (int)x - (x < 0); double r = 1, t = 1; x -= k; for (int i = 1; i < 14; i++) r += t *= x / i;
  double b = k < 0 ? 1 / 2.718281828459045 : 2.718281828459045; for (k = k < 0 ? -k : k; k; k--) r *= b; return r; }
static double ln_(double x) { double s = 0; while (x > 1.5) { x *= .5; s += .6931471805599453; } while (x < .75) { x *= 2; s -= .6931471805599453; }
  double y = (x - 1) / (x + 1), t = y, r = 0; for (int i = 1; i < 16; i += 2) { r += t / i; t *= y * y; } return s + 2 * r; }
static double channel(double u) { double l = u > 40 ? u : u < -40 ? 0 : ln_(1 + exp_(u)); return l * l; }   /* weak to strong inversion */
static void sid_filter_regs(void) {
  float r = (sreg[0x17] >> 4) / 15.f;
  f_q = sid_p[P_Q0] + r * (sid_p[P_Q1] + r * sid_p[P_Q2]); f_vol = (sreg[0x18] & 15) / 15.f;
  if (vcr_fc == fc_reg) return;
  vcr_fc = fc_reg;
  double g = sid_p[P_VG0] + sid_p[P_VG1] * dac11[fc_reg], phi = sid_p[P_PHI], body = sid_p[P_BODY];
  for (int i = 0; i < VT + 2; i++) { double x = (i - VT / 2) * (2. * VR / VT), gate = g + body * x;
    double c = sid_p[P_GR] * x + sid_p[P_IS] * (channel(gate / phi) - channel((gate - x) / phi));
    vcr[i] = (float)(c * 1e-3); }
}
static inline float current(float x) {
  float t = (x + VR) * (VT / (2 * VR)); if (t < 0) t = 0; if (t > VT) t = VT; int i = (int)t; return vcr[i] + (t - i) * (vcr[i + 1] - vcr[i]); }
static void sid_tables(void) { vcr_fc = -1; sid_filter_regs(); }   /* after a change of sid_p */
static void sid_defaults(void);
static void sid_reset(void) {
  static u8 made;
  if (!made) { made = 1; ladder(dac12, 12); ladder(dac8, 8); ladder(dac11, 11); sid_defaults(); sid_set_rate(48000); }
  memset(vo, 0, sizeof vo); memset(sreg, 0, sizeof sreg);
  for (int i = 0; i < 3; i++) { vo[i].noise = 0x7ffff8; vo[i].acc = 0x555555; vo[i].rate_per = 9; vo[i].state = RELEASE; vo[i].exp_per = 1; vo[i].zero = 1; }
  sid_clk = clk; filt_mask = filt_mode = v3off = 0; fc_reg = 0; f_bp = f_lp = ext_lp = ext_hp = 0; sid_out_n = 0; sid_tables();
}
static const u16 rates[16] = { 9, 32, 63, 95, 149, 220, 267, 313, 392, 977, 1954, 3126, 3907, 11720, 19532, 31251 };
static void rate_of(voice_t *o) { o->rate_per = rates[o->state == ATTACK ? o->ad >> 4 : o->state == DECAY ? o->ad & 15 : o->sr & 15]; }

static inline void envelope(voice_t *o) {
  if (++o->rate_n & 0x8000) o->rate_n = 1;       /* the late-note bug: it runs once around when it has passed */
  if (o->rate_n != o->rate_per) return;
  o->rate_n = 0;
  if (o->state != ATTACK && ++o->exp_n != o->exp_per) return;
  o->exp_n = 0;
  if (o->zero) return;
  if (o->state == ATTACK) { if (++o->env == 255) { o->state = DECAY; rate_of(o); } }
  else if (o->state == RELEASE || o->env != (o->sr >> 4) * 17) o->env--;
  switch (o->env) { case 255: o->exp_per = 1; break; case 93: o->exp_per = 2; break; case 54: o->exp_per = 4; break; case 26: o->exp_per = 8; break;
    case 14: o->exp_per = 16; break; case 6: o->exp_per = 30; break; case 0: o->exp_per = 1; o->zero = 1; break; }
}
static inline u16 noise_bits(u32 n) {
  return (n >> 20 & 1) << 11 | (n >> 18 & 1) << 10 | (n >> 14 & 1) << 9 | (n >> 11 & 1) << 8 | (n >> 9 & 1) << 7 | (n >> 5 & 1) << 6 | (n >> 2 & 1) << 5 | (n & 1) << 4; }
static inline u16 waveform(voice_t *o, voice_t *src) {
  u8 w = o->ctrl >> 4; if (!w) return o->wave;   /* the converter keeps its last value */
  u32 a = o->acc; u16 out = 0xfff;
  if (w == 4) return o->wave = o->ctrl & 8 || (a >> 12) >= o->pw ? 0xfff : 0;
  if (w == 2) return o->wave = a >> 12;
  if (w == 8) return o->wave = noise_bits(o->noise);
  if (w & 1) { u32 s = o->ctrl & 4 ? a ^ ~src->acc : a; out = (a >> 11 ^ (s & 0x800000 ? 0xfff : 0)) & 0xffe; }
  if (w & 2) out &= a >> 12;
  if (w & 4) out &= o->ctrl & 8 || (a >> 12) >= o->pw ? 0xfff : 0;
  if (w & 8) out &= noise_bits(o->noise);
  if (w & (w - 1)) out &= (out >> 1 | 0x800) & (out << 1 | 1);   /* mixed waveforms pull each other down: roughly */
  return o->wave = out;
}
static inline float bend(float x, float lim) { return x > lim ? lim : x < -lim ? -lim : x; }

enum { CHUNK = 64 };
static float to_filter[CHUNK], to_mixer[CHUNK];

/* n cycles of one voice added to *to. Nothing but the oscillator moves between two steps of the envelope. */
static void run_voice(voice_t *o, int n, float *to, float zero, float vdc) {
  u8 w = o->ctrl >> 4; u32 a = o->acc; const u32 f = o->freq;
  while (n) {
    int event = o->rate_n < o->rate_per ? o->rate_per - o->rate_n : 0x7fff - o->rate_n + o->rate_per, k = event - 1;
    if (k > n) k = n;
    if (!k) { envelope(o); k = 1; int more = o->rate_per - 1; if (more > n - 1) more = n - 1;
      if (more > 0) { o->rate_n += more; k += more; } }
    else { u32 r = o->rate_n + k; o->rate_n = r > 0x7fff ? r - 0x7fff : r; }
    n -= k; const float g = dac8[o->env];
    if (w == 8) {
      for (; k; k--) { u32 b = a + f; if (~a & b & 0x80000) o->noise = (o->noise << 1 | ((o->noise >> 22 ^ o->noise >> 17) & 1)) & 0x7fffff;
        a = b & 0xffffff; *to++ += (dac12[noise_bits(o->noise)] - zero) * g + vdc; }
      continue; }
    for (u32 c = ((a + k * f + 0x80000) >> 20) - ((a + 0x80000) >> 20); c; c--) o->noise = (o->noise << 1 | ((o->noise >> 22 ^ o->noise >> 17) & 1)) & 0x7fffff;
    if (w == 4) { const float hi = (1 - zero) * g + vdc, lo = -zero * g + vdc; const u32 pw = (u32)o->pw << 12;
      for (; k; k--) { a = (a + f) & 0xffffff; *to++ += a >= pw ? hi : lo; } }
    else if (w == 2) for (; k; k--) { a = (a + f) & 0xffffff; *to++ += (dac12[a >> 12] - zero) * g + vdc; }
    else if (w == 1) for (; k; k--) { a = (a + f) & 0xffffff; *to++ += (dac12[(a >> 11 ^ (a & 0x800000 ? 0xfff : 0)) & 0xffe] - zero) * g + vdc; }
    else for (; k; k--) { o->acc = a = (a + f) & 0xffffff; *to++ += (dac12[waveform(o, o)] - zero) * g + vdc; } }
  o->acc = a; if (w) waveform(o, o);
}
#ifdef SID_PARTS                                 /* only for the demo of the weapons' sounds: who is how loud, and who is heard at all */
/* 0 melody, 1 chords, 2 bass and drums, 3 shot. The program tells in two registers that the chip does not have, $d41d for voice 2 and $d41e for
   voice 3, whose sound that is at the moment (0 = the voice's own) */
static float part_gain[4] = { 1, 1, 1, 1 }, part_sum[4], part_square[4]; static f32 part_rms[4]; static int part_n;
static inline int part_of(int i) { int m = i ? sreg[0x1c + i] & 3 : 0; return m ? m : i; }
static inline float part(int i, float x) { const int p = part_of(i); part_sum[p] += x; part_square[p] += x * x; return x * part_gain[p]; }
#endif
/* one cycle of everything, for hard sync, ring modulation and the test bit */
static void run_linked(int at, float zero, float vdc) {
  for (int i = 0; i < 3; i++) { voice_t *o = &vo[i];
    if (o->ctrl & 8) { o->msb_up = 0; if (o->test_len && !--o->test_len) o->noise = 0x7fffff; }
    else { u32 a = o->acc, b = (a + o->freq) & 0xffffff, up = ~a & b; o->acc = b; o->msb_up = up >> 23 & 1;
      if (up & 0x80000) o->noise = (o->noise << 1 | ((o->noise >> 22 ^ o->noise >> 17) & 1)) & 0x7fffff; }
    envelope(o); }
  if ((vo[0].ctrl | vo[1].ctrl | vo[2].ctrl) & 2) for (int i = 0; i < 3; i++) {
    voice_t *o = &vo[i], *s = &vo[(i + 2) % 3], *ss = &vo[(i + 1) % 3];
    if (o->ctrl & 2 && s->msb_up && !(s->ctrl & 2 && ss->msb_up)) o->acc = 0; }
  for (int i = 0; i < 3; i++) { voice_t *o = &vo[i];
    float x = (dac12[waveform(o, &vo[(i + 2) % 3])] - zero) * dac8[o->env] + vdc;
#ifdef SID_PARTS
    x = part(i, x - vdc) + vdc; if (part_gain[part_of(i)] == 0) { to_mixer[at] += x; continue; }
#endif
    if (filt_mask >> i & 1) to_filter[at] += x; else if (i < 2 || !v3off) to_mixer[at] += x; }
}
HOT void sid_sync(void) {
  i32 n = (i32)(clk - sid_clk); sid_clk = clk;
  const float zero = sid_p[P_ZERO], vdc = sid_p[P_VDC], fdc = sid_p[P_FDC], ka = sid_p[P_KAPPA], q = f_q, vol = f_vol, s2 = sid_p[P_S2], s3 = sid_p[P_S3],
    m2 = sid_p[P_M2], m3 = sid_p[P_M3], glp = sid_p[P_GLP], gbp = sid_p[P_GBP], ghp = sid_p[P_GHP], dcm = sid_p[P_DCMIX],
    lpc = sid_p[P_LPC], hpc = sid_p[P_HPC], outg = sid_p[P_OUT];
  float bp = f_bp, lp = f_lp, el = ext_lp, eh = ext_hp;
  while (n > 0) {
    int len = n < CHUNK ? n : CHUNK; n -= len;
    for (int i = 0; i < len; i++) { to_filter[i] = fdc; to_mixer[i] = 0; }
    if ((vo[0].ctrl | vo[1].ctrl | vo[2].ctrl) & 14) for (int i = 0; i < len; i++) run_linked(i, zero, vdc);
#ifdef SID_PARTS
    else for (int i = 0; i < 3; i++) { static float alone[CHUNK]; float *to = filt_mask >> i & 1 && part_gain[part_of(i)] != 0 ? to_filter : i < 2 || !v3off ? to_mixer : 0;   /* (one that is not heard must not move the filter with its offset) */
      memset(alone, 0, sizeof alone); run_voice(&vo[i], len, alone, zero, 0); if (to) for (int k = 0; k < len; k++) to[k] += part(i, alone[k]) + vdc; }
    part_n += len;
#else
    else for (int i = 0; i < 3; i++) { static float nowhere[CHUNK];
      run_voice(&vo[i], len, filt_mask >> i & 1 ? to_filter : i < 2 || !v3off ? to_mixer : nowhere, zero, vdc); }
#endif
    const float ml = filt_mode & 1 ? glp : 0, mb = filt_mode & 2 ? gbp : 0, mh = filt_mode & 4 ? ghp : 0;
    for (int i = 0; i < len; i++) {
      float hp = -(to_filter[i] + lp + q * bp); hp = bend(hp, 3.5f); hp += hp * hp * (s2 + s3 * hp);
      lp += current(bp + ka * lp); bp += current(hp + ka * bp);
      bp = bend(bp, 3.5f); lp = bend(lp, 3.5f);
      float mix = to_mixer[i] + lp * ml + bp * mb + hp * mh;
      mix += dcm + mix * mix * (m2 + m3 * mix);
      float y = mix * vol * outg;
      if (sid_trace) *sid_trace++ = y;
      el += lpc * (y - el); eh += hpc * (el - eh);
      sample(el - eh); } }
  f_bp = bp; f_lp = lp; ext_lp = el; ext_hp = eh;
}
static u8 sid_read(int r) {
  switch (r) { case 0x19: case 0x1a: return 255;
    case 0x1b: sid_sync(); return waveform(&vo[2], &vo[1]) >> 4;
    case 0x1c: sid_sync(); return vo[2].env;
    default: return sid_bus; }
}
static void sid_write(int r, u8 x) {
  sid_sync(); sid_bus = x; sreg[r] = x;
#ifndef __wasm__
  if (sid_log) { *sid_log++ = clk; *sid_log++ = r << 8 | x; }
#endif
  if (r < 21) { voice_t *o = &vo[r / 7];
    switch (r % 7) {
      case 0: o->freq = (o->freq & 0xff00) | x; break; case 1: o->freq = (o->freq & 255) | x << 8; break;
      case 2: o->pw = (o->pw & 0xf00) | x; break; case 3: o->pw = (o->pw & 255) | (x & 15) << 8; break;
      case 4: { u8 was = o->ctrl; o->ctrl = x;
        if (x & 8 && !(was & 8)) { o->acc = 0; o->test_len = 200000; }
        if (was & 8 && !(x & 8)) o->noise = (o->noise << 1 | (~o->noise >> 17 & 1)) & 0x7fffff;
        if (x & 1 && !(was & 1)) { o->state = ATTACK; o->zero = 0; rate_of(o); }
        else if (!(x & 1) && was & 1) { o->state = RELEASE; rate_of(o); } } break;
      case 5: o->ad = x; rate_of(o); break; case 6: o->sr = x; rate_of(o); break; }
    return; }
  switch (r) {
    case 0x15: fc_reg = (fc_reg & 0x7f8) | (x & 7); break; case 0x16: fc_reg = (fc_reg & 7) | x << 3; break;
    case 0x17: filt_mask = x & 7; break;
    case 0x18: filt_mode = x >> 4 & 7; v3off = x >> 7; break; }
  sid_filter_regs();
}
static void sid_defaults(void) {
  static const float d[P_N] = { 0.1942f, 0.2808f, 1.9254f, -0.2089f, 1.6131f, 0.0209f, 0.0150f, -0.1539f, 0.8796f, 0.3625f, 1.1214f, -0.8879f, -0.2140f, 0.9516f, 0.5892f, 0.0052f, 0.0016f, 1.0190f, -0.9698f, 0.5781f, 1.0000f, 0.1843f, 0.0960f, 1.0157e-04f };
  for (int i = 0; i < P_N; i++) sid_p[i] = d[i];
}
