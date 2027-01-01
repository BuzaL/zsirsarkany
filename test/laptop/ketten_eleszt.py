"""Two players, cartridge: grease (10), a shield (11) or a bomb (12) brings the other dragon back. ketten_eleszt.py x STAGE vissza KIND"""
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
PAL = int(eset); P = lambda k: int(v.mem(A[k], 3)[::-1].hex()); FJ = int(sys.argv[4]) if len(sys.argv) > 4 else 10; v = nyit('')
M = lambda q: v.byte(A['ship_mode'] + q)
def hajt(q, fajtak, cel, meddig=500, masik=True):         # a q sarkanyt a kivant targyra viszi; a masik vedve all
    for k in range(meddig):
        if cel(): return k
        r = v.mem(A['r_kind'], 30); i = next((i for i in range(30) if r[i] in fajtak and 20 < v.byte(A['r_xh'] + i) < 150), None); hal = FJ not in fajtak
        if not hal and i is None:
            i = next((i for i in range(30) if r[i] in (1, 2, 3) and 40 < v.byte(A['r_xh'] + i) < 140), None)
            if i is not None: v.poke(A['r_kind'] + i, bytes([FJ]))
        v.poke(A['safe'], bytes([0 if z == q and hal or z != q and not masik else 0x43 for z in (0, 1)])); v.poke(A['m_drop'], b'\xff')
        if hal: v.poke(A['hp'] + q, b'\1')
        if i is not None and M(q) == 0: v.poke(A['ship_xh'] + q, v.mem(A['r_xh'] + i, 1)); v.poke(A['ship_y'] + q, bytes([max(50, min(226, v.byte(A['r_y'] + i)))]))
        elif M(q) == 0: v.poke(A['ship_xh'] + q, b'\x18'); v.poke(A['ship_y'] + q, bytes([60 + k * 11 % 150]))
        v.joy(FIRE if k % 8 < 4 else 0); v.run(2)
    return None
al = lambda: 'allapot %s, pont %d (alap %d), zsir %s, mod %s' % (STATES.get(v.b('state')), P('score'), P('score_from'), list(v.mem(A['hp'], 2)), list(v.mem(A['ship_mode'], 2)))
try:
    menube(v); v.poke(A['set_players'], bytes([1, 0, 6, 1, 1, PAL - 1, 0, 1])); v.nyom(FIRE, lambda: v.b('state') == 1, 600); v.run(80); say('indul:', al(), 'players', v.b('players'))
    if len(sys.argv) > 3:
        v.poke(A['score'], bytes([0x00, 0x50, 0x02])); v.run(2)
        for kor in (1, 2):
            q = kor % 2; k = hajt(q, (1, 2, 3), lambda: M(q) in (2, 3)); a = P('score'); say(kor, '%d. sarkany elesik (%s): %s' % (q + 1, k, al())); k = hajt(1 - q, (FJ,), lambda: M(q) == 0 and v.byte(A['hp'] + q) > 0, 400); say(kor, {10: 'ZSIR', 11: 'PAJZS', 12: 'BOMBA'}[FJ] + ' felveve, %d. sarkany vissza (%s): %s, a pont %s' % (q + 1, k, al() + ' bombak %s pajzs %s' % (list(v.mem(A['bombs'], 2)), list(v.mem(A['shield'], 2))), 'nem csokkent' if P('score') >= a else 'CSOKKENT')); v.run(100)
    else:
        for kor in (1, 2, 3):
            pont = P('score_from') + 20000 * kor; v.poke(A['score'], bytes.fromhex('%06d' % pont)[::-1]); v.run(2)
            k = hajt(kor % 2, (1, 2, 3), lambda: M(kor % 2) in (2, 3)); k2 = hajt(1 - kor % 2, (1, 2, 3), lambda: M(1 - kor % 2) in (2, 3) or v.b('state') != 1); v.joy(0); ok = v.until(lambda: v.b('state') == 3 and v.b('scene') == 1, 900); p, f = P('score'), P('score_from'); say(kor, 'mindketto elesett (%s, %s) %s:' % (k, k2, ok), al()); v.run(80)
            for _ in range(14):
                if v.b('state') != 3: break
                v.poke(A['pick'], b'\1'); v.joy(FIRE); v.run(5); v.joy(0); v.run(15)
            ok = v.until(lambda: v.b('state') == 1, 1500); vart = (p + f) // 20 * 10; say(kor, 'folytatas %s: %s | vart alap %d: %s' % (ok, al(), vart, 'JO' if P('score_from') == vart else 'ROSSZ')); v.shot(WORK + '/ki/%s-%d.png' % (n, kor)); v.run(60)
except (ViceError, AssertionError) as e: say('HIBA', repr(e), al())
finally: v.close()
