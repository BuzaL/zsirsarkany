"""Can a shot be heard through the music? Splits what the chip plays into the shot and everything else (two emulated chips get the same writes, in each the
other's waveform is switched off) and compares them as the ear does: in 24 critical bands, with the masking of neighbouring bands, every 10 ms.
result = how much loudness the shot adds to the music (Moore's partial loudness, simplified), 1 = the laser of now in CLASSIC, which the player hears well.
python3 tools/sounds/masking.py [sound ...]"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, render as R, table as T
SR = R.SR; N = 1024; HOP = 441
bark = lambda f: 13 * np.arctan(.00076 * f) + 3.5 * np.arctan((f / 7500) ** 2); FR = np.fft.rfftfreq(N, 1 / SR); B = np.clip(bark(FR).astype(int), 0, 23)
quiet = 3.64 * (np.maximum(FR, 40) / 1000) ** -.8 - 6.5 * np.exp(-.6 * (FR / 1000 - 3.3) ** 2) + 1e-3 * (FR / 1000) ** 4   # threshold in silence, dB
gain = 10 ** (-np.clip(quiet, -8, 60) / 10); d = np.arange(24)[:, None] - np.arange(24)[None, :]; SPREAD = 10 ** (np.where(d >= 0, -10 * d, 27 * d) / 10)     # a loud band covers higher ones more than lower ones
def bands(x):
    n = (len(x) - N) // HOP; f = np.stack([x[i * HOP:i * HOP + N] for i in range(n)]) * np.hanning(N); P = np.abs(np.fft.rfft(f, axis=1)) ** 2 * gain * 1e4; E = np.zeros((n, 24)); np.add.at(E.T, B, P.T); return E @ SPREAD.T
PRESETS = {'now': dict(share=2, music=15, chords=15, shot=5, duck=0, tuned=0, grid=0), 'louder': dict(share=2, music=12, chords=15, shot=15, duck=0, tuned=0, grid=0), 'climbs': dict(share=2, music=12, chords=13, shot=15, duck=1, tuned=1, grid=1)}
def settings(p, share, music, chords, shot, duck, tuned, grid, own=0):
    R.patch(p, share, music, chords); up = shot - 11 + own; p.poke('ws_up', max(0, up) * 16); p.poke('ws_down', max(0, -up) * 16); p.poke('ws_first', int(share == 3)); p.poke('ws_duck', duck); p.poke('ws_tuned', tuned); p.poke('ws_grid', grid)
    p.poke('ws_old', (15 + min(0, shot - 11)) * 16); p.poke('shot_mode', int(share < 4))
def split(name, tune, at, s, dragon=0, calls=45, scale=0):
    p = R.begun(tune, 1, at, scale); settings(p, **s); a, b = R.Chip(), R.Chip(); first = [(r, p.mem[0xd400 + r]) for r in range(25)]
    for c in (a, b): c.step(first)
    for _ in range(12): w = p.step(); a.step(w); b.step([(r, v & 15 if r in (4, 11, 18) else v) for r, v in w])
    p.shot(name, dragon); A, S = [], []
    for k in range(calls):
        w = p.step(); hi, lo = p.mem[0xd408], p.mem[0xd407]; bass = name == 'boom' and (p.var('fx_pos') or p.var('fx_pos', 1))
        ours = p.var('ws_left') and p.var('ws_wave') and lo == p.var('ws_pl') and hi in (p.var('ws_ph'), min(255, p.var('ws_ph') + p.var('ws_alt'))) or p.var('prog', 1) >= 7 and lo == 0 and p.mem[0xd40a] == 8
        A.append(a.step([(r, v & 15 if (r == 11 and ours) or (r == 18 and bass) else v) for r, v in w])); S.append(b.step([(r, v & 15 if r == 4 or (r == 18 and not bass) or (r == 11 and not ours) else v) for r, v in w]))
    return np.concatenate(A), np.concatenate(S)
def heard(name, tune, at, s, **k):                                              # -> loudness it adds in its best 100 ms; that of the shot alone; share of its strongest bands above the music
    a, x = split(name, tune, at, s, **k); M, X = bands(a), bands(x); n = min(len(M), len(X)); M, X = M[:n], X[:n]; e0 = 1e-1
    part = ((M + X + e0) ** .23 - (M + e0) ** .23).sum(1); w = np.ones(10) / 10; i = int(np.convolve(part, w, 'valid').argmax()); return part[i:i + 10].mean(), ((X + e0) ** .23 - e0 ** .23).sum(1)[i:i + 10].mean(), 10 * np.log10((X[i:i + 10].mean(0) / (M[i:i + 10].mean(0) + e0)).max())
TUNES = {'menu': (6, 700, 0), 'level 1': (0, 1900, 0), 'lead-in': (1, 900, 0), 'level 3': (2, 2600, 60), 'vortex': (4, 1500, 0)}; MOMENTS = (0, 37, 90)
def result(name, s, tunes=TUNES, dragon=0):
    v = [heard(name, t, at + m, s, dragon=dragon, scale=c) for t, at, c in (TUNES[k] for k in tunes) for m in MOMENTS]; return np.array(v)
def parts():                                                                     # what each setting is worth: "climbs" without it, and other shares
    ref = result('now', {**PRESETS['now'], 'share': 4}).mean(0)[0]; base = PRESETS['climbs']; names = [f'{w}{1 + i % 3}' for i, w in enumerate(T.WEAPONS)]
    for text, change in [('climbs', {}), ('music 15', dict(music=15)), ('music 9', dict(music=9)), ('chords 15', dict(chords=15)), ('shot 11', dict(shot=11)), ('shot 5', dict(shot=5)), ('share 1/4', dict(share=0)), ('share 2/4', dict(share=1)), ('nearly all', dict(share=3)), ('CLASSIC', dict(share=4)), ('no ducking', dict(duck=0)), ('not tuned', dict(tuned=0)), ('at once', dict(grid=0))]:
        print(f'{text:12} {np.mean([result(n, {**base, **change}, ("level 1", "level 3")).mean(0)[0] for n in names]) / ref:.2f}', flush=True)
if __name__ == '__main__' and 'parts' in sys.argv: R.build('WS_LIVE'); parts()
elif __name__ == '__main__':
    R.build('WS_LIVE'); names = sys.argv[1:] or [n for n in T.every() if not n.startswith('charging')]; ref = result('now', {**PRESETS['now'], 'share': 4}).mean(0)[0]
    print('1.00 = the laser of now in CLASSIC. mean over five tunes / worst moment, dB = how far its best band stands above the music'); print('           ' + ''.join(f'{k:>22}' for k in PRESETS))
    for n in ['now', 'boom'] + names: r = {k: result(n, s) for k, s in PRESETS.items()}; print(f'{n:10} ' + ''.join(f'{v[:, 0].mean() / ref:9.2f} /{v[:, 0].min() / ref:5.2f} {v[:, 2].mean():+4.0f}' for v in r.values()), flush=True)
