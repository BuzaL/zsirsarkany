#!/usr/bin/env python3
"""What the variants of the red zone cost: measure.py [variant ...]
raster lines: the zone's own routines on a 6502 simulator, from the memory of the running demo (63 cycles are a line; interrupts and the lines
on which the VIC stops the CPU are not in it, they make it about a tenth more); late frames: from the line's start to its stop, in VICE."""
import os, sys; ROOT = os.path.abspath(os.path.dirname(os.path.abspath(__file__)) + '/../..'); sys.path.insert(0, ROOT + '/test/vicetools')
from play import Vice
from py65.devices.mpu6502 import MPU
B = ROOT + '/build/redzone/redzone'; what = [int(a) for a in sys.argv[1:]] or [5, 1, 2, 3, 4]
def cycles(m, *routines):
    n = 0
    for a in routines:
        c = MPU(memory=m); c.pc = a; c.sp = 0xf0; m[0x1f1] = 0xff; m[0x1f2] = 0xef; c.sp = 0xf0; k = 0       # comes back to $f000
        while c.pc != 0xf000 and k < 60000: c.step(); k += 1
        assert k < 60000; n += c.processorCycles
    return n
v = Vice(B + '-raw.prg', labels=B + '.lbl', sound=False); v.run_to(40); S = v.sym; rts = next(a for a in range(0x810, 0xfff) if v.byte(a, 'ram') == 0x60)
for k, full in [(k, f) for k in what for f in (0, 1)]:
    v.poke('wanted', bytes([k])); v.poke('crowd', bytes([full])); v.run_frames(3); runs = []; cost = []; turn = []
    for loop in range(1 + 2 * full):
        while v.byte('ending') or not v.byte('front_on'): v.run_frames(1)
        f0, l0, n = v.frame, v.byte('lost'), 0
        while not v.byte('ending') and v.byte('front_on'):
            v.run_frames(1); n += 1
            if n % 12 == 0:
                m = list(v.mem(0, 0x10000, 'ram')); m[0xd800:0xdc00] = list(v.mem(0xd800, 0x400, 'io'))
                star = S('stars_update'); pebble = S('pebbles_update'); m[star] = m[pebble] = 0x60          # not the game's own part
                cost.append(cycles(m, S('z_work')) + (cycles(m, S('over_stars'), S('z_pebbles')) if k == 1 else 0))
        runs.append((v.frame - f0, (v.byte('lost') - l0) & 255, v.byte('music_bar'), sum(1 for q in v.mem('r_kind', 30) if q)))
    cost.sort(); print(f'variant {k}, {"as many rocks as at the end of a round" if full else "few rocks"}: raster lines average {sum(cost) / len(cost) / 63:.1f}, most {cost[-1] / 63:.1f}; line on its way: frames, late ones, bar at its end, rocks', runs, flush=True)
v.close()
