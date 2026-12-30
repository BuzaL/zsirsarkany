#!/usr/bin/env python3
"""The tape in VICE: its introduction turns its pages by itself while the parts come, then with the keys; only return starts the game.   python3 test/tape.py
Pictures: /tmp/tape-*.png"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [HERE + '/vicetools', HERE]
from play import Vice, load_labels
B = ROOT + '/build/'; I, G = load_labels(B + 'intro-tape.lbl'), load_labels(B + 'game-tape.lbl'); bad = 0; open('/tmp/tape-mon.txt', 'w').write('tapectrl 1\n')
def say(ok, text): global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
v = Vice(B + 'tape.prg', sound=False, extra=['-controlport1device', '0', '-controlport2device', '0', '-1', B + 'zsirsarkany.tap', '-moncommands', '/tmp/tape-mon.txt'])
intro = lambda: v.mem(0xfc09, 2, 'ram') == b'ZI'; page = lambda: v.byte(I['page'], 'ram'); n = 0; seen = []
while not intro() and n < 6000: v.run_frames(50); n += 50
say(intro(), f'the introduction after {n // 50} s')
for k in range(150):
    v.run_frames(50)
    if page() not in seen: seen.append(page()); v.run_frames(20); v.screenshot(f'/tmp/tape-{page() + 1}.png')
say(seen == [0, 1, 2, 3], f'the pages come by themselves: {seen}')
def key(k): v.key(k); v.run_frames(5); v.key(k, False); v.run_frames(40); return page()
got = [key('stop') for _ in range(4)], [key('space') for _ in range(5)] + [key('crsr_right')]; say(got == ([2, 1, 0, 0], [1, 2, 3, 3, 3, 3]) and intro(), f'RUN/STOP back, space forwards, and no further: {got}')
key('return'); v.run_frames(300); say(not intro() and v.byte(G['state'], 'ram') == 0, 'return: the menu'); v.screenshot('/tmp/tape-menu.png'); v.close(); print('tape:', bad, 'wrong'); sys.exit(bad > 0)
