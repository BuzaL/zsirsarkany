/* The browser version's core, looked at from the inside, for test/ends.py: the picture without its sprites (webc64/core/vic.c), at which line and
   cycle the program passes certain addresses, and how long it waits. Built by the test itself. */
#define CORE_TEST 1
#include "../webc64/core/core.c"
typedef struct { u32 what, line, cycle, x, y, frame, a; } event_t;
static u8 watch[65536], idle_at[65536]; static event_t events[1 << 18]; static int n_events, frame_no; static u32 idle; static u8 were[64];
API(bare_) u8 *bare_(void) { return bare; }
API(bare_from_) u8 *bare_from_(void) { return bare_from; }
API(watch_) u8 *watch_(void) { return watch; }
API(idle_at_) u8 *idle_at_(void) { return idle_at; }
API(vic_registers) u8 *vic_registers(void) { return vreg; }
API(colours_) u8 *colours_(void) { return colram; }
API(events_) event_t *events_(void) { return events; }
API(events_take) int events_take(void) { int n = n_events; n_events = 0; return n; }
API(idle_take) int idle_take(void) { int n = idle; idle = 0; return n; }
static int depth, entered; static u64 since; static u32 busy, longest;
static u8 bus_read_quiet(u16 a) { return ram[a]; }
API(busy_take) int busy_take(void) { int n = busy; busy = 0; return n; }                /* cycles that interrupts have worked */
API(longest_take) int longest_take(void) { int n = longest; longest = 0; return n; }    /* the longest time without the main program */
API(depth_reset) void depth_reset(void) { depth = entered = 0; busy = longest = 0; }
/* calls a routine, nothing else runs */
API(call_) void call_(int addr, int a) { SP = 0x57; ram[0x100 + SP--] = 2; ram[0x100 + SP--] = 0x0f; A = a; fI = 1; fD = 0; pc = addr; while (pc != 0x210) cpu_step(); sid_sync(); }
/* one routine (the player): does it begin while it is still at work? How long does it take, interrupts and all? */
static int player, in_player, player_sp, nested; static u64 player_since; static u32 player_longest;
API(player_at) void player_at(int a) { player = a; in_player = nested = 0; player_longest = 0; }
API(nested_) int nested_(void) { return nested; }
API(player_longest_) int player_longest_(void) { return player_longest; }
static inline void look(void) {
  if (player) {
    if (in_player && SP > player_sp && SP < player_sp + 9) { in_player = 0; if (clk - player_since > player_longest) player_longest = clk - player_since; }
    if (pc == player) { if (in_player) nested++; in_player = 1; player_sp = SP; player_since = clk; } }
  if (watch[pc] && n_events < 1 << 18) events[n_events++] = (event_t){pc, next_line(), vic_cyc % 63, X, Y, frame_no, A};
  for (int r = 0; r < 47; r++) if (vreg[r] != were[r]) {                /* registers of the VIC that are watched: whenever they change */
    if (watch[0xd000 + r] && n_events < 1 << 18) events[n_events++] = (event_t){0xd000 + r, next_line(), vic_cyc % 63, vreg[r], pc, frame_no, 0};
    were[r] = vreg[r]; }
  u16 vector = ram[0xfffe] | ram[0xffff] << 8; int rti = bus_read_quiet(pc) == 0x40;      /* how deep in interrupts? */
  if (pc == vector && !entered) { if (!depth++) since = clk; entered = 1; } else if (pc != vector) entered = 0;
  if (depth) { u64 c = clk; cpu_step(); busy += clk - c; if (rti && !--depth && clk - since > longest) longest = clk - since; return; }
  if (idle_at[pc]) { u64 c = clk; cpu_step(); idle += clk - c; } else cpu_step(); }
API(watched_frame) void watched_frame(void) {
  while (next_line() >= 288) look();
  while (next_line() < 288) look();
  sid_sync(); frame_no++; }
/* up to the first instruction at or after this line, less than a picture; 1 = there */
API(up_to) void up_to(int line) { while (next_line() == line) look(); while (next_line() != line) look(); }
/* starts a program that is in the memory already, as the film loader does: interrupts off, $01 = $35, the picture off */
API(go) void go(int a) { port_dir = 0x2f; port_val = 0x35; port_update(); ram[1] = 0x35; vreg[0x11] = 0x0b; vic_write(0x1a, 0); v.irq = 0; vic_irq(); cia[0].mask = 0; cia_lines(); irq_d1 = irq_d2 = 0; SP = 0x57; fI = 1; pc = a; frame_no = 0; }
/* the second CIA's timer A against the raster beam: what it would say at the beginning of a line */
API(timer_phase) int timer_phase(void) { return (timer_a(&cia[1]) + vic_cyc) % 63; }
