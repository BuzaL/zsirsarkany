# Plays the game in VICE with real joystick signals. Used for testing and for the film.
import sys, os, json
sys.path.insert(0, os.environ.get('VICETOOLS', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'vicetools')))
from play import Vice
UP, DOWN, LEFT, RIGHT, FIRE = 1, 2, 4, 8, 16
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SONG = {l.split()[0]: int(l.split()[2]) for l in open(ROOT + '/build/song.inc') if ' = ' in l and l.split()[2].isdigit()}
HOLE, SWALLOW = SONG['BAR_HOLE'], SONG['BAR_SWALLOW']   # bars
W = [0, 6, 10, 10, 12, 12, 12, 12, 0, 0, 10, 10, 10]; H = [0, 11, 19, 19, 21, 21, 21, 21, 0, 0, 14, 13, 14]
PER_DRAGON = ('face', 'turning', 'ship_xh', 'ship_y', 'ship_mode', 'safe', 'hp')
v_players = lambda v: v.byte('players')
def start(v, players=1, play=True):           # from the title screen into the game
    tap = lambda b: (v.joy(b), v.run_frames(8), v.joy(0), v.run_frames(5))
    v.run_to(20); steady = lambda state: v.byte('state') == state and not v.byte('fade')
    if not steady(0):                         # (from tape it begins with the menu)
        while not (steady(4) and v.byte(0xd011, 'io') & 32): v.run_frames(1)   # the picture fades in
        tap(FIRE)
    while not (steady(0) and v.byte('idle')): v.run_frames(1)     # and out, and the menu in
    [tap(RIGHT) for _ in range(players - 1)]
    if play: v.joy(FIRE); v.run_frames(4); v.joy(0)
class Robot:
    def __init__(self, v, player=0): self.v = v; self.player = player
    def play(self, frames=2):                # both dragons, if there are two
        for i in range(self.v.byte('players')): self.player = i; self.v.joy(self.think(), port=2 - i)
        self.v.run_frames(frames)
    def sees(self):
        v = self.v; a = v.sym('r_kind'); m = v.mem(a, 30 * 7); z = v.mem('p', 0xc0); zp = v.sym('p'); g = lambda n: z[v.sym(n) - zp + (self.player if n in PER_DRAGON else 0)]
        rocks = [(m[i], m[60 + i] + m[30 + i] / 256, ((m[120 + i] ^ 128) - 128) + m[90 + i] / 256, m[180 + i]) for i in range(30) if m[i]]
        return rocks, g('ship_xh'), g('ship_y'), g('ship_mode'), g('safe'), g
    def think(self):                         # try every direction 28 frames ahead, take the safest
        rocks, sx, sy, mode, safe, g = self.sees(); rocks = [r for r in rocks]; part, bar = g('part'), g('bar')
        if mode: return 0
        if g('turning'): return 0
        if part >= 4 and bar >= HOLE + 1 and not g('face'):        # turn round in time: stick back, then fire
            self.t = getattr(self, 't', 0) + 1; q = self.t % 12; return FIRE | (LEFT if q < 3 else RIGHT if q < 6 else 0)
        left = g('face')
        hx = self.v.byte('hole_x'); best = None; shot = False
        homex, homey = (34 if part < 4 else 60 if bar < HOLE + 8 else 24), 140 if v_players(self.v) == 1 else (105, 175)[self.player]
        for d in (0, UP, DOWN, LEFT, RIGHT, UP | LEFT, DOWN | LEFT, UP | RIGHT, DOWN | RIGHT):
            dx = ((d & 8) // 8 * (0.62 if left else 1.56) - (d & 4) // 4 * (1.56 if left else 0.62)) if part >= 4 else ((d & 8) // 8 - (d & 4) // 4) * 1.25; dy = ((d & 2) // 2 - (d & 1)) * 2.25; ahead = part >= 4; push = self.v.byte(self.v.sym('hole_pull') + bar - HOLE) / 128 if HOLE <= bar < SWALLOW else 0; bad = 0
            for t in range(2, 44, 3):
                x = min(146, max(20, sx + dx * min(t, 16) + push * t)); y = min(219, max(56, sy + dy * min(t, 16)))
                for k, rx, rv, ry in rocks:
                    if not W[k]: continue
                    X = rx - rv * t + (0.0024 * t * t if part > 3 else 0); gapx = max(X + 1 - (x + 22), x + 3 - (X + W[k])); gapy = max(ry - (y + 17), y + 4 - (ry + H[k]))
                    gap = max(gapx * 2, gapy)
                    if k >= 10: bad -= 6 if gap < 0 else 0
                    elif gap < 7: bad += (60 if gap < 1 else 14) * (1 - t / 60)
            x = sx + dx * 16; y = sy + dy * 16; bad += abs(x - homex) * (0.12 if part < 4 else 0.6) + abs(y - homey) * 0.05 + (0.4 if d else 0)
            if best is None or bad < best[0]: best = (bad, d)
        for k, rx, rv, ry in rocks:
            if W[k] and k < 10 and (rx < sx + 4 if left else 165 > rx > sx + 18) and ry - 5 < sy + 11 < ry + H[k] + 3: shot = True
        return best[1] | (FIRE if shot and not best[1] & (RIGHT if left else LEFT) else 0)      # never turn by accident
