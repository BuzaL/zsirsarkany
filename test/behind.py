#!/usr/bin/env python3
"""Is the program still what it was after some games? Compares the memory with the file: the code and tables behind the I/O
chips, and the music.   python3 test/behind.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [ROOT + '/webc64/test']
from native import Core
AT = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(ROOT + '/build/game.lbl') if l.startswith('al ')}
PIECES = ['BEHIND', 'BEHIND2', 'BEHIND3'] + sorted(n[2:-7] for n in AT if n.startswith('__SHAPE_') and n.endswith('_LOAD__'))
raw = open(ROOT + '/build/game-raw.prg', 'rb').read(); file = lambda a: raw[2 + a - 0x801]; bad = 0
g = Core(ROOT + '/build/zsirsarkany-web.d64'); b = lambda n: int(g.ram[AT[n]])
def tap(j, n=6): g.L.joy_raw(2, j); g.run_frames(n); g.L.joy_raw(2, 0); g.run_frames(8)
def until(f, n=9000):
    while not f() and n: g.run_frames(1); n -= 1
def check(when):
    global bad
    for n in PIECES:
        l, r, s = (AT['__%s_%s__' % (n, k)] for k in ('LOAD', 'RUN', 'SIZE')); d = [hex(r + i) for i in range(s) if g.ram[r + i] != file(l + i) and not AT['copy_dragon'] <= r + i < AT['copy_dragon_end']]
        if d: bad += 1; print('WRONG', when, n, d[:8])
    for a in range(0x1020, AT['patterns']):       # (the player changes some of its own instructions: the same ones each time)
        if g.ram[a] != file(a): seen.setdefault(a, when)
seen = {}
g.run_frames(400); tap(16); until(lambda: b('state') == 4 and not b('fade')); g.run_frames(30); tap(16); until(lambda: b('state') == 0 and b('idle')); check('menu')
for stage in range(5):
    until(lambda: b('state') == 0 and b('idle')); g.run_frames(30); g.ram[AT['set_stage']] = stage; tap(16); until(lambda: b('state') == 1); g.run_frames(300)
    def die(): g.ram[AT['safe']] = 0; g.ram[AT['hp']] = 1; return b('flying') == 0
    until(die); until(lambda: b('state') == 3 and b('scene') == 1); g.run_frames(80); tap(8); g.run_frames(80); tap(4); g.run_frames(80); g.L.set_key(3, 1, 1); g.run_frames(5); g.L.set_key(3, 1, 0)      # yes: once more
    until(lambda: b('state') == 1); g.run_frames(200); check('stage %d, once more' % stage); n = b('music_bar')
    if n >= 54: bad += 1; print('WRONG bar', n)
    until(die); until(lambda: b('state') == 3 and b('scene') == 2); g.run_frames(200); check('stage %d, table' % stage)
    while b('state'): tap(16, 4); g.run_frames(30)
if len(seen) > 4: bad += 1; print('WRONG music program:', {hex(a): w for a, w in seen.items()})
print('behind:', bad, 'wrong'); sys.exit(bad > 0)
