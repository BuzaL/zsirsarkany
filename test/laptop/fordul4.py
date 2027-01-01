"""Stage 4: when can the dragon turn round. fordul4.py x LEVEL x"""
import os, sys, shutil, ctypes
ctypes.windll.kernel32.SetProcessAffinityMask(ctypes.c_void_p(ctypes.windll.kernel32.GetCurrentProcess()), 0xFF00)
src = open(os.path.dirname(os.path.abspath(__file__)) + '/ment_cart.py', encoding='utf-8').read(); src = src[src.index("import os"):src.index("v = nyit('')")].replace("'m23-%s-%s-%s' % (t, eset, mod)", "'f4-%s-%s-%s' % (t, eset, mod)"); exec(src)
FOK = int(eset); v = nyit(''); B = lambda k, i=0: v.byte(A[k] + i); say = lambda *a: print(*a, flush=True)
SH = next(k for k in KEYS if 'shift' in k.lower()) if 'KEYS' in globals() else 'lshift'
def ved(): v.poke(A['safe'], b'\x43\x43'); v.poke(A['hp'], b'\x28\x28'); v.poke(A['ship_y'], b'\x3c'); v.poke(A['ship_xh'], b'\x20' if B('hole_x') > 85 or not B('hole_wait') else b'\x80')
try:
    menube(v); v.poke(A['set_players'], bytes([0, 0, 6, FOK, 1, 3, 0, 1])); v.nyom(FIRE, lambda: v.b('state') == 1, 900); v.run(60); k = 0; prob = 0; kp = 0
    while v.b('state') == 1 and k < 7000:
        fw = B('fall_way')
        if not fw and k > 400: ved(); v.run(1); k += 1; continue
        f0, x0 = B('face'), B('hole_x'); ved(); v.key(SH); v.run(3); v.key(); v.run(1); k += 4
        for _ in range(24): ved(); v.run(1); k += 1
        f1 = B('face'); prob += 1; say('utem %2d fall_way %d lyuk x %3d: nez %s -> %s %s' % (B('bar'), B('fall_way'), B('hole_x'), 'JB'[f0], 'JB'[f1], 'FORDULT' if f0 != f1 else 'nem fordult'))
        if fw and kp < 12: kp += 1; v.shot(WORK + '/ki/f4-%s-%d-%02d-%s.png' % (t, FOK, kp, 'JB'[f1]))
        for _ in range(12 if fw else 60): ved(); v.run(1); k += 1
    say('vege', STATES.get(v.b('state')), 'utem', B('bar'))
except (ViceError, AssertionError) as e: say('HIBA', repr(e))
finally: v.close()
