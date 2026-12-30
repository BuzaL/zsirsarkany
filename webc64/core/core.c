/* webc64: a small PAL Commodore 64 (6510, 6569, 6581, 2 x 6526) for the browser.
   One translation unit, no C library, no ROM images. Written from public hardware
   descriptions and from measurements; see CREDITS-web.md.

   Timing model: every CPU cycle is one bus access. rd() and wr() first let the rest of the
   machine do that cycle (tick), then access the bus, so badlines, sprite DMA and
   register writes land on the right cycle by construction. */
#include <stdint.h>
typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32; typedef int32_t i32; typedef uint64_t u64; typedef float f32;
#ifdef CORE_JS                                   /* plain JavaScript has only doubles: rounding each step to 32 bits would cost time */
#define float double
#endif
#ifdef __wasm__
#define API(name) __attribute__((export_name(#name)))
#else
#define API(name) __attribute__((visibility("default")))
#endif
#define HOT static __attribute__((noinline))

#ifdef __wasm__
void *memset(void *d, int c, __SIZE_TYPE__ n) { u8 *p = d; while (n--) *p++ = c; return d; }
void *memcpy(void *d, const void *s, __SIZE_TYPE__ n) { u8 *p = d; const u8 *q = s; while (n--) *p++ = *q++; return d; }
static int memcmp(const void *a, const void *b, __SIZE_TYPE__ n) { const u8 *p = a, *q = b; while (n--) if (*p++ != *q++) return 1; return 0; }
#else
#include <string.h>
#endif

static u8 ram[65536 + 8], colram[1024];
static u8 port_dir, port_val, io_on, basic_on, kernal_on, chars_on;
static u64 clk;                                  /* cycles since power on */
static u8 bus_vic;                               /* last byte the VIC has read, seen on open bus lines */
static u8 irq_d1, irq_d2;       /* interrupt line as sampled in the last cycles */
static u8 nmi_line, nmi_edge, nmi_d1, nmi_d2;
static u8 irq_vic, irq_cia;

static u8 image[1 << 19];                        /* .prg or .d64 as handed over by the page */
static u8 kernal_rom(u16 a);

#include "sid.c"
#include "vic.c"
#include "cia.c"
#include "cpu.c"
#include "kernal.c"

/* ---- the outside ------------------------------------------------------- */

API(image_buffer) u8 *image_buffer(void) { return image; }
API(image_capacity) int image_capacity(void) { return sizeof image; }
/* powers on and starts the program: 0 = running, otherwise an error */
API(boot) int boot(int size) { return machine_boot(size); }
static int next_line(void) { return vic_cyc < 63 ? vic_line : vic_line == 311 ? 0 : vic_line + 1; }
API(run_frame) int run_frame(void) {             /* up to the first instruction at or after line 288 */
  while (next_line() >= 288) cpu_step();
  while (next_line() < 288) cpu_step();
  sid_sync();
  return want_reset;
}
API(picture) u32 *picture(void) { return rgba; }
API(palette) u32 *palette(void) { return rgb_of; }
API(set_joy) void set_joy(int port, int bits) { joy[(port - 1) & 1] = bits & 31; }
API(set_key) void set_key(int pa, int pb, int down) { if (down) keys[pa & 7] |= 1 << (pb & 7); else keys[pa & 7] &= ~(1 << (pb & 7)); }
API(keys_scanned) int keys_scanned(void) { int s = scan; scan = 0; return s; }   /* bit n: column n has been read since the last call. So a key can stay down until the program has seen it */
API(kept_file) u8 *kept_file(void) { return kept; }           /* what the program has saved, address first */
API(kept_length) int kept_length(void) { return kept_size; }
API(kept_changes) int kept_changes(void) { return kept_count; }
API(kept_restore) void kept_restore(int size) { static const u8 n[] = "SAVED"; for (kept_len = 0; n[kept_len]; kept_len++) kept_name[kept_len] = n[kept_len]; kept_size = size; }
API(audio_buffer) f32 *audio_buffer(void) { return sid_out; }
API(audio_take) int audio_take(void) { int n = sid_out_n; sid_out_n = 0; return n; }
API(audio_rate) void audio_rate(f32 hz) { sid_set_rate(hz); }
#ifdef SID_PARTS
API(parts) f32 *parts(void) {                    /* how loud each part has been since the last call */
  for (int i = 0; i < 4; i++) { float n = part_n ? part_n : 1, m = part_sum[i] / n, v = part_square[i] / n - m * m; part_rms[i] = v > 0 ? __builtin_sqrtf(v) : 0; part_sum[i] = part_square[i] = 0; }
  part_n = 0; return part_rms; }
API(part_heard) void part_heard(int i, f32 g) { part_gain[i & 3] = g; }
#endif
API(peek) int peek(int a) { return ram[a & 65535]; }
API(poke) void poke(int a, int v) { ram[a & 65535] = v; }
API(cpu_pc) int cpu_pc(void) { return pc; }

#ifndef __wasm__                                 /* for the comparison with VICE */
API(index_picture) u8 *index_picture(void) { return pixels; }
API(memory) u8 *memory(void) { return ram; }
API(step) void step(void) { cpu_step(); }
API(line) int line(void) { return next_line(); }
API(cycle) int cycle(void) { return vic_cyc % 63; }
API(clock_) u64 clock_(void) { return clk; }
API(position) void position(int l, int c) { vic_line = v.line_reg = l; vic_cyc = c; if (!c) { vic_cyc = 63; vic_line = v.line_reg = l ? l - 1 : 311; } }
API(joy_raw) void joy_raw(int port, int bits) { joy[port - 1] = bits; }
API(tick_) void tick_(void) { tick(); }
API(sid_direct) void sid_direct(int reg, int v) { sid_write(reg, v); }
API(sid_run) void sid_run(int n) { clk += n; sid_sync(); }
API(sid_raw) void sid_raw(float *to) { sid_trace = to; }
API(sid_log_) u32 *sid_log_(u32 *to) { u32 *p = sid_log; sid_log = to; return p; }
API(sid_param) float *sid_param(void) { return sid_p; }
API(sid_reset_) void sid_reset_(void) { sid_reset(); }
API(sid_tables_) void sid_tables_(void) { sid_tables(); }
API(regs_) int regs_(void) { return A | X << 8 | Y << 16 | SP << 24; }
#endif
