"""felvevo.py KI FEGYVER FOKOZAT MAG [proba]: teljes vegigjatszas felvetele (kep kockankent, SID ciklusonkent), cartridge, 1 jatekos, sebzessel. KI.idx, KI.raw, KI.json"""
import os, sys, ctypes
KI, FEGY, FOK, MAG = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]); PROBA = 'proba' in sys.argv
k32 = ctypes.windll.kernel32; k32.SetProcessAffinityMask(ctypes.c_void_p(k32.GetCurrentProcess()), 0xFF00)
_KI = os.path.abspath(KI)
from robot import *
KI = _KI
os.environ['ZS_PRIO'] = 'normal'; NEV = 'vid23-%d' % MAG + ('p' if PROBA else ''); c = WORK + '/lemez/%s.crt' % NEV; shutil.copyfile(MAPPA + '/jatek.crt', c); T0 = time.time(); LOG = open(KI + '.log', 'w', encoding='utf-8')
v = Gep(NEV, ['-cartcrt', c, '-easyflashcrtwrite', '-soundwarpmode', '1', '-residsamp', '1', '-residrawoutput', '-sound', '-sounddev', 'dump', '-soundarg', 'sid.dump'], console=True, ports=(0, 37)); v.s.settimeout(60); B = v.b; N = 0; jel = []
def ir(*a): s = '%s %6d kocka %5.1f p  %s' % (time.strftime('%H:%M:%S'), N, N / 3007.5, ' '.join(map(str, a))); print(s, flush=True); LOG.write(s + '\n'); LOG.flush(); jel.append([N, ' '.join(map(str, a))])
def clock(): f = v.dir + '/c.vsf'; v.dump(f); d = open(f, 'rb').read(); i = d.index(b'MAINCPU\0'); return struct.unpack('<Q', d[i + 22:i + 30])[0]
F = open(KI + '.idx', 'wb'); C0 = clock(); v.poke(0xd418, 15, 'io'); FIRST = clock()
v.shot(v.dir + '/p.png'); json.dump([list(p) for p in v.pal], open(KI + '.pal.json', 'w'))
run0 = v.run
def rec(n=1):
    global N
    for _ in range(n): run0(1); w, h, px = v.pixels(); assert (w, h) == (384, 272), (w, h); F.write(px); N += 1
v.run = rec                                        # innen minden kocka felveve, akarmelyik fuggveny lepteti
def bomba_(): v.key('space')                        # valodi billentyu; 4 kockaval kesobb v.key() engedi fel
def bot(be): q = b'JoyPort2Device'; v.cmd(0x52, struct.pack('<BB', 1, len(q)) + q + struct.pack('<BB', 1, 37 if be else 0)); v.sticks = {2: 0} if be else {}
CSUSZ = 0
def orajel(t):                                     # a felvett kockak es a gep oraja: egyutt haladnak-e
    global CSUSZ
    c = (clock() - FIRST) / CPF - N; CSUSZ = max(CSUSZ, abs(c)); assert abs(c) < 1.5, 'a kep es a hang elcsuszott: %.1f kocka (%s)' % (c, t)
TART = [(0, 256), (A['r_kind'], 600), (A['pb_on'], 92), (0xfd00, 0x60), (0xc0e0, 16), (A['score'], 3), (A['tally'], 16), (A['m_factor'], 1), (0xc100, 8)]; PR, FW = A['planet_row'] - 0xc0e0, A['flick_way'] - 0xc0e0
ossz = dict(halal=0, folyt=0, palya=0, film=0, bomba=0)
def palya(probal):
    st, lap = B('stage'), B('lap'); wob, hpull = v.mem(A['wobble'], 64), v.mem(A['hole_pull'], 14); mdam = v.mem(A['m_damage'], 3); sh, rd = B('m_front'), B('round')
    p = DLL.uj(KESES, MAG + probal, {1: 62, 2: 75}.get(FOK, 50) if st == 4 else 100); ki = (ctypes.c_float * 8)(); f0 = None; joy = bombat = 0; b0 = B('bar'); ok = '?'; hpm = 40; mode0 = 0; n0 = N
    try:
        while True:
            v.run(1); o = v.olvas(TART); z = o[0]; f = z[A['frame']]
            if z[A['state']] != 1 or z[A['stage']] != st: break
            if f == f0: continue
            f0 = f; assert N - n0 < 18000; mode, bar, fd = z[A['ship_mode']], z[A['bar']], o[3]
            if mode0 == 0 and mode in (1, 2): ok = 'ko' if mode == 2 else 'lyuk/vonal'
            mode0 = mode; hpm = min(hpm, z[A['hp']])
            be = regi(z) + o[1] + o[2][:91] + fd + bytes([o[4][PR], o[2][91], *mdam, o[8][6], rd, sh, o[4][FW], 0, 0, 0, 0, 0, 0, 0]) + wob + hpull + b'\0\0'
            j = DLL.lep(p, be, ctypes.addressof(ki)) & 31
            if bombat:
                bombat -= 1
                if not bombat: v.key(); v.joy(joy)
            elif ki[4] and o[2][91] and mode == 0 and z[A['blast_step']] == 0: bomba_(); bombat = 4; ossz['bomba'] += 1; ki[4] = 0; ir('bomba')
            if j != joy: v.joy(j); joy = j
            if PROBA and N > 3000: raise SystemExit
    finally: DLL.vege(p)
    if bombat: v.key()
    v.joy(0); tul = B('saved_count') > 0; orajel('palya'); ossz['palya'] += tul; ossz['halal'] += not tul; ir('kor %d palya %d, %d. utemtol: %s, legkisebb zsir %d, pont %d' % (lap + 1, st + 1, b0, 'TULELTE' if tul else 'elesett (%s)' % ok, hpm, bcd(v.mem(A['score'], 3)))); return tul
jo = False
try:
    v.until(v.globe, 9000); v.run(150); v.nyom(FIRE, lambda: v.g('leaving'), 100); v.until(v.intro, 6000); ir('intro')
    for q in range(4):
        v.run(120)
        if q < 3: v.nyom(RIGHT, lambda: v.byte(I['page']) == q + 1, 1500); v.until(lambda: v.byte(I['held']) == 0, 1500)
    v.nyom(FIRE, lambda: v.byte(I['through']) or v.game(), 1500); v.until(v.game, 7000); v.until(lambda: v.steady(4) or v.steady(0), 3000); ir('nyitokep', STATES.get(B('state'))); v.run(150)
    if B('state') == 4: v.nyom(FIRE, lambda: B('fade_out') or B('state') == 0, 100)
    v.until(lambda: v.steady(0) and v.byte(A['idle']), 3000); szin = list(v.mem(A['colour_weapon'], 12)).index(FEGY); v.poke(A['set_players'], bytes([0, szin, (szin + 5) % 12, FOK, 0, 0, 0, 1])); v.run(120); v.nyom(FIRE, lambda: B('state') == 1, 400); ir('indul', FEGYVER[FEGY], 'fokozat', B('set_level')); probal = all_ = 0; kesz = False
    while not kesz:
        if not v.game(): ossz['film'] += 1; ir('FILM', ossz['film']); n0 = N; v.until(v.game, 20000); assert v.game(), 'a film nem er veget'; ir('film vege', '%.0f mp' % ((N - n0) / 50.125)); v.run(10); continue
        s = B('state')
        if s == 1: all_ = 0; probal += 1; palya(probal); assert probal < 80; continue
        if s == 3 and B('scene') == 1: v.run(60); _p = B('pick'); (v.joy(LEFT), v.run(4), v.joy(0), v.run(14)) if not _p else None; ir('FOLYTATOD, pick', _p, '->', B('pick')); v.joy(FIRE); v.run(5); v.joy(0); ossz['folyt'] += 1; v.until(lambda: B('state') != 3 or B('scene') != 1, 300)
        elif s == 3 and B('scene') == 2: v.run(130); v.nyom(FIRE, lambda: not v.game() or B('state') != 3 or B('scene') != 2, 400)
        elif s == 6 and B('naming'):
            ir('nev'); v.run(50)
            bot(False)
            for g in 'claude': v.key(g); v.run(5); v.key(); v.run(9)
            orajel('nev')
            v.run(30); v.key('return'); v.run(4); v.key(); v.run(1000); ir('musor vege'); kesz = True
        elif s == 6 or s == 0: v.run(5); all_ += 5; kesz = all_ > 900
        else: v.run(5); all_ += 5; assert all_ < 3000, 'all ' + str((s, B('scene')))
    jo = True
except SystemExit: orajel('proba'); jo = True
except Exception as e: ir('HIBA', repr(e))
try: VEG = clock(); run0(3)
finally: v.close(); F.close()
R = v.dir + '/resid.raw'; kell = N * CPF * 2; a = (FIRST - C0) * 2; m = os.path.getsize(R)
json.dump(dict(kocka=N, eltol=a, raw=R, jel=jel, jo=jo, ossz=ossz), open(KI + '.json', 'w')); ir('KESZ', jo, ossz, 'legnagyobb csuszas %.2f kocka,' % CSUSZ, 'hang bajt', m, 'kell', a + kell, 'orajel szerint', (VEG - C0) * 2)
