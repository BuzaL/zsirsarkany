"""Writes a C64 program that keeps storing random values in chosen VIC registers, all over the picture.
fuzzprg.py OUT.prg SEED REG[,REG...] [fixed REG=VALUE ...]"""
import sys, random
out, seed, regs = sys.argv[1], int(sys.argv[2]), [int(x, 16) for x in sys.argv[3].split(',')]
R = random.Random(seed); init = {0x11: 0x1b, 0x16: 8, 0x18: 0x12, 0x15: 0, 0x17: 0, 0x1a: 0, 0x1b: 0, 0x1c: 0, 0x1d: 0, 0x10: 0}
for i in range(8): init[2 * i] = 30 + 28 * i; init[2 * i + 1] = 60 + 20 * i
for i in range(0x20, 0x2f): init[i] = R.randrange(16)
mask = {}
for a in sys.argv[4:]:
    k, val = a.split('='); 
    if k.startswith('m'): mask[int(k[1:], 16)] = int(val, 16)       # m11=07: only these bits change
    else: init[int(k, 16)] = int(val, 16)
c = bytearray(); org = 0x080d
def b(*x): c.extend(x)
b(0x78, 0xa9, 0x35, 0x85, 1, 0xa9, 0x7f, 0x8d, 0x0d, 0xdc, 0xad, 0x0d, 0xdc, 0xa9, 6, 0x8d, 0, 0xdd, 0xa9, 0x3f, 0x8d, 2, 0xdd)
b(0xa2, 0); a = org + len(c)                                          # colour RAM
b(0xbd, 0, 0x90)
for p in range(4): b(0xbd, 0, 0x90 + p, 0x9d, 0, 0xd8 + p)
b(0xe8, 0xd0, (a - (org + len(c) + 3)) & 255)
for r, val in init.items(): b(0xa9, val, 0x8d, r, 0xd0)
b(0xa2, 0); loop = org + len(c)
b(0xbd, 0, 0x20); sm = org + len(c) + 6 + 1; b(0x8d, sm & 255, sm >> 8, 0xbd, 0, 0x30, 0x8d, 0, 0xd0, 0xe8, 0xd0, (loop - (org + len(c) + 12)) & 255)
b(0xee, loop + 2 & 255, loop + 2 >> 8, 0xee, loop + 8 & 255, loop + 8 >> 8, 0xad, loop + 2 & 255, loop + 2 >> 8, 0xc9, 0x30, 0xd0, 10)
b(0xa9, 0x20, 0x8d, loop + 2 & 255, loop + 2 >> 8, 0xa9, 0x30, 0x8d, loop + 8 & 255, loop + 8 >> 8, 0x4c, loop & 255, loop >> 8)
m = bytearray(0x9400 - 0x801); basic = bytes([0x0b, 8, 0xea, 7, 0x9e]) + b'2061\0\0\0'
m[0:len(basic)] = basic; m[org - 0x801:org - 0x801 + len(c)] = c
for i in range(4096): r = R.choice(regs); m[0x2000 - 0x801 + i] = r; q = mask.get(r, 255); m[0x3000 - 0x801 + i] = (R.randrange(256) & q) | (init.get(r, 0) & ~q)
for i in range(0x4000, 0x9400): m[i - 0x801] = R.randrange(256)
open(out, 'wb').write(b'\x01\x08' + m)
