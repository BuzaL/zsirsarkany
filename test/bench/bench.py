# Fixed-load benchmark and equality test on a 6502 simulator (no lost frames, no bus stealing, no interrupts,
# so both builds play exactly the same game).
#   bench.py NEW.prg [OLD.prg]     cycles of every part of play_frame in several scenes; with OLD also
#                                  compares the game's variables, the sprite buffers and the screen every frame
import sys, os, ctypes, subprocess, random, collections
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); lib = '/tmp/cpu6502.so'
if not os.path.exists(lib) or os.path.getmtime(lib) < os.path.getmtime(here + '/cpu6502.c'):
    subprocess.run(['gcc', '-O2', '-w', '-shared', '-fPIC', '-o', lib, here + '/cpu6502.c'], check=True)
core = ctypes.CDLL(lib)
class S(ctypes.Structure):
    _fields_ = [('m', ctypes.c_uint8 * 65536), ('mark', ctypes.c_uint8 * 65536)] + [(n, ctypes.c_uint8) for n in 'axysp'] + [('pc', ctypes.c_uint16), ('cyc', ctypes.c_uint64)] + [(n, ctypes.c_uint8) for n in ('d011', 'd012', 'dc00', 'dc01')] + [('bad', ctypes.c_int), ('log_n', ctypes.c_int), ('log', ctypes.c_uint16 * 4096)]
core.run.argtypes = [ctypes.c_void_p, ctypes.c_uint64]
class Cpu:
    def __init__(self): self.s = S(); self.s.d011 = 0x1b
PARTS = ['play_frame', 'ships_update', 'beams_update', 'big_spawn', 'rocks_update', 'rocks_hits', 'stars_update', 'hole_update', 'pebbles_update', 'frame_done']
class Game(Cpu):
    def __init__(self, prg):
        super().__init__(); d = open(prg, 'rb').read(); a = d[0] | d[1] << 8; s = self.s
        s.m[a:a + len(d) - 2] = d[2:]; lbl = prg.replace('-raw.prg', '.lbl')
        self.at = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(lbl)}
        s.dc00 = s.dc01 = 0xff; s.pc = self.at['start']; self.until('main'); self.mus = []
    def until(self, *names):
        marks = [self.at[n] for n in names]; s = self.s
        for a in marks: s.mark[a] = 1
        r = core.run(ctypes.byref(s), 400000)
        for a in marks: s.mark[a] = 0
        if r or s.bad: raise RuntimeError(f'run {r} bad {s.bad} pc {s.pc:04x}')
        return names[marks.index(s.pc)]
    def call(self, name, a=0):
        s = self.s; keep = s.pc, s.a, s.x, s.y, s.s, s.p; c = s.cyc
        s.m[0x100 + s.s] = 0xff; s.m[0xff + s.s] = 0xef; s.s -= 2; s.a = a; s.pc = self.at[name]; s.mark[0xfff0] = 1
        r = core.run(ctypes.byref(s), 100000); s.mark[0xfff0] = 0
        if r or s.bad: raise RuntimeError(f'{name} {r} {s.bad} {s.pc:04x}')
        c = s.cyc - c; s.pc, s.a, s.x, s.y, s.s, s.p = keep; return c
    def b(self, n, i=0): return self.s.m[self.at[n] + i]
    def mem(self, n, k): a = self.at[n]; return bytes(self.s.m[a:a + k])
    def poke(self, n, *v): a = self.at[n]; self.s.m[a:a + len(v)] = v
    def irq(self):                               # what the interrupts do during a frame, without the band changes
        m = self.s.m; c = [0, 0]
        for k in (0, 1):
            snd = self.b('sound')
            if snd < 128: self.call('music_shot' if snd == 3 else 'sfx_play', snd); self.poke('sound', 255)
            c[k] = self.call('music_play')
        self.poke('front', self.b('front') ^ 32); self.poke('ready', 0); self.poke('frame', (self.b('frame') + 1) & 255); self.mus += c
    def frame(self, j1=0, j2=0):                 # cycles of every part, or None outside the game
        s = self.s; s.dc00, s.dc01 = 0xff ^ j1, 0xff ^ j2
        self.until('read_input'); n = self.until('play_frame', 'frame_done'); out = None
        if n == 'play_frame':
            out = {}; last = n; c = s.cyc
            while last != 'frame_done':
                n = self.until(*PARTS[PARTS.index(last) + 1:]); out[last] = s.cyc - c; c = s.cyc; last = n
        self.until('main'); self.irq(); return out
    def begin(self, players, rnd, seed, shot=0):
        for _ in range(8): self.frame()
        self.poke('set_players', players - 1); self.poke('set_shot', shot); self.poke('rnd', *seed); self.frame(16); self.poke('round', rnd)
    def dense(self):                             # more rocks and pebbles than the level ever asks for
        self.poke('lv_step', *[4] * 6); self.poke('lv_pebbles', *[1] * 6); self.poke('lv_big', *[40] * 4)

# (name, dense, players, round, first bar measured, frames)
SCENES = [('level, 1 player', 0, 1, 0, 0, 2700), ('level, 2 players round 5', 0, 2, 4, 0, 2700), ('dense, 1 player', 1, 1, 4, 4, 2700), ('dense, 2 players', 1, 2, 4, 4, 2700)]
R = 30
LOGIC = [('r_kind', R), ('r_xl', R), ('r_xh', R), ('r_vl', R), ('r_vh', R), ('r_y', R), ('r_cy', R), ('r_frame', R), ('r_ptr', R), ('r_col', R), ('big_hp', 3), ('big_flash', 3),
         ('bm_on', 4), ('bm_tail', 4), ('bm_end', 4), ('pb_on', 16), ('pb_x', 16), ('pb_y', 16), ('pb_dy', 16), ('score', 3), ('grease', 2), ('rnd', 4), ('ship_xh', 2), ('ship_y', 2), ('ship_mode', 2),
         ('safe', 2), ('flying', 1), ('part', 1), ('big_wanted', 1), ('st_col', 24), ('st_frac', 24)]
def pilot(rng, hold):                            # random but smooth flying, mostly firing
    if hold[0] == 0: hold[:] = [rng.randrange(4, 30), rng.choice([0, 1, 2, 4, 8, 5, 6, 9, 10]) | (16 if rng.random() < .8 else 0)]
    hold[0] -= 1; return hold[1]
def scene(new, old, sc, seed, tolerate=()):
    name, dense, players, rd, bar, frames = sc; games = [Game(new)] + ([Game(old)] if old else []); rng = random.Random(seed); h = [[0, 0], [0, 0]]
    sd = [rng.randrange(256) for _ in range(4)]; diffs = collections.Counter(); first = {}; early = {}; T = [collections.defaultdict(list) for _ in games]; load = []
    for g in games:
        g.begin(players, rd, sd)
        if dense: g.dense()
        g.mus.clear()
    for f in range(frames):
        j = pilot(rng, h[0]), pilot(rng, h[1]); outs = []
        for g, t in zip(games, T):
            g.poke('grease', 3, 3); o = g.frame(*j); outs.append(o)
            if o and g.b('music_bar') >= bar and g.b('flying'):
                for k, v in o.items(): t[k].append(v)
                t['whole frame'].append(sum(o.values()))
        if outs[0] is None: break
        g = games[0]; load.append((sum(1 for v in g.mem('r_kind', R) if v), sum(g.mem('pb_on', 16)), sum(g.mem('bm_on', 4))))
        if old:
            a, b = games
            for n, k in LOGIC:
                x, y = (g.mem(n, k) if n in g.at else b'' for g in games)
                if n == 'st_frac' and ('star_char' in a.at) != ('star_char' in b.at): x = bytes(255 - v for v in x)   # counts the other way since the stars got their own code
                if n in ('r_frame', 'r_ptr', 'r_cy'): kd = b.mem('r_kind', R); x, y = ([v for v, q in zip(z, kd) if q] for z in (x, y))   # free slots do not matter
                if n == 'r_col': continue                    # may be missing: b_col is what counts
                if x and y and n not in tolerate and x != y: diffs[n] += 1; first.setdefault(n, f)
            for n, at, k, mask in (('screen', 0x6000, 1000, 255), ('colours', 0xd800, 1000, 15), ('d018/charset', 0x4000, 0x2000, 255)):
                if n[0] == 'd' and f % 50: continue
                x, y = (np.frombuffer(bytes(q.s.m[at:at + k]), np.uint8) & mask for q in games)
                if n == 'colours': v = np.frombuffer(bytes(a.s.m[0x6000:0x63e8]), np.uint8) != 0; x, y = x * v, y * v   # colour of an empty cell does not show
                k = int((x != y).sum())
                if k: diffs[n] += k; first.setdefault(n, f)
            fr = a.b('front')                    # the half just finished, as the interrupts will show it
            for n in ('b_y', 'b_x', 'b_ptr', 'b_col'):
                p, q = (np.frombuffer(g.mem(n, 64)[fr:fr + R], np.uint8) for g in games); on = np.frombuffer(b.mem('b_y', 64)[fr:fr + R], np.uint8) != 0
                w = (p != q) & (on if n != 'b_y' else True); k = int(w.sum())
                if n == 'b_col':                 # new colours may show one frame early, but never a wrong one
                    k = sum(1 for i, v in early.items() if on[i] and q[i] != v); early = {int(i): int(p[i]) for i in np.nonzero(w)[0]}
                if k: diffs[n] += k; first.setdefault(n, f)
            for i in range(6):
                y = b.mem('b_y', 64)[fr + i * 5:fr + i * 5 + 5]; m = 7 | sum(8 << s for s in range(5) if y[s])
                if (a.b('b_msb', fr + i * 5) ^ b.b('b_msb', fr + i * 5)) & m: diffs['b_msb'] += 1; first.setdefault('b_msb', f)
    return T, [g.mus for g in games], load, {k: (diffs[k], 'first frame', first[k]) for k in diffs}
def main():
    new = sys.argv[1]; old = sys.argv[2] if len(sys.argv) > 2 else None
    print('cycles without bus stealing; mean / 99% / max' + (', new against old' if old else ''))
    for i, sc in enumerate(SCENES):
        T, mus, load, diffs = scene(new, old, sc, 7 + i); l = np.array(load); print(f'\n--- {sc[0]}: {len(load)} frames, on average {l[:,0].mean():.1f} rocks, {l[:,1].mean():.1f} pebbles, {l[:,2].mean():.1f} beams (most {l[:,0].max()}, {l[:,1].max()}, {l[:,2].max()})')
        for t, m in zip(T, mus): t['music, 2 calls'] = [a + b for a, b in zip(m[::2], m[1::2])]; t['music, 1 call'] = m
        for k in PARTS[:-1] + ['whole frame', 'music, 2 calls', 'music, 1 call']:
            f = lambda t: f'{np.mean(t[k]):7.0f} {np.percentile(t[k], 99):7.0f} {max(t[k]):7d}'
            print(f'{k:16}', '   |   '.join(f(t) for t in T), f'   {np.mean(T[0][k]) / np.mean(T[1][k]) - 1:+.0%}' if old else '')
        if old: print('differences:', diffs or 'none')
if __name__ == '__main__': main()
