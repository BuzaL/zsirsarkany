import os, sys, shutil
src = open(os.path.dirname(os.path.abspath(__file__)) + '/ment_cart.py', encoding='utf-8').read(); src = src[src.index("import os"):src.index("v = nyit('')")].replace("'m23-%s-%s-%s' % (t, eset, mod)", "'n4-%s-%s-%s' % (t, eset, mod)"); exec(src)
FOK, JAT = int(eset), int(mod); v = nyit(''); B = lambda k, i=0: v.byte(A[k] + i); say = lambda *a: print(*a, flush=True)
def ved():
    v.poke(A['safe'], b'\x43\x43'); v.poke(A['hp'], b'\x28\x28')
    if JAT == 2: v.poke(A['ship_xh'] + 1, b'\x14' if B('hole_x') > 85 else b'\x8c'); v.poke(A['ship_y'] + 1, b'\xdc'); v.poke(A['face'] + 1, b'\1' if B('hole_x') > 85 else b'\0')
try:
    menube(v); v.poke(A['set_players'], bytes([JAT - 1, 0, 6, FOK, 1, 3, 0, 1])); v.nyom(FIRE, lambda: v.b('state') == 1, 900); v.run(60); SN = {}
    for k in range(6000):
        ved(); v.poke(A['ship_xh'], b'\x14' if B('hole_x') > 85 or not B('fall_way') else b'\x8c'); v.poke(A['ship_y'], b'\x3c'); v.run(1)
        if B('hole_wait'):
            for nev, hol in (('jobbrol jon', 125), ('kozepen', 84), ('balra tart', 60)):
                if nev not in SN and B('hole_x') <= hol: SN[nev] = (WORK + '/run/%s-%d.vsf' % (n, hol)).replace('/', chr(92)); v.dump(SN[nev], 0); say('fok', FOK, nev, 'hole_x', B('hole_x'), 'utem', B('bar'), 'fall_way', B('fall_way'))
            if len(SN) == 3: break
    for nev in SN:
        for f, fn in ((1, 'hattal (balra nez)'), (0, 'szemben (jobbra nez)')):
            for y in (55, 80, 100, 225):
                v.undump(SN[nev]); v.joy(0); v.poke(A['ship_xh'], bytes([16 if nev != 'balra tart' else 8])); v.poke(A['ship_y'], bytes([y])); v.poke(A['face'], bytes([f])); o = 'nem ment at'; fo = 0
                for k in range(420):
                    ved(); v.joy(RIGHT | (UP if y < 141 else DOWN)); v.run(1)
                    if k % 8 == 4 and any(v.mem(0x0400 if 0 else A.get('SCREEN', 0x5c00) + 24 * 40 + 14, 12)): fo += 1
                    if B('ship_mode'): o = 'ELNYELTE' if B('ship_mode') == 1 else 'mod %d' % B('ship_mode'); break
                    if B('ship_xh') + 12 > B('hole_x') + 20: o = 'ATMENT'; break
                    if v.b('state') != 1: o = 'vege'; break
                say('  %-12s %-22s y %3d: %s, %d kocka, x %d, lyuk %d, fall_way %d' % (nev, fn, y, o, k, B('ship_xh'), B('hole_x'), B('fall_way')))
except (ViceError, AssertionError) as e: say('HIBA', repr(e))
finally: v.close()
