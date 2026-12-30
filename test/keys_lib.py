# Every key and joystick together: what does the game make of it?   used by keys.py and leftover.py
# In the emulator of the web version (native, see webc64/test/native.py): VICE's monitor cannot hold a joystick and leave the
# keyboard alone. The keyboard has no diodes: three keys at the corners of a rectangle look like all four; "wires" adds that.
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE + '/vicetools', (os.environ.get('WEBC64') or next((d for d in (HERE + '/../webc64', HERE + '/../../webc64') if os.path.isdir(d)), '')) + '/test']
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
    def __init__(self, players, colours=None):
        self.c = Core(ROOT + '/build/zsirsarkany-web.d64'); self.held = set(); f = self.c.run_frames; b = self.byte
        tap = lambda j: (self.hold((), j, 0, 8), self.hold((), 0, 0, 6))
        press = lambda j: (self.c.L.joy_raw(2, j), f(6), self.c.L.joy_raw(2, 0), f(8))
        f(400); press(FIRE)                    # the first language
        while b('state') != 4 or b('fade'): f(1)
        f(30); press(FIRE)
        while b('state') != 0 or not b('idle'): f(1)
        for _ in range(players - 1): tap(RIGHT)
        f(20)
        if colours: self.poke('set_colour', *colours)
        press(FIRE)
        while b('state') != 1: f(1)
        f(150); assert b('state') == 1 and b('players') == players
    def byte(self, n, i=0): return int(self.c.ram[AT[n] + i])
    def poke(self, n, *v): self.c.ram[AT[n]:AT[n] + len(v)] = v
    def hold(self, keys=(), j2=0, j1=0, frames=3):
        for a, b in self.held: self.c.L.set_key(a, b, 0)
        self.held, rows = wires(keys, [r for r in range(5) if j1 >> r & 1])
        for a, b in self.held: self.c.L.set_key(a, b, 1)
        self.c.L.joy_raw(2, j2); self.c.L.joy_raw(1, rows); self.poke('safe', 100, 100); self.c.run_frames(frames)
        n = 0
        while (self.c.L.cpu_pc() & 0xffff) != AT['main'] and n < 20000: self.c.L.step(); n += 1       # not in the middle of read_input
        return self.byte('input'), tuple(int(self.byte('bomb_key', i) > 0) for i in range(4)), self.byte('state')
