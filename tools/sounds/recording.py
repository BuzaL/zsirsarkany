"""Two recordings and their lists of times: build/hangok.mp3, one version of every weapon over the music in the three presets; build/hangok-csupasz.mp3, all versions
one after the other without music; build/hangok.txt.   python3 tools/sounds/recording.py"""
import os, subprocess, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import json, numpy as np, render as R, table as T, soundfile as sf, masking as K
from scipy import signal
D = json.load(open(R.ROOT + '/build/sounddemo.json')); PACE = [13, 24, 13, 7, 18, 18, 32, 30, 22, 14, 10, 32]
R.build('WS_LIVE'); HP = signal.butter(2, 28, 'high', fs=R.SR, output='sos'); clock = lambda k: f'{int(k / R.RATE // 60)}:{k / R.RATE % 60:04.1f}'
def mp3(x, name, title): x = signal.sosfiltfilt(HP, x); sf.write(R.W + '/all.wav', x * .85 / np.abs(x).max(), R.SR); subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', R.W + '/all.wav', '-ac', '1', '-b:a', '128k', '-metadata', f'title={title}', '-metadata', 'artist=BLZ & Claude', '-metadata', 'album=Zsírsárkány', f'{R.ROOT}/build/{name}'], check=True)
# --- over the music: every weapon three times, NOW, LOUDER, CLIMBS IN; the song of the first level, from the field on, goes on underneath
BEST = dict(fire=1, cone=2, ice=1, gun=1, laser=0, wave=1, rocket=1, plasma=1, shot=2, seek=1, charge=1, mine=1); NAMES = dict(now='most', louder='hangosabb', climbs='belemászik')
p, c = R.begun(0, 1, 1900), R.Chip(); out = [c.step([(r, p.mem[0xd400 + r]) for r in range(25)])]; over, k = [], 0
def go(n):
    global k
    for _ in range(n):
        if p.var('music_bar') == 39 and p.var('music_tick') > 30: list.__setitem__(p.mem, slice(0, 0xc000), R.begun(0, 1, 1900).mem[0:0xc000]); list.__setitem__(p.mem, slice(0xcf00, 0xd000), R.begun(0, 1, 1900).mem[0xcf00:0xd000]); K.settings(p, **K.PRESETS[preset])
        w = p.mem.log; p.mem.log = []; out.append(c.step(w + p.step())); k += 1
for i, w in enumerate(D['order']):
    key = T.WEAPONS[w]; v = BEST[key]
    for preset in ('now', 'louder', 'climbs'):
        K.settings(p, **K.PRESETS[preset]); go(25); over.append(f'{clock(k)}  {D["weapons"][0][i]:<12} {v}  {NAMES[preset]}')
        if key == 'charge': p.shot('charging1'); go(80); p.shot('charge1'); go(70)
        else:
            for _ in range(max(2, min(6, round(75 / PACE[w])))): p.shot(f'{key}{v}' if v else 'now'); go(2 * PACE[w])
        go(20)
mp3(np.concatenate(out), 'hangok.mp3', 'Fegyverhangok zenével'); print(f'over the music: {clock(k)}')
# --- all versions, nothing underneath
def plain(p): K.settings(p, 4, 15, 15, 11, 0, 0, 0)
events, lines, at = {}, [], 60
for i, w in enumerate(D['order']):                                             # in the order of the menu
    key = T.WEAPONS[w]
    for v in range(4):
        t = at / R.RATE; lines.append(f'{int(t // 60)}:{t % 60:04.1f}  {D["weapons"][0][i]:<12} {v}  {D["versions"][0][i][v].lower():<16} ({D["weapons"][1][i].lower()}: {D["versions"][1][i][v].lower()})')
        put = lambda k, n, d=0: events.setdefault(k, []).append((n, d))
        if key == 'charge':
            if v: put(at, f'charging{v}'); at += 90
            put(at, f'charge{v}' if v else 'now'); at += 60; put(at, f'tapped{v}' if v else 'now'); at += 70
        else:
            n = f'{key}{v}' if v else 'boom' if key == 'cone' else 'now'; many = 7 if key == 'gun' else 4
            for k in range(many): put(at, n); at += 2 * PACE[w]
            at += 65
    at += 60
p, c = R.Player(), R.Chip(); out = [c.step(p.start(None, 0))]; plain(p)
for k in range(at):
    for e in events.get(k, []): p.shot(*e)
    w = p.mem.log; p.mem.log = []; out.append(c.step(w + p.step()))
mp3(np.concatenate(out), 'hangok-csupasz.mp3', 'Fegyverhangok zene nélkül')
open(R.ROOT + '/build/hangok.txt', 'w').write('Zsírsárkány, a fegyverek hangjai\n\nhangok.mp3: az 1. pálya zenéje alatta, fegyverenként egy változat háromszor: ahogy most van, hangosabb lövéssel, a zenébe belemászva\n\n' + '\n'.join(over)
  + '\n\nhangok-csupasz.mp3: minden változat zene nélkül, a fegyver ütemében. A töltöttnél előbb a töltés és a nagy lövés, utána a rövid koppintás. 0 = ami most a játékban van\n\n' + '\n'.join(lines) + '\n'); print(f'without music: {clock(at)}')
# what each one costs: bytes in the table; processor time while it sounds, in raster lines for one call (there are two in a picture), on top of the music
def lines_of(n, mix):
    a, b = R.begun(0, mix, 760), R.begun(0, mix, 760); K.settings(a, **{**K.PRESETS['climbs'], 'music': 15, 'chords': 15, 'share': 2 if mix else 4}); c = [a.shot(n)]; m = [0]
    for _ in range(40):
        a.step(); b.step(); c.append(a.cycles[-1]); m.append(b.cycles[-1])
        if n not in ('now', 'boom') and not a.var('ws_left') or n == 'now' and not a.var('prog', 1): break
    return (sum(c) - sum(m)) / (len(c) - 1) / 63
every = T.every(); tab = ['', 'Ára: bájt a táblázatban; átlagos többlet rasztersorban lépésenként, a „belemászik” beállítással (egy képben kettő van), CLASSIC / PREMIX', f'  a mostani lézer         -   {lines_of("now", 0):.1f} / {lines_of("now", 1):.1f}']
for w in T.WEAPONS:
    for v in (1, 2, 3): n = f'{w}{v}'; i = D['order'].index(T.WEAPONS.index(w)); tab.append(f'  {D["weapons"][0][i]:<12} {v}  {len(every[n]):>8}   {lines_of(n, 0):.1f} / {lines_of(n, 1):.1f}')
for k, t in (('charging', 'TÖLTÖTT, töltés'), ('tapped', 'TÖLTÖTT, koppintás')): tab += [f'  {t} {v}  {len(every[f"{k}{v}"])} bájt' for v in (1, 2, 3)]
open(R.ROOT + '/build/hangok.txt', 'a').write('\n'.join(tab) + '\n')
