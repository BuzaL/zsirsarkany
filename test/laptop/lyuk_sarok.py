"""The hole of stages 1 to 3: who can still get away from the corner. lyuk_sarok.py x STAGE(1-3) LEVEL(0-2)"""
import os, sys, shutil
src = open(os.path.dirname(os.path.abspath(__file__)) + '/ment_cart.py', encoding='utf-8').read(); src = src[src.index("import os"):src.index("v = nyit('')")].replace("'m23-%s-%s-%s' % (t, eset, mod)", "'ts-%s-%s-%s' % (t, eset, mod)"); exec(src)
PAL, FOK = int(eset), int(mod); v = nyit(''); B = lambda k, i=0: v.byte(A[k] + i); say = lambda *a: print(*a, flush=True)
try:
    menube(v); v.poke(A['set_players'], bytes([0, 0, 6, FOK, 1, PAL - 1, 0, 1])); v.nyom(FIRE, lambda: v.b('state') == 1, 900); v.run(60)
    for k in range(3300):
        if B('hole_shown') < 128: break
        v.poke(A['safe'], b'\x43\x43'); v.poke(A['hp'], b'\x28'); v.poke(A['ship_xh'], b'\x14'); v.poke(A['ship_y'], b'\x3c'); v.run(2)
    SN = (WORK + '/run/%s.vsf' % n).replace('/', chr(92)); u0 = B('bar'); v.dump(SN, 0)
    say('m_front', B('m_front'))
    for nev, x0, y0, irany, fordul, ut in (('sarok: 47-nel fordul, balra le', 146, 228, LEFT | DOWN, 1, 47), ('sarok: 48-nal fordul, balra le', 146, 228, LEFT | DOWN, 1, 48), ('sarok: 49-nel fordul, balra le', 146, 228, LEFT | DOWN, 1, 49), ('sarok: 48, balra, le nem', 146, 228, LEFT, 1, 48), ('sarok: 48, fordulas nelkul', 146, 228, LEFT | DOWN, 0, 48)):
        v.undump(SN); v.joy(0); v.poke(A['ship_xh'], bytes([x0])); v.poke(A['ship_y'], bytes([y0])); o = 'meg el'; t = []
        for k in range(1500):
            v.poke(A['safe'], b'\x43\x43'); v.poke(A['hp'], b'\x28'); b = B('bar')
            if fordul and b >= ut: v.poke(A['face'], b'\1')
            v.joy(irany if b >= ut else DOWN); v.run(1); m = B('ship_mode')
            if k % 100 == 0: t.append(B('ship_xh'))
            if m == 1: o = 'ELNYELTE, %d. utem' % b; break
            if m or v.b('state') != 1: o = 'TULELTE' if m in (5, 6) else 'mod %d' % m; break
        say('palya', PAL, 'fok', FOK, '%-26s' % nev, o, k, 'kocka, x:', t)
except (ViceError, AssertionError) as e: say('HIBA', repr(e))
finally: v.close()
