#!/usr/bin/env python3
"""FAST START, the second program on the disk (src/start.s), in VICE with our stand-in 1541: it loads the first one with the KERNAL and leaves it a mark; the
language menu goes on at once with the language of the last time.
    python3 test/faststart.py [none en ja lost country nine kernal chance]     none: nobody has chosen a language yet; ja: it lies in LANGUAGE-LAST; lost: it should, but does not (Hungarian
                                          instead); nine: drive 9; kernal: a drive that does not run our program; chance: without the mark the globe comes"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); BUILD = ROOT + '/build'; sys.path[:0] = [HERE + '/drive', HERE]; bad = 0
import drive
drive.BUILD = BUILD; drive.DISK = BUILD + '/zsirsarkany.d64'
from drive import *
import globe
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
def disk(number, last=None):                    # as the introduction leaves it (src/remember.s)
    d = globe.saved(drive.DISK, number) if number is not None else drive.DISK
    if last is None: return d
    b = bytearray(open(d, 'rb').read()); new = open(f'{BUILD}/language-{ALL[last]}.prg', 'rb').read()
    for i, (t, s) in enumerate(files(d)['LANGUAGE-LAST'][0]): part = new[i * 254:i * 254 + 254]; o = AT(t, s) + 2; b[o:o + len(part)] = part
    out = WORK + '/faststart.d64'; open(out, 'wb').write(b); return out
def run(what, want, image, prg='start', **kw):
    l = Load(disk=image, prg=f'{BUILD}/{prg}.prg', wait=170, **kw); v = l.v; M, G, I = (load_labels(f'{BUILD}/{n}.lbl') for n in ('globe', 'game', 'intro')); v.joy(0, 1); v.joy(0, 2); t = v.clock(); at = globe_ = None
    for k in range(9000):
        v.run_frames(2)
        if at is None and v.mem(0xfffe, 2, 'ram') == M['irq'].to_bytes(2, 'little') and v.byte(1) == 0x35: globe_ = True; break
        if v.mem(0xfc09, 2, 'ram') == b'ZI': at = at or (v.clock() - t) / CPU_HZ; v.poke(I['through'], b'\1')
        if at and v.byte(1) == 0x35 and v.byte(0xd01a, 'io') & 1 and v.byte(G['state']) == 4 and v.mem(0xfffe, 2, 'ram') == G['irq'].to_bytes(2, 'little'): break
    if want is None: say(globe_, f'{what}: the globe comes'); l.close(); return
    s = (v.clock() - t) / CPU_HZ; v.labels = G; n = v.byte('language_no'); texts = all(v.mem(a, len(d), 'ram') == d for a, d in language(ALL[want]) if a == 0x400)
    say(not globe_ and k < 8999 and n == want and texts, f'{what}: no globe, the introduction after {at or 0:.1f} s, the game after {s:.1f} s, language {ALL[n] if n < 72 else n}'); say(v.mem(0x2a7, 1) != bytes([ord('F') ^ 0x80]), '      the mark is gone'); l.close()
ja = ALL.index('ja')
CASES = {'none': lambda: run('nothing chosen yet', 0, disk(None)), 'en': lambda: run('English', 1, disk(1)), 'ja': lambda: run('Japanese', ja, disk(ja, ja)), 'lost': lambda: run('Japanese, but something else is saved', 0, disk(ja, 5)),
  'country': lambda: run('Australia, a line of the globe', 1, disk(80 | 128)),
  'nine': lambda: run('drive 9, German', 2, disk(2), dev=9), 'chance': lambda: run('the first program', None, disk(1), prg='loader'),
  'kernal': lambda: run('by the KERNAL, French', 3, disk(3), stubrom=deaf())}
def deaf(): b = open(stub(), 'rb').read(); f = WORK + '/deaf.bin'; open(f, 'wb').write(b.replace(b'\x6c\x52\x00', b'\x60\xea\xea')); return f
for c in [c for c in CASES if c in sys.argv] or CASES: CASES[c]()
print(bad, 'wrong'); sys.exit(bad > 0)
