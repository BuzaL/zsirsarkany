"""Two players, cartridge: a dragon that does not move takes the grease it draws. ketten_zsir.py x DRAGON(0|1) Y,Y,..."""
import os, sys, shutil
t, eset, mod = sys.argv[1], sys.argv[2], 'k'; HX = os.path.dirname(os.path.abspath(__file__)); pass; pass
from jatek import *
G.update({k: x for k, x in cimkek('globe-cart').items() if k in G}); I.update({k: x for k, x in cimkek('intro-cart').items() if k in I}); LB = MAPPA + '/build/game-cart.lbl' if t == 'x' else '%s/build/game-cart.lbl' % t; A.clear(); A.update({l.split()[2][1:]: int(l.split()[1], 16) for l in open(LB) if l.startswith('al ')})
n = 'zv-%s-%s' % (t, '-'.join(sys.argv[2:]).replace(',', '-')); c = WORK.replace('/', chr(92)) + r'\lemez\%s.crt' % n; shutil.copyfile(MAPPA + '/jatek.crt' if t == 'x' else '%s/build/zsirsarkany.crt' % t, c); say = lambda *a: print(t, eset, mod, *a, flush=True)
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
Q = int(eset); YS = [int(x) for x in sys.argv[3].split(',')]; v = nyit(''); B = lambda k, i=0: v.byte(A[k] + i); import collections
try:
    menube(v); v.poke(A['set_players'], bytes([1, 0, 6, 1, 1, 0, 0, 1])); v.nyom(FIRE, lambda: v.b('state') == 1, 600); v.run(80); print('alaphely', [(B('ship_xh', z), B('ship_y', z)) for z in (0, 1)]); E = collections.Counter(); RO = []; kez = v.frame
    y = 0
    while v.b('state') == 1 and len(RO) < 26 and v.frame - kez < 5200:
        v.poke(A['safe'], b'\x43\x43'); hp = b'\x14\x14'; v.poke(A['hp'], hp); Y = YS[y % len(YS)]
        v.poke(A['ship_xh'] + Q, b'\x30'); v.poke(A['ship_y'] + Q, bytes([Y])); v.poke(A['ship_xh'] + 1 - Q, b'\x80'); v.poke(A['ship_y'] + 1 - Q, bytes([60 if Y > 130 else 220])); v.run(1)
        r = v.mem(A['r_kind'], 30); i = next((i for i in range(30) if r[i] == 1 and 0x30 + 14 < B('r_xh', i) < 0x30 + 40 and 14 < abs(Y + 4 - B('r_cy', i)) < 44), None)
        if i is None: continue
        g0 = B('lap_grease'); v.poke(A['r_kind'] + i, b'\x0a'); L = B('r_link', i)
        if L: j = next((z for z in range(30) if z != i and r[z] == 1 and abs(B('r_xh', z) - B('r_xh', i)) < 2), None); j is not None and v.poke(A['r_kind'] + j, b'\x0a')
        t = []; y += 1
        for k in range(260):
            v.poke(A['safe'], b'\x43\x43'); v.poke(A['ship_xh'] + Q, b'\x30'); v.poke(A['ship_y'] + Q, bytes([Y])); v.run(1)
            if B('lap_grease') != g0: break
            m = [z for z in range(30) if B('r_kind', z) == 10] if k % 20 == 19 else None
            if m is not None:
                if not m: break
                z = m[0]; t.append((k + 1, B('r_xh', z) - 0x30, B('r_cy', z) - Y, B('r_dir', z), B('r_link', z)))
        e = 'felveve' if B('lap_grease') != g0 else 'NEM'; E[e] += 1; RO.append(e); say(Q + 1, 'y', Y, 'link', L, e, k + 1, 'kocka', t[-3:] if e == 'NEM' else '')
        [v.poke(A['r_kind'] + z, b'\0') for z in range(30) if B('r_kind', z) == 10]
    print('OSSZ', Q + 1, YS, dict(E))
except (ViceError, AssertionError) as e: say('HIBA', repr(e))
finally: v.close()
