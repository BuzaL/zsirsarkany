#!/usr/bin/env python3
"""The .sid files are what the game plays: every write into the SID chip is compared with those of the game itself, which runs in the browser version's
emulator core. The game has the levels of music and chords from tools/sounds/valasztas.json, the .sid files those the music was composed with: here they get the game's.
python3 test/music.py   (after make all sid, and make build/core.so in webc64)"""
import os, sys, ctypes, glob
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [ROOT + '/webc64/test', ROOT + '/tools']
from native import Core
from sidrun import Sid
bad = 0
def say(ok, text): global bad; bad += not ok; print('ok   ' if ok else 'WRONG', text, flush=True)
labels = lambda f: {l.split()[2][1:]: int(l.split()[1], 16) for l in open(f'{ROOT}/build/{f}.lbl') if l.startswith('al ')}
AT = labels('game'); RTS = 0x60
class Game(Core):
    def __init__(self):
        super().__init__(ROOT + '/build/zsirsarkany-web.d64'); self.buf = np.zeros((4000, 2), np.uint32); self.log = []
        self.run(400); self.first = self.log[:]; self.tap(16); self.until(lambda: self.b('state') == 4 and not self.b('fade')); self.run(30); self.tap(16); self.until(lambda: self.b('state') == 0 and self.b('idle'))
        for n in ('sfx_play', 'weapon_shot', 'music_boom'): self.ram[AT[n]] = RTS      # only the music
        self.ram[AT['vortex_eats']:AT['vortex_eats'] + 2] = [0x38, RTS]                        # sec, rts: never
    def b(self, n): return int(self.ram[AT[n]])
    def run(self, n=1):
        for _ in range(n):
            self.L.sid_log_(self.buf.ctypes.data); self.run_frames(1); k = (self.L.sid_log_(None) - self.buf.ctypes.data) // 8; self.log += [(int(v) >> 8, int(v) & 255) for v in self.buf[:k, 1]]
    def tap(self, j, n=6): self.L.joy_raw(2, j); self.run(n); self.L.joy_raw(2, 0); self.run(8)
    def until(self, f, n=9000):
        while not f() and n: self.run(1); n -= 1
        assert n, 'the game does not get there'
CLEAR = [(24 - i, 0) for i in range(25)] + [(24, 0x1f)]                                    # how music_init begins
def tunes(log):                                                                             # the writes of each tune that has begun
    at = [i for i in range(len(log)) if log[i] == CLEAR[0] and log[i:i + 26] == CLEAR]; return [log[a:b] for a, b in zip(at, at[1:] + [len(log)])]
def same(name, game, sid, least, again=False):                                                          # (without the fast loader the game turns the volume down while it loads)
    game, sid = [[w for w in x if w[0] != 24] for x in (game, sid)]
    n = min(len(game), len(sid)); d = next((i for i in range(n) if game[i] != sid[i]), n)
    if again and d < n: print(f'      {name}: {d} of {n} writes the same; once more with another beginning'); return False
    say(d == n and n >= least, f'{name}: {d} of {n} writes the same as in the game' + ('' if d == n else f': {game[d:d+4]} {sid[d:d+4]}')); return True
def levels(s):                                                                              # five tables, and the drums' least sustain ("ora #$40" in player.s)
    raw, there = open(ROOT + '/build/game-raw.prg', 'rb').read(), labels('zsirsarkany'); put = lambda a, b: [list.__setitem__(s.mem, a + i, v) for i, v in enumerate(b)]
    for n in ('inst_wave', 'inst_ad', 'inst_sr', 'inst_pwspeed', 'inst_pwbase'): put(there[n], raw[AT[n] - 0x7ff:][:33])
    drum = [a for a in range(there['borrowed'], there['borrowed'] + 90) if s.mem[a:a + 2] == [0x09, 0x40]]; assert len(drum) == 1; put(drum[0] + 1, raw[AT['drum_least'] - 0x7ff:][:1]); return s
def sid(song, seconds, path=ROOT + '/build/zsirsarkany.sid', game=True):
    s = Sid(path); game and levels(s); s.init(song - 1); out = list(s.writes)
    for _ in range(int(seconds * s.HZ)): out += s.play()[1]
    return tunes(out)[-1]
def fall(seconds):
    s = levels(Sid(ROOT + '/build/zsirsarkany.sid')); s.init(0); out = s.call(labels('zsirsarkany')['tune_fall'])[1]
    for _ in range(int(seconds * s.HZ)): out = out + s.play()[1]
    return tunes(out)[-1]

if __name__ == '__main__':
    g = Game(); s = Sid(ROOT + '/build/zsirsarkany.sid'); s.init(9); own = s.writes[:]
    for _ in range(1400): own += s.play()[1]
    begin = lambda x: x[len(x) - x[::-1].index((24, 15)):]; hush = [(4, 0), (11, 0), (18, 0)]; a, own = begin(g.first), begin(own)
    k = next((i for i in range(len(a)) if a[i:i + 3] == hush), len(a)); same('language menu', a[:k], own, 2000)   # (until it is silent for the first time)
    if '--quick' in sys.argv: sys.exit(bool(bad))
    # Where LOAD takes no time the hole's file comes within one picture, and the music makes up for it at once. If a bar of the third stage begins just then, it
    # gets faster two calls later than in the .sid: then the same round once more
    todo = [(0, 1, 1), (1, 1, 2), (2, 1, 3), (2, 0, 11), (2, 2, 12), (3, 1, 4), (4, 1, 5)]; tried = 0
    while todo:
        stage, level, song = todo[0]
        g.until(lambda: g.b('state') == 0 and g.b('idle')); g.run(100 + 17 * tried); g.ram[AT['set_stage']] = stage; g.ram[AT['set_level']] = level; menu = tunes(g.log)[-1]
        if song == 1: same('menu', menu, sid(9, 30), 8000)
        g.log = []; g.tap(16); g.until(lambda: g.b('state') == 1 and g.b('music_bar') < 9); end = 60 if stage == 4 else 54
        def alive():
            for n, v in (('safe', 60), ('hp', 40), ('ship_xh', 24)): g.ram[AT[n]] = v
            return g.b('music_bar') >= 38 or g.b('music_section') == 6
        if song in (3, 5, 11, 12):                                                          # to the end: through the field twice, or the whole vortex
            again = lambda: (alive(), g.b('music_bar') >= (53 if stage == 2 else 58))[1]; g.until(again, 6000)
        else: g.until(alive, 6000)
        got = max(tunes(g.log), key=len); good = same(f'stage {stage + 1}, mode {level}, up to bar {g.b("music_bar") + 1}', got, sid(song, 80), 40000, stage == 2 and tried < 2)
        def die(): g.ram[AT['safe']] = 0; g.ram[AT['hp']] = 1; return g.b('flying') == 0
        g.log = []; g.until(die); g.until(lambda: g.b('state') == 3 and g.b('scene') >= 1); g.run(200)
        if song == 1: g.run(500); same('everybody falls, silence, the sad tune', tunes(g.log)[-1], fall(12), 8000)
        n = 200
        while g.b('state') and n: g.tap(16, 4); g.run(30); n -= 1
        g.log = g.log[-60000:]; tried = 0 if good else tried + 1; good and todo.pop(0)
    sys.exit(bool(bad))
