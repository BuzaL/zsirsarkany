# Checks the listening files of tools/variants.py, version by version, call by call on a 6502 simulator and by ear of the
# emulated 6581: every note against the score, tempo, the seam where the tune begins again, hanging notes, CPU time.
#   python3 tools/verify_tunes.py [win|menu|lead ...]
import sys, os, json, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import variants as V
from py65.devices.mpu6502 import MPU
RATE = 985248 / (63 * 156); bad = []
class Player:  # (the RAM is full of rubbish at the start, as in a real machine)
    def __init__(self, path, song, lab):
        d = open(path, 'rb').read(); self.m = MPU(); self.mem = self.m.memory = [(k * 37 + 11) & 255 for k in range(65536)]; self.mem[0x0fc0:0x0fc0 + len(d) - 0x7e] = list(d[0x7e:])
        self.init, self.go, self.lab = d[10] * 256 + d[11], d[12] * 256 + d[13], lab; self.mem[0xd400:0xd419] = [0] * 25; self.call(self.init, song)
    def call(self, at, a=0):
        m = self.m; m.pc = at; m.a = a; m.sp = 0xfd; self.mem[0x1fe:0x200] = [0xfe, 0xff]; c = m.processorCycles
        while m.pc != 0xffff: m.step()
        return m.processorCycles - c
    def play(self): return self.call(self.go)
    def var(self, n, i=0): return self.mem[self.lab[n] + i]
def labels(name): return {l.split()[2][1:]: int(l.split()[1], 16) for l in open(f'{V.W}/{name}.lbl')}
JS = """const S=require('./tools/song.js'),p=S.PARTS.find(p=>p.id===process.argv[1]),i=e=>e.bar>=p.from&&e.bar<p.end;
const f=v=>S.songEvents(v).filter(e=>e.midi.length&&i(e)).map(e=>[e.start-p.from*4,e.end-p.from*4,e.midi[0]]);
console.log(JSON.stringify({bars:p.end-p.from,loop:p.loop-p.from,v:[f(0),S.arps().filter(e=>e.midi!==null&&i(e)).map(e=>[e.start-p.from*4,e.end-p.from*4,e.midi]),f(1)],t:S.GRID.slice(p.from*4,p.end*4+1)}))"""
if __name__ == '__main__':
    for g in [a for a in sys.argv[1:] if a in V.GROUPS] or ['win', 'menu', 'lead']:
        file, const, *_ = V.GROUPS[g]; path = f'out/{file}.sid'
        for i in (1, 2, 3):
            song = json.loads(V.run('node', '-e', JS, {'win': 'win', 'menu': 'menu', 'lead': 'slow'}[g], env={**V.chosen, const: i}).stdout)
            t0 = song['t'][0]; at = lambda b: song['t'][int(b)] - t0 + (b % 1) * (song['t'][min(int(b) + 1, len(song['t']) - 1)] - song['t'][int(b)])
            total = at(song['bars'] * 4); round_ = total - at(song['loop'] * 4); p = Player(path, i - 1, labels(f'{file}-{i}')); R = []; C = []; tick = []
            for _ in range(int((total + 2 * round_) * RATE) + 5):
                C.append(p.play()); R.append([(p.mem[0xd400 + 7 * v] + 256 * p.mem[0xd401 + 7 * v], p.mem[0xd404 + 7 * v], p.var('prog', v)) for v in range(3)] + [p.mem[0xd417], p.mem[0xd416]]); tick.append((p.var('music_bar'), p.var('music_tick')))
            wrong = []; checked = 0; silent = []; hidden = 0
            for v, notes in enumerate(song['v']):
                for s, e, n in notes:
                    a, b = int(round(at(s) * RATE)) + 1, int(at(e) * RATE) - 1; good = [k for k in range(a, b) if not R[k][v][2]]
                    if not good: hidden += 1; continue
                    if not any(R[k][v][1] & 1 for k in range(a, b)): silent.append((v + 1, s / 4 + 1, n))
                    want = 440 * 2 ** ((n - 69) / 12) * 16777216 / 985248; got = np.mean([R[k][v][0] for k in (good[-17:] if v == 0 and b - a > 40 else good[-1:])]); checked += 1
                    if abs(1200 * np.log2(got / want)) > (45 if v == 0 else 5): wrong.append((v + 1, round(s / 4 + 1, 2), n, round(1200 * np.log2(got / want))))
            jumps = [k for k in range(1, len(tick)) if tick[k][1] == 1 and tick[k][0] != tick[k - 1][0] or k > 1 and tick[k][1] < tick[k - 1][1] and False]; bars = np.diff(jumps); m = round(round_ * RATE)
            first = round(at(song['loop'] * 4) * RATE); seam = round(total * RATE)  # two rounds, call by call: the same registers, up to one call of rounding
            same = np.mean([any(R[k][v][:2] == R[k + m + d][v][:2] or not (R[k][v][1] | R[k + m + d][v][1]) & 1 for d in (-1, 0, 1)) for k in range(seam + 40, seam + m - 40) for v in range(3) if k + m + 1 < len(R)])
            runs = 0
            for v in range(3):
                n = 0
                for r in R: n = n + 1 if r[v][1] & 1 else 0; runs = max(runs, n)
            x = V.clean(V.wav(path, i, total + round_ + 1)); sr = V.SR; env = np.sqrt(np.convolve(x ** 2, np.ones(sr // 20) / (sr // 20), 'same')); s = int((seam / RATE) * sr); near = env[s - sr // 2:s + sr // 2]
            hf = np.abs(np.diff(x, 2)); click = hf[s - sr // 20:s + sr // 20].max() / np.percentile(hf[sr:-sr], 99.99)
            ok = not wrong and not silent and max(C) <= 2200 and same > .97; bad += [] if ok else [(g, i)]
            print(f'{"ok   " if ok else "WRONG"} {file}-{i}: {checked} notes on pitch, wrong {wrong[:5]}, without sound {silent[:5]}, {hidden} under drums; cycles mean {np.mean(C):.0f} max {max(C)}')
            print(f'      bar {bars.min()}-{bars.max()} calls; rounds alike {same:.1%}; longest gate {runs / RATE:.1f} s; at the seam: quietest 50 ms {20 * np.log10(near.min() / np.sqrt(np.mean(x ** 2))):.0f} dB (whole tune: {20 * np.log10(np.percentile(env[sr:-sr], .5) / np.sqrt(np.mean(x ** 2))):.0f}), sharpest edge {click:.2f} of the usual')
    print('ALL OK' if not bad else f'PROBLEMS {bad}')
