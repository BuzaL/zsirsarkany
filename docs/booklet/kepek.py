"""All rendered pictures of the booklet into v/: kepek.py [only those with this in their name]. What is there already stays; about 6 minutes on 11 threads"""
from r3 import *; import betu, sys, time
csak = sys.argv[1] if len(sys.argv) > 1 else ''; t0 = time.time()
def van(n): return csak in n and not (os.path.exists(HERE+'v/'+n+'.png') and not csak)
os.makedirs(HERE+'v', exist_ok=True)
SZ = dict(zold='.075,.50,.045', piros='.55,.035,.03', kek='.05,.10,.60', sarga='.80,.62,.03', feher='.74,.75,.78', lila='.32,.06,.52', narancs='.74,.20,.015', turkiz='.03,.50,.46', rozsaszin='.80,.21,.33', almazold='.38,.74,.10', egkek='.14,.38,.82', ezust='.30,.32,.35')
def cim(n, t, mag=0, **k):
    if not van(n): return
    sz, w = betu.szoveg(t, mag=mag); betu.fajl(sz, HERE+'c-%s.txt' % n); uw = w+7; kep('v/%s.png' % n, 1500 if len(t) > 6 else 900, round((1500 if len(t) > 6 else 900)*64/uw), aa=3, layers=8, letters=HERE+'c-%s.txt' % n, x0=-3, y0=-16, uw=uw, **k); print(n, round(time.time()-t0), flush=True)
def sark(n, w=620, h=480, **k):
    if van(n): kep('v/%s.png' % n, w, h, **{**dict(aa=2, layers=4, x0=0, y0=0, uw=230, drx=108, dry=97, drs=31, drops=0, halo=.75), **k}); print(n, round(time.time()-t0), flush=True)
def targy(n, sc, w=620, **k):
    if van(n): kep('v/%s.png' % n, w, w, **{**dict(aa=3, layers=4, scene=sc, x0=-2.2, y0=-2.3, uw=4.4, drx=0, dry=0, drs=1), **k}); print(n, round(time.time()-t0), flush=True)
for i, (n, t) in enumerate(dict(c_tortenet='A TÖRTÉNET', c_inditas='INDULÁS', c_iranyitas='IRÁNYÍTÁS', c_menu='A MENÜ', c_fegyverek='FEGYVEREK', c_zsir='ZSÍR ÉS BAJ', c_palyak='AZ ÖT PÁLYA', c_kepernyo='A KÉPERNYŐ', c_tippek='TIPPEK', c_bodon='ZSÍR').items()): cim(n, t, i, **(dict(lcol='1.0,.62,.05') if n == 'c_bodon' else {}))
for i, (n, t) in enumerate(dict(e_story='THE STORY', e_start='TAKE-OFF', e_control='CONTROLS', e_menu='THE MENU', e_weapons='WEAPONS', e_grease='GREASE AND GRIEF', e_levels='FIVE LEVELS', e_screen='THE SCREEN', e_tips='TIPS').items()): cim(n, t, i+20)
targy('t_csepp', 1, tip=-.3); targy('t_bodon', 2, 900, tip=-.5, y0=-2.5, uw=4.7, x0=-2.35); targy('t_pajzs', 3); targy('t_bomba', 4); targy('t_bolygo', 5, tip=-.35)
for n, c in SZ.items(): sark('s_'+n, skin=c)
sark('s_nagy', 1100, 900, uw=205, drx=100, dry=100, drs=32, drops=1); sark('s_szembe', 1000, 900, uw=190, drx=88, dry=100, drs=32, yaw=1.05, hyaw=.25, hands=0, drops=1)
for n, s in (('k_1',19),('k_2',23),('k_3',57)):
    if van(n): kep('v/%s.png' % n, 420, 420, aa=2, layers=2, x0=0, y0=0, uw=100, rocks='50,50,40,%d' % s); print(n, flush=True)
if van('lyuk'): kep('v/lyuk.png', 1748, 760, aa=2, layers=1, x0=0, y0=0, uw=300, stars=1, bhx=150, bhy=66, bhs=11.5); print('lyuk', round(time.time()-t0), flush=True)
if van('hatso'): kep('v/hatso.png', 1748, 2480, aa=1, layers=3, x0=0, y0=0, uw=300, stars=1, bhx=215, bhy=92, bhs=8, rocks='40,70,17,19;270,232,9,23;30,330,8,41;256,345,17,57;120,30,6,11'); print('hatso', round(time.time()-t0), flush=True)
if van('borito'):
    sz, bw = betu.szoveg('ZSÍRSÁRKÁNY', mag=3, koz=3.0, H=40., W=21.); k = 286/(bw+6); sz = [(g, 7+a*k, 38+b*k, 7+c*k, 38+d*k, r*k, cs) for g, a, b, c, d, r, cs in sz]; betu.fajl(sz, HERE+'bor.txt')
    kep('v/borito.png', 1748, 2480, aa=2, layers=15, uw=300, x0=0, y0=0, letters=HERE+'bor.txt', ltop=38, lbot=38+40*k, inf=5*k, stars=1, bhx=260, bhy=212, bhs=14.5, drx=103, dry=258, drs=41, halo=.8, rocks='252,322,33,19;38,140,14,11;26,392,9,23;279,128,8,41;196,130,5,33;278,402,7,57'); print('borito', round(time.time()-t0), flush=True)
for n in ('borito', 'hatso', 'lyuk'): Image.open(HERE+'v/%s.png' % n).convert('RGB').save(HERE+'v/%s.jpg' % n, quality=93, subsampling=0)
print('ready', round(time.time()-t0))
