"""All of it: arzenal.py [HOW MANY AT ONCE=4] [only=TEXT]. Logs: ZS_WORK/log/NAME.txt, the list: ZS_WORK/log/allas.txt
Ends with 1 when a test failed or its log has a word that only a failure writes."""
import glob, os, queue, re, subprocess, sys, threading, time
from utak import ITT, WORK, PACK
DB = next((int(a) for a in sys.argv[1:] if a.isdigit()), 4); CSAK = next((a[5:] for a in sys.argv[1:] if a.startswith('only=')), ''); J = []
def j(nev, *a, perc=12, **env): J.append((nev, list(map(str, a)), perc, env))
n = 2400                                            # random play: the one that found most. Every round has other numbers
for kor in (0, 1):
    for v in ('disk', 'cart', 'tape'): n += 1; j('nyustol-%s-%d' % (v, kor), 'nyustol.py', 'v', v, n, 8)
for v in ('disk', 'cart', 'tape'): n += 1; j('nyustol-nev-' + v, 'nyustol.py', 'v', v, n, 5, ZS_NEV='1')
for v in ('disk', 'cart'): n += 1; j('nyustol-ketten-' + v, 'nyustol2.py', 'k', v, n, 8)
for f in (0, 1, 2):
    for p in (0, 1): j('filmnev-%d-%d' % (f, p), 'filmnev.py', 'v', f, p, 'return')
j('filmnev-stop', 'filmnev.py', 'v', 2, 0, 'stop'); j('filmnev-tuz', 'filmnev.py', 'v', 0, 0, 'tuz')
for v in ('disk', 'cart', 'tape'): j('nevgomb-' + v, 'nevgomb.py', 'v', v)
j('kazetta-f7', 'kazetta_f7.py', 'v')
for v in ('disk', 'cart', 'tape'): j('intro-' + v, 'intro.py', v)
for e in ('menu', 'menu-start', 'sajat', 'sajat-start'):
    for m in ('rst', 'ki'): j('ment-cart-%s-%s' % (e, m), 'ment_cart.py', 'x', e, m)
for t in ('1541', '1571', '1581'): j('ment-' + t, 'ment_lemez.py', t)
j('ketten-pont', 'ketten_pont.py', 'x', 1); j('ketten-maradek', 'ketten_maradek.py', 'x', 1)
for x in (10, 11, 12): j('ketten-eleszt-%d' % x, 'ketten_eleszt.py', 'x', 1, 'vissza', x)
for q in (0, 1): j('ketten-zsir-%d' % q, 'ketten_zsir.py', 'x', q, '80,110,140,170,200')
for p in (1, 2, 3):
    for f in (0, 1, 2): j('lyuk-sarok-%d-%d' % (p, f), 'lyuk_sarok.py', 'x', p, f); j('lyuk-kicsi-%d-%d' % (p, f), 'lyuk_kicsi.py', 'x', p, f)
for f in (0, 1, 2): j('lyuk-ero5-%d' % f, 'lyuk_ero.py', 'x', 5, f); j('lyuk-negy-%d' % f, 'lyuk_negy.py', 'x', f, 1); j('fordul4-%d' % f, 'fordul4.py', 'x', f, 'x')
for g in 'ks': j('fordul1-' + g, 'fordul1.py', 'x', 0, g)
for i in range(8): j('nyelvek-%d' % i, 'nyelvek.py', i, 8, 0)
for lap in (0, 1, 2):
    for v in ('cart', '1541'): j('film-%s-%d' % (v, lap), 'film.py', v, lap, 'hu', 'vegig')
j('film-1571-2', 'film.py', '1571', 2, 'hu', 'vegig'); j('film-loves', 'film.py', '1541', 2, 'hu', 'loves'); j('film-ar', 'film.py', 'cart', 2, 'ar', 'vegig'); j('film-de', 'film.py', '1541', 1, 'de', 'vegig')
for v in ('joy2', 'joy1', 'kurzor'): j('foldgomb-' + v, 'foldgomb.py', 'cart', v, 30, 1)
for g, k in (('return', 3500), ('f7', 1200)): j('tancolo-' + g, 'tancolo.py', 'x', g, k)
if os.path.exists(os.environ.get('ZS_PILOT', WORK + '/pilota.dll')): j('vegig-nehez', 'robot/vegigjatszo.py', 'v', 4, 31, 'warp', perc=20)
else: print('no pilota.dll in %s: without the robot that plays the whole game (robot/, see the README)' % WORK)
J = [x for x in J if CSAK in x[0]]
for p in glob.glob(WORK + '/run/ny-menu-*.vsf'): os.remove(p)   # snapshots of another version would test that one
if any('1581' in x[0] for x in J): subprocess.run([sys.executable, ITT + '/lemez81.py'], stdout=subprocess.DEVNULL, check=True)
KELL = {'nevgomb-' + v: WORK + '/run/ny-menu-v-%s.vsf' % v for v in ('disk', 'cart', 'tape')}   # nyustol.py makes the snapshot of the menu
ROSSZ = re.compile(r'^HIBAS|HIBA |HIBA$|Traceback|FAGYAS|\*\*\*|: ROSSZ| ROSSZ NYELV|ATUGROTTA|NEM JOTT', re.M); TUDJUK = {'ment-cart-menu-ki', 'ment-cart-sajat-ki'}
Q = queue.Queue(); [Q.put(x) for x in J]; A = open(WORK + '/log/allas.txt', 'w', encoding='utf-8'); L = threading.Lock(); t00 = time.time(); bajok = []
def ir(s):
    with L: s = time.strftime('%H:%M:%S ') + s; A.write(s + '\n'); A.flush(); print(s, flush=True)
def dolgozik():
    while True:
        try: nev, a, perc, env = Q.get_nowait()
        except queue.Empty: return
        t0 = time.time(); ut = WORK + '/log/%s.txt' % nev
        while nev in KELL and not os.path.exists(KELL[nev]) and time.time() - t0 < 600: time.sleep(2)
        with open(ut, 'w', encoding='utf-8') as f:
            p = subprocess.Popen([sys.executable, ITT + '/' + a[0]] + a[1:], cwd=WORK, env={**os.environ, 'PYTHONIOENCODING': 'utf-8', **env}, stdout=f, stderr=subprocess.STDOUT)
            try: r = p.wait(perc * 60)
            except subprocess.TimeoutExpired: subprocess.run(['taskkill', '/F', '/T', '/PID', str(p.pid)], capture_output=True); r = 'TIME'
        s = open(ut, encoding='utf-8', errors='replace').read(); baj = r != 0 or (ROSSZ.search(s) or 'ELVESZETT' in s and nev not in TUDJUK)
        if baj: bajok.append(nev)
        ir('%-22s %s, %.0f s, %d left' % (nev, 'FAILED (%s)' % r if baj else 'ok', time.time() - t0, Q.qsize()))
ir('%d tests, %s' % (len(J), PACK)); T = [threading.Thread(target=dolgozik) for _ in range(DB)]
for t in T: t.start(); time.sleep(1.5)
for t in T: t.join()
ir('done in %.0f minutes, failed: %s' % ((time.time() - t00) / 60, ', '.join(bajok) or 'none')); sys.exit(bool(bajok))
