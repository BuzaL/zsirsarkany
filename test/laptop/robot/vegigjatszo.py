"""vegigjatszo.py VALT FEGYVER MAG [warp]: a teljes jatek cartridge-en, NEHEZ, 1 jatekos, sebzessel, gyorsitas nelkul: bekapcsolas, intro, minden kor, minden film vegig, halalnal FOLYTATOD: igen, nev, musor."""
import os, sys, ctypes
VALT = sys.argv[1]; FEGY, MAG = int(sys.argv[2]), int(sys.argv[3]); WARP = 'warp' in sys.argv
k32 = ctypes.windll.kernel32; k32.SetProcessAffinityMask(ctypes.c_void_p(k32.GetCurrentProcess()), 0x00F0 if not WARP else 0xFF00)
from robot import *
os.environ['ZS_PRIO'] = 'normal'; NEV = 'vegig-%s-%d-%d' % (VALT, FEGY, MAG); KI = WORK + '/ki/' + NEV; os.makedirs(KI, exist_ok=True)
c = WORK + '/lemez/%s.crt' % NEV; shutil.copyfile(MAPPA + '/jatek.crt', c); T0 = time.time(); LOG = open(KI + '.log', 'w', encoding='utf-8')
def ir(*a): s = '%s %6.1f p  %s' % (time.strftime('%H:%M:%S'), (time.time() - T0) / 60, ' '.join(map(str, a))); print(s, flush=True); LOG.write(s + '\n'); LOG.flush()
v = Gep(NEV, ['-cartcrt', c, '-easyflashcrtwrite', '+sound'], console=True, ports=(0, 37), warp=WARP); v.s.settimeout(60); B = v.b; kn = 0
def kep(t):
    global kn; kn += 1; v.shot(KI + '/%03d-%s.png' % (kn, t))
TART = [(0, 256), (A['r_kind'], 600), (A['pb_on'], 92), (0xfd00, 0x60), (0xc0e0, 16), (A['score'], 3), (A['tally'], 16), (A['m_factor'], 1), (0xc100, 8)]; PR, FW = A['planet_row'] - 0xc0e0, A['flick_way'] - 0xc0e0
ossz = dict(halal=0, folyt=0, palya=0, film=0, kocka=0)
def palya(probal):
    st, lap = B('stage'), B('lap'); wob, hpull = v.mem(A['wobble'], 64), v.mem(A['hole_pull'], 14); mdam = v.mem(A['m_damage'], 3); sh, rd = B('m_front'), B('round')
    p = DLL.uj(KESES, MAG + probal, 75 if st == 4 else 100); ki = (ctypes.c_float * 8)(); v.lepteto(); f0 = None; kocka = joy = bombat = 0; hp0 = 40; b0 = B('bar'); bomb = 0; ok = '?'; kesik = 0; t0 = time.time(); hpm = 40; kep_ut = -9; mode0 = 0
    try:
        while True:
            v.lep(); o = v.olvas(TART); z = o[0]; f = z[A['frame']]; d = 1 if f0 is None else (f - f0) & 255; kocka += d; kesik += d > 1; f0 = f
            if z[A['state']] != 1 or z[A['stage']] != st: break
            assert kocka < 6 * 3000, 'a palya 6 perce nem er veget'
            mode, bar, fd = z[A['ship_mode']], z[A['bar']], o[3]; hx, hy = z[A['hole_x']], fd[9]; sx, sy = z[A['ship_xh']], z[A['ship_y']]
            if mode0 == 0 and mode in (1, 2): ok = 'ko' if mode == 2 else 'vonal' if z[A['front_on']] and sx >= z[A['front_x']] - 1 and not (sx + 33 >= hx and 115 <= sy < 167) else 'lyuk'; ossz['halal'] += 1; ir('   halal: %s, %d. utem, x %d y %d, lyuk x %d meret %d' % (ok, bar, sx, sy, hx, sg(z[A['hole_shown']])))
            mode0 = mode; hpm = min(hpm, z[A['hp']])
            be = regi(z) + o[1] + o[2][:91] + fd + bytes([o[4][PR], o[2][91], *mdam, o[8][6], rd, sh, o[4][FW], 0, 0, 0, 0, 0, 0, 0]) + wob + hpull + b'\0\0'
            j = DLL.lep(p, be, ctypes.addressof(ki)) & 31
            if bombat:
                bombat -= 1
                if bombat == 0: v.key()
            elif ki[4] and o[2][91] and mode == 0 and z[A['blast_step']] == 0: v.key('space'); bombat = 4; bomb += 1; ki[4] = 0
            if j != joy: v.joy(j); joy = j
            if bar != kep_ut and bar in (5, 20, 35, 44, 50): kep_ut = bar; kep('kor%d-palya%d-utem%02d' % (lap + 1, st + 1, bar))
    finally: DLL.vege(p)
    if bombat: v.key()
    v.kepkocka_mod(); v.joy(0); ossz['kocka'] += kocka; mp = kocka / 50.125; tul = B('saved_count') > 0
    ir('kor %d palya %d, %d. utemtol: %s, %.0f mp jatekido %.0f mp alatt, legkisebb zsir %d, bomba %d, ugro kocka %d, pont %d' % (lap + 1, st + 1, b0, 'TULELTE' if tul else 'elesett (%s)' % ok, mp, time.time() - t0, hpm, bomb, kesik, bcd(v.mem(A['score'], 3)))); ossz['palya'] += tul; return tul
try:
    v.menubol(); ir('menu; warp', WARP); kep('menu'); szin = list(v.mem(A['colour_weapon'], 12)).index(FEGY); v.poke(A['set_players'], bytes([0, szin, (szin + 5) % 12, 2, 0, 0, 0, 1])); v.run(10); v.nyom(FIRE, lambda: B('state') == 1, 400); ir('indul, fegyver', FEGYVER[FEGY]); probal = 0; all_ = 0; kesz = False
    while not kesz:
        if not v.game():
            ossz['film'] += 1; f = v.frame; t0 = time.time(); ir('FILM %d' % ossz['film']); i = 0
            while not v.game():
                v.run(5); i += 5
                if i % 500 == 0: kep('film%d-%03d' % (ossz['film'], i // 50))
                assert i < 50 * 400, 'a film nem er veget'
            ir('film vege: %.0f mp jatekido, %.0f mp' % ((v.frame - f) / 50.125, time.time() - t0)); v.run(30); kep('film-utan'); continue
        s = B('state')
        if s == 1: all_ = 0; probal += 1; palya(probal); assert probal < 150; continue
        if s == 3 and B('scene') == 1:
            v.run(60); kep('folytatod') if ossz['folyt'] < 3 else None
            if not B('pick'): v.joy(LEFT); v.run(4); v.joy(0); v.run(10); ir('   pick', B('pick'))
            v.joy(FIRE); v.run(5); v.joy(0); ossz['folyt'] += 1; v.until(lambda: B('state') != 3 or B('scene') != 1, 300)
        elif s == 3 and B('scene') == 2: v.run(150); kep('tabla'); v.nyom(FIRE, lambda: not v.game() or B('state') != 3 or B('scene') != 2, 400)
        elif s == 6 and B('naming'):
            ir('nev beirasa'); v.run(50)
            for g in 'robot': v.key(g); v.run(4); v.key(); v.run(8)
            kep('nev'); v.key('return'); v.run(4); v.key(); f = B('frame'); v.run(1); g0 = v.regs()
            for i in range(12): v.run(100); kep('musor')
            ir('musor 24 mp-ig, PC', hex(v.regs()['PC'])); v.key('return'); v.run(5); v.key(); ok = v.until(lambda: v.steady(0), 1500); kep('vege-menu'); ir('menu a vegen:', ok); kesz = True
        elif s == 6 or (s == 0 and all_ > 400): v.run(300); kep('veg'); ir('vege, allapot', STATES.get(s)); kesz = True
        else: v.run(5); all_ += 5; assert all_ < 3000, 'all: ' + str((s, B('scene')))
    ir('KESZ', ossz)
except Exception as e:
    ir('HIBA', repr(e), ossz, 'allapot', B('state') if v.p.poll() is None else '-')
    try: kep('hiba'); v.dump((KI + '-hiba.vsf').replace('/', '\\'), 0)
    except Exception as e2: ir(repr(e2))
finally: v.close()
