"""The trailer with one command: trailer.py [--ujra] [--csak-vagas]   -> ZS_WORK/trailer/zsirsarkany-trailer.mp4 and six pictures
1. records the parts from the game (trailer_felvesz.py, ZS_DB=6 VICEs at once; what is there already only with --ujra)
2. puts them together frame by frame, with captions (texts and letters of the game), and encodes (ffmpeg)
3. sound: the SID's output, -16 LUFS.   The cut is the table REND."""
import argparse, glob, json, os, re, shutil, subprocess, sys, time
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE)); from utak import REPO, WORK, PACK
a = argparse.ArgumentParser(); a.add_argument('--mappa', default=PACK); a.add_argument('--ki', default=WORK + '/trailer'); a.add_argument('--nyers', default=WORK + '/trailer/nyers'); a.add_argument('--ujra', action='store_true'); a.add_argument('--csak-vagas', action='store_true'); a.add_argument('--font', help='mas font.txt a feliratokhoz'); o = a.parse_args(); N = o.nyers; os.makedirs(N, exist_ok=True); os.makedirs(o.ki, exist_ok=True)
FF = shutil.which('ffmpeg') or next(iter(glob.glob(os.environ.get('LOCALAPPDATA', '') + '/Microsoft/WinGet/Packages/Gyan.FFmpeg*/ffmpeg*/bin/ffmpeg.exe')), None)
RESZEK = 'fegyverek p2 p4 p5 targyak duo eleje bomba p1 p3 kor2 kor3 zene3 zenemenu nyelvek0-4 nyelvek1-4 nyelvek2-4 nyelvek3-4'.split()
def felvetel():
    todo = [r for r in RESZEK if o.ujra or not os.path.exists('%s/%s.json' % (N, r))]; run = []; bad = []
    for r in todo:
        if os.path.exists('%s/%s.json' % (N, r)): os.remove('%s/%s.json' % (N, r))
    while todo or run:
        while todo and len(run) < int(os.environ.get("ZS_DB", "6")): r = todo.pop(0); run.append((r, subprocess.Popen([sys.executable, HERE + '/trailer_felvesz.py', o.mappa, N, r])))
        time.sleep(.5)
        for r, p in run[:]:
            if p.poll() is not None: run.remove((r, p)); bad += [r] * (p.returncode != 0)
    if bad: sys.exit('nem sikerult: %s' % bad)
if not o.csak_vagas: felvetel()
if not FF: sys.exit('nincs ffmpeg: a nyers felvetelek itt vannak: ' + N)

# ---- betuk, feliratok ----
W, H, FR = 384, 272, 384 * 272; PAL = [tuple(p) for p in json.load(open(N + '/paletta.json'))]; FLAT = sum(map(list, PAL), []); G = {}
font = o.font or REPO + '/gfx/font.txt'
L = [l for l in open(font, encoding='utf8').read().split('\n') if l and (l[0] == '@' or set(l) <= set('.# ') and len(l) >= 8 and not l.startswith('# '))]
for i in range(0, len(L), 9):
    for k, n in enumerate(L[i][1:]): G[n] = [r.split(' ')[k] for r in L[i + 1:i + 9]]
def szoveg(d, x, y, s, m, c):
    for ch in s:
        if ch != ' ':
            for r, row in enumerate(G[ch]):
                for k, p in enumerate(row):
                    if p == '#': d.rectangle([x + k * m, y + r * m, x + (k + 1) * m - 1, y + (r + 1) * m - 1], fill=c)
        x += 8 * m
szel = lambda s, m: len(s) * 8 * m - m
def felirat(big, small, c):                       # -> (kep, helye): csik, felette kicsi szurke, alatta nagy szines sor
    w = max(szel(big, 7), szel(small, 4)) + 52; im = Image.new('RGBA', (w, 142), (0, 0, 0, 200)); d = ImageDraw.Draw(im); d.rectangle([0, 0, 8, 141], fill=c + (255,)); szoveg(d, 32, 18, small, 4, (178, 178, 178, 255)); szoveg(d, 32, 68, big, 7, c + (255,)); return im, (312, 756)
ease = lambda t: 1 - (1 - min(1, max(0, t))) ** 3
class Idx:
    kesz = {}
    def __init__(s, r): s.f = open('%s/%s.idx' % (N, r), 'rb'); s.n = json.load(open('%s/%s.json' % (N, r)))['kepkocka']
    @classmethod
    def of(c, r): return c.kesz.setdefault(r, c(r)) if r not in c.kesz else c.kesz[r]
    def px(s, k): assert 0 <= k < s.n, k; s.f.seek(k * FR); return s.f.read(FR)
def kep(px, m=4):
    im = Image.frombytes('P', (W, H), px); im.putpalette(FLAT); return im.resize((W * m, H * m), 0).convert('RGB')
def vaszon(px): im = Image.new('RGB', (1920, 1080)); im.paste(kep(px), (192, -4)); return im
T = dict(re.findall(r'^(\w+)\s*= "(.*)"', open(REPO + '/src/texts/en.txt', encoding='utf8').read(), re.M))
Y, C, R, GR = PAL[7], PAL[3], PAL[10], PAL[13]
STAGE = [T['stage%d' % i].split('. ')[1] for i in range(5)]
SZIN = [int(x) for x in re.search(r'^dragon_colours: \.byte (.*)', open(REPO + '/src/game/title.s').read(), re.M)[1].split(',')]
fegy = [(i * 100 + 5, i * 100 + 97, felirat(T['weapon%d' % w], T['colour%d' % c], PAL[SZIN[c]])) for i, (_, c, w) in enumerate(json.load(open(N + '/fegyverek.json'))['jel'])]
def jel(r, n, alap):                              # egy esemeny kockaja a felvetelben (a vegleges valtozaton mashol lehet)
    return next((q[1] for q in reversed(json.load(open('%s/%s.json' % (N, r)))['jel']) if isinstance(q, list) and q[0] == n), alap)
VEGE, FORD, ZSIR, PAJZS = jel('p2', 'vege', 275), jel('p4', 'fordul', 365), jel('targyak', 'zsir', 25), jel('targyak', 'pajzs', 260)
# (resz, elso kocka, hany, [(tol, ig, felirat)])
REND = [('eleje', 10, 420, []), ('fegyverek', 0, 1200, fegy),
        ('p1', 10, 150, [(6, 142, felirat(STAGE[0], 'LEVEL 1', C))]),
        ('p2', max(0, VEGE - 255), 253, [(6, 110, felirat(STAGE[1], 'LEVEL 2', C)), (118, 246, felirat('RED ZONE', "DON'T GET BEHIND THE LINE", R))]),
        ('p3', 60, 170, [(6, 162, felirat(STAGE[2], 'LEVEL 3', C))]),
        ('p4', 20, 150, [(6, 144, felirat(STAGE[3], 'LEVEL 4', C))]), ('p4', FORD - 105, 200, [(6, 190, felirat('TURN AROUND', 'BEFORE IT PULLS YOU IN', R))]),
        ('p5', 60, 232, [(6, 222, felirat(STAGE[4], 'LEVEL 5', C))]),
        ('duo', 100, 140, [(6, 132, felirat('TWO PLAYERS', 'AT THE SAME TIME', Y))]), ('bomba', 26, 110, [(14, 102, felirat('VACUUM BOMB', 'SMASHES EVERYTHING', Y))]),
        ('targyak', max(0, ZSIR - 3), 105, [(6, 97, felirat('GREASE', 'MAKES YOU STRONG', Y))]), ('targyak', PAJZS - 45, 125, [(6, 117, felirat('SHIELD', 'NOTHING HURTS YOU', C))]),
        ('kor2', 40, 110, [(6, 102, felirat('ROUND 2', 'FASTER', GR))]), ('kor3', 60, 150, [(6, 142, felirat('ROUND 3', 'EVEN FASTER', R))])]
def jatekresz(r, elso, n, caps):
    q = Idx.of(r)
    for k in range(n):
        im = vaszon(q.px(elso + k))
        for t0, t1, (c, (x, y)) in caps:
            if t0 <= k < t1:
                be, ki = ease((k - t0 + 1) / 12), ease((t1 - k) / 7); w = max(9, int(c.width * min(be, ki))); p = c.crop((0, 0, w, c.height)); im.paste(p, (x, y), p)
        yield im
def nyelvek():
    px = {}
    for i in range(4):
        q = Idx.of('nyelvek%d-4' % i)
        for k, l in enumerate(json.load(open('%s/nyelvek%d-4.json' % (N, i)))['jel']): px[l] = q.px(k)
    assert len(px) == 72, len(px); elso = ['en', 'de', 'ja', 'ar']; tobbi = [l for i in range(18) for q in range(4) for l in [json.load(open('%s/nyelvek%d-4.json' % (N, q)))['jel'][i]] if l not in elso]
    hossz = [38, 34, 34, 34] + [12] * 4 + [8] * 4 + [6] * 6 + [4] * 10 + [3] * 20 + [2] * 24; assert len(hossz) == 72, len(hossz); e = Idx.of('eleje').px(json.load(open(N + '/eleje.json'))['jel'][0] + 4)
    mind = elso + tobbi; hossz[-1] = 24; nagy = Image.new('RGB', (1920, 1080)); d = ImageDraw.Draw(nagy); s = '72 LANGUAGES'; szoveg(d, (1920 - szel(s, 12)) // 2, 900, s, 12, Y); k = 0
    for l, h in zip(mind, hossz):
        p = bytearray(px[l]); im = nagy.copy()       # a sarkany mindig ugyanaz, a szoveg a nyelve
        for y in range(84, 109):
            for x in range(W):
                k_ = y * W + x; c = e[k_] if 128 <= x < 214 else 0
                if c and not any(e[k_ + q] for q in (-2, -1, 1, 2, W, -W)): c = 0          # egy csillag
                p[k_] = c or (p[k_] if y >= 98 and p[k_] == 1 else 0)
        im.paste(kep(bytes(p), 3), (384, 30))
        for _ in range(h):
            k += 1; q = im
            if k < 14: q = im.copy(); ImageDraw.Draw(q).rectangle([384 + int(1152 * ease(k / 14)), 880, 1919, 1079], fill=(0, 0, 0))
            yield q
def zaro(n=270):
    p = Idx.of('eleje').px(100); al = Image.new('RGB', (1920, 1080)); im = Image.frombytes('P', (W, H), p); im.putpalette(FLAT); al.paste(im.crop((32, 36, 352, 236)).resize((960, 600), 0).convert('RGB'), (480, 40))
    sorok = [('FREE. DISK, TAPE, CARTRIDGE, BROWSER', 6, 700, (255, 255, 255), 14), ('BLZ AND CLAUDE 2026', 6, 800, C, 34), ('GITHUB.COM/BUZAL/ZSIRSARKANY', 7, 910, PAL[5], 54)]; kepek = []
    for s, m, y, c, t in sorok: w = szel(s, m); t_ = Image.new('RGB', (w, 8 * m)); szoveg(ImageDraw.Draw(t_), 0, 0, s, m, c); kepek.append((t_, (1920 - w) // 2, y, t))
    for k in range(n):
        q = al.copy()
        for t_, x, y, t in kepek:
            if k >= t: q.paste(t_.crop((0, 0, max(1, int(t_.width * ease((k - t + 1) / 18))), t_.height)), (x, y))
        yield q
def minden():
    k = 0
    for r in REND:
        VAGAS.append((k, r[0]))
        for im in jatekresz(*r): yield im; k += 1
    VAGAS.append((k, 'nyelvek'))
    for im in nyelvek(): yield im; k += 1
    VAGAS.append((k, 'zaro'))
    for im in zaro(): yield im; k += 1
VAGAS = []; NYH, ZH = 38 + 34 * 3 + 48 + 32 + 36 + 40 + 60 + 46 + 24, 270; OSSZ = sum(r[2] for r in REND) + NYH + ZH
# ---- hang ----
def hang(wav):
    b = REND[0][2]; c = REND[1][2]; d = sum(r[2] for r in REND[2:]); e = NYH + ZH; be = []; f = []; at = 0
    for i, (r, elso, n, ki_) in enumerate((('eleje', REND[0][1], b, .25), ('fegyverek', REND[1][1], c, .25), ('zene3', 0, d, .35), ('zenemenu', 0, e, 1.6))):
        assert os.path.getsize('%s/%s.raw' % (N, r)) >= (elso + n) * 39312, r; s = n / 50
        be += ['-skip_initial_bytes', str(elso * 39312), '-f', 's16le', '-ar', '982800', '-ac', '1', '-t', str(s), '-i', '%s/%s.raw' % (N, r)]
        f.append('[%d:a]highpass=f=16:p=1,lowpass=f=15900:p=1,aresample=48000:filter_size=64:cutoff=0.95,apad=whole_dur=%f,atrim=duration=%f,afade=t=in:d=%s,afade=t=out:st=%f:d=%s,adelay=%dS[a%d]' % (i, s, s, '0.03' if i < 2 else '0.2', s - ki_, ki_, at * 960, i)); at += n
    f = ';'.join(f) + ';[a0][a1][a2][a3]amix=inputs=4:normalize=0,'; cel = 'loudnorm=I=-16:TP=-1.5:LRA=11'
    r = subprocess.run([FF, '-hide_banner', '-nostats', *be, '-filter_complex', f + cel + ':print_format=json[o]', '-map', '[o]', '-f', 'null', '-'], capture_output=True, text=True); m = json.loads(r.stderr[r.stderr.rindex('{'):r.stderr.rindex('}') + 1]); print('hang merve:', m['input_i'], 'LUFS, csucs', m['input_tp'])
    subprocess.run([FF, '-y', '-v', 'error', *be, '-filter_complex', f + cel + ':measured_I=%s:measured_TP=%s:measured_LRA=%s:measured_thresh=%s:offset=%s:linear=true,aresample=48000,aformat=channel_layouts=stereo[o]' % tuple(m[k] for k in ('input_i', 'input_tp', 'input_lra', 'input_thresh', 'target_offset')), '-map', '[o]', '-c:a', 'pcm_s16le', wav], check=True)
t0 = time.time(); wav = N + '/hang.wav'; hang(wav); ki = o.ki + '/zsirsarkany-trailer.mp4'
enc = subprocess.Popen([FF, '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '1920x1080', '-r', '50', '-i', '-', '-i', wav, '-vf', 'fade=in:0:8,fade=out:%d:35,scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int,format=yuv420p' % (OSSZ - 35), '-c:v', 'libx264', '-profile:v', 'high', '-preset', 'medium', '-crf', '17', '-g', '100', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-color_range', 'tv', '-c:a', 'aac', '-b:a', '192k', '-shortest', '-movflags', '+faststart', N + '/tmp.mp4'], stdin=subprocess.PIPE)
k = 0
for im in minden(): enc.stdin.write(im.tobytes()); k += 1
enc.stdin.close(); assert enc.wait() == 0; assert k == OSSZ, (k, OSSZ); os.replace(N + '/tmp.mp4', ki); json.dump({'kepkocka': k, 'vagasok': VAGAS}, open(N + '/vagas.json', 'w'))
# ---- hat allokep az itch.io-hoz: valodi jatekkepek, felirat nelkul ----
for nev, r, f in (('1-nyitokep', 'eleje', 100), ('2-lezer', 'fegyverek', 440), ('3-voros-zona', 'p2', 200), ('4-fekete-lyuk', 'p4', 300), ('5-ket-jatekos', 'duo', 205), ('6-vakuumbomba', 'bomba', 84)): vaszon(Idx.of(r).px(f)).save('%s/allokep-%s.png' % (o.ki, nev), optimize=True)
print('%s: %d kepkocka, %.1f s, %.1f MB, %.0f s alatt' % (ki, k, k / 50, os.path.getsize(ki) / 1e6, time.time() - t0)); print(VAGAS)
