"""How hard the hole draws up and down, bar by bar. lyuk_kicsi.py x STAGE(1-3) LEVEL"""
import os, sys, shutil, ctypes
ctypes.windll.kernel32.SetProcessAffinityMask(ctypes.c_void_p(ctypes.windll.kernel32.GetCurrentProcess()), 0xFF00)
src = open(os.path.dirname(os.path.abspath(__file__)) + '/ment_cart.py', encoding='utf-8').read(); src = src[src.index("import os"):src.index("v = nyit('')")].replace("'m23-%s-%s-%s' % (t, eset, mod)", "'kh-%s-%s-%s' % (t, eset, mod)").replace('ports=(0, 37)', 'ports=(37, 37)'); exec(src)
PAL, FOK = int(eset), int(mod); v = nyit(''); B = lambda k, i=0: v.byte(A[k] + i); say = lambda *a: print(*a, flush=True)
def ved(): v.poke(A['safe'], b'\x43\x43'); v.poke(A['hp'], b'\x28\x28')
try:
    menube(v); v.poke(A['set_players'], bytes([0, 0, 6, FOK, 1, PAL - 1, 0, 1])); v.nyom(FIRE, lambda: v.b('state') == 1, 900); v.run(60); say('jatekosok', v.b('players'))
    N = 20
    for u in range(38, 49):
        for k in range(2400):
            if B('bar') >= u: break
            ved(); v.poke(A['ship_xh'], b'\x14\x14'); v.poke(A['ship_y'], b'\x3c\x3c'); v.run(1)
        o = []
        for dx in (0, 30, -30, 60, -60):
            x = B('hole_x') - 12 + dx
            if not 10 < x < 147: o.append('   -  '); continue
            ved(); v.poke(A['ship_xh'], bytes([x, 0x14])); v.poke(A['ship_y'], bytes([200, 60])); v.poke(A['ship_yl'], b'\0\0'); y0 = 200; x0 = x
            for k in range(6): ved(); v.run(1)
            y = B('ship_y') + B('ship_yl') / 256; o.append('%+.2f' % ((y - y0) / 6))
        say('palya', PAL, 'fok', FOK, 'utem', u, 'meret', B('hole_shown'), 'hole_x', B('hole_x'), 'fuggoleges kepsor/kocka, oldalt 0/+30/-30/+60/-60:', ' '.join(o))
except (ViceError, AssertionError) as e: say('HIBA', repr(e))
finally: v.close()
