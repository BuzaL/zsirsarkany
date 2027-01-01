"""Two players, cartridge: what does not fit into one dragon goes to the other. ketten_maradek.py x STAGE"""
import os, sys, shutil
t, eset, mod = sys.argv[1], sys.argv[2], 'k'; HX = os.path.dirname(os.path.abspath(__file__)); pass; pass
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
PAL = int(eset); P = lambda k: int(v.mem(A[k], 3)[::-1].hex()); v = nyit('')
M = lambda q: v.byte(A['ship_mode'] + q)
def hajt(q, fajtak, cel, meddig=500, masik=True):         # a q sarkanyt a kivant targyra viszi; a masik vedve all
    for k in range(meddig):
        if cel(): return k
        r = v.mem(A['r_kind'], 30); i = next((i for i in range(30) if r[i] in fajtak and 20 < v.byte(A['r_xh'] + i) < 150), None); hal = 10 not in fajtak
        if not hal and i is None:
            i = next((i for i in range(30) if r[i] in (1, 2, 3) and 40 < v.byte(A['r_xh'] + i) < 140), None)
            if i is not None: v.poke(A['r_kind'] + i, b'\x0a')
        v.poke(A['safe'], bytes([0 if z == q and hal or z != q and not masik else 0x43 for z in (0, 1)])); v.poke(A['m_drop'], b'\xff')
        if hal: v.poke(A['hp'] + q, b'\1')
        if i is not None and M(q) == 0: v.poke(A['ship_xh'] + q, v.mem(A['r_xh'] + i, 1)); v.poke(A['ship_y'] + q, bytes([max(50, min(226, v.byte(A['r_y'] + i)))]))
        elif M(q) == 0: v.poke(A['ship_xh'] + q, b'\x18'); v.poke(A['ship_y'] + q, bytes([60 + k * 11 % 150]))
        v.joy(FIRE if k % 8 < 4 else 0); v.run(2)
    return None
al = lambda: 'allapot %s, pont %d (alap %d), zsir %s, mod %s' % (STATES.get(v.b('state')), P('score'), P('score_from'), list(v.mem(A['hp'], 2)), list(v.mem(A['ship_mode'], 2)))
try:
    menube(v); v.poke(A['set_players'], bytes([1, 0, 6, 1, 1, PAL - 1, 0, 1])); v.nyom(FIRE, lambda: v.b('state') == 1, 600); v.run(80); say('indul:', al(), 'players', v.b('players'))
    for (a, b) in ((40, 10), (35, 20), (20, 20), (40, 38), (38, 40)):
        for q in (0, 1):
            h = [a, b] if q == 0 else [b, a]; g0 = v.byte(A['lap_grease']); ok = None
            for k in range(400):
                v.poke(A['safe'], b'\x43\x43'); v.poke(A['hp'], bytes(h)); r = v.mem(A['r_kind'], 30); i = next((i for i in range(30) if r[i] in (1, 2, 3, 10) and 40 < v.byte(A['r_xh'] + i) < 140), None); v.poke(A['ship_xh'] + 1 - q, b'\x18'); v.poke(A['ship_y'] + 1 - q, b'\x38')
                if i is not None: v.poke(A['r_kind'] + i, b'\x0a'); v.poke(A['ship_xh'] + q, bytes([v.byte(A['r_xh'] + i) - 6])); v.poke(A['ship_y'] + q, bytes([max(90, min(226, v.byte(A['r_y'] + i)))]))
                v.run(1)
                if v.byte(A['lap_grease']) != g0: ok = k; break
            [v.poke(A['r_kind'] + z, b'\0') for z in range(30) if v.byte(A['r_kind'] + z) == 10]
            e = list(v.mem(A['hp'], 2)); m = v.b('m_heal'); t = h[q] + m; vart = list(h); vart[q] = min(40, t); vart[1 - q] = min(40, h[1 - q] + max(0, t - 40)); say('%d. veszi fel, zsir %s + %d -> %s, vart %s: %s' % (q + 1, h, m, e, vart, 'JO' if e == vart else 'ROSSZ')); v.run(40)
except (ViceError, AssertionError) as e: say('HIBA', repr(e), al())
finally: v.close()
