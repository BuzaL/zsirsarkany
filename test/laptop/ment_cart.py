"""Cartridge: menu and own settings after a reset (rst) or with the power off and on (ki). ment_cart.py x menu|menu-start|sajat|sajat-start rst|ki
(ki without -start: the settings are lost, that is meant)"""
import os, sys, shutil
t, eset, mod = sys.argv[1:4]; HX = os.path.dirname(os.path.abspath(__file__)); pass; pass
from jatek import *
G.update({k: x for k, x in cimkek('globe-cart').items() if k in G}); I.update({k: x for k, x in cimkek('intro-cart').items() if k in I}); LB = MAPPA + '/build/game-cart.lbl' if t == 'x' else '%s/build/game-cart.lbl' % t; A.clear(); A.update({l.split()[2][1:]: int(l.split()[1], 16) for l in open(LB) if l.startswith('al ')})
n = 'm23-%s-%s-%s' % (t, eset, mod); c = WORK.replace('/', chr(92)) + r'\lemez\%s.crt' % n; shutil.copyfile(MAPPA + '/jatek.crt' if t == 'x' else '%s/build/zsirsarkany.crt' % t, c); say = lambda *a: print(t, eset, mod, *a, flush=True)
nyit = lambda k: Jatek(n + k, ['-cartcrt', c, '-easyflashcrtwrite', '-residsamp', '0'], console=True, ports=(0, 37))
def menube(v):
    ok = v.until(lambda: v.globe() or v.intro() or v.game(), 900)
    if v.globe(): v.run(60); v.nyom(FIRE, lambda: v.g('leaving'), 200); v.until(lambda: v.intro() or v.game(), 900)
    if v.intro(): v.run(15); v.atlapoz()
    for _ in range(30):
        if v.steady(0): break
        if v.b('state') == 4: v.joy(FIRE); v.run(6); v.joy(0)
        v.run(20)
    assert v.until(lambda: v.steady(0) and v.byte(A['idle']), 900), 'menu'; v.run(40)
al = lambda v: (v.mem(A['set_players'], 7).hex(), v.b('set_shot'), v.mem(A['custom'], 12).hex())
def tap(v, b, f=5, g=14): v.joy(b); v.run(f); v.joy(0); v.run(g)
v = nyit('')
try:
    menube(v); e0 = al(v)
    if eset.startswith('menu'): tap(v, DOWN); tap(v, RIGHT); tap(v, RIGHT); [tap(v, DOWN) for _ in range(2)]; tap(v, RIGHT)
    else:
        q = b'JoyPort2Device'; sw = lambda be: (v.cmd(0x52, struct.pack('<BB', 1, len(q)) + q + struct.pack('<BB', 1, 37 if be else 0)), setattr(v, 'sticks', {2: 0} if be else {})); sw(False); v.key('space'); v.run(5); v.key(); v.run(60); say('allapot', STATES.get(v.b('state'))); sw(True); v.joy(0); v.run(5); [tap(v, DOWN) for _ in range(6)]; tap(v, RIGHT); tap(v, RIGHT)
    e1 = al(v); ch = v.byte(0xdf20 + 78, 'io') if 0 else None; v.run(20)
    if eset.endswith('start'): v.nyom(FIRE, lambda: v.b('state') == 1, 400); v.run(60); say('jatek', STATES.get(v.b('state')), 'keszletek egyformak', len({v.mem(0x4000 + 0x800 * i, 0x400) for i in range(4)}) == 1); v.shot(WORK + '/ki/%s.png' % n)
    say('valtozott', e0 != e1, e0, '->', e1)
    if mod == 'rst': v.cmd(0xcc, b'\0'); v.run(100); w = v
    else: v.poke(0xdf20, bytes(80), 'io'); say('RAM uritve', v.mem(0xdf20, 4, 'io').hex()); v.cmd(0xcc, b'\1'); v.run(100); w = v
    menube(w); e2 = al(w); say('MEGMARADT' if e2 == e1 else 'ELVESZETT', e2)
except (ViceError, AssertionError) as e: say('HIBA', repr(e))
finally: v.close()
