"""Which way and how hard a hole draws, from eight places around it. lyuk_ero.py x STAGE(1-5) LEVEL"""
import os, sys, shutil
src = open(os.path.dirname(os.path.abspath(__file__)) + '/ment_cart.py', encoding='utf-8').read(); src = src[src.index("import os"):src.index("v = nyit('')")].replace("'m23-%s-%s-%s' % (t, eset, mod)", "'hy-%s-%s-%s' % (t, eset, mod)"); exec(src)
PAL, FOK = int(eset), int(mod); v = nyit(''); B = lambda k, i=0: v.byte(A[k] + i); say = lambda *a: print(*a, flush=True)
try:
    menube(v); v.poke(A['set_players'], bytes([0, 0, 6, FOK, 1, PAL - 1, 0, 1])); v.nyom(FIRE, lambda: v.b('state') == 1, 900); v.run(60)
    for k in range(3300):
        if B('hole_shown') < 128 and (PAL == 5 and k > 100 and 70 < B('hole_y') + 43 < 170 and 40 < B('hole_x') < 130 or B('hole_shown') == 3): break
        v.poke(A['safe'], b'\x43\x43'); v.poke(A['hp'], b'\x28')
        if PAL < 5: v.poke(A['ship_xh'], b'\x14'); v.poke(A['ship_y'], b'\x3c')
        else: v.poke(A['ship_xh'], bytes([20 if B('hole_x') > 85 else 140])); v.poke(A['ship_y'], bytes([64 if B('hole_y') > 90 else 210]))
        v.run(2)
    if PAL == 4:
        for _ in range(900):
            if 60 < B('hole_x') < 100: break
            v.poke(A['safe'], b'\x43\x43'); v.poke(A['hp'], b'\x28'); v.poke(A['ship_xh'], bytes([10 if B('hole_x') > 90 else 140])); v.poke(A['ship_y'], b'\x3c'); v.run(2)
    if PAL == 4: v.run(1); v.poke(A['ship_xh'], b'\x14'); v.poke(A['ship_y'], b'\x3c')
    hx = B('hole_x'); hy = B('hole_y') + 43 if PAL == 5 else 141; say('PALYA', PAL, 'fok', FOK, 'utem', B('bar'), 'meret', B('hole_shown'), 'hole_x', hx, 'kozep y', hy); SN = (WORK + '/run/%s.vsf' % n).replace('/', chr(92)); v.dump(SN, 0)
    for nev, dx, dy in (('balra tole', -60, 0), ('jobbra tole', 45, 0), ('folotte', 0, -55), ('alatta', 0, 55), ('balra fent', -40, -45), ('balra lent', -40, 45), ('jobbra fent', 30, -45), ('jobbra lent', 30, 45)):
        x, y = hx - 12 + dx // 2, hy + dy
        if not (4 < x < 146 and 52 < y < 226): say('  %-12s nem fer ki a kepen (x %d, y %d)' % (nev, x, y)); continue
        v.undump(SN); v.joy(0); v.poke(A['ship_xh'], bytes([x])); v.poke(A['ship_xl'], b'\0'); v.poke(A['ship_yl'], b'\0'); v.poke(A['ship_y'], bytes([y])); [v.poke(A[q], b'\0') for q in ('speed_lo', 'speed_hi')]; N = 24; ny = 0
        P = lambda: ((B('ship_xh') + B('ship_xl') / 256) * 2, B('ship_y') + B('ship_yl') / 256); a = P(); h0 = (B('hole_x') * 2, B('hole_y'))
        for k in range(N):
            v.poke(A['safe'], b'\x43\x43'); v.poke(A['hp'], b'\x28'); v.run(1)
            if B('ship_mode'): ny = k + 1; break
        b = P(); m = max(1, ny or N); say('  %-12s vizszintes %+5.2f, fuggoleges %+5.2f keppont/kocka%s | lyuk mozgasa %+d, %+d' % (nev, (b[0] - a[0]) / m, (b[1] - a[1]) / m, ', ELNYELTE a %d. kockan' % ny if ny else '', B('hole_x') * 2 - h0[0], B('hole_y') - h0[1]))
except (ViceError, AssertionError) as e: say('HIBA', repr(e))
finally: v.close()
