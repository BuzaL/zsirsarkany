"""kazf7.py VALTOZAT: kazetta, menubol F7; el-e a program, latszik-e a toplista"""
import os, sys
pass; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from jatek import *
A.clear(); A.update(cimkek('game-tape')); n = 'kazf7-' + sys.argv[1]; c = WORK.replace('/', chr(92)) + r'\lemez\%s.tap' % n; shutil.copyfile(MAPPA + '/jatek.tap', c); v = Jatek(n, ['-autostart', c], console=True, ports=(0, 37)); say = lambda *a: print(sys.argv[1], '%5.0f mp' % v.t(), *a, flush=True)
try:
    for k in range(5000):
        if v.game() and v.b('state') in (0, 4): break
        if k % 8 == 0: v.joy(FIRE)
        elif k % 8 == 1: v.joy(0)
        v.run(10)
    v.joy(0); v.run(60); say('jatek', v.game(), STATES.get(v.b('state')))
    for _ in range(20):
        if v.steady(0): break
        if v.b('state') == 4: v.tap(FIRE, 5, 60)
        else: v.run(30)
    v.run(100); say('menu', v.steady(0)); q = b'JoyPort2Device'; v.cmd(0x52, struct.pack('<BB', 1, len(q)) + q + struct.pack('<BB', 1, 0)); v.sticks = {}
    L = open(BUILD + '/game-tape-raw.prg', 'rb').read(); print(sys.argv[1], 'fd5c:', v.mem(0xfd5c, 40).hex(), 'a programban benne van:', bytes(v.mem(0xfd5c, 24)) in L)
    def lyuk(t):
        f = v.b('frame'); p = v.pixels()[2]; kul = 0
        for _ in range(12): v.run(5); q = v.pixels()[2]; kul += q != p; p = q
        say(t, STATES.get(v.b('state')), 'frame halad', v.b('frame') != f, 'pc %04x' % v.regs()['PC'], 'valtozo kepek', kul, 'closed', v.b('closed'))
    lyuk('menu'); v.key('f7'); v.run(6); v.key()
    for k in range(5): v.run(200); lyuk('F7 utan')
    v.shot(KEP + '/kazf7-%d.png' % 5)
    for g in ('f7', 'return', 'f7'): v.key(g); v.run(6); v.key(); v.run(120); lyuk('gomb ' + g)
    v.shot(KEP + '/kazf7-vege.png')
except ViceError as e: say('HIBA', e)
finally: v.close()
