#!/usr/bin/env python3
"""A monkey at the keys: menu, settings, opening picture, high scores, game, and back, at random moments. The same numbers every time.
    python3 test/monkey.py [vice | cart | tape] [STEPS [SEED]]     without a word: the browser version's core with the disk; vice, cart: the
                                                                   disk (a true 1541) and the cartridge in VICE; tape: the tape version in the core
After every step the screen must be the one that the key leads to (WANT below; docs/JATEKMOTOR.md has the table for people). Half of the steps do not
wait until the screen stands still: then it only has to be a screen that some key could have led to. And always:
    a game begins only with fire or return, no key does something on two screens, the menu goes away by itself only after its full 15 seconds without
    a key, nothing starts the program anew, and in the end the program in memory is still what it was"""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path.insert(0, HERE)
MODE = next((a for a in sys.argv[1:] if a in ('vice', 'cart', 'tape')), 'core'); numbers = [int(a) for a in sys.argv[1:] if a.isdigit()]
STEPS, SEED = (numbers + [None, None])[:2]; STEPS = STEPS or {'core': 700, 'tape': 400}.get(MODE, 150); SEED = 1 if SEED is None else SEED
UP, DOWN, LEFT, RIGHT, FIRE = 1, 2, 4, 8, 16; MENU_TIME = 752; bad = 0
KEYS = {'del': (0, 0), 'return': (0, 1), 'crsr_right': (0, 2), 'f7': (0, 3), 'f1': (0, 4), 'crsr_down': (0, 7), 'b': (3, 4), 'q': (7, 6), 'y': (3, 1), 'space': (7, 4), 'stop': (7, 7)}
STICK = {'fire': FIRE, 'up': UP, 'down': DOWN, 'left': LEFT, 'right': RIGHT}
if MODE == 'cart': del KEYS['f1']                                        # (the language menu: test/cart.py)
WAYS = ('up', 'down', 'left', 'right', 'crsr_right', 'crsr_down'); GO = ('fire', 'return'); IDLE = ('del', 'b', 'q', 'y', 'f1')          # (these mean nothing in the menu: it does not notice them)
def want(where, key):                                                    # where a key leads to, from a screen that stands still
    if where == 'menu': return 'game' if key in GO else 'settings' if key == 'space' else 'table 1' if key == 'f7' else where
    if where == 'settings': return 'game' if key in GO else 'menu' if key in ('space', 'stop') else where
    if where == 'picture': return 'table 1' if key == 'f7' else 'menu' if key in GO + WAYS + ('space', 'stop') else where
    if where == 'table 0': return 'menu' if key in GO + WAYS + ('space', 'stop', 'f7') else where
    if where in ('table 1', 'table 2'): return 'menu' if key in GO + ('space', 'stop', 'f7') else where
    if where == 'name': return 'menu' if key == 'stop' else ('menu' if MODE == 'tape' else 'table 2') if key in GO else where
    if where == 'game': return 'result' if key == 'stop' else where
    if where == 'result': return 'menu' if key == 'stop' else None       # (fire: when its lines are there, see below)
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
labels = lambda n: {l.split()[2][1:]: int(l.split()[1], 16) for l in open(f'{ROOT}/build/{n}.lbl') if l.startswith('al ')}
AT = labels({'cart': 'game-cart', 'tape': 'game-tape'}.get(MODE, 'game')); MAGIC = 0x200                              # (free, cleared at the start)
if MODE in ('core', 'tape'):
    sys.path.insert(0, ROOT + '/webc64/test')
    if MODE == 'tape':
        import ctypes, native; real, text = native.library, open(ROOT + '/build/lang-hu.prg', 'rb').read()[2:]
        def library():
            L = real(); boot = L.boot
            class Wrapped:
                def __getattr__(self, n): return (lambda k: (boot(k), ctypes.memmove(L.memory() + 0x375, text, len(text)))[0]) if n == 'boot' else getattr(L, n)
            return Wrapped()
        native.library = library
    from native import Core
    class Machine:
        def __init__(self):
            if MODE == 'tape': self.c = Core(ROOT + '/build/game-tape-raw.prg')
            else: import table; self.c = table.Game(ROOT + '/build/zsirsarkany-web.d64'); self.c.menu()          # (through the language menu)
            self.n = 0
        def byte(self, n, i=0): return int(self.c.ram[(AT[n] if isinstance(n, str) else n) + i])
        def poke(self, n, *v): a = AT[n] if isinstance(n, str) else n; self.c.ram[a:a + len(v)] = v
        def frame(self): self.c.run_frames(1); self.n += 1
        def key(self, k, on): self.c.L.set_key(*KEYS[k], int(on)) if k in KEYS else self.c.L.joy_raw(2, STICK[k] if on else 0)
        def close(self): pass
        jump = 1
else:
    STICK = {}; PORTS = ('-controlport1device', '0', '-controlport2device', '0')                       # (its joysticks hold down half of the keyboard)
    class Machine:                                                       # looked at in every third frame: each look costs time here
        jump = 3
        def __init__(self):
            if MODE == 'cart':
                import cart; self.v = v = cart.start(PORTS); v.joy = lambda j=0, p=2: v.key('return', bool(j)); cart.choose(v); v.labels = AT
            else:
                sys.path.insert(0, HERE + '/drive'); import drive; drive.BUILD = ROOT + '/build'; drive.DISK = drive.BUILD + '/zsirsarkany.d64'
                self.l = drive.Load(disk=drive.DISK, wait=170, extra=PORTS); self.v = v = self.l.v; v.joy = lambda j=0, p=2: v.key('return', bool(j)); self.l.choose(); self.l.finish(20); v.labels = AT
            self.n = 0
        def byte(self, n, i=0): return self.v.mem((AT[n] if isinstance(n, str) else n) + i, 1, 'ram')[0]
        def poke(self, n, *v): self.v.poke(n, bytes(v))
        def frame(self):
            try: self.v.run_frames(self.jump); self.n += self.jump
            except Exception as e:
                print('JAM', self.n, steps[-14:], {k: self.v.mem(AT[k],1,'ram')[0] for k in ('state','window_has','table_mode','last_entry','table_place')}, self.v.mem(0x100,256,'ram').hex()); raise
        def key(self, k, on): self.v.key(k, bool(on))
        def close(self): (self.l if MODE == 'vice' else self.v).close()
m = Machine(); b = m.byte
def screen():                                                            # -> what is on the screen, and does it stand still?
    if b(0xffff) == 0xe0: return 'table %d' % b('mode'), True                                           # the show has the interrupts
    s = b('state')
    if s == 0: return 'menu', not b('fade') and not b('page_slide') and b('idle') + 256 * b('idle', 1) > 0
    if s == 4: return 'picture', not b('fade')
    if s == 5: return 'settings', not b('page_slide')
    if s == 6: return ('name' if b('naming') else 'table %d' % b('table_mode')), True
    return ('game' if s in (1, 2, 7) else 'result'), True
quiet = 0; last = None; seen = {}; steps = []                            # frames since a key was down or since the menu has begun
def frame(held=False):                                                   # one frame, and what must always be true
    global quiet, last
    m.frame(); now = screen(); quiet = 0 if held or now[0] != 'menu' or (last and last[0] != 'menu') else quiet + m.jump
    if last and last[0] == 'menu' and now == ('menu', False) and b('fade_out') and b('fade') and quiet and not frame.left:
        frame.left = True
        if not MENU_TIME - 60 < quiet + 1 < MENU_TIME + 90: say(False, f'step {len(steps)}: the menu has gone after {quiet} frames without a key {steps[-4:]}')
    if now[1] or now[0] != 'menu': frame.left = False
    if now[0] == 'game' and b('state') == 1: m.poke('safe', 0x40, 0x40)
    last = now; seen[now[0]] = seen.get(now[0], 0) + 1; return now
frame.left = False
def settle(limit=900):                                                   # until the screen has been the same for a while
    n = same = 0; was = None
    while n < limit and same < 60: now = frame(); same = same + m.jump if now[1] and now == was else 0; was = now; n += m.jump
    return last[0]
for _ in range(420 // m.jump): m.frame()                                 # (the game unpacks itself: nothing may be written meanwhile)
settle(3000); m.poke(MAGIC, 0xa5); r = random.Random(SEED)
settings = lambda: [b('set_players', i) for i in range(8)] + [b('menu_line')]
if MODE == 'core': before = m.c.code()
counted = 0
while len(steps) < STEPS:
    if r.random() < .06: [frame() for _ in range(r.randrange(300, 1100) // m.jump)]                      # nobody there
    calm = r.random() < .5
    if calm: settle()
    if last[0] == 'menu' and last[1] and b('window_has') == 2 and 1:
        now_ = (m.v.mem(0x4f00, 0x1100, 'ram'), m.v.mem(0xe000, 0x1300, 'ram'))
        if 'FIRST' not in globals(): FIRST = now_
        for q in (0, 1):
            d = [i + (0x4f00, 0xe000)[q] for i in range(len(now_[q])) if now_[q][i] != FIRST[q][i]]
            if d: print(now_[q][d[0]-(0x4f00,0xe000)[q]:][:140].hex(), FIRST[q][d[0]-(0x4f00,0xe000)[q]:][:40].hex()); print('CHANGED', len(steps), m.n, len(d), hex(d[0]), hex(d[-1]), steps[-6:], flush=True)
    where, still = last; k = r.choice(list(KEYS) + list(STICK) + ['f7', 'stop', 'space', 'return']); hold = r.choice((2, 4, 8, 8, 20, 60, 120)); hold = max(hold, 2 * m.jump)
    if where == 'game' and r.random() < .5: k = 'stop'
    if where == 'result' and r.random() < .3: m.poke('score', 0x50, 0x40, r.choice((0, 9)))
    time_ = b('idle') + 256 * b('idle', 1) if where in ('picture', 'menu') else 0; short = where in ('table 0', 'table 2') and b(0xffff) == 0xe0 and b('time_left') + 256 * b('time_left', 1) < hold + 60
    if where == 'table 0' and b(0xffff) != 0xe0: short = b('idle', 1) > 1 or MODE == 'vice'
    old = settings(); steps.append((where, k, hold, calm)); m.key(k, 1)
    for _ in range(hold // m.jump): frame(k not in IDLE)
    m.key(k, 0)
    for _ in range(r.randrange(0, 12)): frame()
    w = want(where, k)
    if calm and still and w and not short and not (where == 'picture' and w == where) and not (where == 'menu' and w == where and time_ + hold > 600):
        n = 0
        while (last[0] != w or not last[1]) and n < 400: frame(); n += m.jump                               # it comes ...
        ok = last[0] == w or (w[:7] == 'table 1' and last[0] == 'table 1')
        if ok and not (w == 'menu' and where == 'result'):
            for _ in range(90 // m.jump): frame()                                                       # ... and stays
            ok = last[0] == w
        counted += 1
        if not ok: say(False, f'step {len(steps)}: {k} for {hold} frames on "{where}" leads to {last[0]}, not to {w}   {steps[-4:]}')
        if w == 'menu' and where in ('picture', 'table 0', 'table 1', 'table 2') and settings() != old: say(False, f'step {len(steps)}: {k} on "{where}" has also changed the menu: {old} {settings()}')
    if b(MAGIC) != 0xa5 and b('state') != 0: settle()
    if b(MAGIC) != 0xa5: settle(); say(b(MAGIC) == 0xa5, f'step {len(steps)}: the program has started anew {steps[-6:]}'); m.poke(MAGIC, 0xa5)
    if bad > 12: break
m.key('stop', 1); frame(True); m.key('stop', 0); n = 0
while settle() != 'menu' and n < 40: m.key('stop', 1); [frame(True) for _ in range(6)]; m.key('stop', 0); n += 1
say(last[0] == 'menu', 'RUN/STOP leads back to the menu from everywhere'); say(True, f'{len(steps)} steps, {counted} of them with one right answer; frames on each screen: {seen}')
if MODE == 'core':
    raw = open(ROOT + '/build/game-raw.prg', 'rb').read()[2:]; own = {raw[i + 1] + 256 * raw[i + 2] for i in range(len(raw) - 2) if raw[i] in (0x8c, 0x8d, 0x8e, 0xee, 0xce)}
    d = sorted(m.c.code() - before); say(not set(d) - own, f'the program is still what it was, but for {len(d)} bytes that it writes itself {[hex(x) for x in set(d) - own]}')
if MODE == 'core':                                                       # a film: space and RUN/STOP leave it, as fire does; then the next round
    for k in ('space', 'stop', 'fire'):
        film = lambda: [b(0x200), b(0x203), b(0x204)] == [0x4c, 0x78, 0x8e] and b(0xfffe) + 256 * b(0xffff) != FILM and b(0xffff) != AT['irq'] >> 8
        FILM = labels('film')['irq']; m.poke('set_stage', 1); m.poke('set_lap', 0); m.key('fire', 1); m.c.run_frames(6); m.key('fire', 0); n = 0
        while b('state') != 3 and n < 6000: m.poke('safe', 60); m.poke('hp', 40); m.poke('ship_xh', min(b('ship_xh'), 60) if b('music_bar') > 40 else b('ship_xh')); m.frame(); n += 1
        m.poke('stage', 4); m.poke('round', 4); n = 0                    # as if it had been the last stage of the lap
        while not film() and n < 2500: m.key('fire', n % 40 < 4); m.frame(); n += 1
        m.key('fire', 0); here = film(); m.c.run_frames(120); m.key(k, 1); m.c.run_frames(8); m.key(k, 0); m.c.run_frames(20); say(here and not film(), f'{k} leaves the film'); n = 0
        while (b(0xffff) != AT['irq'] >> 8 or b('state') != 1) and n < 2000: m.frame(); n += 1
        m.c.run_frames(60); say(b('state') == 1 and b('round') > 4, f"and the next round begins: {b('state')}, {b('round')}")
        while settle() != 'menu': m.key('stop', 1); [frame(True) for _ in range(6)]; m.key('stop', 0)
m.close(); print('monkey:', bad, 'wrong'); sys.exit(bad > 0)
