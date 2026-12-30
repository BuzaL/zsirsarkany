#!/usr/bin/env python3
"""The same moment of a round with the old and with the new drawings: the machine is copied, the copy gets the sprites and characters of another build into its memory, both go on for a few frames.
    ugyanaz.py OUTDIR NEWBUILD       NEWBUILD: the build folder of the project with uj/ and valtozasok.patch in it"""
import os, sys, re; OUT, NEW = sys.argv[1], sys.argv[2]; HERE = os.path.dirname(os.path.abspath(__file__)); os.makedirs(OUT, exist_ok=True)
src = open(HERE + '/kepek.py').read(); src = src[:src.index("if 'game' in WHAT:\n    part(lambda: menu")]; sys.argv = ['kepek.py', OUT, 'none']; exec(compile(src.replace('__file__', repr(HERE + '/kepek.py')), 'kepek.py', 'exec'))
C = {k: int(v) for k, v in re.findall(r'^(\w+) = (\d+)', open(NEW + '/gfx.inc').read(), re.M)}
def patch():
    m = g.ram; n = C['DRAGON_FRAMES']; d = np.fromfile(NEW + '/dragons.bin', np.uint8)[:n * 63].reshape(3, n, 21).transpose(1, 2, 0).reshape(n, 63)
    for i in range(n): m[0xd000 + i * 64:0xd000 + i * 64 + 63] = d[i]
    s = np.fromfile(NEW + '/sprites.bin', np.uint8); b = C['SPR_BIG'] - C['SPR_FLAME']; s = s[:b * 63].reshape(3, b, 21).transpose(1, 2, 0).reshape(b, 63)
    for i in range(b): m[0x6400 + i * 64:0x6400 + i * 64 + 63] = s[i]
    c = np.fromfile(NEW + '/chars.bin', np.uint8)
    for n in ('live_id', 'live_old'): g.poke(n, 255, 255, 255, 255)            # (which pictures are ready)
    for k in range(4): m[0x4000 + k * 0x800 + 8:0x4000 + k * 0x800 + C['CH_SLOT'] * 8] = c[8:C['CH_SLOT'] * 8]
def both(name, frames=14, joy=0):
    for tag in 'eu':
        def go():
            if tag == 'u': patch()
            g.L.joy_raw(2, joy); [(alive(), g.run_frames(1)) for _ in range(frames)]; save(g, f'{name}_{tag}')
        part(go)
def kinds(): r = g.ram[G['r_kind']:G['r_kind'] + 30]; x = g.ram[G['r_xh']:G['r_xh'] + 30]; return [int(k) for k, p in zip(r, x) if 35 < p < 165]
def scene(name, stage, colour, want, lots=False, least=0):
    def go():
        begin(stage, 0, colour=colour, level=2)
        for i in range(400):
            if lots: g.poke('m_drop', 50); g.poke('m_shield', 90); g.poke('m_bomb', 160); g.poke('hp', 38); g.poke('bombs', 0)
            ride(7)
            if i > least and want(kinds()): both(name, joy=FIRE if name[0] == 's' else 0); break
        else: print(name, 'not found')
    part(go)
for n, c in enumerate((0, 1, 4, 3, 6, 11)): scene(f'sarkany{c}', 1, c, lambda k: len(k) > 4 and 4 in k, least=60)
scene('felszed', 1, 0, lambda k: {10, 11, 12} <= set(k), True); scene('felszed2', 1, 10, lambda k: {10, 11, 12} <= set(k), True)
scene('kavics', 1, 0, lambda k: int((g.ram[G['pb_on']:G['pb_on'] + 13] > 0).sum()) > 10, least=150)
