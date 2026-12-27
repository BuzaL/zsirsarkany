"""Fits the numbers in core/sid.c (sid_p) to the output measured by sidmeasure.py."""
import sys, os, json, re, ctypes, numpy as np; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from native import library, ROOT
NAMES = re.search(r'enum \{ (P_ZERO.*?), P_N', open(ROOT + '/core/sid.c').read(), re.S).group(1).replace('\n', '').replace(' ', '').split(',')
z = np.load(ROOT + '/work/sidm.npz'); raw = z['raw'].astype(np.float32); at = z['at']; exps = json.load(open(ROOT + '/work/sidm.json'))
L = library(); L.boot(16); par = np.ctypeslib.as_array(ctypes.cast(L.sid_param(), ctypes.POINTER(ctypes.c_float)), (len(NAMES),))
STEP = 16; buf = np.zeros(int(at[-1]) + 64, np.float32); N = int(at[-1]) // STEP
def simulate(p):
    par[:] = p; L.sid_reset_(); L.sid_tables_(); L.sid_raw(buf.ctypes.data)
    for (name, n, regs), a, b in zip(exps, at, at[1:]):
        for r, x in regs: L.sid_direct(r, x)
        L.sid_run(int(b - a)); L.audio_take()
    return buf[:N * STEP].reshape(N, STEP).mean(1) * 32768
target = raw[:N * STEP].reshape(N, STEP).mean(1)
idx = np.zeros(N, int)
for k, a in enumerate(at[:-1]): idx[a // STEP:] = k
settle = np.zeros(N, bool)                         # leave out the first half frame after each change
for a in at[:-1]: settle[a // STEP:(a + 6000) // STEP] = True
def weights(sel): return np.array([sel(exps[k][0]) for k in range(len(exps))])[idx] & ~settle
use = weights(lambda n: n != '-' and not n.startswith(('vol', 'off', 'sus', 'low', 'gate', 'noi')))
K = len(exps); cnt = np.maximum(np.bincount(idx[use], minlength=K), 1)
def demean(x): return x - (np.bincount(idx[use], x[use], minlength=K) / cnt)[idx]
goal = demean(target)[use]
def fit(names, p=None, rounds=8):
    from scipy.optimize import least_squares
    p = par.copy() if p is None else p.copy(); ix = [NAMES.index(n) for n in names]; scale = np.maximum(np.abs(p[ix]), .15)
    def f(q): t = p.copy(); t[ix] = q * scale; return demean(simulate(t))[use][::4] - goal[::4]
    r = least_squares(f, p[ix] / scale, method='trf', x_scale=1.0, diff_step=2e-3, max_nfev=rounds, verbose=0); p[ix] = r.x * scale
    return p, float(np.sqrt((r.fun ** 2).mean())), float(np.sqrt((goal ** 2).mean()))
def report(p):
    s = simulate(p); d = demean(s)[use] - goal; i = idx[use]
    for k, (n, _, _) in enumerate(exps):
        m = i == k
        if m.any(): print('%-14s rms %6.0f  error %5.0f (%.1f dB)' % (n, goal[m].std(), np.sqrt((d[m] ** 2).mean()), 20 * np.log10(np.sqrt((d[m] ** 2).mean()) / goal[m].std())))
if __name__ == '__main__':
    p = par.copy(); early = ['P_KAPPA', 'P_GR', 'P_IS', 'P_VG0', 'P_VG1', 'P_Q0', 'P_Q1', 'P_GLP', 'P_GBP', 'P_GHP', 'P_OUT']
    if len(sys.argv) > 1: p = np.load(sys.argv[1]); p[NAMES.index('P_FDC')] = float(os.environ.get('FDC', 0))
    else: p, e, g = fit(early, p=p, rounds=25); print('first', round(e), 'of', round(g))
    p, e, g = fit([n for n in NAMES if n not in ('P_ZERO', 'P_LPC', 'P_HPC', 'P_DCMIX')], p=p, rounds=int((sys.argv + ['', '40'])[2] or 40) if len(sys.argv) > 2 else 40)
    np.save(ROOT + '/work/' + os.environ.get('NAME', 'fit2') + '.npy', p); print('all', round(e), 'of', round(g), {k: round(float(x), 4) for k, x in zip(NAMES, p)}); report(p)
