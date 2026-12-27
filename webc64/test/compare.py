"""Replays a VICE recording (capture.py) in our core and compares pictures and memory frame by frame.
compare.py DIR [LABELS] [--save FRAME OUT.png]"""
import sys, os, json, numpy as np; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from native import Core
d = sys.argv[1]; info = json.load(open(d + '/info.json')); pix = np.load(d + '/pix.npy', mmap_mode='r'); low = np.load(d + '/low.npy', mmap_mode='r')
script = json.load(open(info['script'])) if info['script'] != '-' else []; ev = {}
for f, b, *p in script: ev.setdefault(f, []).append((b, p[0] if p else 2))
labels = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(sys.argv[2])} if len(sys.argv) > 2 and not sys.argv[2].startswith('--') else {}
off = int(os.environ.get('OFFSET', 0)); e = info['entry'][0] * 63 + info['entry'][1] + off; c = Core(info['prg'], e // 63, e % 63); bad = []; stops = 0; diverged = None; shown = 0; total = 0; maps = np.zeros((272, 384), int)
save = {int(sys.argv[i + 1]): sys.argv[i + 2] for i, a in enumerate(sys.argv) if a == '--save'}
n = min(len(info['stops']), int(os.environ.get('FRAMES', 99999)))
for f in range(n):
    if f: c.run_frames(1)
    diff = c.pix != pix[f]; k = int(diff.sum())
    if k and f > 12: bad.append((f, k)); total += k; maps += diff
    stops += [c.L.cpu_pc(), c.L.line(), c.L.cycle()] == info['stops'][f] or 0
    m = np.concatenate([c.ram[:0x200], c.ram[0xc800:0xcf00]]); w = m[2:] != low[f, 2:]; w[0xfe:0x1fe] = 0   # not the stack
    w = np.nonzero(w)[0]
    if [c.L.cpu_pc(), c.L.line(), c.L.cycle()] != info['stops'][f] and f > 8 and shown < 6: shown += 1; print('stop', f, [hex(c.L.cpu_pc()), c.L.line(), c.L.cycle()], [hex(info['stops'][f][0])] + info['stops'][f][1:], [hex(x + 2 if x < 0x1fe else x + 0xc602) for x in w[:20]])
    if f < 8: print(f, k, [hex(c.L.cpu_pc()), c.L.line(), c.L.cycle()], [hex(info['stops'][f][0])] + info['stops'][f][1:])
    if len(w) and diverged is None and f > 12: diverged = f; print('memory differs from frame', f, [hex(x + 2 if x < 0x1fe else x + 0xc602) for x in w[:10]])
    if f in save:
        from PIL import Image; pal = [0,0,0,255,255,255,136,57,50,103,182,189,139,63,150,85,160,73,64,49,141,191,206,114,139,84,41,87,66,0,184,105,98,80,80,80,120,120,120,148,224,137,120,105,196,159,159,159] + [255, 0, 255] * 240
        a = np.vstack([c.pix, pix[f], np.where(diff, 1, 0)]).astype(np.uint8); im = Image.fromarray(a, 'P'); im.putpalette(pal); im.convert('RGB').save(save[f])
    for b, p in ev.get(f, []): c.joy(b, p)
print('frames %d, identical pictures %d (%.2f%%), stops at the same instruction and cycle %d (%.2f%%), wrong pixels %.4f%%, memory differs from %s' % (n, n - len(bad), 100 * (n - len(bad)) / n, stops, 100 * stops / n, 100 * total / n / pix[0].size, diverged))
print('worst', sorted(bad, key=lambda x: -x[1])[:10], 'first', bad[:10])
if total: r = np.nonzero(maps.sum(1))[0]; q = np.nonzero(maps.sum(0))[0]; print('rows', r[:20], '...', r[-5:], 'columns', q[:20], '...', q[-5:])
if labels:
    for l in ('frame', 'lost'): a = labels[l]; print(l, 'ours', c.ram[a], 'VICE', low[-1, a] if a < 0x200 else low[-1, a - 0xc600])
