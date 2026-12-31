#!/usr/bin/env python3
"""Do the weapons sound in the game as in the demo? A stage is played with every weapon in the browser version's core (two dragons, shooting all the time); whatever the game
asks of its player and every write into the SID is recorded. Then the demo's engine (test/weaponengine.py) gets the same requests: it must write the same.
CLASSIC: the laser of old for every weapon (the demo's music_shot), a rock's explosion for the cone. A weapon with version 0 in PREMIX: only whether the pitches of that laser are heard.
    python3 test/weapongame.py [premix | classic]      (after make; ca65, gcc, clang)"""
import ctypes, json, os, random, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); os.chdir(ROOT); MODES = [m for m in ('premix', 'classic') if m in sys.argv] or ['premix', 'classic']; sys.argv[1:] = []
sys.path[:0] = [HERE, ROOT + '/webc64/test']; import numpy as np, weaponengine as E, native
SRC = '''#include "%s/webc64/core/core.c"
typedef struct { u32 what, a, x, clk, scale, again, mode; } ev_t; static ev_t ev[1 << 18]; static int nev, vars[3]; static u8 wt[65536];
API(wt_) u8 *wt_(void) { return wt; }  API(ev_) ev_t *ev_(void) { return ev; }  API(ev_take) int ev_take(void) { int n = nev; nev = 0; return n; }
API(ev_vars) void ev_vars(int s, int g, int m) { vars[0] = s; vars[1] = g; vars[2] = m; }
API(ev_run) void ev_run(int n) { while (n--) { if (wt[pc] && nev < 1 << 18) { ev_t *e = &ev[nev++]; e->what = wt[pc]; e->a = A; e->x = X; e->clk = clk; e->scale = ram[vars[0]]; e->again = ram[vars[1]]; e->mode = ram[vars[2]]; } cpu_step(); } }
''' % ROOT
open(E.W + '/w.c', 'w').write(SRC); subprocess.run('clang -O3 -ffast-math -march=native -shared -fPIC -fvisibility=hidden -w -o'.split() + [E.W + '/core.so', E.W + '/w.c'], check=True)
def library():
    import shutil, tempfile
    f = tempfile.NamedTemporaryFile(suffix='.so', delete=False); f.close(); shutil.copy(E.W + '/core.so', f.name); L = ctypes.CDLL(f.name); os.unlink(f.name)
    for n in ('image_buffer', 'index_picture', 'memory', 'audio_buffer', 'sid_param', 'picture', 'sid_log_', 'wt_', 'ev_'): getattr(L, n).restype = ctypes.c_void_p
    L.clock_.restype = ctypes.c_uint64; L.audio_rate.argtypes = [ctypes.c_float]; L.sid_log_.argtypes = [ctypes.c_void_p]; L.sid_raw.argtypes = [ctypes.c_void_p]; return L
native.library = library
AT = {}
for l in open('build/game.lbl'): _, a, n = l.split(); AT.setdefault(n[1:], int(a, 16))
CALLS = ['music_part', 'weapon_shot', 'music_boom', 'sfx_play', 'music_play', 'music_continue', 'music_init']; NAMES = ['fire', 'cone', 'ice', 'gun', 'laser', 'wave', 'rocket', 'plasma', 'shot', 'seek', 'tapped', 'mine', 'charge', 'charging']; bad = 0
line = open('tools/sounds/valasztas.json', encoding='utf-8').read().strip()
def play(weapon, stage, mode, seed, seconds=25):
    g = native.Core('build/zsirsarkany-web.d64'); r = g.ram; b = lambda n: int(r[AT[n]])
    def tap(j): g.L.joy_raw(2, j); g.run_frames(6); g.L.joy_raw(2, 0); g.run_frames(8)
    def until(f, n=6000):
        while not f() and n: g.run_frames(1); n -= 1
        assert n
    def put(n, *v): r[AT[n]:AT[n] + len(v)] = v
    g.run_frames(400); tap(16); until(lambda: b('state') == 4 and not b('fade')); g.run_frames(30); tap(16); until(lambda: b('state') == 0 and b('idle')); g.run_frames(20)
    put('set_players', 1); put('set_stage', stage); put('set_shot', mode); buf = np.zeros((1 << 19, 2), np.uint32); wt = np.ctypeslib.as_array(ctypes.cast(g.L.wt_(), ctypes.POINTER(ctypes.c_uint8)), (65536,)); wt[:] = 0
    for i, n in enumerate(CALLS): wt[AT[n]] = i + 1
    g.L.ev_vars(AT['music_scale'], AT['music_again'], AT['shot_mode']); g.L.sid_log_(buf.ctypes.data); g.L.joy_raw(2, 16); rng = random.Random(seed); n = 0; start = None
    while n < seconds * 60:
        g.L.ev_run(6000); n += 1
        if b('state') == 1:
            g.L.joy_raw(2, 16 * (rng.random() < .75) | rng.choice((0, 0, 1, 2))); g.L.joy_raw(1, 16 * (rng.random() < .75) | rng.choice((0, 0, 1, 2)))
            put('hp', 40, 40); put('safe', 64, 64); put('weapon', weapon, weapon); put('heat', 0, 0)
    k = g.L.ev_take(); ev = np.ctypeslib.as_array(ctypes.cast(g.L.ev_(), ctypes.POINTER(ctypes.c_uint32)), (k, 7)).copy(); w = (g.L.sid_log_(None) - buf.ctypes.data) // 8; return ev, buf[:w].astype(np.int64)
def check(weapon, stage, mode, seed):
    global bad
    ev, log = play(weapon, stage, mode, seed); old, new, _ = E.both(line); first = next(i for i, e in enumerate(ev) if e[0] == 1 and e[1] == stage); ev = ev[first:]; asked = {}; calls = wrong = silent = 0; last = None; clocks = log[:, 0]
    plays = [i for i, e in enumerate(ev) if e[0] == 5]
    for i, e in enumerate(ev[:plays[-1]]):
        what = CALLS[e[0] - 1]
        if what == 'music_init' and i and ev[i - 1][0] in (1, 6): continue       # (called by music_part itself)
        if what == 'weapon_shot' and not mode: asked['laser of old'] = asked.get('laser of old', 0) + 1; e[1] in (1, 2, 3) or sys.exit(f'WRONG weapon_shot {e[1]}'); [old.call('music_shot', k) for k in (0, 1) if e[1] >> k & 1]; continue
        if what == 'music_boom' and e[1] == 2 and weapon == 1 and not mode: asked['explosion'] = asked.get('explosion', 0) + 1
        if what == 'weapon_shot' and 'ws_' + NAMES[(e[1] & 127) - 1] not in old.asked: silent += 1; continue
        if what == 'weapon_shot': n = NAMES[(e[1] & 127) - 1]; asked[n] = asked.get(n, 0) + 1; a = old.at['ws_' + n]; old.call('weapon_shot', a & 255, e[1] >> 7, a >> 8); continue
        if what == 'music_boom' and e[1] & 4 and not e[1] & 8 and old.s.m[old.at['ws_left']]:     # on purpose: in the game the crash of a big rock does not cut off a weapon's sound. As if that voice were busy
            v = old.at['prog'] + 1; was = old.s.m[v]; old.s.m[v] = 99; old.call(what, int(e[1]), int(e[2])); old.s.m[v] = was; continue
        if what != 'music_play': old.call(what, int(e[1]), int(e[2])); what == 'music_part' and old.writes(); last = (what, int(e[1]), calls) if what != 'sfx_play' else last; continue
        old.poke('music_scale', int(e[4])); old.poke('music_again', int(e[5])); old.poke('shot_mode', int(e[6])); old.call('music_play'); calls += 1; mine = [x for x in old.writes() if x[0] < 24]
        nxt = next(int(f[3]) for f in ev[i + 1:] if f[0] != 7 or True); a, z = np.searchsorted(clocks, [int(e[3]), nxt]); game = [(int(v) >> 8, int(v) & 255) for v in log[a:z, 1] if v >> 8 < 24]
        if game != mine:
            wrong += 1
            if wrong == 1 and not silent: d = next((j for j, (x, y) in enumerate(zip(game, mine)) if x != y), 0); print(f'      call {calls}: game {game[d:d + 3]}, demo {mine[d:d + 3]}; before it: {last}')
    if silent:                                                                  # version 0
        zap = {0xb9, 0x96, 0x7a, 0x64, 0x53, 0x45, 0x39, 0x30, 0x29, 0x23, 0x1f, 0x1b, 0x18, 0x16}; heard = zap & {int(v) & 255 for v in log[:, 1] if v >> 8 == 8}; asked = {'laser of old': silent}; wrong = len(heard) < 12
    bad += wrong > 0 or not asked; print(('ok    ' if not wrong and asked else 'WRONG ') + f'{NAMES[weapon] if weapon != 10 else "charge"}, stage {stage + 1}, {("classic", "premix")[mode]}: {calls} calls, {wrong} different; asked for {asked}', flush=True)
for m in MODES:
    for w in range(12): check(w, (0, 1, 3)[w % 3], int(m == 'premix'), w + 1)
print(bad, 'wrong'); sys.exit(bad > 0)
