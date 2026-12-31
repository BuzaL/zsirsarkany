"""What does each control of the mixer really change? Measured in the sound that the page plays (build/sounds.prg in the emulator core with the switches for each part,
build/parts.so), not in the tables: every control at its lowest, middle and highest value, the others as in the preset CLIMBS IN.
Every setting begins at the same moment of the same song (the process is copied), and is measured for four seconds.
dB in the bands in which the part stands out most: level at the value, compared with that at the highest value: | first in the whole mix (mean over the moments), then with
the other parts switched off (whole power; -60 = nothing left).   python3 tools/sounds/reach.py [tune ...]"""
import os, pickle, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE)); os.environ['CORE_SO'] = ROOT + '/build/parts.so'; sys.path[:0] = [ROOT + '/webc64/test', HERE]
import ctypes, numpy as np
from native import Core
from measure import aw
SR = 44100; EDGE = 50 * 2 ** (np.arange(26) / 3); N = 2048; FR = np.fft.rfftfreq(N, 1 / SR); BAND = np.searchsorted(EDGE, FR)
AT = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(ROOT + '/build/sounds.lbl') if l.startswith('al ')}
TUNES = ['menu', 'level 1', 'level 3', 'vortex']; PARTS = ['melody', 'chords', 'bass', 'shot']; NEW = 'part_now_2' in AT
CLIMBS = dict(music=12, chords=9, shot=15, share=2, duck=1, tuned=1, grid=1); KEYS = list(CLIMBS); MOST = [15, 15, 15, 4, 1, 1, 1]
def spectrum(x):                                                                 # level of each third of an octave, moment by moment, as the ear weighs it
    P = np.abs(np.fft.rfft(np.stack([x[i:i + N] for i in range(0, len(x) - N, N // 2)]) * np.hanning(N), axis=1)) ** 2 * aw(FR) ** 2; return np.stack([np.bincount(BAND, p, 27) for p in P])
class Demo(Core):
    def b(self, n, i=0): return int(self.ram[AT[n] + i])
    def poke(self, n, v, i=0): self.ram[AT[n] + i] = v
    def order(self, k, v=0): self.poke('remote_value', v); self.poke('remote', k + 1); self.run_frames(2)
    def hear(self, *parts):
        for i in range(4): self.L.part_heard(i, ctypes.c_float(1. if i in parts else 0.))
def machine(tune, line=0, version=1):                                            # stands in the first bar of the field (menu: bar 4)
    g = Demo(ROOT + '/build/sounds.prg'); g.L.audio_rate(SR)
    while g.ram[0xffff] != AT['irq'] >> 8 or g.ram[0xfffe] != AT['irq'] & 255: g.run_frames(1); assert g.frame < 600
    g.run_frames(5); g.poke('line', line); g.poke('version', version, line); g.poke('song', (tune - 1) & 3); g.order(5)
    n = 0
    while not (g.b('music_section') in (1, 9, 10) and g.b('music_tick') == 0 and n > 300): g.run_frames(1); n += 1; assert n < 3000
    g.audio(); return g
def measure(g, s, fire, heard=(0, 1, 2, 3), calls=200, f=None):                                   # in a copy of the process: nothing is changed here
    r, w = os.pipe(); pid = os.fork()
    if not pid:
        try:
            for i, k in enumerate(KEYS): g.poke('mixer', s[k], i)
            g.order(15, 3 << 5 | s['share']); g.hear(*heard); out = []
            for n in range(calls + 25):
                g.poke('touch', fire); g.poke('heat', 0); g.poke('hot', 0); g.run_frames(1); x = g.audio()
                if n >= 25: out.append(x)
            x = np.concatenate(out); os.write(w, pickle.dumps(f(x) if f else spectrum(x)))
        finally: os._exit(0)
    os.close(w); d = b''
    while (c := os.read(r, 1 << 20)): d += c
    os.close(r); os.waitpid(pid, 0); return pickle.loads(d)
def dB(a, b): return max(-60, 10 * np.log10((a + 1e-9) / (b + 1e-9)))
def compare(mix, alone, rest, floor=0):                                          # lists of spectra, the last ones at the highest value; -> in the mix, alone
    k = (alone[-1].mean(0) / (rest.mean(0) + rest.mean() * 1e-2)).argsort()[-3:]; level = lambda m: 10 * np.log10(m[:, k].sum(1) + 1e-6).mean()
    return [level(m) - level(mix[-1]) for m in mix[:-1]], [dB(max(0, a.sum() - floor), alone[-1].sum() - floor) for a in alone[:-1]]
def control(g, key, base, fire, part):                                           # -> dB at lowest, middle value against the highest: in the mix, alone
    top = MOST[KEYS.index(key)]; values = [0, top // 2, top] if top > 1 else [0, 1]; own = PARTS.index(part); s = [{**base, key: v} for v in values]
    alone = [measure(g, x, fire, (own,)) for x in s]; rest = measure(g, s[-1], fire, tuple(i for i in range(4) if i != own)); mix = [measure(g, x, fire) for x in s]; floor = min(measure(g, x, fire, ()).sum() for x in s)
    return None if alone[-1].sum() < 2 * floor else compare(mix, alone, rest, floor)
if __name__ == '__main__':
    print(f'{"":30}' + ''.join(f'{t:^30}' for t in TUNES))
    machines = [machine(t) for t in (range(4) if len(sys.argv) < 2 else map(int, sys.argv[1:]))]
    for key, part in (('music', 'melody'), ('music', 'bass'), ('chords', 'chords'), ('shot', 'shot'), ('share', 'shot'), ('share', 'chords')):
        for fire in ((0, 1) if part != 'shot' else (1,)):
            for music in ((None,) if key == "music" else (0, 8, 15)):
                line = f'{key:6} {part:6} {"fire" if fire else "    "} {"" if music is None else "music " + str(music):8}  '
                for g in machines:
                    r = control(g, key, {**CLIMBS, **({} if music is None else {'music': music})}, fire, part)
                    line += f'{"-":^30}' if r is None else f'{" ".join("%+.0f" % v for v in r[0]):>12} | {" ".join("%+.0f" % v for v in r[1]):<14} '
                print(line, flush=True)
