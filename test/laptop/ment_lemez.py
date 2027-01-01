"""Hideg inditas, 5. palya ketszer, uj nev, mentes, aztan ujrainditas a mentett lemezrol. ment22.py 1541|1571|1581"""
import os, sys, subprocess
typ = sys.argv[1]; pass
from jatek import *
n = 'me23-' + typ; say = lambda *a: print(typ, '%6.0f mp' % v.t(), *a, flush=True); C1 = exe('c1541')
def bot(be): q = b'JoyPort2Device'; v.cmd(0x52, struct.pack('<BB', 1, len(q)) + q + struct.pack('<BB', 1, 37 if be else 0)); v.sticks = {2: 0} if be else {}
def boot(): say('foldgomb', v.until(v.globe, 12000, 5)); v.run(100); v.nyom(FIRE, lambda: v.g('leaving'), 200); say('bevezeto', v.until(v.intro, 12000, 5)); v.run(15); fel()
def fel():
    f = lambda: v.until(lambda: v.byte(I['held']) == 0, 3000)
    while v.byte(I['page']) < 3 and v.intro(): f(); q = v.byte(I['page']); v.nyom(RIGHT, lambda: v.byte(I['page']) != q, 3000)
    f(); v.nyom(FIRE, lambda: v.byte(I['through']) or v.game(), 3000); say('jatek', v.until(v.game, 15000, 5)); say('menu', v.menube()); v.run(60)
v = meghajto(n, typ, ports=(0, 37)); img = None
try:
    boot(); say('disk_alive', v.b('disk_alive'))
    for kor in (1, 2):
        v.until(lambda: v.steady(0), 1500); v.poke(A['set_players'], bytes([0, 0, 6, 1, 1, 4, 0, 1])); v.joy(FIRE); v.run(6); v.joy(0); t = v.frame; ok = v.until(lambda: v.b('state') == 1, 4000)
        say('5. palya, %d.: %s, %.1f mp, disk_have %d' % (kor, ok, (v.frame - t) / 50.1, v.b('disk_have')))
        for _ in range(60): v.poke(A['hp'], b'\x28'); v.poke(A['safe'], b'\x43'); v.run(10)
        say('  12 mp mulva allapot', v.b('state'), 'utem', v.b('bar')); v.shot(KEP + '/ment-%s-%d.png' % (typ, kor))
        if kor == 2: v.poke(A['score'], bytes([0, 0x55, 0x33]))
        bot(False); v.key('stop'); v.run(6); v.key(); v.run(150)
        for _ in range(20):
            if v.b('state') == 6 and v.b('naming'):
                for c in 'mentes': v.key(c); v.run(4); v.key(); v.run(6)
                v.key('return'); v.run(6); v.key(); t = v.frame; v.run(100); ok = v.until(lambda: not v.b('unsaved') and not v.b('disk_save'), 3000); say('mentes kesz:', ok, '%.1f mp' % ((v.frame - t) / 50.1)); break
            if v.steady(0): break
            v.key('return'); v.run(6); v.key(); v.run(80)
        v.run(300)
        for _ in range(20):
            if v.steady(0): break
            v.game() and (v.key('stop'), v.run(6), v.key()); v.run(60)
        bot(True); v.run(60)
    v.run(1200); say('tablazat', v.mem(A['table'], 9).hex()); T = v.mem(A['table'], 45)
    lem = [x for x in v.p.args if str(x).lower().endswith(('.d64', '.d81'))][-1]
    v.close(); out = os.path.abspath('run/saved-%s.bin' % typ); r = subprocess.run([C1, '-attach', lem, '-read', 'saved,s', out], capture_output=True, text=True); d = open(out, 'rb').read(); print(typ, 'SAVED', len(d), 'bajt; a tabla benne van:', T in d)
    v = meghajto(n + 'b', typ, img=lem, ports=(0, 37)); boot(); print(typ, 'ujrainditas utan a tabla ugyanaz:', v.mem(A['table'], 45) == T)
finally: v.close()
