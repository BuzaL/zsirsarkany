"""Compares the sound of a whole recorded game (capture.py) with VICE's: level, spectrum per band, waveform; also per voice.
sound.py DIR [FIT.npy]"""
import sys, os, json, ctypes, numpy as np; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from native import Core, library, ROOT
from scipy.signal import resample_poly, welch, firwin, butter, sosfilt
d = sys.argv[1]; info = json.load(open(d + '/info.json')); F = 19656; n = len(info['stops']) - 1
script = json.load(open(info['script'])) if info['script'] != '-' else []; ev = {}
for f, b, *p in script: ev.setdefault(f, []).append((b, p[0] if p else 2))
c = Core(info['prg'], *info['entry']); c0 = c.L.clock_()
if len(sys.argv) > 2: p = np.load(sys.argv[2]); np.ctypeslib.as_array(ctypes.cast(c.L.sid_param(), ctypes.POINTER(ctypes.c_float)), (len(p),))[:] = p; c.L.sid_tables_()
buf = np.zeros((n + 2) * F, np.float32); c.L.sid_run(0); start = c.L.clock_(); c.L.sid_raw(buf.ctypes.data); out = []; c.L.audio_rate(48000.)
for f in range(n):
    for b, p in ev.get(f, []): c.joy(b, p)
    c.run_frames(1); out.append(c.audio())
raw = np.memmap(d + '/sid.raw', np.int16, 'r'); off = info['entry_clock'] - info['raw_clock'] + int(start - c0) + 3
N = (n - 3) * F // 16 * 16; ours = buf[:N].reshape(-1, 16).mean(1) * 32768; best = None
v = np.asarray(raw[off:off + N], np.float32).reshape(-1, 16).mean(1); fs = 985248 / 16
hp = butter(1, [16, 15900], 'band', fs=fs, output='sos'); a, b = sosfilt(hp, ours)[min(int(fs), N // 64):], sosfilt(hp, v)[min(int(fs), N // 64):]
db = lambda x: 20 * np.log10(np.sqrt((x ** 2).mean()) + 1e-9)
lag = int(np.argmax([np.dot(a[100:200000], b[100 + k:200000 + k]) for k in range(-90, 600)])) - 90; a, b = (a[:len(a) - lag], b[lag:]) if lag >= 0 else (a[-lag:], b[:lag]); print('lag', lag * 16, 'cycles')
print('level: ours %.2f dB, VICE %.2f dB, correlation %.4f, difference %.1f dB below the music' % (db(a) - 90.3, db(b) - 90.3, np.corrcoef(a, b)[0, 1], db(b) - db(a - b)))
f, A = welch(a, fs, nperseg=8192); f, B = welch(b, fs, nperseg=8192); e = [30, 60, 120, 250, 500, 1000, 2000, 4000, 8000, 15000]
print('band  ' + ' '.join('%6d' % x for x in e[1:])); print('ours-VICE dB ' + ' '.join('%+6.1f' % (10 * np.log10(A[(f >= x) & (f < y)].sum() / B[(f >= x) & (f < y)].sum())) for x, y in zip(e, e[1:])))
q = int(fs / 2); m = len(a) // q; la, lb = [np.array([db(x[i * q:i * q + q]) for i in range(m)]) for x in (a, b)]; w = lb > lb.max() - 30
print('level in half seconds: mean difference %+.2f dB, spread %.2f dB, worst %.2f dB' % ((la - lb)[w].mean(), (la - lb)[w].std(), np.abs(la - lb)[w].max()))
o = np.concatenate(out); print('page sound: peak %.3f rms %.4f, %d values, values/frame %.2f' % (np.abs(o).max(), o.std(), len(o), len(o) / n))
np.save(ROOT + '/work/ours48.npy', o); np.save(ROOT + '/work/cmp.npy', np.stack([a, b]))
