"""Cold start from disk, cartridge or tape: the four pages of the introduction as pictures, then the game. intro.py disk|cart|tape"""
import os, sys, ctypes
ctypes.windll.kernel32.SetProcessAffinityMask(ctypes.c_void_p(ctypes.windll.kernel32.GetCurrentProcess()), 0xFF00)
pass; from jatek import *
var = sys.argv[1]; n = 'i4-' + var
if var == 'cart': A.clear(); A.update(cimkek('game-cart')); G.update({k: x for k, x in cimkek('globe-cart').items() if k in G}); I.update({k: x for k, x in cimkek('intro-cart').items() if k in I})
if var == 'tape': A.clear(); A.update(cimkek('game-tape')); I.update({k: x for k, x in cimkek('intro-tape').items() if k in I})
if var in ('cart', 'tape'): c = WORK.replace('/', chr(92)) + r'\lemez\%s.%s' % (n, 'crt' if var == 'cart' else 'tap'); shutil.copyfile(MAPPA + '/jatek.' + c[-3:], c); v = Jatek(n, ['-cartcrt', c] if var == 'cart' else ['-autostart', c], console=True, ports=(0, 37))
else: v = meghajto(n, '1541')
try:
    if var != 'tape': v.until(v.globe, 9000); v.run(60); v.nyom(FIRE, lambda: v.g('leaving'), 200)
    print(var, 'intro', v.until(v.intro, 14000, 5), '%.0f mp' % v.t(), flush=True); v.run(60); P = lambda: v.byte(I['page']); seen = set()
    for k in range(900):
        p = P()
        if p not in seen: seen.add(p); v.run(80); v.shot(KEP + '/intro-%s-%d.png' % (var, p)); print(var, 'lap', p, '%.0f mp' % v.t(), flush=True)
        if p >= 3: break
        v.joy(RIGHT); v.run(4); v.joy(0); v.run(26)
    print(var, 'jatekig:', v.until(lambda: v.game() or (v.joy(FIRE if v.frame % 40 < 6 else 0) or False), 14000, 2), '%.0f mp' % v.t(), flush=True); v.joy(0); v.run(200); v.shot(KEP + '/intro-%s-utana.png' % var)
except Exception as e: print(var, 'HIBA', repr(e))
finally: v.close()
