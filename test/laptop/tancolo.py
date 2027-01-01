"""Disk, cold start: the show of the high scores twice, out of it with KEY, then a new game. tancolo.py x return|f7 FRAMES"""
import os, sys, shutil
KE, KI_, VAR = sys.argv[1], sys.argv[2], int(sys.argv[3])
HX = os.path.dirname(os.path.abspath(__file__)); pass; pass
from jatek import *
from PIL import Image
A.update({l.split()[2][1:]: int(l.split()[1], 16) for l in open(BUILD + '/game.lbl') if l.startswith('al ')}); n = 'p23-%s-%s-%d' % (KE, KI_, VAR); d = WORK.replace('/', chr(92)) + r'\lemez\%s.d64' % n; shutil.copyfile(MAPPA + '/1-oldal.d64', d); v = meghajto(n, '1541', img=d, ports=(0, 37)); say = lambda *a: print('%5.0f mp' % v.t(), *a, flush=True)
def bot(be): q = b'JoyPort2Device'; v.cmd(0x52, struct.pack('<BB', 1, len(q)) + q + struct.pack('<BB', 1, 37 if be else 0)); v.sticks = {2: 0} if be else {}
mus = lambda: v.mem(0xffff, 1)[0] == 0xc8
try:
    assert v.until(v.globe, 9000, 5); v.run(80); v.nyom(FIRE, lambda: v.g('leaving'), 200); assert v.until(v.intro, 6000, 5); v.run(15); v.atlapoz(); assert v.until(lambda: v.steady(0), 1500); v.run(60); bot(False); say('menu')
    def naplo(k, cim):
        f0 = v.frame; e = None; o = []
        for _ in range(k):
            q = (STATES.get(v.b('state')), 'musor' if mus() else '-', 'half %02x' % v.b('table_half'), 'have %d' % v.b('disk_have'), 'st %d' % v.b('disk_state'))
            if q[:2] != (e or ())[:2]: o.append('%d: %s' % (v.frame - f0, ' '.join(q)))
            e = q; v.run(1)
        say(cim, ' | '.join(o), '|| vegen', *e)
    v.key('f7'); v.run(6); v.key(); assert v.until(mus, 2000); say('musor'); v.until(lambda: v.b('table_half') & 1, 1500); v.run(VAR); naplo(5, 'most')
    v.key(KI_); v.run(6); v.key(); naplo(150, 'kilepes ' + KI_); v.key('f7'); v.run(6); v.key(); naplo(1000, 'F7'); v.key(KI_); v.run(6); v.key(); naplo(150, 'kilepes'); v.key('return'); v.run(6); v.key(); naplo(400, 'RETURN')
except (ViceError, AssertionError) as e: say('HIBA', repr(e))
finally: v.close()
