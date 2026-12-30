# Checks every song of build/player.sid call by call on a 6502 simulator and by ear of the emulated 6581: every note
# against the score, tempo, the seams where something begins again, hanging notes, silence, CPU time.
#   python3 tools/verify_tunes.py [number of a song ...] [--quick]      --quick: without the emulated 6581
# and the rest of the player's interface: music_continue from every section, the count of rounds.
import sys, os, json, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import variants as V
from py65.devices.mpu6502 import MPU
RATE = 985248 / (63 * 156); bad = []
class Player:  # (the RAM is full of rubbish at the start, as in a real machine)
    def __init__(self, path, song, lab):
        d = open(path, 'rb').read(); self.m = MPU(); self.mem = self.m.memory = [(k * 37 + 11) & 255 for k in range(65536)]; at = d[0x7c] + 256 * d[0x7d]; self.mem[at:at + len(d) - 0x7e] = list(d[0x7e:])
        self.init, self.go, self.lab = d[10] * 256 + d[11], d[12] * 256 + d[13], lab; self.mem[0xd400:0xd419] = [0] * 25; self.mem[lab['shot_mode']] = 0; self.call(self.init, song)
    def call(self, at, a=0):
        m = self.m; m.pc = at; m.a = a; m.sp = 0xfd; self.mem[0x1fe:0x200] = [0xfe, 0xff]; c = m.processorCycles
        while m.pc != 0xffff: m.step()
        return m.processorCycles - c
    def play(self): return self.call(self.go)
    def var(self, n, i=0): return self.mem[self.lab[n] + i]
    def poke(self, n, v): self.mem[self.lab[n]] = v
def labels(name): return {l.split()[2][1:]: int(l.split()[1], 16) for l in open(name if '/' in name else f'{V.W}/{name}.lbl')}
NAMES = ('stage 1', 'stage 2', 'stage 3, 50 %', 'stage 3, 75 %', 'stage 3, 100 %', 'vortex', 'sad', 'win', 'menu')
def check(ok, text):
    global bad
    print(('ok    ' if ok else 'WRONG ') + text); bad += [] if ok else [text]
if __name__ == '__main__':
    SID = 'build/player.sid'; LAB = labels('build/sid.lbl'); args = sys.argv[1:]
    for song in [int(a) for a in args if a.isdigit()] or range(1, 10):
        s = V.score(song, 3 if song > 6 else 1); T = np.array(s['T']); at = lambda b: T[int(b)] + (b % 1) * (T[min(int(b) + 1, len(T) - 1)] - T[int(b)])
        p = Player(SID, song - 1, LAB); R = []; C = []; tick = []; last = s['swallow'] if s['swallow'] >= 0 else len(s['bars'])
        for _ in range(int(T[-1] * RATE) - 2):
            C.append(p.play()); R.append([(p.mem[0xd400 + 7 * v] + 256 * p.mem[0xd401 + 7 * v], p.mem[0xd404 + 7 * v], p.var('prog', v)) for v in range(3)]); tick.append((p.var('music_bar'), p.var('music_tick')))
        begin = [k for k in range(len(tick)) if tick[k][1] == 1 and (k == 0 or tick[k - 1][1] in (0, 31) or tick[k - 1][0] != tick[k][0])]; begin += [begin[-1] + round((T[i * 4] - T[(len(begin) - 1) * 4]) * RATE) for i in range(len(begin), len(s['bars']) + 1)]
        call = lambda b, i: begin[i] + (at(b) - T[i * 4]) * RATE  # when a beat of bar i is heard, counted from the bar line as it really came
        wrong = []; checked = 0; silent = []; hidden = [0, 0, 0]; share = [[], [], []]; joined = 0; pairs = 0
        for v, notes in enumerate(s['v']):
            for a_, e, n, i in notes:
                if i == last: continue  # (there everything falls)
                a, b = int(round(call(a_, i))) + 1, int(call(e, i)) - 1; good = [k for k in range(a, max(a + 1, b)) if k < len(R) and not R[k][v][2]]; share[v].append(len(good) / max(1, b - a))
                if a >= len(R) - 2: continue
                if not good or len(good) < 2 <= (b - a) / 2: hidden[v] += 1; continue  # (one call may already belong to the next note)
                if not any(R[k][v][1] & 1 for k in good): silent.append((v + 1, i, n))
                want = 440 * 2 ** ((n - 69) / 12) * 16777216 / 985248; checked += 1; short = v == 1 and b - a < 4 or v == 0 and b - a <= 40  # (its vibrato has not gone round once, or only the time of two calls)
                got = min((R[k][v][0] for k in ([k for k in range(max(0, a - 2), min(len(R), a + 2)) if not R[k][v][2]] or good if v else good[-9:] + [k for k in (b, b + 1) if k < len(R)])), key=lambda f: abs(f - want)) if short else np.mean([R[k][0][0] for k in good[-17:]]) if v == 0 else R[good[len(good) // 2]][v][0]
                if v and song == 6 and i >= 32: got = want * 2 ** (np.log2(got / want) - round(np.log2(got / want)))  # (chords and basses may lie an octave away there, see FOLD in song2sid.js)
                if abs(1200 * np.log2(got / want)) > (60 if v == 0 else 5): wrong.append((v + 1, i, round(a_ % 4 + 1, 2), n, round(1200 * np.log2(got / want))))
                if v == 0 and b + 4 < len(R) and e - a_ >= .5: pairs += 1; joined += all(R[k][0][1] & 1 for k in range(b - 1, b + 4))
        heard = [b for k, (b, t) in enumerate(tick) if k == 0 or b != tick[k - 1][0]]; late = max(abs(k / RATE - T[i * 4]) for i, k in enumerate(begin)) * 1000
        first = s['bars'][0]; logical = [b - first if (b >= 106 or b < 16) and song < 7 else b for b in s['bars']]; logical = [b for i, b in enumerate(logical) if i == 0 or b != logical[i - 1]]
        heard = heard[:len(logical)]; runs = 0                                               # (a few ms early: the sad tune has begun again)
        for v in range(3):
            n = 0
            for r in R: n = n + 1 if r[v][1] & 1 else 0; runs = max(runs, n)
        lengths = [round(240 / (T[i * 4 + 4] - T[i * 4])) for i in range(len(s['bars']))]
        print(f'\n{song} {NAMES[song - 1]}: {T[-1]:.1f} s; {len(s["bars"])} bars, beats per minute {lengths[0]}' + ''.join(f' {b}' for a, b in zip(lengths, lengths[1:]) if a != b))
        if s['swallow'] > 0: print(f'      field from {T[s["bars"].index(16) * 4]:.1f} s, hole from {T[s["bars"].index(40) * 4]:.1f} s,' if 40 in s['bars'] else '     ', f'swallowed at {T[last * 4]:.1f} s')
        check(not wrong and not silent, f'{checked} notes on pitch, wrong {wrong[:6]}, without sound {silent[:5]}, wholly under drums {hidden}')
        check(heard == logical[:len(heard)] and late < 60, f'bars {heard[0]}..{heard[-1]} in the right order, never more than {late:.0f} ms off the score')
        check(np.mean(C) < 850 and max(C) <= 2400, f'cycles mean {np.mean(C):.0f} max {max(C)}'); print(f'      share of the notes\' time that is heard (the rest: drums) {[f"{np.mean(x):.0%}" for x in share]}; longest gate {runs / RATE:.1f} s; {joined} of {pairs} lead notes run into the next without a breath')
        if '--quick' in args: continue
        t = T[(last + 1) * 4] if s['swallow'] > 0 else T[-1]; x = V.clean(V.song_wav(song, t)); sr = V.SR; w = sr // 20; env = 20 * np.log10(np.sqrt(np.convolve(x ** 2, np.ones(w) / w, 'same')) + 1e-9); mid = env[sr // 4:int((T[last * 4] if s['swallow'] > 0 else t - .2) * sr)]
        gaps = np.diff(np.nonzero(np.diff(np.r_[0, mid < np.median(mid) - 25, 0]))[0])[::2]; hf = np.abs(np.diff(x, 2)); parts = [20 * np.log10(np.sqrt(np.mean(c ** 2))) for c in np.array_split(x[:int(T[last * 4] * sr)] if s['swallow'] > 0 else x, 8)]
        check(np.abs(x).max() < .95 and (len(gaps) == 0 or gaps.max() < .5 * sr), f'sound: peak {np.abs(x).max():.2f}, longest near silence {gaps.max() / sr * 1000 if len(gaps) else 0:.0f} ms, level in eight parts {" ".join(f"{q:.0f}" for q in parts)} dB')
    if not [a for a in args if a.isdigit()]:
        print('\nmusic_continue'); inc = {l.split()[0]: int(l.split()[2]) for l in open('build/song.inc') if ' = ' in l}
        def bars(p, n):
            out = []
            while len(out) < n:
                p.play(); b = p.var('music_bar')
                if not out or out[-1] != b: out.append(b)
            return out
        for stage, die, again, want in ((0, 5, 0, [0, 1, 2]), (0, 11, 0, [0]), (0, 17, 0, [16, 17]), (1, 7, 0, [*range(8), 16]), (2, 20, 2, [*range(16, 40), 16]), (2, 33, 1, [*range(32, 40), *range(16, 41)]), (2, 27, 0, [*range(24, 41)]),
                                        (3, 45, 0, [*range(40, 57)]), (3, 53, 0, [40, 41]), (4, 3, 0, [0, 1]), (4, 23, 0, [20, 21]), (4, 59, 0, [*range(40, 60), 54, 55, 56])):
            p = Player(SID, 0, LAB); part, cont, init = LAB['music_part'], LAB['music_continue'], LAB['music_init']; p.call(part, stage); p.poke('music_again', again)
            while p.var('music_bar') < die or p.var('music_bar') >= 40 > die: p.play()
            left = p.var('music_again'); p.call(init, inc['BAR_SWALLOW']); bars(p, 5); p.call(part, inc['MUSIC_SAD']); bars(p, 2); p.call(cont, stage); first = p.var('music_bar'); speed = p.var('music_speed') + 256 * p.var('music_speed', 1); got = bars(p, len(want))
            check(got == want and first == want[0], f'stage {stage + 1}, dead in bar {die} (rounds left {left}): goes on with {got[0]}..{got[-1]}, at once {speed * 2.9375 / 256:.0f} beats per minute')
    print('\nALL OK' if not bad else f'\nPROBLEMS {bad}'); sys.exit(bool(bad))
