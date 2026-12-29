"""Runs a program for a long time and looks for late frames and lost sprites: stats.py PRG FRAMES"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shots import Core, labels
prg, n = sys.argv[1], int(sys.argv[2]); c = Core(prg); L = labels(prg); c.run_frames(250); g = lambda k: int(c.ram[L[k]])
def line(b): return b * 2 if b * 2 >= 0 else 0
worst = 0; late = []; drops = []; last = (g('lost'), g('dropped')); hist = {}; most = 0
for i in range(n):
    c.run_frames(1); now = (g('lost'), g('dropped')); b = g('busy') * 2; b = b + 312 - 251 if b < 251 else b - 251  # lines since the picture changed
    worst = max(worst, b); hist[b // 20 * 20] = hist.get(b // 20 * 20, 0) + 1
    if now[0] != last[0]: late.append(c.frame)
    if now[1] != last[1]: drops.append(c.frame)
    last = now; h = g('hs_front'); most = max(most, sum(1 for y in c.ram[L['d_y']:L['d_y'] + 22] if y != 255))
print(os.path.basename(prg), 'late', len(late), late[:12], 'without a sprite', len(drops), drops[:12], 'worst: %d of 312 lines' % worst, 'most sprites', most, 'letters ready', g('job_ready'))
print(dict(sorted(hist.items())))
