#!/usr/bin/env python3
"""The new sounds of the weapons (tools/sounds/table.py): bytes, processor time, what is left of the music, loudness over it, clicks, clipping, how different they are.
python3 test/weaponsounds.py   (needs webc64/build/core.so)"""
import os, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [ROOT + '/tools/sounds']
import render as R, table as T, measure as M
from scipy import signal
bad = 0
def say(ok, t): global bad; bad += not ok; print('ok   ' if ok else 'WRONG', t, flush=True)
GAME = ('WS_LEVEL=15', 'WS_DUCK=1', 'WS_TUNED=1', 'WS_GRID=1')         # "climbs into the music", as constants: what the game would have
R.build(*GAME); every = T.every(); shots = [n for n in every if not n.startswith('charging')]
PAUSE = dict(fire=13, cone=24, ice=13, gun=7, laser=18, wave=18, rocket=32, plasma=30, shot=22, seek=14, charge=46, mine=32, tapped=10, charging=46, now=13); PAUSE['cone0'] = 13; pace = lambda n: 2 * PAUSE[n if n in T.AGAIN else n.rstrip('123')]          # (cone0: the dragon's fire has it)
# --- processor time: two dragons, every weapon in its own rhythm, the laser of now for comparison
TUNES = {'stage 1': (0, 0), 'stage 3, twice as fast': (2, 128)}
def run(names, tune, scale, mix, calls=220, skip=1900):
    p = R.begun(tune, mix, skip, scale); out = []
    for k in range(calls):
        c = 0
        for d, n in enumerate(names):
            if n and (k + d * 7) % pace(n) == 0: c += p.shot(n, d)
        p.step(); p.cycles[-1] += c; out.append(p.mem[0xd400:0xd419])
    return p, out
worst = {}
for t, (tune, scale) in TUNES.items():
    for mix in (0, 1):
        q, ref = run([None], tune, scale, mix); o, _ = run(['now', 'now'], tune, scale, mix); mean = []; top = []
        for n in every:
            p, regs = run([n, n], tune, scale, mix); mean.append(np.mean(p.cycles)); top.append(max(p.cycles)); worst[n] = max(worst.get(n, 0), max(p.cycles) - max(q.cycles))
            other = [k for k in range(len(regs)) if regs[k][0:7] + regs[k][14:25] != ref[k][0:7] + ref[k][14:25]]
            other = [k for k in range(len(regs)) if regs[k][0:7] != ref[k][0:7]]                                          # (the bass goes back on purpose)
            if other: say(False, f'{t}: {n} touches the melody at {other[:3]}')
        say(max(top) <= max(o.cycles) + 63 * 3, f'{t}, {("CLASSIC", "PREMIX")[mix]}: cycles for one step, mean / most: music alone {np.mean(q.cycles):.0f} / {max(q.cycles)}, laser of now {np.mean(o.cycles):.0f} / {max(o.cycles)}, new sounds {np.mean(mean):.0f} / {max(top)}; so in raster lines at most {(max(top) - max(o.cycles)) / 63:+.1f}')
# --- the arpeggio comes back
for mix in (0, 1):
    late = []
    for n in shots:
        for d in (0, 1)[:2 - mix]:
            one = []                                    # (from three moments: the song's own drum may just lie there)
            for at in (700, 760, 823):
              p, r = R.begun(0, mix, at), R.begun(0, mix, at); L = sum(x[1] for x in T.AGAIN[n]) if n in T.AGAIN else sum(x[1] for x in (T.SOUNDS.get(n[:-1]) or [None] * 3)[int(n[-1]) - 1][2]) if n[:-1] in T.SOUNDS else sum(x[1] for x in T.TAPPED[int(n[-1]) - 1])
              p.shot(n, d); back = None
              for k in range(L + 40):
                p.step(); r.step()
                if [p.mem[a] == r.mem[a] for a in (0xd407, 0xd408, 0xd40b, 0xd40c, 0xd40d)] == [True] * 5 and k > L // 2:   # (the pulse width goes on from where it was, as after the laser)
                    back = back or k
                elif k > L: back = None
              one.append((back or 99) - L)
            late.append((min(one), n, d))
    print('     ', sorted(late)[-6:]); say(max(late)[0] <= 3, f'{("CLASSIC", "PREMIX")[mix]}: the arpeggio has its voice back {max(late)} calls after a sound at the latest')
# --- by ear of the emulated chip
F = {n: M.features(n) for n in ['now'] + shots}; now = F['now']['loud']
say(all(-10.5 < F[n]['loud'] - now < 1.5 for n in shots), 'loudness, dB against the laser of now: ' + ', '.join(f'{n} {F[n]["loud"] - now:+.0f}' for n in shots))
hi = signal.butter(4, 9000, 'high', fs=R.SR, output='sos')
def edge(n):                                       # what is above 9 kHz, in the first and last moments, against the loudest moment of the laser: a click is that and nothing else
    x, _ = M.alone(n); y = np.abs(signal.sosfilt(hi, x)); e = int(F[n]['ms'] / 1000 * R.SR); return y[:int(.004 * R.SR)].max() / F['now']['peak'], y[e:e + int(.05 * R.SR)].max() / F['now']['peak']
E = {n: edge(n) for n in ['now'] + shots}; say(all(a < max(.25, E['now'][0] * 1.5) and b < max(.12, E['now'][1] * 1.5) for a, b in E.values()), f'no clicks: beginning {max(v[0] for v in E.values()):.2f}, end {max(v[1] for v in E.values()):.2f} of a laser\'s peak (laser of now {E["now"][0]:.2f}, {E["now"][1]:.2f})')
near = []; far = lambda a, b: np.abs(a['cells'] - b['cells']).mean() + 6 * abs(np.log2(a['ms'] / b['ms']))
for i, a in enumerate(shots):
    for b in shots[i + 1:]: near.append((far(F[a], F[b]), a, b))
# (the measure knows nothing of rhythm: cone3 is three bursts, cone1 is one)
near.sort(); own = [x for x in near if x[1][:-1] == x[2][:-1]]; say(near[0][0] > 3.4 and own[0][0] > 3.5, 'most alike: ' + ', '.join(f'{a}/{b} {d:.1f}' for d, a, b in near[:6]) + '; versions of one weapon: ' + ', '.join(f'{a}/{b} {d:.1f}' for d, a, b in own[:4]))
music = {}; res = []
for tune in (0, 2):
    for mix in (0, 1):
        ref, _ = R.audio(150, {}, tune, mix, 1900); base = M.weigh(ref)
        for n in ['now'] + shots:
            x, _ = R.audio(150, {k: [(n, 0)] for k in range(20, 130, max(pace(n), 1))}, tune, mix, 1900); m = min(len(x), len(ref)); d = M.weigh(x)[:m] - base[:m]; res.append((n, tune, mix, 10 * np.log10((d ** 2).mean() / (base ** 2).mean()), np.abs(x).max(), np.abs(ref).max()))
get = lambda n, mix: np.mean([r[3] for r in res if r[0] == n and r[2] == mix])
say(all(r[4] < .95 for r in res), f'no clipping: peak at most {max(r[4] for r in res):.2f} (music alone {max(r[5] for r in res):.2f}, full scale 1)')
print('      held fire over the music, dB against the music, CLASSIC / PREMIX: ' + ', '.join(f'{n} {get(n, 0):+.0f}/{get(n, 1):+.0f}' for n in ['now'] + shots))
# --- what it would cost in the game
import masking as K
size = lambda *d: {l.split(':')[0].strip(): int(l.split(':')[1]) for l in subprocess.run(f'ca65 -g {" ".join("-D " + x for x in d)} -I src -I build -o build/sounds/size.o src/music/player.s && od65 --dump-segsize build/sounds/size.o', shell=True, capture_output=True, text=True, cwd=ROOT).stdout.split('\n') if ':' in l and l.split(':')[1].strip()}
a, b = size(), size('WEAPON_SOUNDS', *GAME); engine = b.get('WEAPONSOUND', 0); hooks = b['MUSIC'] - a['MUSIC']; v = b['MUSICVAR'] - a['MUSICVAR']
print(f'      bytes: engine {engine}, hooks in the player {hooks}, variables {v}')
print('      each sound: ' + ', '.join(f'{n} {len(x)}' for n, x in every.items()))
for text, o in (('without all that', ()), ('ducking', ('WS_DUCK=1',)), ('tuned', ('WS_TUNED=1',)), ('on the beat', ('WS_GRID=1',)), ('nearly all instead of 3/4', ('WS_FIRST=1',))): c = size('WEAPON_SOUNDS', *o); print(f'      {text}: {c["MUSIC"] - a["MUSIC"] + c["WEAPONSOUND"]} bytes')
import json; V = json.load(open('tools/sounds/valasztas.json'))['versions']; CHOSEN = [v if isinstance(v, str) else f'{w}{v}' for w, v in V.items() if v] + [f'{n}{V["charge"]}' for n in ('charging', 'tapped') if V['charge']]
BEST = sys.argv[1].split(',') if len(sys.argv) > 1 else CHOSEN   # (a weapon with version 0 keeps the laser)
t = sum(len(every[n]) for n in BEST); print(f'      in the game with {", ".join(BEST)}: table {t} + {len(BEST)} for its places, engine {engine}, hooks {hooks}, variables {v}, about 40 in the weapons: {t + len(BEST) + engine + hooks + v + 40} bytes; and all versions of the table together {sum(map(len, every.values()))}')
K.MOMENTS = (0, 37); some = [n for n in BEST if not n.startswith('charging')]                    # (the chosen ones; all of them: tools/sounds/masking.py)
R.build('WS_LIVE'); two = ('level 1', 'level 3'); ref = K.result('now', {**K.PRESETS['now'], 'share': 4}, two).mean(0)[0]; H = {n: K.result(n, K.PRESETS['climbs'], two)[:, 0] / ref for n in some}; weak = min(H, key=lambda n: H[n].mean()); low = min(H, key=lambda n: H[n].min())
say(H[weak].mean() > .7 and H[low].min() > .4, f'heard through the music (1 = the laser of now in CLASSIC): on average {np.mean([h.mean() for h in H.values()]):.2f}, the weakest sound {weak} {H[weak].mean():.2f}, the worst moment {low} {H[low].min():.2f}')
sys.exit(bool(bad))
