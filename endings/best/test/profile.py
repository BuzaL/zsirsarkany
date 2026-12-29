"""Raster lines for every part of a picture (63 cycles each, without the time the interrupts take): profile.py PRG FROM FRAMES
The three longest pictures and the mean and the maximum of every part."""
import sys, os, collections; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shots import Core, labels
prg, first, n = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); c = Core(prg); L = labels(prg); c.run_frames(first); lib = c.L
parts = 'letters_swap director rocks_move rocks_meet letters_move dragon_move puffs_move tremble hs_build hits sparks_draw flash_draw nods_draw heat_draw gold_draw stars_update'.split()
at = {L[p]: p for p in parts if p in L}; at[L['main']] = 'wait'; irq, snd = L['hs_irq'], L['hs_sound']
pics = []; cur = collections.Counter(); part = 'wait'; depth = []; begin = lib.clock_(); t = lib.clock_(); end = t + n * 19656; ram = c.ram; hs = L['hs_frame']; begun = t
while t < end:
    pc = lib.cpu_pc()
    if pc == irq: depth.append('irq')
    elif depth:
        if pc == snd: depth.append('sound')
        elif depth[-1] == 'sound' and ram[pc] == 0x60 and lib.regs_() >> 24 & 255 == sp: depth.pop()
    elif pc in at:
        if pc == L['main'] and part != 'wait': pics.append((t - begun, c.frame, cur)); cur = collections.Counter()
        part = at[pc]
    elif pc == hs: begun = t; cur = collections.Counter()
    if pc == snd and depth and depth[-1] == 'sound': sp = lib.regs_() >> 24 & 255
    rti = depth and ram[pc] == 0x40
    lib.step(); u = lib.clock_(); cur[depth[-1] if depth else part] += u - t; t = u
    if rti: depth.pop()
tot = collections.defaultdict(list)
for _, _, k in pics:
    for p in [*parts, 'irq', 'sound']: tot[p].append(k[p] / 63)
print(len(pics), 'pictures in', n, 'frames'); order = sorted(pics, key=lambda x: -x[0])[:3]
print('%-14s %6s %6s   the longest:' % ('', 'mean', 'most'))
for p in [*parts, 'irq', 'sound']: print('%-14s %6.1f %6.1f   ' % (p, sum(tot[p]) / len(tot[p]), max(tot[p])), *('%5.0f' % (k[p] / 63) for _, _, k in order))
print('whole          %6.1f %6.1f' % (sum(x[0] for x in pics) / len(pics) / 63, order[0][0] / 63))
