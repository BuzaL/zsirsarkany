# How good is each weapon?   python3 test/weapons.py OUT.json [normal|easy|hard] [seeds] [weapons, e.g. 0,3,7]
# A robot of middling skill plays one minute with every weapon, in the browser version's emulator core (webc64/test/native.py):
#   1 moves and shoots with sense   2 stands still, shoots with sense   3 stands still and shoots all the time
#   4 a tour of all five rounds, 25 s each, moving: 60 % how little it is hurt, 40 % how much rock it breaks
# The dragon cannot fall: what it loses and gains is counted. Ease = 100 * 40 / (40 + loss - half of the grease it finds): 100 = not
# hurt at all, 50 = it loses exactly one full bar of grease in a minute. It decides every 3 frames. SKILL=0, 1 (usual) or 2: it sees
# everything 12, 6 or 0 frames late and does not pay attention 20, 8 or 0 % of the time.
# Trying other numbers without building: TUNE='{"w_heat": {"6": 18}, "o_high": {"0": 24}}' (table, place, value). HOW=1,2,3: only these.
import sys, os, json, random, time
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [(os.environ.get('WEBC64') or ROOT + '/webc64') + '/test']
from native import Core
AT = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(ROOT + '/build/game.lbl') if l.startswith('al ')}
COLOURS = [0, 1, 2, 3, 4, 7, 6, 5, 11, 10, 8, 9]                                     # weapon -> colour that has it, see weapons.s
NAMES = ['Sárkánytűz', 'Tűzkúp', 'Jégsugár', 'Géppuska', 'Lézer', 'Hullám', 'Zsírrakéta', 'Plazmagolyó', 'Sörét', 'Célkövető', 'Töltött', 'Akna']
UP, DOWN, LEFT, RIGHT, FIRE = 1, 2, 4, 8, 16
W = [0, 6, 10, 10, 12, 12, 12, 12]; H = [0, 11, 19, 19, 21, 21, 21, 21]
s8 = lambda v: (v ^ 128) - 128
class Game(Core):
    def __init__(self):
        super().__init__(ROOT + '/build/zsirsarkany-web.d64'); self.run_frames(400); self.tap(16)
        while not (self.b('state') == 4 and not self.b('fade') and self.frame > 600): self.run_frames(1)
        self.run_frames(30); self.tap(16)
        while self.b('state') or not self.b('idle'): self.run_frames(1)
        self.run_frames(30)
    def b(self, n, i=0): return int(self.ram[AT[n] + i])
    def poke(self, n, *v): self.ram[AT[n]:AT[n] + len(v)] = v
    def tap(self, j, n=6): self.L.joy_raw(2, j); self.run_frames(n); self.L.joy_raw(2, 0); self.run_frames(8)
def rocks_of(g):
    r = []; a = AT; m = g.ram
    for i in range(30):
        k = int(m[a['r_kind'] + i])
        if 0 < k < 8: r.append((k, int(m[a['r_xh'] + i]) + int(m[a['r_xl'] + i]) / 256, int(m[a['r_cy'] + i]), -(s8(int(m[a['r_vh'] + i])) + int(m[a['r_vl'] + i]) / 256), i))
    return r
def pebbles_of(g):
    m = g.ram; return [(0, int(m[AT['pb_at'] + i]) * 4 + 10, int(m[AT['pb_y'] + i]) + 5, (1 if m[AT['pb_on'] + i] & 128 else -1) * int(m[AT['pb_v'] + i]) / 64, 0) for i in range(13) if m[AT['pb_on'] + i]]
def wants(w, dx, dy, near):                      # is a rock dx in front (2-pixel units), dy lines below the mouth worth a shot?
    if w == 1: return 0 < dx < 38 and abs(dy) < 2 * dx + 8
    if w == 8: return 0 < dx < 70 and abs(dy) < 12 + dx * .35
    if w == 11: return 8 < dx < 60 and abs(dy) < 14
    if w == 9: return dx > 0 and abs(dy) < 10 + dx * .7
    return dx > 0 and abs(dy) < {5: 20, 6: 24, 7: 16, 10: 16}.get(w, 13)
SKILL = int(os.environ.get('SKILL', 1)); LATE, ASLEEP = ((5, .2), (3, .08), (1, 0))[SKILL]; TUNE = json.loads(os.environ.get('TUNE', '{}')); HOWS = [int(x) for x in os.environ.get('HOW', '1,2,3,4').split(',')]
def play(g, w, how, frames, seed, stage):
    """-> grease lost, grease found, rock broken, seconds"""
    rnd = random.Random(seed * 1000 + how); L = g.L; loss = gain = 0; old = []; held = 0; vortex = stage == 4; joy = 0; start = [int(g.ram[AT['tally'] + i]) + 256 * int(g.ram[AT['tally'] + i + 1]) for i in range(8, 16, 2)]
    g.poke('hp', 20); g.poke('heat', 0); n = 0; move = 0
    while n < frames and g.b('state') == 1:
        old.append((rocks_of(g), pebbles_of(g) if stage else [], g.b('hole_x'), g.b('hole_high')))
        rocks, dust, hx, hy = old[-LATE] if len(old) >= LATE else old[0]; x, y = g.b('ship_xh'), g.b('ship_y'); face = g.b('face'); heat = g.b('heat')
        if len(old) > 6: old.pop(0)
        if rnd.random() >= ASLEEP:                    # (now and then it does not pay attention)
            move = 0
            if how in (1, 4):
                best = None
                for d in (0, UP, DOWN, LEFT, RIGHT, UP | LEFT, DOWN | LEFT, UP | RIGHT, DOWN | RIGHT):
                    dx = ((d & 8) // 8 - (d & 4) // 4) * 1.25; dy = ((d & 2) // 2 - (d & 1)) * 2.25; bad = 0
                    for t in (3, 9, 15, 24):
                        X = min(146, max(20, x + dx * t)); Y = min(219, max(56, y + dy * t))
                        for k, rx, ry, v, _ in rocks:
                            gap = max((max(rx + v * (t + 6) - (X + 22), X + 3 - (rx + v * (t + 6) + W[k]))) * 2, max(ry - (Y + 17), Y + 4 - (ry + H[k])))
                            if gap < 7: bad += (60 if gap < 1 else 14) * (1 - t / 60)
                        if vortex: D = max(abs(X + 12 - hx), abs(Y - hy) / 2); bad += max(0, 60 - D) * 1.2
                    aim = min((abs(ry + H[k] / 2 - (y + dy * 10 + 11)) for k, rx, ry, v, _ in rocks if rx > x + 24 and rx < 160), default=0)
                    bad += abs(x + dx * 12 - (80 if vortex else 40)) * .1 + abs(y + dy * 12 - 135) * .04 + min(aim, 60) * .12 + (.4 if d else 0)
                    if best is None or bad < best[0]: best = (bad, d)
                move = best[1]
        fire = 0
        if how == 3: fire = FIRE if w != 10 or n % 15 < 9 else 0
        else:
            ahead = [((rx - x - 22 if not face else x - rx - W[k]), ry + H[k] / 2 - (y + 11), k) for k, rx, ry, v, _ in rocks + dust if 8 < rx < 166]
            good = [a for a in ahead if wants(w, *a) and (a[2] or a[0] < 40)]; near = min((a[0] for a in good), default=999)
            if w == 10:                           # hold it until a rock is in line, or let go at once when one is near
                c = g.b('charge'); fire = 0 if good and (c >= 36 or (near < 45 and c > 3)) else FIRE if heat < 26 or near < 45 else 0
            elif good and (heat < 28 or near < 40): fire = FIRE
        L.joy_raw(2, move | fire); g.run_frames(3); n += 3
        hp = g.b('hp')
        if hp < 20: loss += 20 - hp
        elif hp > 20: gain += hp - 20
        g.poke('hp', 20)
        if g.b('ship_mode') or not g.b('flying'): break
        if vortex and max(abs(g.b('ship_xh') + 12 - g.b('hole_x')), abs(g.b('ship_y') - g.b('hole_high')) / 1.5) < 17: loss += 20; g.poke('ship_xh', 20 if g.b('hole_x') > 90 else 140); g.poke('safe', 48)
    now = [int(g.ram[AT['tally'] + i]) + 256 * int(g.ram[AT['tally'] + i + 1]) for i in range(8, 16, 2)]; L.joy_raw(2, 0)
    return loss, gain, sum((b - a) * f for a, b, f in zip(start, now, (1, 2, 3, 8))), n / 50.12
def stage_jobs(g, stage, jobs, level, out):         # g is in the menu; everything below happens in copies of this process
    for t, v in TUNE.items():
        for i, x in v.items(): g.ram[AT[t] + int(i)] = x
    for seed in sorted({s for _, _, s in jobs}):      # every seed is a round of its own from the start on, and all weapons meet the same one: only then the seeds are independent
        if os.fork(): os.wait(); continue
        r = random.Random(seed); g.run_frames(1 + 53 * seed); g.poke('rnd', *[r.randrange(256) for _ in range(4)])
        g.poke('set_level', level); g.poke('set_colour', 0); g.poke('set_stage', stage); g.tap(16)
        while g.b('state') != 1: g.run_frames(1)
        while stage < 4 and g.b('bar') < 16: g.poke('safe', 9); g.poke('music_again', 3); g.run_frames(2)      # (then a minute without the hole)
        for w, how, s in jobs:
            if s == seed and os.fork() == 0:
                r = random.Random(seed); g.poke('weapon', W_OF[w]); g.poke('heat', 0); g.poke('rnd', *[r.randrange(256) for _ in range(4)]); g.poke('ship_xh', 20); g.poke('ship_y', 130)
                os.write(out, (json.dumps([w, how, seed, stage, play(g, w, how, 1250 if how == 4 else 3006, seed, stage)]) + '\n').encode()); os._exit(0)
            if s == seed: os.wait()
        os._exit(0)
W_OF = list(range(12))
if __name__ == '__main__':
    level = {'easy': 0, 'normal': 1, 'hard': 2}[sys.argv[2] if len(sys.argv) > 2 else 'normal']; seeds = int(sys.argv[3]) if len(sys.argv) > 3 else 5; which = [int(x) for x in sys.argv[4].split(',')] if len(sys.argv) > 4 else range(12)
    many = {1: seeds, 2: seeds, 3: max(2, seeds // 2 + 1), 4: max(2, seeds // 2 + 1)}; jobs = {st: [(w, how, s) for how in ((1, 2, 3, 4) if st == 1 else (4,)) if how in HOWS for s in range(many[how]) for w in which] for st in range(5)}
    t0 = time.time(); g = Game(); WORKERS = int(os.environ.get('WORKERS', 2)); r, out = os.pipe(); order = [1, 0, 2, 3, 4]
    for k in range(WORKERS):
        if os.fork() == 0:
            for st in order:
                if os.fork() == 0: stage_jobs(g, st, [j for j in jobs[st] if j[2] % WORKERS == k], level, out); os._exit(0)
                os.wait()
            os._exit(0)
    os.close(out); res = []
    for l in os.fdopen(r): res.append(json.loads(l)); json.dump(res, open(sys.argv[1], 'w'))
    print('%d runs, %.0f s' % (len(res), time.time() - t0))
