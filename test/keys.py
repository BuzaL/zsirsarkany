# Every key and joystick together: what does the game make of it?   python3 test/keys.py
import keys_lib
from keys_lib import *
expect = keys_lib.expect
if 1:
    v = V(1)
    for keys, bits in (('z', LEFT), ('x', RIGHT), (';', UP), (':', UP), ('/', DOWN), ('w', UP), ('a', LEFT), ('s', DOWN), ('d', RIGHT), ('z ;', LEFT | UP), ('x /', RIGHT | DOWN), ('x ; space', RIGHT | UP | FIRE), ('z / space', LEFT | DOWN | FIRE)):
        for more, hits in (('', (0, 0, 0, 0)), ('lshift', (0, 0, 1, 0)), ('rshift', (0, 0, 1, 0)), ('b', (1, 0, 0, 0)), ('q', (1, 0, 0, 0))):
            expect(f'{keys} + {more}', v.hold(keys.split() + more.split()), (bits, hits, 1))
    for k in ('lshift', 'rshift'): v.hold(); f = v.byte('face'); expect(k + ' + 7, as VICE sends another key: up', v.hold((k, '7'))[0], UP); v.hold((k,)); v.hold(); expect('and nobody turns round', v.byte('face'), f)
    for d in range(16):                      # alone with joystick 2
        if d & 3 == 3 or d & 12 == 12: continue
        for f in (0, 16):
            v.hold((), RIGHT)
            for keys, hits in (('', (0, 0, 0, 0)), ('b', (1, 0, 0, 0)), ('q', (1, 0, 0, 0)), ('space', (1, 0, 0, 0)), ('lshift', (0, 0, 1, 0)), ('rshift', (0, 0, 1, 0))):
                v.hold((), d | f or RIGHT); expect(f'joystick {d | f} + {keys}', v.hold(keys.split(), d | f or RIGHT), (d | f or RIGHT, hits, 1))
    v.hold(); expect('joystick 1 alone', v.hold((), 0, FIRE)[1:], ((0, 0, 0, 0), 1)); v.hold()
    for k in ('lshift', 'rshift'): f = v.byte('face'); v.poke('turning', 0); v.hold((k,)); expect(k + ' turns', v.byte('face'), f ^ 1); v.hold(); v.c.run_frames(40)
    v.poke('bombs', 2); v.hold(('b',)); expect('bombs left', v.byte('bombs'), 1); v.hold()
    v.hold(('stop',)); v.c.run_frames(60); expect('RUN/STOP', v.byte('state') != 1, True)
if 1:
    v = V(2); D = [d | f for f in (0, 16) for d in range(16) if d & 3 != 3 and d & 12 != 12]
    for a in D:
        for b in D:
            if not a or a == b or b in (0, 16, 1, 2):
                for keys, hits in (('q', (1, 0, 0, 0)), ('k', (0, 1, 0, 0)), ('lshift', (0, 0, 1, 0)), ('@', (0, 0, 0, 1)), ('q @', (1, 0, 0, 1)), ('k lshift', (0, 1, 1, 0)), ('', (0, 0, 0, 0))):
                    got = v.hold(keys.split(), a, b)
                    if a or b: expect(f'two: {a}, {b} + {keys}', (got[0], v.byte('input', 1), got[1], got[2]), (a, b, hits, 1))
    for k, i in (('lshift', 0), ('@', 1)): v.hold(); v.c.run_frames(40); f = (v.byte('face'), v.byte('face', 1)); v.hold((k,)); g = (v.byte('face'), v.byte('face', 1)); expect('two: ' + k, (g[i] ^ f[i], g[1 - i] ^ f[1 - i]), (1, 0))
print('keys:', keys_lib.bad, 'wrong')
v = V(1)                                         # turning with the stick alone: forwards, back, fire
for first, second, turns in ((RIGHT, LEFT, 1), (RIGHT, LEFT, 0), (LEFT, RIGHT, 1), (LEFT, RIGHT, 0)):
    v.hold(frames=60); f = v.byte('face'); v.hold((), first, 0, 5); v.hold((), 0, 0, 2); v.hold((), second, 0, 5); v.hold((), FIRE, 0, 5); expect(f'stick {first} {second}', v.byte('face') ^ f, turns)
print('with the stick:', keys_lib.bad, 'wrong')
v = V(1); v.poke('score', 0x50, 0x04, 0x01)       # a name for the table: every key once, then delete, blank, return
while v.byte('state') == 1: v.poke('hp', 1, 1); v.poke('safe', 0, 0); v.c.run_frames(2)
while v.byte('state') != 3 or v.byte('scene') != 1: v.c.run_frames(1)
v.c.run_frames(20); v.hold(('n',)); v.hold()                              # go on? no
while v.byte('scene') != 2: v.c.run_frames(1)
v.c.run_frames(200); v.hold(('space',)); v.hold(('space',), frames=30)
expect('blank held from the page before', [v.byte('state'), v.byte('table_at')], [6, 0]); v.hold(); name = lambda: [v.byte('table', i) for i in range(6)]
for i, k in enumerate('abcdefghijklmnopqrstuvwxyz0123456789'): v.hold((k,)); v.hold(); expect('letter ' + k, v.byte('table', min(i, 5)), 65 + i)
for n in (5, 4, 3, 2, 1, 0, 0): v.hold(('del',)); v.hold(); expect(f'deleted to {n}', name()[n:], [0] * (6 - n))
for k in ('b', 'l', 'z', 'space', '6', '4', 'return'): last = name(); v.hold((k,)); v.hold()
expect('name', last, [66, 76, 90, 0, 97, 95]); v.c.run_frames(10); expect('done', [v.byte('naming'), [v.byte('last_name', i) for i in range(6)]], [0, last])
print('names:', keys_lib.bad, 'wrong')
