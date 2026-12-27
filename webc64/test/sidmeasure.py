"""Plays register experiments on VICE's 6581 and keeps its output, one value per cycle: work/sidm.npz"""
import sys, os, json, numpy as np; sys.path.insert(0, '/home/claude/zsir64/test/vicetools')
from play import Vice
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
prg = ROOT + '/work/idle.prg'                     # sei : lda #$35 : sta 1 : jmp *
open(prg, 'wb').write(b'\x01\x08\x0b\x08\xea\x07\x9e2061\0\0\0' + bytes([0x78, 0xa9, 0x35, 0x85, 1, 0x4c, 0x12, 0x08]))
exps = []                                         # (name, frames, [(register, value), ...])
V1 = lambda f, pw, ctrl, ad=0, sr=0xf0: [(0, f & 255), (1, f >> 8), (2, pw & 255), (3, pw >> 8), (5, ad), (6, sr), (4, ctrl)]
def E(name, frames, regs):
    if (4, 0x41) in regs or (4, 0x21) in regs or (4, 0x11) in regs or (4, 0x81) in regs: exps.append(['-', 3, [(4, 0x40), (6, 0)]])   # let the envelope fall to 0 first
    exps.append([name, frames, regs])
E('off', 3, [(4, 8), (11, 8), (18, 8)] + [(i, 0) for i in range(24)] + [(0x18, 0)])
for vol in (0, 1, 2, 4, 8, 12, 15): E('vol%d' % vol, 1, [(0x18, vol)])
E('gate', 6, V1(0, 0, 0x41))                      # level fff
for s in (12, 8, 4, 2, 1, 0): E('sus%d' % s, 8, [(4, 0x40), (6, s << 4), (4, 0x41)])
E('low', 8, V1(0, 0xfff, 0x41, 0, 0xf0))
E('saw', 6, V1(2000, 0, 0x21)); E('tri', 6, V1(2000, 0, 0x11)); E('pul', 6, V1(2000, 0x800, 0x41)); E('noi', 6, V1(9000, 0, 0x81)); E('pul4', 6, V1(2000, 0x800, 0x41, 0, 0x40))
FC = list(range(0, 2048, 64)) + [2047]
for amp, sr in (('hi', 0xf0), ('lo', 0x40)):
    E(amp + '-set', 5, V1(2000, 0x800, 0x41, 0, sr) + [(0x17, 0x01), (0x18, 0x1f)])
    for fc in FC: E('%s-lp-%d' % (amp, fc), 3, [(0x15, fc & 7), (0x16, fc >> 3)])
    for res in (4, 8, 12, 15):
        for fc in (256, 512, 768, 1024, 1536): E('%s-lp-%d-r%d' % (amp, fc, res), 3, [(0x17, res << 4 | 1), (0x15, fc & 7), (0x16, fc >> 3)])
    for mode, nm in ((0x20, 'bp'), (0x40, 'hp'), (0x70, 'all')):
        for fc in (512, 1024, 1536): E('%s-%s-%d' % (amp, nm, fc), 3, [(0x17, 0x01), (0x18, mode | 15), (0x15, 0), (0x16, fc >> 3)])
E('three', 5, V1(2000, 0x800, 0x41) + [(7 + r, x) for r, x in V1(3011, 0x800, 0x41)] + [(14 + r, x) for r, x in V1(1303, 0x400, 0x41)] + [(0x17, 0), (0x18, 15)])
for fc in (512, 1024, 1536): E('three-lp-%d' % fc, 4, [(0x17, 7), (0x18, 0x1f), (0x16, fc >> 3)])
vc = Vice(prg, entry=0x80d, raw_audio=ROOT + '/work/sidm.raw'); at = []; 
try:
    vc.run_frames(3)
    for name, n, regs in exps:
        t = vc.clock() - vc._raw_clk
        for r, x in regs: vc.poke(0xd400 + r, x)
        at.append(t); vc.run_frames(n)
    at.append(vc.clock() - vc._raw_clk)
finally: vc.close()
raw = np.fromfile(ROOT + '/work/sidm.raw', np.int16); print(len(raw), at[-1])
np.savez_compressed(ROOT + '/work/sidm.npz', raw=raw[at[0]:at[-1]], at=np.array(at) - at[0]); json.dump(exps, open(ROOT + '/work/sidm.json', 'w'))
for (name, n, r), a, b in list(zip(exps, at, at[1:]))[:24]: x = raw[(a + b) // 2:b]; print(name, 'mean %.0f min %d max %d' % (x.mean(), x.min(), x.max()))
