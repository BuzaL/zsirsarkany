#!/usr/bin/env python3
"""The arrival and the farewell in one file, because they have so much in common: the planet, the sprites, much of their program.
    join.py OUT-raw.prg ARRIVE-raw.prg ARRIVE.lbl BYE-raw.prg BYE.lbl
Their memory is laid out so that whatever is different lies in different places (arrive.cfg, bye.cfg). The first one's "farewell_: jmp" gets the second one's start."""
import sys; out, a, al, b, bl = sys.argv[1:]
def image(f): d = open(f, 'rb').read(); s = d[0] | d[1] << 8; return bytes(s) + d[2:]
def label(f, n): return [int(l.split()[1], 16) for l in open(f) if l.split()[2] == '.' + n]
A, B = image(a), image(b); assert len(A) == len(B); at, = label(al, 'farewell_'); start = [v for v in label(bl, 'start') if 0x4000 <= v < 0x6000]; assert len(start) == 1 and A[at:at + 3] == b'\x4c\xff\xff'
A = A[:at + 1] + start[0].to_bytes(2, 'little') + A[at + 3:]; B = bytes(0x810) + B[0x810:]       # (the line that starts it is the first one's)
bad = [i for i in range(len(A)) if A[i] and B[i] and A[i] != B[i]]; assert not bad, 'different bytes at ' + ', '.join(hex(v) for v in bad[:8]) + f' ({len(bad)})'
one = sum(1 for i in range(0x2450, len(A)) if A[i] and A[i] == B[i]); open(out, 'wb').write(b'\x01\x08' + bytes(x or y for x, y in zip(A, B))[0x801:]); print(f'{out}: {one} bytes in both')
