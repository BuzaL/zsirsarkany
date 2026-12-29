# Plays the song of the first stage on an emulated 6581 and checks it against song.js: pitch, timing, balance, CPU time.
import subprocess, os, sys, numpy as np, soundfile as sf
from scipy import signal
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import variants
z = variants.score(1); T = z['T']; at = lambda b: T[int(b)] + (b % 1) * (T[min(int(b) + 1, len(T) - 1)] - T[int(b)]); FALL = z['swallow']; END = (FALL + 2) * 4  # until the sad tune
f = lambda v: [[at(a), at(e), n, i] for a, e, n, i in z['v'][v] if a < END]; feels = z['feel'][:FALL + 2]
ev = {'v1': f(0), 'v2': f(1), 'v3': f(2), 'drums': [[at(a), d] for a, _, d, i in z['drums'] if a < END], 'sec': [[k, T[i * 4]] for i, k in enumerate(feels) if i == 0 or k != feels[i - 1]], 'end': T[END], 'hor': feels.index('horizon')}
L = int(ev['end']) + 5  # seconds to record; FALL: the bar in which everything falls
for name, mute in (('mix', []), ('v1', ['-u2', '-u3']), ('v2', ['-u1', '-u3']), ('v3', ['-u1', '-u2'])):
    subprocess.run(['sidplayfp', '-q', '-os', f'-t{L}', '-mof', '-vpf', '-f44100', *mute, f'-wout/{name}.wav', 'build/zsirsarkany.sid'], check=True, capture_output=True)
A = {k: sf.read(f'out/{k}.wav')[0] for k in ('mix', 'v1', 'v2', 'v3')}; SR = 44100
A = {k: (x if x.ndim == 1 else x.mean(1)) for k, x in A.items()}
hp = lambda x, f: signal.sosfiltfilt(signal.butter(2, f, 'high', fs=SR, output='sos'), x)
h = signal.oaconvolve(hp(A['v2'], 200)**2, np.ones(100)/100, 'same'); lead_in = int(np.argmax(h > .012**2))  # sidplayfp starts with two seconds of silence and a click
A = {k: hp(x, 28)[lead_in:] for k, x in A.items()}  # the 6581 thumps below hearing; the C64's output stage removes that too
for k, x in A.items(): sf.write(f'out/{k}.wav', x, SR)
drums = np.array([d[0] for d in ev['drums'] if d[1] != 'zap']); zaps = np.array([d[0] for d in ev['drums'] if d[1] == 'zap'])
def cents(x, m):
    n = 1 << 16; X = np.abs(np.fft.rfft((x-x.mean())*np.hanning(len(x)), n)); f = np.fft.rfftfreq(n, 1/SR); best = None; f0 = 440*2**((m-69)/12)
    c = np.arange(-150, 151, 5); s = [sum(np.interp(h*f0*2**(k/1200), f, X)/h**.5 for h in range(1, 7)) for k in c]; return c[int(np.argmax(s))]
r = [(cents(A['v2'][int((t+.03)*SR):int((e-.02)*SR)], m), b+1) for t, e, m, b in ev['v2'] if e-t > .07 and b != FALL and not ((zaps > t-.16) & (zaps < e)).any()]
c = np.array([q[0] for q in r]); print('arpeggio heard:', len(c), 'notes, median', np.median(c), 'cents, worst', np.abs(c).max())
r = [(cents(A['v1'][int((t+.12)*SR):int((e-.03)*SR)], m), b+1) for t, e, m, b in ev['v1'] if e-t > .24 and not ev['hor'] <= b <= FALL]
c = np.array([q[0] for q in r]); print('long lead notes heard:', len(c), 'median', np.median(c), 'cents, worst', np.abs(c).max())
secs = ev['sec']+[['tail', ev['end']]]
for (n, a), (_, b) in zip(secs, secs[1:]): print(f'{n:8}', ' '.join(f"{k} {np.sqrt((x[int(a*SR):int(b*SR)]-x[int(a*SR):int(b*SR)].mean()).__pow__(2).mean()):.3f}" for k, x in A.items()))
print('peak', np.abs(A['mix']).max().round(2))
# CPU time of music_play, measured on a 6502 simulator
from py65.devices.mpu6502 import MPU
d = open('build/zsirsarkany.sid', 'rb').read()[0x7e:]; m = MPU(); m.memory = [0]*65536; m.memory[0x1000:0x1000+len(d)] = list(d); h = open('build/zsirsarkany.sid', 'rb').read(12)
def call(a, A=0):
    m.pc = a; m.a = A; m.sp = 0xfd; m.memory[0x1fe] = 0xfe; m.memory[0x1ff] = 0xff; c = m.processorCycles
    while m.pc != 0xffff: m.step()
    return m.processorCycles-c
call(h[10] * 256 + h[11]); c = []; regs = []
lab = {l.split()[2][1:]: int(l.split()[1], 16) for l in open('build/sid.lbl')}
for _ in range(int(ev['end'] * 985248 / (63 * 156)) - 2): c.append(call(0x1003)); regs.append(([m.memory[0xd400+7*v]+256*m.memory[0xd401+7*v] for v in range(3)], [m.memory[lab['prog']+v] for v in range(3)], [m.memory[0xd404+7*v] & 1 for v in range(3)]))
RATE = 985248/(63*156)
for v, k in enumerate(('v1', 'v2', 'v3')):
    off = []; late = []; checked = 0
    for t, e, n, b in ev[k]:
        if b == FALL: continue
        i0 = int(round(t*RATE)); span = range(i0+2, int(e*RATE)-1); good = [i for i in span if not regs[i][1][v]]
        if not good: continue
        want = 440*2**((n-69)/12)*16777216/985248; got = np.mean([regs[i][0][v] for i in (good[-17:] if k == 'v1' and e-t > .4 else good[-1:])]); checked += 1; q = 1200*np.log2(got/want)
        if abs(q) > (45 if k == 'v1' else 5): off.append((b+1, n, round(q)))
        near = [i for i in range(max(0, i0-6), i0+8) if abs(1200*np.log2(max(1, regs[i][0][v])/want)) < 30]
    print(k, 'register check:', checked, 'of', len(ev[k]), 'notes, wrong:', off[:10])
print('ends silent:', not any(regs[-1][2]))
print('music_play cycles: mean', int(np.mean(c)), 'max', max(c), '= raster lines', round(max(c)/63, 1))
