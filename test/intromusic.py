#!/usr/bin/env python3
"""The tune of the language menu while the introduction is read (src/intro.s, tools/tunefix.js), in VICE with our stand-in 1541, by FAST START.
    python3 test/intromusic.py [fast kernal]        kernal: a drive that does not run our program"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); BUILD = ROOT + '/build'; sys.path[:0] = [HERE + '/drive', HERE]; bad = 0; asked = sys.argv[1:]; sys.argv = sys.argv[:1] + ['x']
import drive
drive.BUILD = BUILD; drive.DISK = BUILD + '/zsirsarkany.d64'
from drive import *
import globe
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
M, G, I = (load_labels(f'{BUILD}/{n}.lbl') for n in ('globe', 'game', 'intro')); UP = 0xe200 - 0xc600
prg = open(BUILD + '/tune-fix.prg', 'rb').read(); a = M['__TUNE_LOAD__'] - 0x801 + 2; CODE = prg[a:a + M['t_left'] - 0xc600]
def deaf(): b = open(stub(), 'rb').read(); f = WORK + '/deaf.bin'; open(f, 'wb').write(b.replace(b'\x6c\x52\x00', b'\x60\xea\xea')); return f
def run(what, **kw):
    l = Load(disk=globe.saved(drive.DISK, 1), prg=BUILD + '/start.prg', wait=170, **kw); v = l.v; v.joy(0, 1); v.joy(0, 2); began = None; clocks = []; seen = set(); t = v.clock()
    for k in range(30000):
        v.run_frames(1)
        if v.mem(0xfffe, 2, 'ram') != I['irq'].to_bytes(2, 'little') or v.mem(0xe200, len(CODE), 'ram') != CODE: continue
        if began is None: began = v.clock(); say(v.byte(M['t_instr'] + UP + 2, 'ram') < 16, f'{what}: the tune begins after {(began - t) / CPU_HZ:.1f} s, its instrument {v.byte(M["t_instr"] + UP + 2, "ram")}')
        clocks.append(v.byte(M['t_clock'] + UP, 'ram')); seen.add(tuple(v.mem(M['t_at_lo'] + UP, 3, 'ram')))
        if len(clocks) == 1500: break
    late = [i for i in range(1, len(clocks)) if (clocks[i] - clocks[i - 1]) & 255 not in (0, 1, 2)]; total = sum((clocks[i] - clocks[i - 1]) & 255 for i in range(1, len(clocks)))
    say(len(clocks) == 1500 and not late and total > 1490, f'{what}: {total} of {len(clocks) - 1} pictures with a step of the tune, {len(seen)} different notes'); say(len(seen) > 100, f'{what}: it goes on')
    v.poke(I['through'], b'\1')
    for k in range(2000):
        v.run_frames(1)
        if v.byte(1) == 0x35 and v.byte(0xd01a, 'io') & 1 and v.byte(G['state']) == 4 and v.mem(0xfffe, 2, 'ram') == G['irq'].to_bytes(2, 'little'): break
    say(k < 1999, f'{what}: the game begins'); l.close()
if 'kernal' not in asked: run('the fast loader')
if 'fast' not in asked: run('the KERNAL', stubrom=deaf())
print(bad, 'wrong'); sys.exit(bad > 0)
