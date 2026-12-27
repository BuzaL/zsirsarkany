"""Stops VICE and our core at the first instruction of every raster line and shows where they part. SKIP=frames lines.py PRG LINES [SCRIPT]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, '/home/claude/zsir64/test/vicetools')
from native import Core
from play import Vice, STOP_LINE, LINES
class V(Vice):
    e = None
    def _advance_to(self, lo, hi):
        if self.e is None: r = self.regs(); self.e = [r['LIN'], r['CYC']]
        super()._advance_to(lo, hi)
if __name__ == '__main__':
    vc = V(sys.argv[1], sound=False); o = vc.e[0] * 63 + vc.e[1] 
    c = Core(sys.argv[1], o // 63, o % 63); shown = 0
    r = vc.regs(); print('start', hex(r['PC']), r['LIN'], r['CYC'], '|', hex(c.L.cpu_pc()), c.L.line(), c.L.cycle())
    skip = int(os.environ.get('SKIP', 0)); ev = {}
    if len(sys.argv) > 3:
        import json
        for f, b, *p in json.load(open(sys.argv[3])): ev.setdefault(f, []).append((b, p[0] if p else 2))
    for f in range(skip):
        for b, p in ev.get(f, []): vc.joy(b, p); c.joy(b, p)
        vc.run_frames(1); c.run_frames(1)
    r = vc.regs(); line = r['LIN']; last = None
    for k in range(int(sys.argv[2])):
        line = (line + 1) % 312; vc._advance_to(line, line); r = vc.regs(); a = [r['PC'], r['LIN'], r['CYC'], r['A'], r['X'], r['Y'], r['SP']]
        while c.L.line() != line: c.L.step()
        g = c.L.regs_() & 0xffffffff; b = [c.L.cpu_pc(), c.L.line(), c.L.cycle(), g & 255, g >> 8 & 255, g >> 16 & 255, g >> 24]
        if a != b and k >= int(os.environ.get("FROM", 0)): print(k, 'VICE', [hex(a[0])] + a[1:], 'ours', [hex(b[0])] + b[1:], 'line before', last); shown += 1
        if shown > 8: break
        last = [hex(a[0])] + a[1:]
    print('compared', k + 1, 'lines'); vc.close()
