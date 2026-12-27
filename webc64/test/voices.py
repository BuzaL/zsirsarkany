"""One voice at a time: the register writes of a recorded game, thinned out to one voice (or the drums' voice 3 with its filter),
played by a small program in VICE and in our core. voices.py DIR FIRST_FRAME FRAMES"""
import sys, os, json, subprocess, numpy as np; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from native import Core, ROOT
d, first, count = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); info = json.load(open(d + '/info.json')); ev = {}
for f, b, *p in json.load(open(info['script'])): ev.setdefault(f, []).append((b, p[0] if p else 2))
c = Core(info['prg'], *info['entry']); log = np.zeros((900000, 2), np.uint32); c.L.sid_log_(log.ctypes.data); marks = []
for f in range(first + count):
    if f >= first: marks.append(c.L.clock_())
    for b, p in ev.get(f, []): c.joy(b, p)
    c.run_frames(1); c.audio()
log = log[:(c.L.sid_log_(None) - log.ctypes.data) // 8]
half = [m + k for m in marks for k in (0, 9828)] + [c.L.clock_()]; state = [0] * 25; ticks = []; i = 0
for t, w in log.tolist():
    if t < half[0]: state[w >> 8 & 31] = w & 255
ticks.append([(r, state[r]) for r in range(25) if r % 7 != 4 or r > 20] + [(r, state[r]) for r in (4, 11, 18)])
for a, b in zip(half, half[1:]): ticks.append([(w >> 8, w & 255) for t, w in log[(log[:, 0] >= a) & (log[:, 0] < b)].tolist() if w >> 8 < 25])
for name, voice in (('voice 1 (melody)', 0), ('voice 2 (chords, laser)', 1), ('voice 3 (bass, drums, filter)', 2), ('all', None)):
    data = bytearray(); used = 0
    for t in ticks:
        x = b''.join(bytes(q) for q in t if voice is None or q[0] > 20 or q[0] // 7 == voice) + b'\xff'
        if len(data) + len(x) > 0xb000: break
        data += x; used += 1
    code = bytes([0x78, 0xa9, 0x34, 0x85, 1, 0xa9, 0, 0x85, 2, 0xa9, 0x10, 0x85, 3, 0xa0, 0])                     # $02/$03 -> data at $1000
    base = 0x80d + len(code); w = lambda line: bytes([0xa9, line, 0xcd, 0x12, 0xd0, 0xd0, 0xfb])
    sub = 0x900; body = bytes([0xa9, 0x35, 0x85, 1]) + w(40) + bytes([0x20, 0, 9]) + bytes([0xa9, 0x35, 0x85, 1]) + w(196) + bytes([0x20, 0, 9])
    body += bytes([0x4c, base & 255, base >> 8])
    nxt = [0xe6, 2, 0xd0, 2, 0xe6, 3]                                                                              # one tick: pairs until $ff
    s = [0xb1, 2, 0xc9, 0xff, 0xf0, 17, 0xaa] + nxt + [0xb1, 2, 0x9d, 0, 0xd4] + nxt; s = s[:5] + [len(s) - 6 + 3] + s[6:] + [0x4c, 0, 9] + nxt + [0x60]
    m = bytearray(0x1000 - 0x801) + data + b'\xff' * 4000; m[0:12] = bytes([0x0b, 8, 0xea, 7, 0x9e]) + b'2061\0\0\0'; m[12:12 + len(code + body)] = code + body; m[0xff:0xff + len(s)] = bytes(s)
    prg = ROOT + '/work/voice.prg'; open(prg, 'wb').write(b'\x01\x08' + m); n = used // 2 - 2
    subprocess.run([sys.executable, ROOT + '/test/capture.py', prg, '-', ROOT + '/work/voice', str(n)], check=True, stdout=subprocess.DEVNULL)
    print('==', name, n, 'frames'); subprocess.run([sys.executable, ROOT + '/test/sound.py', ROOT + '/work/voice'])
