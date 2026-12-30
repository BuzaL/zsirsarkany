"""Measures the sounds of table.py: how loud (as the ear weighs it, in dB against the laser of now), how long, how high, clicks, how alike.
python3 tools/sounds/measure.py"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, render as R, table as T
from scipy import signal
SR = R.SR; HP = signal.butter(2, 28, 'high', fs=SR, output='sos')
def aw(f): f = np.maximum(f, 10.); return (12194**2 * f**4 / ((f**2 + 20.6**2) * np.sqrt((f**2 + 107.7**2) * (f**2 + 737.9**2)) * (f**2 + 12194**2))) * 1.2589
def weigh(x): X = np.fft.rfft(x); return np.fft.irfft(X * aw(np.fft.rfftfreq(len(x), 1 / SR)), len(x))
def alone(name, dragon=0, calls=100): x, p = R.audio(calls, {5: [(name, dragon)]}); x = signal.sosfilt(HP, x); n = int(5 * SR / R.RATE); return x[n:], p
def features(name, dragon=0):
    x, p = alone(name, dragon); y = weigh(x); k = int(.04 * SR); e = np.sqrt(np.convolve(y ** 2, np.ones(k) / k, 'same')); on = np.nonzero(e > e.max() / 10)[0]; length = on[-1] / SR
    X = np.abs(np.fft.rfft(y)) ** 2; f = np.fft.rfftfreq(len(y), 1 / SR); c = np.exp((X[1:] * np.log(f[1:])).sum() / X[1:].sum())
    cells = []; edges = np.geomspace(60, 14000, 25)                                    # power of 24 bands in five parts of its length
    for part in np.array_split(x[:max(on[-1], SR // 20)], 5): P = np.abs(np.fft.rfft(part)) ** 2; g = np.fft.rfftfreq(len(part), 1 / SR); cells.append([P[(g >= a) & (g < max(b, a + SR / len(part)))].sum() for a, b in zip(edges, edges[1:])])
    cells = np.array(cells); cells = 10 * np.log10(cells / cells.sum() + 1e-4)
    return dict(name=name, peak=np.abs(x).max(), loud=20 * np.log10(e.max()), sum=10 * np.log10((y ** 2).sum() / SR), ms=length * 1000, hz=c, cells=cells, cycles=max(p.cycles))
if __name__ == '__main__':
    R.build(); names = ['now', 'boom'] + list(T.every()); F = {n: features(n) for n in names}; now = F['now']
    print('sound        loudest 40 ms   in all   length ms   middle Hz   peak   nearest other')
    def far(a, b): return np.abs(a['cells'] - b['cells']).mean() + 6 * abs(np.log2(a['ms'] / b['ms']))
    for n, a in F.items(): d, m = min((far(a, b), k) for k, b in F.items() if k != n); print(f"{n:12} {a['loud'] - now['loud']:+8.1f} {a['sum'] - now['sum']:+12.1f} {a['ms']:10.0f} {a['hz']:10.0f} {a['peak']:9.2f}   {m} {d:.1f}")
