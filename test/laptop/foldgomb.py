"""Foldgomb: egy rovid koppintas pontosan egy nyelvet lep-e. gomb13.py cart|1541 joy2|joy1|kurzor|zx DARAB MAG"""
import sys, random
from jatek import *
hol, mi, N, mag = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]); n = 'gomb-%s-%s-%d' % (hol, mi, mag); R = random.Random(mag); P = (37, 37) if mi.startswith('joy') else (0, 0)
if hol == 'cart': c = WORK.replace('/', chr(92)) + r'\lemez\%s.crt' % n; shutil.copyfile(MAPPA + '/jatek.crt', c); v = Jatek(n, ['-cartcrt', c, '+easyflashcrtwrite'], console=True, ports=P); G.update({k: x for k, x in cimkek('globe-cart').items() if k in G})
else: v = meghajto(n, hol, ports=P)
rossz = {}; db = 0
try:
    v.until(v.globe, 9000); v.run(60); IT = items(); sorok = lambda c: sum(1 for i in IT if i[0] == c); t = 0
    while sorok(v.g('cont')) < 8: k = v.g('cont'); (v.nyom(RIGHT, lambda: v.g('cont') != k, 300) if P[1] else (v.key('crsr_right'), v.until(lambda: v.g('cont') != k, 300), v.key())); v.run(60)
    while db < N and not v.g('leaving'):
        fel = R.random() < .5; h = R.randint(3, 6); g = R.choice((8, 10, 14, 20, 30)); a = v.g('item'); c = v.g('cont'); m = sorok(c)
        if mi == 'joy2': v.tap(UP if fel else DOWN, h, g, 2)
        elif mi == 'joy1': v.tap(UP if fel else DOWN, h, g, 1)
        elif mi == 'kurzor': v.ktap(*(('lshift', 'crsr_down') if fel else ('crsr_down',)), hold=h, gap=g)
        d = (v.g('item') - a) % m; d = d - m if d > m // 2 else d; db += 1
        if d != (-1 if fel else 1) or v.g('cont') != c: rossz.setdefault((h, g, 'fel' if fel else 'le', d), []).append(db)
    # hosszan nyomva is lepjen (ismetles)
    a = v.g('item'); (v.joy(DOWN, 1 if mi == 'joy1' else 2) if P[1] else v.key('crsr_down')); v.run(100); (v.joy(0, 1 if mi == 'joy1' else 2) if P[1] else v.key()); v.run(20); hossz = (v.g('item') - a) % sorok(v.g('cont'))
    print('%s %s: %d koppintas (3-6 kepkocka), hibas %d %s; 2 s nyomva: %d lepes; a foldgomb %s' % ('JO   ' if not rossz and db == N else 'HIBAS', n, db, sum(map(len, rossz.values())), rossz or '', hossz, "el" if not v.g("leaving") else "ELTUNT"), flush=True)
except ViceError as e: print('HIBA', e)
finally: v.close()
