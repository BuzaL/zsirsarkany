"""ROUND mind a 72 nyelven, cartridge: beallitasok es a palya eleje (a palya neve, folotte a kor). kornyelv.py RESZ RESZEK [KOR]"""
import sys
from jatek import *
A.clear(); A.update(cimkek('game-cart')); G.update({k: x for k, x in cimkek('globe-cart').items() if k in G}); BOOT = cimkek('cart'); part, parts = int(sys.argv[1]), int(sys.argv[2]); kor = int(sys.argv[3]) if len(sys.argv) > 3 else 1; out = KEP + '/kor'; os.makedirs(out, exist_ok=True)
c = WORK.replace('/', chr(92)) + r'\lemez\korny-%d.crt' % part; shutil.copyfile(MAPPA + '/jatek.crt', c); v = Jatek('korny-%d' % part, ['-cartcrt', c, '+easyflashcrtwrite'], console=True, ports=(0, 0)); pat = bytes(LANGS.index(i[3]) for i in items())
try:
    for l in LANGS[part::parts]:
        try:
            v.cmd(0xcc, b'\1'); v.run(20); assert v.until(v.globe, 400), 'foldgomb'
            v.run(20); m = v.mem(0, 0x10000); at = m.find(pat); assert at > 0; v.poke(at, bytes([LANGS.index(l)]) * len(pat)); v.poke(BOOT['intro_seen'], b'\x80'); v.key('return'); ok = v.until(lambda: v.g('leaving'), 60); v.key()
            assert v.until(v.game, 900), 'jatek'
            for _ in range(20):
                if v.b('state') == 0 and v.steady(0): break
                if v.b('state') == 4: v.key('return'); v.run(6); v.key()
                v.run(40)
            v.run(10); jo = v.byte(0xdf22, 'io') == LANGS.index(l)
            be = bytes([0, 0, 6, 1, 1, (1, 2, 0)[part % 3], kor, 1]); v.until(lambda: v.steady(0) and v.mem(A['idle'], 2) != bytes(2), 900); v.run(20); v.poke(A['set_players'], be); n = 0
            while v.b('state') != 1 and n < 5: v.key('return'); v.run(6); v.key(); v.until(lambda: v.b('state') == 1, 250); n += 1
            assert v.b('state') == 1, 'palya'
            v.run(45); v.shot('%s/%s-2palya.png' % (out, l)); print(l, 'ok' if jo else 'ROSSZ NYELV', flush=True)
        except AssertionError as e: print(l, 'HIBA', e, S() if 0 else '', flush=True)
finally: v.close()
