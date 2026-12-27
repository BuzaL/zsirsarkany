"""Every opcode (without the unstable ones, jumps and JAM) with random registers, flags and operands, in VICE and in our core."""
import sys, os, random; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, '/home/claude/zsir64/test/vicetools')
from native import Core, ROOT
from play import Vice
R = random.Random(int((sys.argv + ["7"])[1])); L = [0] * 256
for op in range(256):
    lo, cc = op & 31, op & 3
    L[op] = 3 if lo in (0x19, 0x1b) or lo >= 0x1c or 0xc <= lo <= 0xf else 1 if lo in (0x8, 0x18, 0x1a, 0x0a) else 2
skip = {0x00, 0x20, 0x40, 0x60, 0x4c, 0x6c, 0x9a, 0xba, 0x08, 0x28, 0x48, 0x68, 0x58, 0x78, 0x8b, 0xab, 0x93, 0x9f, 0x9b, 0x9c, 0x9e, 0xbb} | {o for o in range(256) if o & 31 == 0x12 or o in (2, 0x22, 0x42, 0x62)} | {o for o in range(256) if o & 31 == 0x10}
code = bytearray(); res = 0x4000; rounds = 0
out = lambda *b: code.extend(b)
out(0x78, 0xa9, 0x35, 0x85, 1)
tests = [o for _ in range(3) for o in range(256) if o not in skip]; start = 0x080d
for o in tests:
    z = R.randrange(0x20, 0xe0)
    out(0xa9, R.randrange(256), 0x85, z, 0xa9, R.randrange(0x30, 0x38), 0x85, z + 1)                         # zero page: data and a pointer to $3xxx
    x = R.choice((0, 1, 5, 0x10, 0xff)) if o & 31 not in (1, 3, 0x14, 0x15, 0x16, 0x17) else R.randrange(0, 4)
    p = (z - (x if o & 31 in (1, 3) else 0)) & 255
    out(0xa9, R.choice((0, 1, 8, 9, 0x40, 0x41, 0x48, 0x49, 0xc3, 0x82)) | 0x34, 0x48, 0xa9, R.randrange(256), 0xa2, x, 0xa0, R.randrange(256), 0x28, o)
    if L[o] == 2: out(p if o & 31 not in (0, 2, 9, 0xb) else R.randrange(256))
    if L[o] == 3: out(R.randrange(256), R.randrange(0x30, 0x37))
    out(0x08, 0xd8, 0x8d, res & 255, res >> 8, 0x8e, res + 1 & 255, res + 1 >> 8, 0x8c, res + 2 & 255, res + 2 >> 8, 0x68, 0x8d, res + 3 & 255, res + 3 >> 8, 0xad, 4, 0xdc); out(0x8d, res + 4 & 255, res + 4 >> 8); res += 5
code_at = 0x5000; code += bytes([0xee, 0x20, 0xd0, 0x4c, (code_at + len(code)) & 255, (code_at + len(code)) >> 8])
m = bytearray(code_at - 0x801 + len(code)); m[0:12] = bytes([0x0b, 8, 0xea, 7, 0x9e]) + b'2061\0\0\0'; m[12:15] = bytes([0x4c, 0, 0x50])
for i in range(0x3000, 0x3900): m[i - 0x801] = R.randrange(256)
m[code_at - 0x801:] = code; prg = ROOT + '/work/ops.prg'; open(prg, 'wb').write(b'\x01\x08' + m); assert res < 0x5000 and code_at + len(code) < 0xd000, (hex(res), hex(code_at + len(code)))
v = Vice(prg, entry=0x80d, sound=False); v.run_frames(12); a = v.mem(0, 65536, 'ram'); pcv = v.regs()['PC']; v.close(); c = Core(prg, 294, 35); c.run_frames(12); b = bytes(c.ram)
bad = {}
for k, o in enumerate(tests):
    q = 0x4000 + 5 * k; da, db = a[q:q + 4], b[q:q + 4]
    if da != db: bad.setdefault(o, (da.hex(), db.hex()))
print('tests', len(tests), 'opcodes', len(set(tests)), 'different results:', {hex(o): x for o, x in bad.items()}, 'stored data differ:', sum(a[i] != b[i] for i in range(0x3000, 0x3900)), 'code done', hex(pcv), hex(c.L.cpu_pc()))
t = lambda m, k: m[0x4000 + 5 * k + 4]                                                                       # timer A of CIA 1 after each test: its steps are the cycles used
print('cycle counts different:', sorted({hex(tests[k]) for k in range(1, len(tests)) if (t(a, k - 1) - t(a, k)) & 255 != (t(b, k - 1) - t(b, k)) & 255}))
