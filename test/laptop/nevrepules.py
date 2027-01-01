"""Disk: a name flies in the show of the high scores. nevrepules.py x x NAME LINE(1-5) OWN(0|1); the first run only makes the snapshot of the menu"""
import os, sys, shutil, json
KE, FAK, NEV, SOR, SAJ = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), int(sys.argv[5]); HX = os.path.dirname(os.path.abspath(__file__)); pass; pass
from jatek import *
from PIL import Image, ImageDraw
A.update({l.split()[2][1:]: int(l.split()[1], 16) for l in open(BUILD + '/game.lbl') if l.startswith('al ')}); F = 'folt' in sys.argv; n = 'la-%s-%s-%d-%d%s' % (KE, NEV, SOR, SAJ, '-folt' if F else ''); d = WORK.replace('/', chr(92)) + r'\lemez\%s.d64' % n; shutil.copyfile(MAPPA + '/1-oldal.d64', d); v = meghajto(n, '1541', img=d, ports=(0, 37)); say = lambda *a: print('%5.0f mp' % v.t(), *a, flush=True)
for q_ in ('own', 'home_y', 'nm_state'): A[q_] = min(int(l.split()[1], 16) for l in open(BUILD + '/game.lbl') if l.split()[2] == '.' + q_)
def bot(be): q = b'JoyPort2Device'; v.cmd(0x52, struct.pack('<BB', 1, len(q)) + q + struct.pack('<BB', 1, 37 if be else 0)); v.sticks = {2: 0} if be else {}
try:
    SN = (WORK + '/run/la-menu-%s.vsf' % KE).replace('/', chr(92))
    if not os.path.exists(SN):
        assert v.until(v.globe, 9000, 5); v.run(80); v.nyom(FIRE, lambda: v.g('leaving'), 200); assert v.until(v.intro, 6000, 5); v.run(15); v.atlapoz(); assert v.until(lambda: v.steady(0), 1500); v.run(60); bot(False); v.run(900); v.dump(SN, 1); say('pillanatkep'); raise SystemExit
    bot(False); v.undump(SN); v.run(5)
    v.poke(A['table'] + 9 * (SOR - 1), NEV.ljust(6, '\0').encode()); v.poke(A['last_entry'], bytes([9 * (SOR - 1) if SAJ else 255])); say('tabla', v.mem(A['table'], 45))
    v.key('f7'); v.run(6); v.key(); assert v.until(lambda: v.mem(0xffff, 1)[0] in (0xc8, 0xe0), 2000); v.run(400)
    if F:
        v.until(lambda: v.b('own') == SOR and v.b('nm_state') == 0, 6000); a = A['wave_place']; m = v.mem(a, 80); i = m.index(bytes([0x4a, 0x18, 0x69, 82])); v.poke(a + i + 3, bytes([89])); say('atirva', hex(a + i + 3))
    assert v.until(lambda: v.b('own') == SOR and v.b('nm_state') == 0, 6000); assert v.until(lambda: v.b('nm_state') == 1, 4000); say('indul'); L = []; T = []
    O = A['O_LETTER'] if 'O_LETTER' in A else None
    for k in range(500):
        s = v.b('nm_state')
        if s == 0: break
        T.append([k, list(v.mem(A['l_way'], 6)), list(v.mem(A['d_x'], 40)), list(v.mem(A['d_y'], 40)), list(v.mem(A['d_flag'], 40)), list(v.mem(A['l_t'], 6))])
        if k % 8 == 0: v.shot(KEP + '/la-%s.png' % n); L.append((k, Image.open(KEP + '/la-%s.png' % n).convert('RGB')))
        v.run(1)
    say('kesz', k); json.dump(T, open(KEP + '/%s.json' % n, 'w')); o = Image.new('RGB', (8 * 244, ((len(L) + 7) // 8) * 186), (70, 70, 90)); D = ImageDraw.Draw(o)
    for i, (k, q) in enumerate(L): o.paste(q.resize((240, 170)), (i % 8 * 244, i // 8 * 186 + 13)); D.text((i % 8 * 244 + 2, i // 8 * 186), str(k), fill=(255, 255, 255))
    o.save(KEP + '/%s.png' % n); say('own', v.b('own'), 'home_y', v.b('home_y'))
except (ViceError, AssertionError, KeyError) as e: say('HIBA', repr(e))
finally: v.close()
