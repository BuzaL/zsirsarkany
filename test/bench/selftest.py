# Compares cpu6502.c with py65, instruction by instruction, on random operands: selftest.py [INSTRUCTIONS]
import sys, random, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bench import core, Cpu, ctypes
from py65.devices.mpu6502 import MPU
rnd = random.Random(1); n = int(sys.argv[1]) if len(sys.argv) > 1 else 40000; bad = {}
legal = [o for o in range(1, 256) if MPU.disassemble[o][0] != '???']
class Log(list):                             # remembers what was written, so that memory can be compared and restored
    log = {}
    def __setitem__(self, a, v): self.log.setdefault(a, self[a]); list.__setitem__(self, a, v)
c = Cpu(); s = c.s; mem = Log((a * 7 + (a >> 8) * 13) & 255 for a in range(65536)); s.m[:] = mem; ctypes.memset(s.mark, 1, 65536)
def put(a, v): mem[a] = v; s.m[a] = v
for k in range(n):
    op = rnd.choice(legal); a, x, y, sp = (rnd.randrange(256) for _ in range(4)); p = rnd.choice([0, 1, 128, 2, 64, 65]) | 0x30; pc = 0x3000 + rnd.randrange(256); arg = rnd.randrange(256)
    if op == 0x69 and rnd.random() < .5: p |= 8; a = rnd.randrange(10) * 16 + rnd.randrange(10); arg = rnd.randrange(10) * 16 + rnd.randrange(10)
    put(pc, op); put(pc + 1, arg); put(pc + 2, rnd.choice([0x20, 0x41, 0x7f]))
    m = MPU(memory=mem); m.pc = s.pc = pc; m.a = s.a = a; m.x = s.x = x; m.y = s.y = y; m.sp = s.s = sp; m.p = s.p = p; m.processorCycles = 0; s.cyc = 0; s.bad = 0
    m.step(); core.run(ctypes.byref(s), 1); mask = 0xcf if not p & 8 else 1
    d = [(t, u, v) for t, u, v in (('a', m.a, s.a), ('x', m.x, s.x), ('y', m.y, s.y), ('s', m.sp, s.s), ('pc', m.pc, s.pc), ('cycles', m.processorCycles, s.cyc), ('flags', m.p & mask, s.p & mask)) if u != v]
    d += [('memory', q, mem[q], s.m[q]) for q in mem.log if mem[q] != s.m[q]]
    if d: bad.setdefault(op, []).append(d)
    for q in list(mem.log): s.m[q] = mem[q]
    mem.log.clear(); s.log_n = 0
print(n, 'instructions; differences:', {hex(k): (len(v), v[0]) for k, v in bad.items()} or 'none')
