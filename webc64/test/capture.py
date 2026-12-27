"""Records what VICE does with a program and timed joystick input: every picture, some memory, the sound.
capture.py PRG SCRIPT.json OUTDIR FRAMES"""
import sys, os, json, numpy as np
sys.path.insert(0, os.environ.get('VICETOOLS', '/home/claude/zsir64/test/vicetools'))
from play import Vice, Script
class V(Vice):
    at_entry = None
    def _advance_to(self, lo, hi):
        if self.at_entry is None: r = self.regs(); self.at_entry = [r['LIN'], r['CYC']]
        super()._advance_to(lo, hi)
prg, script, out, n = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]); os.makedirs(out, exist_ok=True)
s = Script(None if script == '-' else script) if script != '-' else Script([])
vc = V(prg, raw_audio=out + '/sid.raw', extra=['-VICIIfilter', '0'])
pix = np.lib.format.open_memmap(out + '/pix.npy', 'w+', np.uint8, (n + 1, 272, 384))
mem = np.lib.format.open_memmap(out + '/low.npy', 'w+', np.uint8, (n + 1, 0x200 + 0x700)); info = []
try:
    for f in range(n + 1):
        w, h, p = vc.pixels(); pix[f] = np.frombuffer(p, np.uint8).reshape(h, w)
        mem[f, :0x200] = np.frombuffer(vc.mem(0, 0x200, 'ram'), np.uint8); mem[f, 0x200:] = np.frombuffer(vc.mem(0xc800, 0x700, 'ram'), np.uint8)
        r = vc.regs(); info.append([vc.pc, r['LIN'], r['CYC']])
        if f < n: s.apply(vc); vc.run_frames(1)
    clk = vc.clock()
finally: vc.close()
json.dump({'entry': vc.at_entry, 'entry_clock': vc.entry_clock, 'raw_clock': vc._raw_clk, 'last_clock': clk, 'stops': info, 'prg': prg, 'script': script}, open(out + '/info.json', 'w'))
print(vc.at_entry, n)
