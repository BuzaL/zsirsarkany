"""felvill.py BE.idx [felso]: rovid (1-3 kockas) felvillanasok: keppontok, amelyek megvaltoznak, es 1-3 kocka mulva ugyanazok, mint elotte"""
import sys
from PIL import Image, ImageChops
import collections, statistics
f = open(sys.argv[1], 'rb'); N = 104448; Q = collections.deque(maxlen=5); R = []; k = 0
ne = lambda a, b: ImageChops.difference(a, b).point(lambda x: 255 if x else 0)
while True:
    b = f.read(N)
    if len(b) < N: break
    Q.append(Image.frombytes('L', (384, 272), b)); k += 1
    if len(Q) < 5: continue
    a, m = Q[0], ne(Q[0], Q[1]); best = (0, 0, None)
    for d in (2, 3, 4):
        x = ImageChops.subtract(m, ne(a, Q[d])); n = x.histogram()[255]
        if n > best[0]: best = (n, d - 1, x.getbbox())
    R.append((k - 4, *best))
v = [r[1] for r in R]; out = []
for i, r in enumerate(R):
    w = v[max(0, i - 25):i] + v[i + 1:i + 26]; med = statistics.median(w); hi = sorted(w)[int(len(w) * .9)]
    if r[1] > 60 and r[1] > 3 * med + 40 and r[1] > 1.6 * hi: out.append((r[1] - med, r))
print(sys.argv[1], 'kocka', k, 'kiugro', len(out))
for s, r in sorted(out, reverse=True)[:60]: print('  %5d. kocka: %5d keppont, %d kockaig, hely %s' % (r[0], r[1], r[2], r[3]))
