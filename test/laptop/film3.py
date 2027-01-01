"""Film 3 from the cartridge for looking at the films (make filmkeys), every picture: ZS_WORK/ki/NAME.idx, 384 x 272 bytes each. film3.py NAME [x] [FRAMES]. Then: felvill.py NAME.idx"""
import os, sys
ki = sys.argv[1]; ver = sys.argv[2] if len(sys.argv) > 2 else '21'; MAX = int(sys.argv[3]) if len(sys.argv) > 3 else 9000; H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(H)); pass
from jatek import *
A.clear(); A.update(cimkek('game-cart')); n = 'f3-' + ki; c = WORK.replace('/', chr(92)) + r'\lemez\%s.crt' % n; shutil.copyfile(MAPPA + '/filmek.crt', c); RAW = open(BUILD + '/game-cart-raw.prg', 'rb').read(); v = Jatek(n, ['-cartcrt', c, '+easyflashcrtwrite'], console=True, ports=(0, 37))
try:
    v.until(v.globe, 9000); v.run(60); v.nyom(FIRE, lambda: v.g('leaving'), 100); v.until(v.intro, 6000); v.run(15); v.atlapoz(); v.until(lambda: v.steady(0) and v.byte(A['idle']), 3000); v.run(60); v.joy(0)
    v.cmd(0x52, struct.pack('<BB', 1, 14) + b'JoyPort2Device' + struct.pack('<BB', 1, 0)); v.sticks = {}; v.key('f5'); v.run(6); v.key(); v.shot(WORK + '/ki/%s-elott.png' % ki); f = open(WORK + '/ki/%s.idx' % ki, 'wb'); vissza = lambda: v.game() and v.mem(0x80d, 3) == RAW[14:17]; k = 0; ment = False
    import json; json.dump([list(p) for p in v.pal], open(WORK + '/ki/pal.json', 'w'))
    while k < MAX:
        v.run(1); f.write(v.pixels()[2]); k += 1
        if k % 25 == 0:
            if not vissza(): ment = True
            elif ment: break
    print(ki, k, 'kocka', flush=True)
finally: v.close()
