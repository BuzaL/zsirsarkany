"""Film a kor vegen, valodi nyelvvalasztassal. film13.py cart|1541|1571 KOR(0-2) NYELV vegig|atugrik|loves [kepek kozti kepkocka]
A film zenejenek az eredeti szintje kell, utana a jateke; a menube es uj jatekba erve a lejatszo bajtra a jateke."""
import sys
from jatek import *
var, lap, l, mod = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4]; koz = int(sys.argv[5]) if len(sys.argv) > 5 else 300; n = 'film-%s-%d-%s-%s' % (var, lap, l, mod); K = KEP + '/film'; os.makedirs(K, exist_ok=True); cart = var == 'cart'; hib = 0
if cart: A.clear(); A.update(cimkek('game-cart')); G.update({k: x for k, x in cimkek('globe-cart').items() if k in G}); c = WORK.replace('/', chr(92)) + r'\lemez\%s.crt' % n; shutil.copyfile(MAPPA + '/jatek.crt', c); v = Jatek(n, ['-cartcrt', c, '+easyflashcrtwrite'], console=True, ports=(0, 37))
else: v = meghajto(n, var, text=True)
RAW = open(BUILD + ('/game-cart-raw.prg' if cart else '/game-raw.prg'), 'rb').read(); FM = open(BUILD + '/film-music.prg', 'rb').read(); hely = lambda b, at: b[A['inst_wave'] - at:][:165] + b[A['drum_least'] - at:][:1]; FILM, JATEK = hely(FM, 0x1000), hely(RAW, 0x7ff); szint = lambda: v.mem(A['inst_wave'], 165) + v.mem(A['drum_least'], 1)
def say(ok, t): global hib; hib += ok is False; print('%s %s %6.1f s  %s' % ({True: 'JO   ', False: 'HIBAS', None: '     '}[ok], n, v.t(), t), flush=True)
def pic(t): v.shot('%s/%s-%s.png' % (K, n, t))
def play_frame(): cp = v.checkpoint(A['play_frame'], A['play_frame']); v.cond(v.cp, 'RL == $fff'); v.resume(); v.cmd(0x13, cp.to_bytes(4, 'little'))
def lejatszo(t): m = v.mem(0x1015, 0x147b - 0x15); r = RAW[2 + 0x1015 - 0x801:][:len(m)]; sajat = {A['music_continue'] + 2, A['music_continue'] + 5, A['which_part'] + 1}; d = [0x1015 + i for i in range(len(m)) if m[i] != r[i] and 0x1015 + i not in sajat]; say(not d, '%s: a lejatszo %d bajtban ter el a jateketol %s' % (t, len(d), [hex(x) for x in d[:6]]))
try:
    v.until(v.globe, 9000); v.run(40); w = next(i for i in items() if i[3] == l and (l != 'it' or i[4] == 'it')); m = sum(1 for i in items() if i[0] == w[0])
    while v.g('cont') != w[0]: k = v.g('cont'); v.nyom(RIGHT, lambda: v.g('cont') != k, 300); v.run(8); v.until(lambda: v.g('shown_view') == v.g('goal_view'), 300)
    while v.g('item') != w[1]: k = v.g('item'); v.nyom(DOWN if (w[1] - k) % m <= m // 2 else UP, lambda: v.g('item') != k, 100); v.run(8)
    v.run(40); v.nyom(FIRE, lambda: v.g('leaving'), 200)
    if not cart:                                  # a 2. oldal nyelvei: lemezforditas
        S = cimkek('side'); side = lambda: v.mem(0xe000, 3) == open(BUILD + '/side.prg', 'rb').read()[2:5] and v.byte(S['wanted']) < 200 and v.byte(0xd011, 'io') & 16; v.until(lambda: side() or v.intro(), 6000)
        if not v.intro():
            a = v.dir and (WORK.replace('/', chr(92)) + r'\lemez\%s.d64' % n); b = a[:-4] + '-2.d64'; shutil.copyfile(MAPPA + '/2-oldal.d64', b); be = lambda f: v.mon('attach "%s" 8' % f.replace('\\', '/')); v.run(60); v.mon('detach 8'); v.run(150); be(b); ok = v.until(lambda: v.byte(S['backwards']) == 1, 3000); say(ok, 'a 2. oldalrol bejott a nyelv'); v.run(30); v.mon('detach 8'); v.run(150); be(a)
    v.until(v.intro, 5000); v.run(15); v.atlapoz(); v.until(lambda: v.steady(0) and v.byte(A['idle']), 900); lejatszo('menu'); v.poke(A['set_go_on'], b'\1\4' + bytes([lap])); v.run(20); v.nyom(FIRE, lambda: v.b('state') != 0, 300); ok = v.until(lambda: v.b('state') == 1 and 2 < v.byte(A['music_bar']) < 60, 3000); say(ok, 'az 5. palya megy')
    for _ in range(30): v.poke(A['safe'], b'\x40\x40'); v.poke(A['hp'], b'\x28\x28'); v.joy(FIRE if _ % 8 < 4 else 0); v.run(5)
    v.joy(0); play_frame(); v.poke(A['score'], b'\x50\x34\x12')
    for x in ('scene', 'dim_row', 'dim_step', 'calm_time', 'no_fire', 'won'): v.poke(A[x], b'\0')
    v.poke(A['saved_count'], b'\2'); v.poke(A['scene_next'], b'\2'); v.poke(A['ship_mode'], b'\6\6'); v.poke(A['state'], b'\3'); v.adv(288, 311)
    ok = v.until(lambda: v.b('scene') == 2, 1500); ok = ok and v.until(lambda: cart or v.b('disk_have') == 6, 2500); say(ok, 'a kor tablaja, a film toltoje bent'); v.run(200); pic('tabla')
    filmben = lambda: v.mem(0x80d, 3) != RAW[2 + 12:2 + 15] and v.byte(0xffff) != 0xe0; vissza = lambda: v.game() and v.mem(0x80d, 3) == RAW[14:17]
    if mod == 'loves':
        for k in range(12): v.poke(A['shots'], b'\5'); v.run(1)
        v.joy(FIRE)
        for k in range(8): v.poke(A['shots'], bytes([1 + k])) if not filmben() else None; v.run(1)
        v.joy(0)
    elif mod == 'tuz':                            # minden fegyver hangja, mindket sarkany, kepkockankent, egeszen a film programjaig
        for k in range(60): v.poke(A['shots'], bytes([(1 + k % 14) | (k & 1) << 7])); v.run(1)
        v.joy(FIRE)
        for k in range(200):
            if filmben(): break
            v.poke(A['shots'], bytes([(1 + k % 14) | (k & 1) << 7])); v.run(1)
        v.joy(0)
    else: v.nyom(FIRE, filmben, 200)
    ok = v.until(filmben, 1500); say(ok, 'a film programja'); f0 = v.frame; v.until(lambda: szint() == FILM, 1500); say(szint() == FILM, 'a film zeneje az eredeti szinten'); k = 0; rossz = 0; tick = None; all_ = most = 0; nyom = 200
    while not vissza() and v.frame - f0 < 50 * 420:
        if mod != 'vegig' and v.frame - f0 > nyom: nyom = v.frame - f0 + 150; v.joy(FIRE); v.run(6); v.joy(0)
        v.run(5); q = v.mem(A['music_tick'], 1); all_ = all_ + 5 if q == tick else 0; tick = q; most = max(most, all_)
        if szint() not in (FILM, JATEK): rossz += 1
        if (v.frame - f0) // koz > k: k = (v.frame - f0) // koz; pic('%03d' % k)
    say(vissza(), 'a film es a visszatoltes %.1f s; a zene leghosszabb allasa %.1f s; idegen szint %d mintaban' % ((v.frame - f0) / 50.1, most / 50.1, rossz)); say(szint() == JATEK, 'visszajott a jatek szintje'); v.run(150); pic('utana'); lejatszo('a film utan'); say(None, 'allapot %s, kor %d' % (STATES.get(v.b('state')), v.b('lap') + 1))
    if v.b('state') == 1:                         # RUN/STOP a menube
        for _ in range(15):
            play_frame(); v.poke(A['stop_key'], b'\1'); v.adv(288, 311); v.run(3)
            if v.b('state') != 1: break
        say(v.b('state') != 1, 'RUN/STOP: %s' % STATES.get(v.b('state'))); v.run(200)
    for _ in range(40):
        if v.steady(0): break
        if v.b('state') == 3:                     # a kerdesnel is RUN/STOP: a tuz az IGEN volna
            cp = v.checkpoint(A['calm_frame'], A['calm_frame']); v.cond(v.cp, 'RL == $fff'); v.resume(); v.cmd(0x13, cp.to_bytes(4, 'little')); v.poke(A['stop_key'], b'\1'); v.adv(288, 311); v.run(20)
        elif v.b('state') == 6: v.tap(FIRE, 5, 60)
        else: v.run(40)
    ok = v.until(lambda: v.steady(0) and v.byte(A['idle']), 1500); say(ok, 'menu'); lejatszo('menu'); v.run(60); v.poke(A['set_stage'], b'\0\0'); v.nyom(FIRE, lambda: v.b('state') == 1, 400); v.run(300); say(v.b('state') in (1, 2, 3) and v.b('stage') == 0, 'uj jatek: %s' % STATES.get(v.b('state'))); say(szint() == JATEK, 'az uj jatek zeneje a jatek szintjen'); pic('uj-jatek'); say(None, 'KESZ, hibak: %d' % hib)
except ViceError as e: say(False, 'HIBA %s' % e)
finally: v.close()
