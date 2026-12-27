"""Second step of the fit: the same numbers against the sound of a recorded game. sidfit2.py DIR START.npy OUT.npy [ROUNDS]"""
import sys, os, json, re, ctypes, numpy as np; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from native import Core, library, ROOT
from scipy.signal import butter, sosfilt
from scipy.optimize import least_squares
NAMES = re.search(r'enum \{ (P_ZERO.*?), P_N', open(ROOT + '/core/sid.c').read(), re.S).group(1).replace('\n', '').replace(' ', '').split(',')
d = sys.argv[1]; info = json.load(open(d + '/info.json')); script = json.load(open(info['script'])); ev = {}; F = 19656; n = int(os.environ.get('FRAMES', 1700))
for f, b, *p in script: ev.setdefault(f, []).append((b, p[0] if p else 2))
c = Core(info['prg'], *info['entry']); c0 = c.L.clock_(); log = np.zeros((400000, 2), np.uint32); c.L.sid_log_(log.ctypes.data)
for f in range(n):
    for b, p in ev.get(f, []): c.joy(b, p)
    c.run_frames(1); c.audio()
m = (c.L.sid_log_(None) - log.ctypes.data) // 8; log = log[:m]; end = c.L.clock_()
raw = np.memmap(d + '/sid.raw', np.int16, 'r'); off = info['entry_clock'] - info['raw_clock'] + 3 - int(c0); N = int(end) // 16 * 16 - 64; lo = max(0, -off); lo = (lo + 15) // 16 * 16
hp = butter(1, [16, 15900], 'band', fs=985248 / 16, output='sos'); band = lambda x: sosfilt(hp, x)[4000::3]
goal = band(np.asarray(raw[off + lo:off + N], np.float32).reshape(-1, 16).mean(1))
L = library(); L.boot(16); par = np.ctypeslib.as_array(ctypes.cast(L.sid_param(), ctypes.POINTER(ctypes.c_float)), (len(NAMES),)); buf = np.zeros(N + 64, np.float32)
def simulate(p):
    par[:] = p; L.sid_reset_(); L.sid_tables_(); L.sid_raw(buf.ctypes.data); at = 0
    for t, w in log.tolist():
        if t > at: L.sid_run(t - at); at = t; L.audio_take()
        L.sid_direct(w >> 8, w & 255)
    L.sid_run(N - at); return band(buf[lo:N].reshape(-1, 16).mean(1) * 32768)
import sidfit as T                                 # both together: the game alone would leave the rest of the registers' range undefined
w1, w2 = 1 / np.sqrt((goal ** 2).mean()) / np.sqrt(len(goal)), 1 / T.goal.std() / np.sqrt(len(T.goal[::4]))
lev = np.array([T.goal[T.idx[T.use] == k].std() if (T.idx[T.use] == k).any() else 1 for k in range(T.K)])[T.idx[T.use]][::4]; w2 = w2 * np.sqrt(T.goal.std() / np.maximum(lev, 100))
p = np.load(sys.argv[2]); FIXED = ('P_LPC', 'P_HPC', 'P_DCMIX'); ix = [i for i, x in enumerate(NAMES) if x not in FIXED]; scale = np.maximum(np.abs(p), .15)
low, high = np.full(len(p), -np.inf), np.full(len(p), np.inf); k = NAMES.index
low[k('P_PHI')] = .01; low[k('P_IS')] = .003; low[k('P_Q0')] = .3; high[k('P_KAPPA')] = -.005; p = np.clip(p, low + 1e-3, high - 1e-3)
parts = lambda t: (simulate(t) - goal, T.demean(T.simulate(t))[T.use][::4] - T.goal[::4])
def f(q): t = p.copy(); t[ix] = q * scale[ix]; a, b = parts(t); return np.concatenate([a * w1, b * w2])
def show(t, n): a, b = parts(t); print(n, 'game: error %.0f of %.0f, test signals: %.0f of %.0f' % (np.sqrt((a ** 2).mean()), np.sqrt((goal ** 2).mean()), np.sqrt((b ** 2).mean()), T.goal.std()), flush=True)
show(p, 'start'); r = least_squares(f, p[ix] / scale[ix], bounds=(low[ix] / scale[ix], high[ix] / scale[ix]), diff_step=3e-3, max_nfev=int((sys.argv + ['12'])[4])); p[ix] = r.x * scale[ix]; np.save(sys.argv[3], p)
show(p, 'end'); print({n: round(float(x), 4) for n, x in zip(NAMES, p)})
