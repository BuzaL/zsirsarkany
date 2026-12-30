"""All sounds one after the other, without music: build/hangok.mp3 and the list of times build/hangok.txt.   python3 tools/sounds/recording.py"""
import os, subprocess, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import json, numpy as np, render as R, table as T, soundfile as sf
from scipy import signal
D = json.load(open(R.ROOT + '/build/sounddemo.json')); PACE = [13, 24, 13, 7, 18, 18, 32, 30, 22, 14, 10, 32]
R.build(); events, lines, at = {}, [], 60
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
x, _ = R.audio(at, events); x = signal.sosfiltfilt(signal.butter(2, 28, 'high', fs=R.SR, output='sos'), x); sf.write(R.W + '/all.wav', x * .8 / np.abs(x).max(), R.SR)
subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', R.W + '/all.wav', '-ac', '1', '-b:a', '128k', '-metadata', 'title=Fegyverhangok', '-metadata', 'artist=BLZ & Claude', '-metadata', 'album=Zsírsárkány', R.ROOT + '/build/hangok.mp3'], check=True)
open(R.ROOT + '/build/hangok.txt', 'w').write('Zsírsárkány, a fegyverek hangjai zene nélkül (hangok.mp3): négyszer-hétszer egymás után, a fegyver ütemében.\nA töltöttnél előbb a töltés és a nagy lövés, utána a rövid koppintás. 0 = ami most a játékban van.\n\n' + '\n'.join(lines) + '\n'); print(f'{at / R.RATE:.0f} s'); print('\n'.join(lines[:6]))
# what each one costs: bytes in the table; processor time while it sounds, in raster lines for one call (there are two in a picture), on top of the music
def lines_of(n, mix):
    a, b = R.begun(0, mix, 760), R.begun(0, mix, 760); c = [a.shot(n)]; m = [0]
    for _ in range(40):
        a.step(); b.step(); c.append(a.cycles[-1]); m.append(b.cycles[-1])
        if n not in ('now', 'boom') and not a.var('ws_left') or n == 'now' and not a.var('prog', 1): break
    return (sum(c) - sum(m)) / (len(c) - 1) / 63
every = T.every(); tab = ['', 'Ára: bájt a táblázatban; átlagos többlet rasztersorban lépésenként (egy képben kettő van), CLASSIC / PREMIX', f'  a mostani lézer         -   {lines_of("now", 0):.1f} / {lines_of("now", 1):.1f}']
for w in T.WEAPONS:
    for v in (1, 2, 3): n = f'{w}{v}'; i = D['order'].index(T.WEAPONS.index(w)); tab.append(f'  {D["weapons"][0][i]:<12} {v}  {len(every[n]):>8}   {lines_of(n, 0):.1f} / {lines_of(n, 1):.1f}')
for k, t in (('charging', 'TÖLTÖTT, töltés'), ('tapped', 'TÖLTÖTT, koppintás')): tab += [f'  {t} {v}  {len(every[f"{k}{v}"])} bájt' for v in (1, 2, 3)]
open(R.ROOT + '/build/hangok.txt', 'a').write('\n'.join(tab) + '\n')
