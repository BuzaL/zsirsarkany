# Plays the game in VICE with real joystick signals. Used for testing and for the film.
import sys, os, json
sys.path.insert(0, os.environ.get('VICETOOLS', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'vicetools')))
from play import Vice
UP, DOWN, LEFT, RIGHT, FIRE = 1, 2, 4, 8, 16
W = [0, 6, 10, 10, 12, 12, 12, 12, 0, 0, 10]; H = [0, 11, 19, 19, 21, 21, 21, 21, 0, 0, 12]
class Robot:
    def __init__(self, v, skill=1.0): self.v = v; self.skill = skill; self.base = v.sym('b_x'); self.n = 0
    def sees(self):
        v = self.v; a = v.sym('r_kind'); m = v.mem(a, 30 * 7); z = v.mem('p', 0x40); zp = v.sym('p'); g = lambda n: z[v.sym(n) - zp]
        rocks = [(m[i], m[60 + i] + m[30 + i] / 256, ((m[120 + i] ^ 128) - 128) + m[90 + i] / 256, m[180 + i]) for i in range(30) if m[i]]
        return rocks, g('ship_xh'), g('ship_y'), g('ship_mode'), g('safe'), g
    def think(self):                         # try every direction 28 frames ahead, take the safest
        rocks, sx, sy, mode, safe, g = self.sees(); part, bar = g('part'), g('bar')
        if mode: return 0
        hx = self.v.byte('hole_x'); best = None; shot = False
        homex, homey = (34 if part < 4 else 26), 140
        for d in (0, UP, DOWN, LEFT, RIGHT, UP | LEFT, DOWN | LEFT, UP | RIGHT, DOWN | RIGHT):
            dx = ((d & 8) // 8 - (d & 4) // 4) * 1.25; dy = ((d & 2) // 2 - (d & 1)) * 2.25; push = self.v.byte(self.v.sym('hole_pull') + bar - 28) / 256 if 28 <= bar < 42 else 0; bad = 0
            for t in range(2, 44, 3):
                x = min(146, max(20, sx + dx * min(t, 16) + push * t)); y = min(219, max(56, sy + dy * min(t, 16)))
                for k, rx, rv, ry in rocks:
                    if not W[k]: continue
                    X = rx - rv * t + (0.0024 * t * t if part > 3 else 0); gapx = max(X + 1 - (x + 22), x + 3 - (X + W[k])); gapy = max(ry - (y + 17), y + 4 - (ry + H[k]))
                    gap = max(gapx * 2, gapy)
                    if k == 10: bad -= 6 if gap < 0 else 0
                    elif gap < 7: bad += (60 if gap < 1 else 14) * (1 - t / 60)
            x = sx + dx * 16; y = sy + dy * 16; bad += abs(x - homex) * (0.12 if part < 4 else 0.6) + abs(y - homey) * 0.05 + (0.4 if d else 0)
            if best is None or bad < best[0]: best = (bad, d)
        for k, rx, rv, ry in rocks:
            if W[k] and k != 10 and rx > sx + 18 and rx < 165 and ry - 5 < sy + 11 < ry + H[k] + 3: shot = True
        return best[1] | (FIRE if shot else 0)
