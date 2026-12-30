"""Plays the sounds of the weapons for the ear and for measuring: the game's own player with weapon-sounds.s on a 6502 simulator, its writes into the
SID emulation of the browser version (webc64/build/core.so).
Player(): .start(tune number or None) .shot(name or 'now', dragon) .boom(bits) .step(); .audio(calls, events) -> the sound at 44100 Hz"""
import ctypes, os, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE)); sys.path[:0] = [HERE, ROOT + '/webc64/test', ROOT + '/tools']
from py65.devices.mpu6502 import MPU
from sidrun import Memory
import native, table, levels
W = ROOT + '/build/sounds'; RATE = 985248 / 9828; SR = 44100
STUB = """.import music_init, music_play, music_part, music_shot, music_boom, weapon_shot
.segment "MUSICENTRY"
.segment "MUSICMORE"
.include "weaponsounds.inc"
"""
def build(*options):                                                             # e.g. 'WS_LIVE': see weapon-sounds.s
    global AT
    os.makedirs(W, exist_ok=True); open(ROOT + '/build/weaponsounds.inc', 'w').write(table.text()); open(W + '/stub.s', 'w').write(STUB)
    run = lambda *a: subprocess.run(a, check=True, cwd=ROOT); size = lambda f: next(int(l.split(':')[1]) for l in subprocess.run(['od65', '--dump-segsize', f], capture_output=True, text=True, cwd=ROOT).stdout.split('\n') if l.split(':')[0].strip() == 'MUSIC')
    run('ca65', '-g', '-D', 'WEAPON_SOUNDS', *(x for o in options for x in ('-D', o)), '-I', 'src', '-I', 'build', '-o', W + '/player.o', 'src/music/player.s'); run('ca65', '-g', '-I', 'build', '-o', W + '/stub.o', W + '/stub.s')
    AT = 0x1100 - (size(W + '/player.o') - 2156)                                  # the notes at the same place in a page as in the game
    open(W + '/r.cfg', 'w').write(f'MEMORY {{ M: start = {AT}, size = $3000, file = %O; V: start = $CF00, size = $0100; }}\nSEGMENTS {{ MUSICENTRY: load = M, type = rw; MUSIC: load = M, type = rw; MUSICMORE: load = M, type = rw; WEAPONSOUND: load = M, type = rw; MUSICVAR: load = V, type = bss; }}\n')
    run('ld65', '-C', W + '/r.cfg', '-Ln', W + '/r.lbl', '-o', W + '/r.bin', W + '/player.o', 'build/instruments.o', 'build/data.o', W + '/stub.o')
class Player:
    def __init__(self):
        self.lab = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(W + '/r.lbl')}; b = open(W + '/r.bin', 'rb').read()
        ram = [0] * 65536; ram[AT:AT + len(b)] = b; self.m = MPU(); self.mem = self.m.memory = Memory(ram); self.quiet = False; self.cycles = []
    def call(self, name, a=0, x=0, y=0):
        m = self.m; m.pc = self.lab[name]; m.a, m.x, m.y = a, x, y; m.sp = 0xfd; list.__setitem__(self.mem, slice(0x1fe, 0x200), [0xfe, 0xff]); c = m.processorCycles
        while m.pc != 0xffff: m.step()
        return m.processorCycles - c
    def var(self, n, i=0): return self.mem[self.lab[n] + i]
    def poke(self, n, v): self.mem[self.lab[n]] = v
    def start(self, tune=None, mix=0):                                       # None: silence, only the sounds
        self.mem.log = []; self.poke('shot_mode', mix); self.quiet = tune is None; self.call('music_init', 55) if self.quiet else self.call('music_part', tune); w = self.mem.log; self.mem.log = []; return w
    def shot(self, name, dragon=0):
        if name == 'now': return self.call('music_shot', dragon)
        if name == 'boom': return self.call('music_boom', 2)
        a = self.lab['ws_' + name]; return self.call('weapon_shot', a & 255, dragon, a >> 8)
    def step(self):
        self.mem.log = []
        if self.quiet: self.poke('rate', 0); self.mem[self.lab['rate'] + 1] = 0
        self.cycles.append(self.call('music_play')); w = self.mem.log; self.mem.log = []; return w
class Chip:                                                                    # the emulated 6581
    def __init__(self, rate=SR): L = self.L = native.library(); L.sid_direct.argtypes = [ctypes.c_int, ctypes.c_int]; L.sid_reset_(); L.sid_tables_(); L.audio_rate(float(rate)); L.sid_run(20000); self.take()
    def take(self): n = self.L.audio_take(); return np.ctypeslib.as_array(ctypes.cast(self.L.audio_buffer(), ctypes.POINTER(ctypes.c_float)), (n,)).copy()
    def step(self, writes):
        for r, v in writes: self.L.sid_direct(r, v); self.L.sid_run(8)
        self.L.sid_run(9828 - 8 * len(writes)); return self.take()
TABLES = ['inst_wave', 'inst_ad', 'inst_sr', 'inst_pwspeed', 'inst_pwbase']
def patch(p, share=2, music=15, chords=10, shot=15, duck=0, tuned=0, grid=0, kept={}):          # what the demo's mixer does (apply_mix in src/sounds-mixer.s), only with WS_LIVE
    put = lambda n, v: list.__setitem__(p.mem, slice(p.lab[n], p.lab[n] + len(v)), v)
    old = kept.setdefault('all', [list(p.mem[p.lab[n]:p.lab[n] + 33]) for n in TABLES])
    for n, t in zip(TABLES, levels.instruments(*old, music, chords)): put(n, t)
    both = -(-music * chords // 15); put('ws_on', [255 * (music > 0), 255 * (both > 0), 255 * (music > 0)]); put('ws_drum', [levels.drum(music)])
    put('ws_map', levels.shot(shot)); put('ws_most', [shot << 4 | 15]); put('ws_ad', [17 * (shot >= 8)]); put('ws_old', [shot << 4]); put('ws_first', [int(share == 3)]); put('ws_duck', [duck]); put('ws_tuned', [tuned]); put('ws_grid', [grid])
    put('premix_mask', [[1, 0, 0, 0], [1, 0, 1, 0], [1, 1, 1, 0], [1, 1, 1, 0], [1, 1, 1, 0]][share]); put('shot_mode', [int(share < 4 and both > 0)])
KEPT = {}
def begun(tune, mix, skip, scale=0):                                            # a player that has already gone so far (kept: the way there takes time)
    k = tune, mix, skip, scale; p = Player()
    if k not in KEPT:
        p.start(tune, mix); p.poke('music_scale', scale)
        for _ in range(skip): p.step()
        KEPT[k] = list(p.mem)
    list.__setitem__(p.mem, slice(0, 65536), KEPT[k]); p.quiet = tune is None; p.cycles = []; p.mem.log = []; return p
def audio(calls, events, tune=None, mix=0, skip=0):                             # events: {call: [(name, dragon), ...]}
    c = Chip()
    if skip: p = begun(tune, mix, skip); out = [c.step([(r, p.mem[0xd400 + r]) for r in range(25)])]
    else: p = Player(); out = [c.step(p.start(tune, mix))]
    for k in range(calls):
        w = []
        for e in events.get(k, []): p.shot(*e); w += p.mem.log; p.mem.log = []
        out.append(c.step(w + p.step()))
    return np.concatenate(out), p
