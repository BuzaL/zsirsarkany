# Compares every sprite pixel the VIC shows with what the game asked for: sprites.py ROUND PLAYERS [FRAMES] [details]
import os, sys, collections, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from robot import *
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
v = Vice(root + '/build/game-raw.prg', labels=root + '/build/game.lbl', sound=False)
start(v, int(sys.argv[2])); v.poke('round', int(sys.argv[1])); r = Robot(v)
ram = v.mem(0x4000, 0x4000, 'ram'); LIVE = v.byte('SPR_LIVE') if 0 else 144 + 88; SH = lambda p: v.mem(0x4000 + p * 64, 63, 'ram') if LIVE <= p < LIVE + 8 else ram[p * 64:p * 64 + 63]
def expected():
    f = v.byte('front'); B = [v.mem(v.sym(n) + f, 32) for n in ('b_x', 'b_y', 'b_ptr', 'b_col', 'b_msb')]
    lx, ly, ptr, col = (v.mem(n, 3) for n in ('la_x', 'la_y', 'la_ptr', 'la_col')); msb = B[4][0]; io17 = v.byte('first_slot')
    global B2; B2 = B
    im = np.full((312, 512), -1); own = np.full((312, 512), -1)
    def draw(x, y, p, c, multi, name):
        if y < 50 or y > 249: return
        d = SH(p)
        for j in range(21):
            w = int.from_bytes(d[j * 3:j * 3 + 3], 'big')
            for i in range(24):
                k = (w >> (22 - i // 2 * 2)) & 3 if multi else (w >> (23 - i) & 1) * 2
                if k and y + 1 + j < 312: im[y + 1 + j, (x + i) % 504] = (0, 11, c, 1)[k]; own[y + 1 + j, (x + i) % 504] = name
    for s in range(4, -1, -1):              # the lower sprite number is in front
        for b in range(6):
            n = b * 5 + s; draw(B[0][n] | (B[4][b * 5] >> (3 + s) & 1) << 8, B[1][n], B[2][n] - 0, B[3][n] & 15, True, n)
    for s in (2, 1, 0): draw(lx[s] | (msb >> s & 1) << 8, ly[s], ptr[s], col[s] & 15, s > 0 or io17 & 1, 40 + s)
    return im, own
off = None; dbg = len(sys.argv) > 4; bad = total = frames = 0; who = collections.Counter(); worst = []
N = int(sys.argv[3]) if len(sys.argv) > 3 else 2900
while v.frame < N and v.byte('state') == 1:
    v.poke('hp', [40, 40]); r.play(5)
    im, own = expected(); v.run_frames(1); px = np.frombuffer(v.pixels()[2], np.uint8).reshape(272, 384).astype(int)
    if off is None:                          # where line 51 / x 24 is in the picture: best match
        sc = [(sum(((px[l - oy, 32:352] == im[l, 24:344]) & (im[l, 24:344] >= 0)).sum() for l in range(51, 251)), oy) for oy in range(8, 26)]; off = max(sc)[1]; print('first line of the picture', off, max(sc))
    A = px[51 - off:251 - off, 32:352]; E = im[51:251, 24:344]; O = own[51:251, 24:344]; m = E >= 0; w = m & (A != E); total += m.sum(); frames += 1; bad += w.sum()
    if w.any():
        c = collections.Counter(O[w].tolist()); ys, xs = np.nonzero(w); dbg and print('box', xs.min() + 24, xs.max() + 24, ys.min() + 51, ys.max() + 51, 'shown', collections.Counter(A[w].tolist()).most_common(3));  who.update(c); dbg and print(v.frame, [(n, B2[0][n], B2[1][n], B2[2][n], B2[3][n], v.byte('r_kind+%d'%n), v.byte('r_y+%d'%n)) for n in c]) or worst.append((int(w.sum()), v.frame, c.most_common(3)))
print('round', sys.argv[1], 'players', sys.argv[2], 'frames', frames, 'sprite pixels', total, 'wrong', bad, sorted(worst, reverse=True)[:6]); v.close()
