#!/usr/bin/env python3
"""Does A2 keep to docs/BEFEJEZES.md, and are its stars where they should be? Runs build/end-a2-raw.prg (make end-a2) in VICE.   check.py [end] [fire] [junk] [stars]
end, fire, junk: as in ../a1/check.py. stars: while the ground rises every star must be shown in every picture; and no picture may come too late."""
import sys, os, re; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + '/../a1')
import check
import numpy as np
check.FILM = check.ROOT + '/build/end-a2-raw'; LAB = {}; noise, Vice = check.noise, check.Vice
for l in open(check.FILM + '.lbl'): _, a, n = l.split(); LAB.setdefault(n[1:], int(a, 16))
TEXT, END = LAB['film_text'], 1976
def start(): v = Vice(check.FILM + '.prg', sound=False, timeout=120, palette='colodore'); v.run_until(LAB['start']); return v
check.start = start
def pictures(dirty):
    v, out = start(), []
    if dirty:
        raw = open(check.FILM + '.prg', 'rb').read()[2:]; mem = bytearray(0x801) + raw + bytes(0x10000 - 0x801 - len(raw)); mem[0xc000:0xc100] = bytes(0x100); mem[0xd000:0xd700] = b'\1' * 0x700; a = 0x801; v.poke(2, noise(0xfe)); text = open(check.ROOT + '/build/end-a2-text.bin', 'rb').read()
        while a < 0x10000:
            b = a
            while b < 0x10000 and not mem[b]: b += 1
            if b - a >= 512: v.poke(a, noise(b - a), 'ram'); print('junk at %04x-%04x' % (a, b - 1), end=' ')
            a = b + 1
        v.poke(TEXT, text); print()
    for f in range(30, END, 30): v.run_to(f); out.append((f, v.rgb()[2]))
    v.close(); return out
def stars():
    spr = open(HERE + '/gen/sprites.bin', 'rb').read(); first = int(re.search(r'STAR0 = (\d+)', open(HERE + '/gen/story.inc').read())[1]); gone = []; late = []; before = []; v = start()
    dots = [np.argwhere(np.unpackbits(np.frombuffer(spr[(first + i) * 64:(first + i) * 64 + 63], np.uint8)).reshape(21, 24)) for i in range(4)]; n = None
    for f in range(30, END + 5):
        v.run_to(f); k = v.byte(LAB['late']); late += [f] * (n is not None and k != n); n = k
        if f >= 214: continue
        w, h, rgb = v.rgb(); lit = np.frombuffer(rgb, np.uint8).reshape(h, w, 3).any(2)
        now = v.mem(LAB['star_x'], 20), v.mem(LAB['star_h'], 20), v.byte(LAB['star_v'])     # (where a picture ends for us the next places may be there already)
        if len(before) == 3:
            def there(i, x, high, y, d): return all(lit[Y, X] for r, c in dots[i % 4] for X, Y in [(x[i] + d + (256 if high[i] else 0) + c + 8, y + i // 4 * 48 + 8 + i % 4 * 11 % 16 + r - 15)] if 47 <= X < 343 and 36 <= Y < 232)
            gone += [(f, i) for i in range(20) if not any(there(i, *q, d) for q in (*before, now) for d in (0, 1, -1, 2))]
        before = before[-2:] + [now]
    v.close(); print('stars that are not in their place:', gone[:9], len(gone), '; pictures too late:', late); assert not gone and not late
if __name__ == '__main__':
    what = [a for a in sys.argv[1:] if a != 'sand'] or ['end', 'fire', 'junk', 'stars']
    if 'end' in what: check.run()
    if 'fire' in what: [check.run(f) for f in (200, 360, 867, 1009, 1767)]
    if 'junk' in what: bad = [a[0] for a, b in zip(pictures(False), pictures(True)) if a[1] != b[1]]; print('pictures that are different with junk in the memory:', bad); assert not bad
    if 'stars' in what: stars()
