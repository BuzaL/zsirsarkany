# Measures the explosions: python3 tools/verify_booms.py [sound|music|rules ...]
#   sound  each one alone, in silence: length, pitch of the noise, loudness, and how different they are
#   music  on top of the field, from the dodging on, voice 3 and (for comparison) voice 1: how far they stand out, how much music is left
#   rules  thousands of random fights on a 6502 simulator: nothing cuts a big one, nothing hangs, the music comes back in place
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import variants as V
from verify_tunes import Player, labels, RATE
from scipy import signal
SR = V.SR; what = sys.argv[1:] or ['sound', 'music', 'rules']; KINDS = ('small', 'medium', 'big'); problems = []
EDGES = np.geomspace(60, 12000, 25)
def spectrum(x):
    f, p = signal.welch(x, SR, nperseg=min(len(x), 2048)); return f, p
def bands(x): f, p = spectrum(x); return np.array([p[(f >= a) & (f < max(b, a + 22))].sum() for a, b in zip(EDGES, EDGES[1:])])
def aw(f): f = np.maximum(f, 10.); return (12194**2 * f**4 / ((f**2 + 20.6**2) * np.sqrt((f**2 + 107.7**2) * (f**2 + 737.9**2)) * (f**2 + 12194**2)))**2 * 1.585
def loud(x): f, p = spectrum(x); return 10 * np.log10((p * aw(f)).sum() + 1e-12)  # as the ear weighs it
if 'sound' in what:
    print('ALONE            length ms   middle Hz   low<250 / mid / high>3k %   loudness (A)   energy over all')
    for e in (1, 2, 3):
        b = V.version(4, 0x1000, 0xcf00, {'EXPLOSIONS': e}, f'solo-{e}'); V.sid(f'{V.W}/solo.sid', [b, b, b], 'x'); x = V.clean(V.wav(f'{V.W}/solo.sid', 1, 7)); S = {}; t0 = 39.6 / RATE  # events at calls 40, 140, 240 (small, medium, big) and 340, 440 (lasers)
        for k, n in enumerate((*KINDS, 'laser 1', 'laser 2')):
            s = x[int((t0 - .005 + k / RATE * 100) * SR):int((t0 + .97 / RATE * 100 + k / RATE * 100) * SR)]; m = np.sqrt(np.convolve(s**2, np.ones(441) / 441, 'same')); on = np.nonzero(m > m.max() / 10)[0]; s = s[:on[-1] + 1]
            f, p = spectrum(s); c = np.cumsum(p) / p.sum(); S[n] = s; q = lambda a, b: 100 * p[(f >= a) & (f < b)].sum() / p.sum()
            print(f'  set {e} {n:8} {len(s) / SR * 1000:6.0f}      {np.sum(f * p) / p.sum():6.0f}       {q(0, 250):3.0f} / {q(250, 3000):3.0f} / {q(3000, 22050):3.0f}            {loud(s):6.1f}         {10 * np.log10((s**2).sum() / SR * 1000):5.1f}')
        def far(a, b):  # mean difference of the shape of the spectrum over time (five steps), dB per band, and of the length
            A, B = ([10 * np.log10(bands(p) / (bands(p).sum()) + 1e-3) for p in np.array_split(S[k], 5)] for k in (a, b)); return np.abs(np.array(A) - np.array(B)).mean(), max(len(S[a]), len(S[b])) / min(len(S[a]), len(S[b]))
        out = [(a, b, *far(a, b)) for i, a in enumerate(S) for b in list(S)[i + 1:] if not (a.startswith('laser') and b.startswith('laser'))]
        print('    apart (dB per band, times as long):', ', '.join(f'{a}/{b} {d:.0f} dB x{r:.1f}' for a, b, d, r in out))
        weak = [(a, b) for a, b, d, r in out if d < 4 and r < 1.8]
        if weak: problems.append((e, weak)); print('    TOO ALIKE:', weak)
def frames(x):  # power of 20 bands every 10 ms; what is 50 dB below full level is not heard
    f, _, z = signal.stft(x, SR, nperseg=1024, noverlap=1024 - 441); e = np.geomspace(90, 12000, 21); P = np.abs(z)**2 * aw(f)[:, None]
    return np.array([P[(f >= a) & (f < max(b, a + 44))].sum(0) + 10**-7.5 for a, b in zip(e, e[1:])])
if 'music' in what:
    voices = [2, 0] if 'voice1' in what else [2]
    print("\nIN THE FIELD, average of 15 places, the same bars with and without the sound. Bands (of 20) that it lifts by 3 dB or more, in steps of 40 ms from its start;")
    print('strongest lift of a band; louder (A) in the first 100 ms; bands that lose 3 dB or more meanwhile; [control: the same, 0.9 s after the start, when nothing sounds]')
    V.script_backup = V.script
    for voice in voices:
        for e in (1, 2, 3):
            res = {}; times = range(100, 2050, 131); kinds = {None: 0, 'small': 4, 'medium': 8, 'big': 16, **({'laser 1': 1, 'laser 2': 2} if e == 1 and voice == 2 else {})}
            for n, bit in kinds.items():
                V.script = lambda: f'FIRST = {V.FIRST}\n' + V.table('half0', [(t, bit) for t in times]) + V.table('half1', [(50, 0)])
                b = V.version(3, 0x1000, 0xcf00, {'EXPLOSIONS': e}, 'm', [f'FX_VOICE={voice}']); V.sid(f'{V.W}/m.sid', [b, b, b], 'x'); res[n] = V.clean(V.wav(f'{V.W}/m.sid', 1, 21))
            cut = lambda n: sum(frames(res[n])[:, int(round(t / RATE * 100)):][:, :128] for t in times)
            ref = cut(None); step = lambda P, k, w=4: P[:, k:k + w].sum(1)
            for n in list(kinds)[1:]:
                P = cut(n); d = lambda k: 10 * np.log10(step(P, k) / step(ref, k)); long = {'small': 8, 'medium': 20, 'big': 64}.get(n, 14)
                lift = [int((d(k) >= 3).sum()) for k in range(0, long, 4)]; loss = np.mean([(d(k) <= -3).sum() for k in range(0, long, 4)]); calm = [int((np.abs(d(k)) >= 3).sum()) for k in range(95, 123, 4)]
                tot = 10 * np.log10(P[:, 1:11].sum() / ref[:, 1:11].sum())
                print(f'  voice {voice + 1} set {e} {n:8} lifts {str(lift):54} best {max(d(k).max() for k in range(0, long, 4)):+5.1f} dB, all {tot:+4.1f} dB; loses {loss:3.1f} [{np.mean(calm):.1f}]')
    V.script = V.script_backup
if 'rules' in what:
    print('\nRULES')
    for e in (1, 2, 3):
        b = V.version(3, 0x1000, 0xcf00, {'EXPLOSIONS': e}, f'r{e}'); V.sid(f'{V.W}/r.sid', [b, b, b], 'x'); lab = labels(f'r{e}'); P = lambda: Player(f'{V.W}/r.sid', 0, lab)
        ref = P(); q = P(); base, N = 0x1000, 2160 * 2
        def step(p, shots=(), booms=0):
            c = 0
            for s in shots: p.call(base + 9, s)
            if booms: c += p.call(base + 15, booms)
            return p.call(base + 3) + c
        def big_length(events):  # calls from a big one's start to its end, with other things happening
            p = P(); [step(p) for _ in range(100)]; step(p, booms=4); n = 1
            while p.var('fx_pos', 1): step(p, *events.get(n, ((), 0))); n += 1
            return n
        alone = big_length({}); rng = np.random.default_rng(e); lens = {big_length({int(k): ((int(rng.integers(0, 2)),) if rng.random() < .5 else (), int(rng.integers(0, 4))) for k in rng.integers(1, alone, 12)}) for _ in range(40)}
        ok = lens == {alone}; print('ok   ' if ok else 'WRONG', f'set {e}: a big one always lasts {alone} calls, whatever small, medium or laser comes: {sorted(lens)}'); problems += [] if ok else [e]
        p = P(); step(p, booms=2); n = 1
        while p.var('fx_pos'): step(p, booms=1 if n % 5 == 0 else 0); n += 1
        q1 = P(); step(q1, booms=2); m = 1
        while q1.var('fx_pos'): step(q1); m += 1
        ok = n >= m and n < m + 12; print('ok   ' if ok else 'WRONG', f'set {e}: small ones do not cut a medium one ({m} calls, with small ones pelting it {n} until the last small one is over)'); problems += [] if ok else [e]
        [(z.call(base, 24), z.poke('music_again', 9)) for z in (ref, q)]; top = 0; hurt = []; quiet = 0; late = []
        for k in range(N):
            busy = k % 700 < 520; boom = int(rng.choice([1, 2, 4, 5, 6, 3, 7], p=[.4, .25, .15, .05, .05, .05, .05])) if busy and rng.random() < .04 else 0; shots = [w for w in (0, 1) if busy and (k + 13 * w) % 26 == 0]
            step(ref); top = max(top, step(q, shots, boom)); quiet = k if boom or shots or q.var('fx_pos') or q.var('fx_pos', 1) or q.var('prog', 1) > 4 else quiet
            for v in range(3):
                a, b = (tuple(z.mem[0xd400 + 7 * v:0xd407 + 7 * v]) for z in (ref, q)); alike = a[:2] == b[:2] and a[4] == b[4] and a[5:] == b[5:]
                if not alike and (v == 0 or k - quiet > 40): hurt.append((k, v + 1))
            if ref.var('music_tick') != q.var('music_tick'): late.append(k)
        ok = not hurt and not late and top <= 2400; print('ok   ' if ok else 'WRONG', f'set {e}: {N} calls of fighting: melody untouched, voices back in place, tempo untouched {hurt[:4]}; at most {top} cycles (music_play + music_boom)'); problems += [] if ok else [e]
print('ALL OK' if not problems else f'PROBLEMS {problems}')
