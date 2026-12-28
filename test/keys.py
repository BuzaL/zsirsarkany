# Every key and joystick together: what does the game make of it?   python3 test/keys.py
# In the emulator of the web version (native, see webc64/test/native.py): VICE's monitor cannot hold a joystick and leave the
# keyboard alone. The keyboard has no diodes: three keys at the corners of a rectangle look like all four; "wires" adds that.
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE + '/vicetools', os.environ.get('WEBC64', HERE + '/../../webc64') + '/test']
from native import Core
from play import KEYS
UP, DOWN, LEFT, RIGHT, FIRE = 1, 2, 4, 8, 16; ROOT = os.path.dirname(HERE)
AT = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(ROOT + '/build/game.lbl') if l.startswith('al ')}
bad = 0
def expect(what, got, want):
    global bad
    if got != want: bad += 1; print('WRONG', what, 'is', got, 'not', want)
def wires(keys, rows):                       # what is connected with what
    down = {KEYS[k] for k in keys}; full = set()
    for c in range(8):
        cs, rs = {c}, set()
        for _ in range(8): rs |= {b for a, b in down if a in cs}; cs |= {a for a, b in down if b in rs}
        full |= {(c, r) for r in rs}
    low = set(rows)
    for _ in range(8): cs = {a for a, b in down if b in low}; low |= {b for a, b in down if a in cs}
    return full, sum(1 << r for r in low)
class V:
    def __init__(self, players):
        self.c = Core(ROOT + '/build/game-raw.prg'); self.held = set(); f = self.c.run_frames; b = self.byte
        tap = lambda j: (self.hold((), j, 0, 8), self.hold((), 0, 0, 6))
        while b('state') != 4 or b('fade'): f(1)
        f(5); tap(FIRE)
        while b('state') != 0 or not b('idle'): f(1)
        for _ in range(players - 1): tap(RIGHT)
        f(20); tap(FIRE); f(150); assert b('state') == 1 and b('players') == players
    def byte(self, n, i=0): return int(self.c.ram[AT[n] + i])
    def poke(self, n, *v): self.c.ram[AT[n]:AT[n] + len(v)] = v
    def hold(self, keys=(), j2=0, j1=0, frames=3):
        for a, b in self.held: self.c.L.set_key(a, b, 0)
        self.held, rows = wires(keys, [r for r in range(5) if j1 >> r & 1])
        for a, b in self.held: self.c.L.set_key(a, b, 1)
        self.c.L.joy_raw(2, j2); self.c.L.joy_raw(1, rows); self.poke('safe', 100, 100); self.c.run_frames(frames)
        return self.byte('input'), tuple(int(self.byte('bomb_key', i) > 0) for i in range(4)), self.byte('state')
if 1:
    v = V(1)
    for keys, bits in (('z', LEFT), ('x', RIGHT), (';', UP), (':', UP), ('/', DOWN), ('w', UP), ('a', LEFT), ('s', DOWN), ('d', RIGHT), ('z ;', LEFT | UP), ('x /', RIGHT | DOWN), ('x ; space', RIGHT | UP | FIRE), ('z / space', LEFT | DOWN | FIRE)):
        for more, hits in (('', (0, 0, 0, 0)), ('lshift', (0, 0, 1, 0)), ('rshift', (0, 0, 1, 0)), ('b', (1, 0, 0, 0)), ('q', (1, 0, 0, 0))):
            expect(f'{keys} + {more}', v.hold(keys.split() + more.split()), (bits, hits, 1))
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
print('keys:', bad, 'wrong')
