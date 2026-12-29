"""Is the table on the screen what it should be? Looks at every picture in which no letter nods: screen.py PRG FRAMES"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shots import Core, labels
prg, n = sys.argv[1], int(sys.argv[2]); c = Core(prg); L = labels(prg); ram = c.ram; c.run_frames(700); rows = [1, 5, 9, 13, 17, 21]; seen = 0; bad = []
colour = [[int(ram[L[k] + i]) for i in range(6)] for k in ('name_top', 'name_low', 'rest_top', 'rest_low')]
for _ in range(n):
    c.run_frames(1)
    if any(ram[L['nd_line'] + i] != 255 for i in range(8)): continue
    seen += 1; want = {}
    for i, r in enumerate(rows):
        for x in range(40):
            m = int(ram[L['map'] + i * 40 + x])
            if m and not (i == 4 and 7 <= x < 19 and ram[L['l_shown'] + (x - 7) // 2]): want[r, x] = m; want[r + 1, x] = m + 1
    for r in range(25):
        for x in range(40):
            v = int(ram[0x6000 + r * 40 + x]); w = want.get((r, x))
            if (w is not None and v != w) or (w is None and v >= 29 - 2): bad.append((c.frame, r, x, v, w))
    if len(bad) > 20: break
print(os.path.basename(prg), seen, 'pictures compared, wrong cells:', bad[:8])
