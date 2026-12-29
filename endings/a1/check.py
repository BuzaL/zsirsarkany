#!/usr/bin/env python3
"""Does A1 keep to docs/BEFEJEZES.md? Runs build/end-a1-raw.prg (make end-a1) in VICE.   check.py [end] [fire] [junk]
end, fire: the game's bundle $0158-$07FF must be the same when the film ends by itself or with fire (but for film_skip), and the stack must not grow into it.
junk: what tools/film.js leaves out (long rows of zeros) and what nobody loads is filled with junk; the pictures must be the same as without."""
import sys, os, random; ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0, ROOT + '/test/vicetools')
from play import Vice
FILM, BUNDLE, SIZE, STACK, SKIP = ROOT + '/build/end-a1-raw', 0x158, 0x6a8, 0x58, 0x1ed; rnd = random.Random(1); noise = lambda n: bytes(rnd.randrange(256) for _ in range(n))
def start():                                    # up to the film's own first instruction, behind the stub that stands for the loader
    first = [int(l.split()[1], 16) for l in open(FILM + '.lbl') if l.split()[2] == '.start' and 0x6000 <= int(l.split()[1], 16) < 0x6800][0]
    v = Vice(FILM + '.prg', sound=False, timeout=60); v.run_until(first); return v
def run(fire=None):
    v = start(); junk = bytearray(noise(SIZE)); junk[0x200 - BUNDLE:0x210 - BUNDLE] = v.mem(0x200, 16); v.poke(BUNDLE, junk); v.poke(0x100, b'\xa5' * STACK)
    if fire: v.run_to(fire); v.joy(16)
    v.run_until(0x200); m = v.mem(BUNDLE, SIZE); bad = [i + BUNDLE for i in range(SIZE) if m[i] != junk[i] and i + BUNDLE != SKIP]
    st = v.mem(0x100, STACK); used = STACK - next(i for i in range(STACK) if st[i] != 0xa5); r = v.regs()
    print('fire at', fire, ': film_skip', v.byte(SKIP), 'bundle changed at', [hex(b) for b in bad[:5]], len(bad), 'stack used', used, 'of', STACK, ', $01 =', hex(r['01']), 'interrupts off:', bool(r['FL'] & 4)); v.close(); assert not bad and used < STACK
def pictures(dirty):
    v, out = start(), []
    if dirty:
        raw = open(FILM + '.prg', 'rb').read()[2:]; mem = bytearray(0x801) + raw + bytes(0x10000 - 0x801 - len(raw)); mem[0x3d00:0x4000] = b'x' * 0x300; a = 0x801; v.poke(2, noise(0xfe))
        while a < 0x10000:
            b = a
            while b < 0x10000 and not mem[b]: b += 1
            if b - a >= 512: v.poke(a, noise(b - a), 'ram'); print('junk at %04x-%04x' % (a, b - 1), end=' ')
            a = b + 1
        print()
    for f in range(60, 2800, 45): v.run_to(f); out.append((f, v.rgb()[2]))
    v.close(); return out
if __name__ == '__main__':
    what = sys.argv[1:] or ['end', 'fire', 'junk']
    if 'end' in what: run()
    if 'fire' in what: [run(f) for f in (200, 900, 2300)]
    if 'junk' in what: bad = [a[0] for a, b in zip(pictures(False), pictures(True)) if a[1] != b[1]]; print('pictures that are different with junk in the memory:', bad); assert not bad
