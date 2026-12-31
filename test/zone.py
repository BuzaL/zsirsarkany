#!/usr/bin/env python3
"""The red zone (src/game/zone.s) in VICE: it has to come from the disk (or the cartridge) while the round goes on, and the hole again for the next one.
    python3 test/zone.py [disk | cart | browser | bad]      browser: LOAD takes no time (webc64/build/core.so has to be there); bad: a disk on which BLACK HOLE names a wrong place for RED ZONE, as after copying the files one by one"""
import os, sys, shutil
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); B = ROOT + '/build/'; WHAT = (sys.argv[1:] or ['disk'])[0]; sys.path[:0] = [HERE + '/drive', HERE]; bad = 0
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
import robot
if WHAT == 'cart':
    sys.argv = ['cart.py', 'nothing']; src = open(HERE + '/cart.py').read(); exec(src[:src.index('def play():')].replace('__file__', repr(HERE + '/cart.py'))); v = start(); choose(v); to_menu(v); G = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(B + 'game-cart.lbl')}
elif WHAT == 'browser':
    sys.path.insert(0, ROOT + '/webc64/test'); from native import Core
    G = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(B + 'game.lbl')}
    class Browser(Core):                             # with the names of vicetools/play.py
        def sym(self, n): return G[n]
        def mem(self, a, n=1, bank=''): a = G[a] if isinstance(a, str) else a; return bytes(self.ram[a:a + n])
        def byte(self, a, bank=''): return self.mem(a)[0]
        def poke(self, a, d): a = G[a] if isinstance(a, str) else a; d = bytes([d]) if isinstance(d, int) else d; self.ram[a:a + len(d)] = list(d)
        def joy(self, bits=0, port=2): super().joy(bits, port)
        def close(self): pass
        def screenshot(self, name):
            from PIL import Image; im = Image.fromarray(self.pix.copy(), 'P'); im.putpalette([int(c[i:i + 2], 16) for c in '000000 ffffff 9f4e44 6abfc6 a057a3 5cab5e 50459b c9d487 a1683c 6d5412 cb7e75 626262 898989 9ae29b 887ecb adadad'.split() for i in (0, 2, 4)]); im.convert('RGB').save(name)
    v = Browser(B + 'zsirsarkany-web.d64')
    def wait(f, limit=4000):
        while not f() and limit: v.run_frames(1); limit -= 1
    idle = lambda s: v.byte('state') == s and not v.byte('fade'); wait(lambda: idle(4) and v.frame > 60); v.run_frames(30); v.joy(16); v.run_frames(6); v.joy(0); wait(lambda: idle(0) and v.byte('idle')); v.run_frames(30)
else:
    import drive; from drive import *
    disk = WORK + '/zone.d64'; shutil.copy(drive.DISK, disk); G = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(B + 'game.lbl')}
    if WHAT == 'bad':                                # another file's place: HIGH SCORES-1
        d = bytearray(open(disk, 'rb').read()); at = lambda t, s: (sum(21 if k < 18 else 19 if k < 25 else 18 if k < 31 else 17 for k in range(1, t)) + s) * 256
        def find(n):
            t, s = 18, 1
            while t:
                o = at(t, s)
                for e in range(o, o + 256, 32):
                    if d[e + 5:e + 21].rstrip(b'\xa0') == n: return d[e + 3], d[e + 4]
                t, s = d[o], d[o + 1]
        (t, s), n = find(b'BLACK HOLE'), 2
        while n >= 254: o = at(t, s); t, s = d[o], d[o + 1]; n -= 254
        o = at(t, s) + 2 + n; d[o:o + 2] = bytes(find(b'HIGH SCORES-1')); open(disk, 'wb').write(d)
    l = Load(disk=disk, wait=170); v = l.v; l.choose(); l.finish(25); v.labels = load_labels(B + 'game.lbl'); v.frame = 0; robot.start(v, 1, False)
b = v.byte; here = (lambda: b('window_has') == 1) if WHAT == 'cart' else (lambda: b('disk_have') == 5 and b('zone_magic') == 0x5a); hole = open(B + ('cart-hole.bin' if WHAT == 'cart' else 'hole.bin'), 'rb').read()
def over():                                          # the round is over. (Not only for a moment: during a LOAD our variables lie elsewhere, see kernal_begin)
    if b('state') != 1: v.run_frames(4)
    return b('state') != 1
def until(f, limit, each=lambda: None):
    n = 0
    while not f() and n < limit: each(); v.run_frames(1); n += 1
    return n
v.poke('set_stage', b'\1'); v.joy(16); v.run_frames(5); v.joy(0); until(lambda: b('state') == 1 and b('music_bar') < 9, 1500); pilot = robot.Robot(v)
def play(): pilot.play(1); v.poke('safe', b'\x40\x40'); v.poke('hp', b'\x28\x28'); v.poke('ship_xh', bytes([min(b('ship_xh'), 60)])) if b('music_bar') > 40 else None
for r in (1, 2):
    until(lambda: b('music_bar') >= 38, 6000, play); have = v.mem(0xe000, len(hole), 'ram'); d = [i for i in range(len(hole)) if have[i] != hole[i]]; say(len(d) <= 2, f'stage {b("stage") + 1}: the hole is there: {len(d)} bytes are different (where ZONE begins)')
    was = [0, b('frame'), 0]
    def watch():                                     # how long the game stands still: the interrupt counts the frames
        play(); now = b('frame'); was[0] = was[0] + 1 if now == was[1] else 0; was[1] = now; was[2] = max(was[2], was[0])
    until(lambda: here() or b('front_on') and (r == 1 or WHAT == 'bad' or b('front_col') < 33) or over(), 4000, watch);   # (the song of stage 3 is fast)
    say(not here() if WHAT == 'bad' else here() and (not b('front_on') or r == 2 and b('front_col') > 32), f'the zone {"is there" if here() else "is not there"} in bar {b("music_bar")}, the front {"has come" if b("front_on") else "has not come"}; the game stood still for {was[2]} frames at most'); lost = b('lost')
    until(lambda: b('front_on') or over(), 2000, play); f0 = v.frame
    for col in (30, 22): until(lambda: b('front_col') < col or over(), 2000, play); v.screenshot(f'/tmp/zone-{WHAT}-{r}-{col}.png')
    n = v.frame - f0; own = sum(c >= 243 for c in v.mem(0xc800, 1000)); say(own > 200 if WHAT != 'bad' else own == 0, f'{own} cells with embers; late frames {b("lost") - lost & 255} of {n}')
    until(lambda: over(), 2000, play); say(b('saved_count') == 1, 'survived'); v.joy(0, 1); v.joy(0, 2); until(lambda: b('state') == 3 and b('scene') == 2, 2000); v.run_frames(30); own = sum(c >= 243 for c in v.mem(0x6000, 1000)); say(own == 0, f'the table of the round: {own} cells are left'); v.screenshot(f'/tmp/zone-{WHAT}-{r}-table.png')
    k = [0]
    def press(): k[0] += 1; v.joy(16 if k[0] % 40 < 4 else 0)
    s = b('stage'); until(lambda: b('state') == 1 and b('stage') == s + 1 and b('music_bar') < 9, 2000, press); v.joy(0); say(b('stage') == s + 1, 'the next round')
print(bad, 'wrong'); v.close(); sys.exit(bad > 0)
