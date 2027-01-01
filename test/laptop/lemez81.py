import subprocess, os
from jatek import *
C = exe('c1541'); w = WORK.replace('/', chr(92)) + r'\lemez\f23'; os.makedirs(w, exist_ok=True)
AT = lambda t, s: (sum(21 if k < 18 else 19 if k < 25 else 18 if k < 31 else 17 for k in range(1, t)) + s) * 256
d = open(MAPPA + '/1-oldal.d64', 'rb').read(); t, s = 18, 1; fs = []
while t:
    o = AT(t, s)
    for e in range(o, o + 256, 32):
        if d[e + 2] & 7 in (1, 2):
            a, b, data = d[e + 3], d[e + 4], b''; n = d[e + 5:e + 21].split(b'\xa0')[0]
            while a: q = AT(a, b); a, b = d[q], d[q + 1]; data += d[q + 2:q + 256] if a else d[q + 2:q + b + 1]
            fs.append((n, d[e + 2] & 7, d[e + 30] | d[e + 31] << 8, data))
    t, s = d[o], d[o + 1]
print(d[AT(18, 0) + 144:AT(18, 0) + 171]); args = []
for i, (n, ty, bl, data) in enumerate(fs): p = '%s\\%02d.prg' % (w, i); open(p, 'wb').write(data); args += ['-write', p, n.decode('ascii').lower() + (',s' if ty == 1 else '')]
out = WORK.replace('/', chr(92)) + r'\lemez\1581.d81'
if os.path.exists(out): os.remove(out)
r = subprocess.run([C, '-format', 'zsirsarkany,81', 'd81', out, *args, '-list'], capture_output=True, text=True); print(r.stdout[-1800:], r.stderr[-500:])
