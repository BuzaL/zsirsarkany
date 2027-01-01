"""Nyustolo: veletlen kilepes, halal, folytatas, nev, toplista, menu, orakon at, warpban.
nyustol.py VALTOZAT(18|19..) disk|cart|tape MAG PERC
Jatszik: vedett sarkannyal a kivalasztott utemig, aztan leveszi a vedelmet (legnagyobb sebzes, se zsir, se pajzs), vagy RUN/STOP; folytat vagy nem; nevet ir; musort nez, kilep.
Figyeli: JAM, allo program, elakadt kepernyo, hianyzo lyuk, voros vonal, parazs, a programkod epsege. Hibanal pillanatkep es kep: kepekNN/nyustol/."""
import os, sys, time, random, struct
ver, var, mag, perc = sys.argv[1], sys.argv[2], int(sys.argv[3]), float(sys.argv[4])
pass
from jatek import *
NEV = os.environ.get('ZS_NEV') == '1'                # ZS_NEV=1: rovid jatekok, mindig nagy pontszam, nevbeiras es musor
n = 'ny-%s-%s-%d' % (ver, var, mag); K = KEP + '/nyustol'; os.makedirs(K, exist_ok=True); SN = WORK + '/run/ny-menu-%s-%s.vsf' % (ver, var); R = random.Random(mag)
if var != 'disk': A.clear(); A.update(cimkek('game-' + var))
X = ['-residsamp', '0']; PORTOK = (0, 0) if os.path.exists(SN) else (0, 37)     # a szimulalt joystick (37) a billentyuzet 5-7. vonalat is lehuzza: csak indulaskor es a filmhez kell
def indit():
    if var == 'disk': return meghajto(n, '1541', ports=PORTOK, extra=X)
    c = WORK.replace('/', chr(92)) + r'\lemez\%s.%s' % (n, 'crt' if var == 'cart' else 'tap'); shutil.copyfile(MAPPA + '/jatek.' + c[-3:], c)
    return Jatek(n, (['-cartcrt', c, '+easyflashcrtwrite'] if var == 'cart' else ['-autostart', c]) + X, console=True, ports=PORTOK)
def indit_(): 
    w = indit()
    def recv(q):
        w.s.settimeout(25)
        while len(w.buf) < q:
            d = w.s.recv(1 << 18)
            if not d: raise ViceError('a VICE bontotta a kapcsolatot')
            w.buf += d
        d, w.buf = w.buf[:q], w.buf[q:]; return d
    w.recv = recv; return w
FOLT = len(sys.argv) > 5 and var == 'disk'         # a 17-es folt (toplista-fagyas) a memoriaban
if FOLT: H = lambda a: a.to_bytes(2, 'little'); JP = b'\x20' + H(A['put_back']); FK = b'\xa2\x00\xad' + H(A['last_entry']) + b'\x30\x0a\x8e' + H(A['table_half']) + b'\xca\x8e' + H(A['disk_have']) + b'\xe8\xf0\x03\x20' + H(A['put_back']) + b'\x60'
def foltoz():
    if v.mem(0xf1de, 3) == JP: v.poke(0xf2c0, FK); v.poke(0xf1df, H(0xf2c0))
v = indit_(); MENU, PLAY, QUIET, CALM, PIC, SET, TABLE, LOAD = range(8)
naplo = []; kocka = 0; hibak = {}; db = dict.fromkeys(('kor', 'halal', 'folytatas', 'kilepes', 'nev', 'musor', 'gyozelem', 'film'), 0); t0 = time.time()
class Baj(Exception): pass
elo = open(WORK + '/run/%s.elo' % n, 'w', encoding='utf-8')
def ir(t): naplo.append('%7.1f s  %s' % (kocka / 50, t)); elo.write('%5.0f mp %s\n' % (time.time() - t0, naplo[-1])); elo.flush()
b = lambda k: v.byte(A[k])
sg = lambda x: x - 256 if x > 127 else x
S = lambda: 'allapot %s jelenet %d palya %d kor %d utem %d lyuk %d vonal %d want %s have %s' % (STATES.get(b('state')), b('scene'), b('stage') + 1, b('lap') + 1, b('bar'), sg(b('hole_shown')), b('front_on'), *((b('disk_want'), b('disk_have')) if var == 'disk' else ('-', '-')))
def musorban(): q = int.from_bytes(v.mem(0xfffe, 2), 'little'); return q >> 8 in (0xe0, 0xc8) and q not in (A['irq'], A.get('irq_behind'))    # $c8: a ketlepcsos musor (23)
def fut(kepkockak):                              # szabadon, warpban; kb. ennyi kepkocka. A megallo utasitas kozben ki van kapcsolva
    global kocka
    v.cmd(0x15, struct.pack('<IB', v.cp, 0)); last = b('frame'); n_ = 0; all_ = 0
    while n_ < kepkockak:
        v.send(0xaa); time.sleep(max(.004, min(.05, (kepkockak - n_) / 300))); x = b('frame'); d = (x - last) & 255; last = x; n_ += d; kocka += d; all_ = 0 if d else all_ + 1; FOLT and foltoz()
        if all_ > 60:
            if not v.game(): return              # film: nincs a jatek szamlaloja
            r = v.regs(); raise Baj('ALL A PROGRAM, PC=$%04x SP=$%02x' % (r['PC'], r['SP']))
def var_ra(f, limit, mi, lep=10):
    q = 0
    while q < limit:
        if f(): return True
        fut(lep); q += lep
    if f(): return True
    raise Baj('ELAKADT: %s (%d kepkocka utan) | %s' % (mi, limit, S()))
def bot(be): nev = b'JoyPort2Device'; v.cmd(0x52, struct.pack('<BB', 1, len(nev)) + nev + struct.pack('<BB', 1, 37 if be else 0)); v.sticks = {2: 0} if be else {}
def gomb(k, hossz=6): v.key('return' if k == 'tuz' else k); fut(hossz); v.key(); fut(6)
def runstop(): gomb('stop')
TART = ((0x2512 if var != 'tape' else 0x2900, 0x3a00), (0x8100, 0xbe00)); kod0 = None
def kod():
    global kod0; m = {a: v.mem(a, e - a) for a, e in TART}
    if kod0 is None: kod0 = m; return
    for a in m:
        d = [i for i in range(len(m[a])) if m[a][i] != kod0[a][i]]; run = 1
        for i, j in zip(d, d[1:]):
            run = run + 1 if j - i == 1 else 1
            if run > 6: raise Baj('A PROGRAMKOD SERULT $%04x korul (%d bajt)' % (a + j, len(d)))
def menuben(): return v.game() and not musorban() and b('state') == MENU and not b('fade') and not b('closed')
def menube():                                    # barhonnan, ahogy egy jatekos tenne
    for _ in range(40):
        if menuben(): fut(20); return
        st = b('state'); runstop() if st == PLAY else gomb('stop' if st not in (TABLE,) or b('naming') else R.choice(('f7', 'tuz', 'space', 'return', 'stop'))); fut(R.choice((10, 40, 90)))
    raise Baj('NEM JUT VISSZA A MENUBE | ' + S())
def beallit(pl, lev, go, st, lap):
    v.poke(A['custom'], bytes([4, 3, 3, 3, 3, 4, 0, 0, 0, 0, 2, 2])); v.poke(A['set_players'], bytes([pl - 1, R.randrange(6), 6 + R.randrange(6), lev, go, st, lap, R.randrange(2)]))
def ved(st):
    v.poke(A['safe'], b'\x40\x40'); v.poke(A['hp'], b'\x28\x28' if b('players') > 1 else b'\x28')
    if st < 3: x, y = 24, 64 if v.mem(A['hole_y'], 1)[0] + 50 > 140 else 210
    elif b('hole_shown') < 4: x, y = 30 if b('hole_x') > 85 else 135, 64 if v.mem(A['hole_y'], 1)[0] + 50 > 140 else 210
    else: return
    v.poke(A['ship_xh'], bytes([x, x])); v.poke(A['ship_y'], bytes([y, y]))
def figyel(st, ut, kezdet, mar):                 # mar: amit ebben a reszben mar jelentettunk
    e = ut - kezdet
    if st < 3 and 44 <= ut <= 53 and e >= 3 and b('hole_shown') >= 4 and 'lyuk' not in mar: mar.add('lyuk'); jelent('NINCS LYUK a %d. palyan, a(z) %d. utemben (a resz a %d.-ban kezdodott)' % (st + 1, ut, kezdet), 'nincs-lyuk')
    if st in (1, 2) and 50 <= ut <= 53 and not b('front_on') and not b('saved_count') and b('state') == PLAY and b('ship_mode') == 0 and 'vonal' not in mar and (fut(3) or not b('front_on') and not b('saved_count') and b('state') == PLAY and b('ship_mode') == 0): mar.add('vonal'); jelent('NINCS VOROS VONAL', 'nincs-vonal')
    if st in (1, 2) and var == 'disk' and 50 <= ut <= 53 and b('disk_have') != 5 and 'parazs' not in mar: mar.add('parazs'); jelent('NINCS PARAZS (a RED ZONE nincs bent)', 'nincs-parazs')
def jelent(t, fajta):
    hibak[fajta] = hibak.get(fajta, 0) + 1; ir('*** ' + t)
    if hibak[fajta] <= 2:
        f = '%s/%s-%s-%d' % (K, n, fajta, hibak[fajta]); print('*** %s: %s | %s' % (n, t, S() if v.game() else ''), flush=True); open(f + '.txt', 'w', encoding='utf-8').write('\n'.join(naplo[-60:]))
        try: v.shot(f.replace('/', '\\') + '.png'); v.dump((f + '.vsf').replace('/', '\\'), 0)
        except Exception as e: ir('kep: %r' % e)
def jatszik(cel):                                # a cel utemig, vedve. Igaz, ha odaert
    st = b('stage'); kezdet = b('bar'); mar = set(); u = kezdet; allt = 0
    while b('state') == PLAY and v.game():
        ut = b('bar')
        if b('stage') != st: return False
        if ut < u: kezdet = ut; mar.clear()
        u = ut
        if ut >= cel: return True
        ved(st); figyel(st, ut, kezdet, mar); fut(8 if ut >= 38 or st > 2 else 14); allt += 1
        if allt > 2500: raise Baj('A PALYA NEM ER VEGET | ' + S())
    return False
def meghal():
    db['halal'] += 1; u0 = b('bar'); t = 0; v.poke(A['safe'], b'\0\0'); ir('halal: ' + S())
    while b('state') == PLAY and t < 1800:
        v.poke(A['safe'], b'\0\0'); v.poke(A['hp'], b'\1\1' if b('players') > 1 else b'\1'); zona = b('front_on')
        R.random() < .3 and v.key(*R.choice(((), ('space',), ('z',), ('x',), (';',), ('/',), ('space', 'x'))))
        if zona: v.poke(A['ship_xh'], bytes([150, 150]))
        fut(10); t += 10
        if b('bar') < u0 or b('bar') == 0: break  # magatol folytatta
    v.key(); ir('elesett %.1f s utan: %s' % (t / 50, S()))
def kor():
    db['kor'] += 1; menube(); kod()
    pl = R.choice((1, 2, 2, 2)); lev = R.choice((0, 1, 2, 3, 3)); go = R.randrange(2); st = R.choice((0, 1, 1, 2, 2, 2, 3, 4)); lap = R.choice((0, 0, 1, 2)); st = max(st, 1) if lap else st
    beallit(pl, lev, go, st, lap); ir('--- jatek: %d jatekos, fokozat %d, orok lang %d, palya %d, kor %d' % (pl, lev, go, st + 1, lap + 1)); gomb('tuz'); fut(60)
    if b('state') == MENU: db['elveszett_gomb'] = db.get('elveszett_gomb', 0) + 1; ir('ELVESZETT GOMB: a RETURN nem inditott'); beallit(pl, lev, go, st, lap); gomb('tuz')
    var_ra(lambda: b('state') == PLAY, 4000, 'a jatek nem indul')
    for lepes in range(R.randrange(1, 9)):
        if b('state') != PLAY: break
        most = b('bar'); cel = R.choice((most + R.randrange(1, 12), R.randrange(1, 40), R.randrange(40, 56), R.randrange(44, 52), R.randrange(44, 52), R.randrange(46, 55), 99))
        if NEV: cel = most + R.randrange(1, 5)
        if cel <= most: cel = most + 1
        ir('vedve a %d. utemig' % cel); ert = jatszik(cel)
        if not v.game() or b('state') != PLAY: break
        if not ert: continue
        mi = 'stop' if NEV and R.random() < .8 else R.choice(('halal', 'halal', 'halal', 'stop'))
        if mi == 'stop': db['kilepes'] += 1; ir('RUN/STOP: ' + S()); runstop(); break
        meghal()
        if b('state') == PLAY: db['folytatas'] += 1; ir('magatol folytatja: ' + S()); continue
        var_ra(lambda: b('state') in (CALM, TABLE, MENU, PLAY, LOAD), 1500, 'halal utan'); fut(R.randrange(5, 200))
        if b('state') == CALM and b('scene') == 1:
            v_ = R.choice(('igen', 'igen', 'igen', 'nem', 'stop', 'var')); ir('FOLYTATOD? %s' % v_)
            if v_ == 'igen':
                for _ in range(12):
                    if b('state') != CALM: break
                    v.poke(A['pick'], b'\1'); gomb('tuz', 5); fut(15)
                var_ra(lambda: b('state') in (PLAY, LOAD), 600, 'igen utan nem folytatodik'); var_ra(lambda: b('state') == PLAY, 3000, 'folytatas: a toltes nem er veget'); db['folytatas'] += 1; ir('folytatja: ' + S()); continue
            if v_ == 'nem': v.poke(A['pick'], b'\0'); gomb('tuz')
            if v_ == 'stop': gomb('stop')
            if v_ == 'var': fut(700)
        break
    if v.game() and b('state') == CALM and b('saved_count'): db['gyozelem'] += 1; ir('gyozelem: ' + S())
    if (NEV or R.random() < .6) and v.game(): v.poke(A['score'], bytes([0, R.randrange(10) * 16, R.randrange(1, 10) * 16 + R.randrange(10)])); ir('nagy pontszam')
    tovabb = 0 if NEV else R.randrange(0, 5)                   # tovabb a statisztikabol: tuzzel (gyozelem utan a kovetkezo palyara), aztan nev, musor
    for _ in range(60):
        if not v.game():
            db['film'] += 1; ir('film'); q = 0; bot(True); R.random() < .5 or time.sleep(1)
            while not v.game():
                v.cmd(0x15, struct.pack('<IB', v.cp, 0)); v.joy(FIRE); v.send(0xaa); time.sleep(.06); v.regs(); v.joy(0); v.send(0xaa); time.sleep(.25); v.regs(); q += 1
                if q > 400: raise Baj('A FILM NEM ER VEGET')
            v.joy(0); bot(False); v.key(); fut(50); ir('film utan: ' + S()); continue
        st = b('state')
        if st == MENU: break
        if st == TABLE:
            if b('naming'):
                db['nev'] += 1; ir('nev beirasa')
                for _ in range(R.randrange(0, 9)): gomb(R.choice('abcdefghijklmnoprstuvwz'), 3)
                gomb(R.choice(('tuz', 'return', 'return', 'stop'))); fut(R.choice((20, 200, 350, 450, 700, 1200))); continue
            musor('utana'); continue
        if st == PLAY:
            if tovabb <= 0: ir('RUN/STOP kozben: ' + S()); runstop(); db['kilepes'] += 1
            else: tovabb -= 1; jatszik(R.choice((99, 99, R.randrange(2, 54)))) and (meghal() if R.random() < .5 else runstop())
            continue
        if st == CALM and b('scene') == 1: v.poke(A['pick'], bytes([R.random() < .4])); gomb('tuz')
        else: gomb(R.choice(('tuz', 'tuz', 'return', 'space', 'space', 'space', 'stop')))
        fut(R.choice((15, 60, 140)))
    var_ra(lambda: menuben() or b('state') in (TABLE, PIC), 3000, 'a jatek utan nincs menu')
def musor(honnan):
    db['musor'] += 1; k = R.choice((30, 150, 320, 420, 620, 800, 1500)); ir('musor (%s), %d kepkocka: %s' % (honnan, k, S())); fut(k)
    if v.game() and b('state') == TABLE: gomb(R.choice(('f7', 'tuz', 'space', 'return', 'stop'))); fut(60)
def menu_jatek():                                # a menuben: F7 tobbszor, beallitasok, varakozas
    for _ in range(R.randrange(0, 4)):
        menube(); m = R.choice(('f7', 'f7', 'f7', 'space', 'var', 'ossze') + (('f5', 'f3', 'f5') if var == 'cart' else ()))
        if m == 'f7':
            if R.random() < .5 and var == 'disk': fut(1000)
            gomb('f7'); musor('F7') if b('state') == TABLE else None
        elif m in ('f5', 'f3'): ir('cartridge ' + m); gomb(m); fut(R.choice((20, 100, 200))); m == 'f3' and gomb(R.choice(('1', '3', 'stop', 'f3'))); fut(120)
        elif m == 'space': ir('beallitasok'); gomb('space'); fut(40); [gomb(R.choice(('crsr_down', 'crsr_right')), 3) for _ in range(R.randrange(6))]; gomb(R.choice(('space', 'stop')))
        elif m == 'var': ir('varakozas a menuben'); fut(R.choice((400, 900, 2500)))
        else: ir('osszevissza gombok'); [gomb(R.choice(('f7', 'space', 'stop', 'crsr_down', 'f7')), R.randrange(1, 8)) for _ in range(R.randrange(3, 12))]
        fut(30)
try:
    if not os.path.exists(SN):
        if var == 'tape': v.until(v.intro, 14000, 10); v.until(lambda: v.byte(I['page']) == 3, 9000, 10); v.until(lambda: v.byte(1, 'cpu') & 32, 4000, 5); v.run(100); v.nyom(FIRE, lambda: v.byte(I['through']) or v.game(), 900); v.until(v.game, 3000)
        else: v.until(v.globe, 9000); v.run(60); v.nyom(FIRE, lambda: v.g('leaving'), 100); v.until(v.intro, 6000); v.run(15); v.atlapoz()
        v.until(lambda: v.steady(0) and v.byte(A['idle']), 3000); v.run(20); v.joy(0); bot(False); v.key(); v.run(20); v.dump(SN.replace('/', '\\'), 1)
    v.undump(SN.replace('/', '\\')); v.sticks = {}; v.key(); v.run(3); kod()
    while time.time() - t0 < perc * 60:
        try: kor(); menu_jatek()
        except (Baj, ViceError, OSError) as e:
            ir('BAJ: %s' % e); jelent(str(e), 'baj');
            v.close(); v = indit_(); v.undump(SN.replace('/', '\\')); v.sticks = {}; v.key(); v.run(3)
finally:
    v.close(); d = time.time() - t0
    print('%s KESZ: %.0f perc jatekido %.1f perc alatt (%.1fx) | %s | hibak: %s' % (n, kocka / 3000, d / 60, kocka / 50 / d, ' '.join('%s %d' % x for x in db.items()), hibak or 'nincs'), flush=True)
    open('%s/%s.log' % (K, n), 'w', encoding='utf-8').write('\n'.join(naplo))
