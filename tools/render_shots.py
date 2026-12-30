# Two .sid files (one per laser sound, three songs each: see shotdemo.s) and MP3s of them, into the
# folder given as argument, and how different they are to the ear: distances between the spectrograms.
import subprocess, sys, os, itertools, numpy as np, soundfile as sf
from scipy import signal
OUT = sys.argv[1] if len(sys.argv) > 1 else 'out'; NAMES = ('classic', 'premix', 'music'); SECONDS = 20; SR = 44100
SRC, OBJ, WORK = 'src', 'build', 'build/shots'
if len(sys.argv) > 2: OBJ = sys.argv[2]; SRC = sys.argv[3]  # another version of the player
WORK = OBJ + '/shots'; os.makedirs(WORK, exist_ok=True)
run = lambda *a: subprocess.run([str(x) for x in a], check=True, capture_output=True)
def render(n, mute=()):
    sid = f'{OUT}/loves-{n + 1}-{NAMES[n]}.sid' if n < 2 else f'{WORK}/music.sid'
    run('ca65', '-I', SRC, '-I', OBJ, '-D', f'MODE={n}', '-o', f'{WORK}/demo.o', 'tools/shotdemo.s')
    run('ld65', '-C', 'cfg/player.cfg', '-o', sid, *(f'{OBJ}/{m}.o' for m in ('player', 'instruments', 'data')), f'{WORK}/demo.o')
    parts = []
    for song in (1, 2, 3):
        run('sidplayfp', '-q', '--delay=0', f'-os{song}', f'-t{SECONDS + 1}', '-mof', '-vpf', f'-f{SR}', *mute, f'-w{WORK}/x.wav', sid)
        x = sf.read(f'{WORK}/x.wav')[0]; x = x if x.ndim == 1 else x.mean(1)
        x = x[2 * SR:(2 + SECONDS) * SR]; t = np.arange(len(x)) / SR  # sidplayfp starts with two seconds of silence
        parts.append(x * np.minimum(1, t / .01) * np.minimum(1, (SECONDS - t) / .5))
    return parts
A = [render(n) for n in range(3)]
for n in range(2):
    base = f'{OUT}/loves-{n + 1}-{NAMES[n]}'; gap = np.zeros(SR // 2)
    sf.write(f'{WORK}/x.wav', np.concatenate([A[n][0], gap, A[n][1], gap, A[n][2]]), SR); run('ffmpeg', '-y', '-i', f'{WORK}/x.wav', '-b:a', '192k', f'{base}.mp3'); print(base + '.sid', base + '.mp3')
def bands(x):  # loudness in dB of 40 bands, every 10 ms; what is 45 dB below the loudest is not heard
    f, _, s = signal.stft(x, SR, nperseg=2048, noverlap=2048 - 441); e = np.geomspace(100, 10000, 41)
    b = np.array([10 * np.log10((np.abs(s[(f >= a) & (f < max(b, a + 22))]) ** 2).sum(0) + 1e-12) for a, b in zip(e, e[1:])])
    return np.maximum(b, -75)
rise = lambda b: np.maximum(0, np.diff(b, axis=1)).mean(0)
for what, A in (('THE WHOLE MIX', A), ('VOICE 2 ALONE', [render(n, ('-u1', '-u3')) for n in range(3)])):
    print(what)
    B = [[bands(x) for x in p] for p in A]
    print('distance between the modes, songs 1 2 3: dB per band while shots sound (the quiet bars) / onsets that differ')
    busy = [np.max([np.abs(B[n][s] - B[2][s]).mean(0) for n in range(2)], 0) > 1 for s in range(3)]
    for a, b in ((0, 1), (0, 2), (1, 2)):
        out = []
        for s in range(3):
            d = np.abs(B[a][s] - B[b][s]).mean(0); p, q = rise(B[a][s])[busy[s][1:]], rise(B[b][s])[busy[s][1:]]
            out.append(f'{d[busy[s]].mean():.1f} ({d[10:120].mean():.1f}) / {np.abs(p - q).sum() / (p + q).sum():.0%}')
        print(f'{NAMES[a]:8}{NAMES[b]:8}', '   '.join(out))
    # The character of a mode, wherever its shots fall: what it adds to the music on average (per band), and its rhythm.
    def character(n, s):
        d = (B[n][s] - B[2][s])[:, busy[s]]; m = np.abs(np.fft.rfft(rise(B[n][s])[busy[s][1:]][:512] - rise(B[2][s])[busy[s][1:]][:512])); return d.mean(1), m / np.linalg.norm(m)
    print('character: average spectrum of the shots, dB per band / rhythm, 0-100 %')
    for a, b in ((0, 1),):
        c = [(character(a, s), character(b, s)) for s in range(3)]; print(f'{NAMES[a]:8}{NAMES[b]:8}', '   '.join(f'{np.abs(p[0] - q[0]).mean():.1f} / {1 - p[1] @ q[1]:.0%}' for p, q in c))
    print('how far shots stand out: mean of the 5 strongest bands, dB above the music alone')
    for n in range(2): print(f'{NAMES[n]:8}', '   '.join(f'{np.sort(np.maximum(0, B[n][s] - B[2][s])[:, busy[s]], 0)[-5:].mean():.1f}' for s in range(3)))
