"""Stage 1: turning round with the key (k) or the stick (s), picture by picture. fordul1.py x LEVEL k|s"""
import os, sys, shutil, ctypes
ctypes.windll.kernel32.SetProcessAffinityMask(ctypes.c_void_p(ctypes.windll.kernel32.GetCurrentProcess()), 0xFF00)
src = open(os.path.dirname(os.path.abspath(__file__)) + '/ment_cart.py', encoding='utf-8').read(); src = src[src.index("import os"):src.index("v = nyit('')")].replace("'m23-%s-%s-%s' % (t, eset, mod)", "'f1-%s-%s-%s' % (t, eset, mod)"); exec(src)
FOK = int(eset); v = nyit(''); B = lambda k, i=0: v.byte(A[k] + i); say = lambda *a: print(*a, flush=True)
SH = next(k for k in KEYS if 'shift' in k.lower()) if 'KEYS' in globals() else 'lshift'
def ved(): v.poke(A['safe'], b'\x43\x43'); v.poke(A['hp'], b'\x28\x28'); v.poke(A['ship_y'], b'\x3c'); v.poke(A['ship_xh'], b'\x20')
def mut(): return bytes(v.mem(0xd000, 1, 'io')) and tuple(v.mem(A['live_id'], 4)) + (v.byte(A['face']), v.byte(A['turning']))
STICK = mod == 's'
def fordit():
    L = []
    def lep(): ved(); v.run(1); L.append(mut())
    if STICK:
        f = B('face'); e, h = (LEFT, RIGHT) if f else (RIGHT, LEFT)
        for bot, n_ in ((e, 3), (0, 2), (h, 3), (FIRE, 4), (0, 14)):
            v.joy(bot)
            for _ in range(n_): lep()
    else:
        v.key(SH); [lep() for _ in range(3)]; v.key(); [lep() for _ in range(23)]
    return L
try:
    menube(v); v.poke(A['set_players'], bytes([0, 0, 6, FOK, 1, 0, 0, 1])); v.nyom(FIRE, lambda: v.b('state') == 1, 900); v.run(90); n1 = n2 = 0
    for k in range(6000):
        if v.b('state') != 1: break
        fw = B('fall_way'); bar = B('bar')
        if (not fw and n1 < 6 and k % 40 == 0) or (fw and n2 < 5 and k % 20 == 0):
            if fw: n2 += 1
            else: n1 += 1
            f0 = B('face'); L = fordit(); f1 = B('face'); r = []
            for x in L:
                if not r or r[-1] != x: r.append(x)
            say('utem %2d fall_way %d: %s -> %s %-12s rajzok (kep-azonositok, face, turning): %s' % (bar, fw, 'JB'[f0], 'JB'[f1], 'FORDULT' if f0 != f1 else 'nem fordult', ' '.join('%d%d%d%d/%d/%d' % x for x in r)[:150]))
        ved(); v.run(1)
        if n2 >= 5: break
except (ViceError, AssertionError) as e: say('HIBA', repr(e))
finally: v.close()
