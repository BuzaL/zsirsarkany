#!/usr/bin/env python3
"""The engine of the weapons' sounds in the game (src/music/weapon-sounds-game.s) against that of the demo (weapon-sounds.s): with many settings (lines of JSON like
tools/sounds/valasztas.json, chosen at random) both must write the same into the SID, call by call, whatever is shot, breaks or is picked up meanwhile.
    python3 test/weaponengine.py [LINES [SEED]]      (after make; ca65, gcc)
With the setting CLASSIC the game has the laser of old for every weapon: then the same as music_shot, which the demo still has.
Not compared, because it is different on purpose: version 0 in PREMIX (the laser as it was, but on the grid), and the crash of a big rock while a weapon is heard (it does not cut that off)."""
import ctypes, json, os, random, re, shutil, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [ROOT + '/tools/sounds']; os.chdir(ROOT)
import table as T, levels, choose
LINES, SEED = ([int(a) for a in sys.argv[1:]] + [24, 1][len(sys.argv) - 1:])[:2]; CALLS = 12000; bad = 0; W = tempfile.mkdtemp(prefix='engine-')
subprocess.run(['gcc', '-O2', '-w', '-shared', '-fPIC', '-o', W + '/cpu.so', HERE + '/bench/cpu6502.c'], check=True); core = ctypes.CDLL(W + '/cpu.so'); core.run.argtypes = [ctypes.c_void_p, ctypes.c_uint64]
class S(ctypes.Structure): _fields_ = [('m', ctypes.c_uint8 * 65536), ('mark', ctypes.c_uint8 * 65536)] + [(n, ctypes.c_uint8) for n in 'axysp'] + [('pc', ctypes.c_uint16), ('cyc', ctypes.c_uint64)] + [(n, ctypes.c_uint8) for n in ('d011', 'd012', 'dc00', 'dc01')] + [('bad', ctypes.c_int), ('log_n', ctypes.c_int), ('log', ctypes.c_uint16 * 4096)]
class Program:
    def __init__(self, name, memory):
        self.s = S(); self.at = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(f'{W}/{name}.lbl')}; self.most = 0
        for a in memory: b = open(f'{W}/{name}-{a:04x}.bin', 'rb').read(); self.s.m[a:a + len(b)] = b
        self.s.mark[0xfff0] = 1
    def call(self, name, a=0, x=0, y=0):
        s = self.s; s.a, s.x, s.y, s.s, s.p, s.pc = a, x, y, 0xfd, 0, self.at[name]; s.m[0x1fe], s.m[0x1ff] = 0xef, 0xff; c = s.cyc
        if core.run(ctypes.byref(s), 60000) or s.bad: raise RuntimeError(f'{name}: does not come back, at {s.pc:04x}')
        return s.cyc - c
    def writes(self): s = self.s; w = [(v >> 8, v & 255) for v in s.log[:s.log_n]]; s.log_n = 0; return w
    def poke(self, n, *v): a = self.at[n]; self.s.m[a:a + len(v)] = v
run = lambda *a: subprocess.run(a, check=True)
def link(name, memory, segments, *objects):
    open(f'{W}/{name}.cfg', 'w').write('MEMORY {\n NOWHERE: start = 0, size = $100, file = "";\n V: start = $C100, size = $0100;\n' + ''.join(f' M{a:04x}: start = {a}, size = {n}, file = "{W}/{name}-{a:04x}.bin";\n' for a, n in memory.items()) + '}\nSEGMENTS {\n MUSICENTRY: load = NOWHERE, type = rw;\n MUSICMORE: load = NOWHERE, type = ro;\n MUSICVAR: load = V, type = bss;\n' + ''.join(f' {s}: load = M{a:04x}, type = rw, optional = yes;\n' for s, a in segments) + '}\n')
    run('ld65', '-C', f'{W}/{name}.cfg', '-Ln', f'{W}/{name}.lbl', '-o', f'{W}/{name}.out', *objects); return Program(name, memory)
def both(line):
    c = json.loads(line); out, _ = choose.text(line)
    for n, t in out.items(): open(f'{W}/{n}.inc', 'w').write(t)
    game = '-D', 'WEAPON_SOUNDS', '-D', 'WS_GAME', '-I', W, '-I', 'src', '-I', 'src/music'
    for n in ('player', 'instruments'): run('ca65', '-g', *game, '-o', f'{W}/g{n}.o', f'src/music/{n}.s')
    run('ca65', '-g', *game[4:], '-o', W + '/gengine.o', 'src/music/weapon-sounds-game.s')
    new = link('game', {0x1000: 0x2000, 0x8000: 0x1000, 0xbffd: 3}, [('MUSIC', 0x1000), ('SOUND', 0x8000), ('SOUNDTAB', 0x8000), ('LATE2', 0x8000), ('EXTRA', 0x8000), ('LATE', 0x8000), ('CODE3', 0x8000), ('SOUNDJUMP', 0xbffd)], W + '/gplayer.o', W + '/ginstruments.o', 'build/data.o', 'build/lasers.o', W + '/gengine.o')
    body, options = T.game(line); open(W + '/demotab.s', 'w').write('.export ' + ', '.join(re.findall(r'^(ws_\w+):', body, re.M)) + '\n.segment "TAB"\n' + body)
    run('ca65', '-g', *(x for o in options for x in ('-D', o)), '-I', 'src', '-I', 'build', '-o', W + '/dplayer.o', 'src/music/player.s'); run('ca65', '-g', '-o', W + '/demotab.o', W + '/demotab.s')
    size = next(int(l.split(':')[1]) for l in subprocess.run(['od65', '--dump-segsize', W + '/dplayer.o'], capture_output=True, text=True).stdout.split('\n') if l.split(':')[0].strip() == 'MUSIC'); at = 0x1100 - (size - 2156)       # (the notes at their place in a page)
    old = link('demo', {at: 0x2000, 0x8000: 0x1000}, [('MUSIC', at), ('WEAPONSOUND', 0x8000), ('TAB', 0x8000)], W + '/dplayer.o', 'build/instruments.o', 'build/data.o', W + '/demotab.o')
    old.asked = set(re.findall(r'^(ws_\w+):', body, re.M))
    names = ('inst_wave', 'inst_ad', 'inst_sr', 'inst_pwspeed', 'inst_pwbase'); t = [list(old.s.m[old.at[n]:old.at[n] + 33]) for n in names]        # the demo's program changes these while it runs
    for n, b in zip(names, levels.instruments(*t, c['music'], c['chords'])): old.poke(n, *b)
    old.poke('premix_mask', *[[1, 0, 0, 0], [1, 0, 1, 0], [1, 1, 1, 0], [1, 1, 1, 0], [1, 1, 1, 0]][c['share']])
    drum = [a for a in range(old.at['borrowed'], old.at['borrowed'] + 90) if bytes(old.s.m[a:a + 2]) == b'\x09\x40']; assert len(drum) == 1; old.s.m[drum[0] + 1] = levels.drum(c['music'])
    return old, new, c
def compare(line, r):
    global bad
    old, new, c = both(line); w = [n for n in T.WEAPONS]; number = {n: k + 1 for k, n in enumerate(w)}; number.update(charge=13, tapped=11, charging=14); shots = n_calls = 0; more = []
    for tune in r.sample(range(5), 3) + [r.choice([5, 6, 7])]:
        mode = 0 if c['share'] == 4 else r.choice((1, 1, 0)); scale = r.choice((0, 0, 40, 128, 250)) if tune == 2 else 0
        for p in (old, new): p.poke('shot_mode', mode); p.call('music_part', tune); p.poke('music_scale', scale)
        assert old.writes() == new.writes()
        for k in range(CALLS // 4):
            cost = []
            for p in (old, new): p.cost = 0
            if r.random() < .06:
                n, d = r.choice([n for n in number if 'ws_' + n in old.asked]), r.randrange(2); shots += 1
                if mode: a = old.at['ws_' + n]; old.cost += old.call('weapon_shot', a & 255, d, a >> 8); new.cost += new.call('weapon_shot', number[n] | 128 * d)
                else: d = r.randrange(1, 4); old.cost += sum(old.call('music_shot', k) for k in (0, 1) if d >> k & 1); new.cost += new.call('weapon_shot', d)
            if r.random() < .02: b = r.choice((1, 2, 3, 8, 9)); [p.call('music_boom', b) for p in (old, new)]
            if r.random() < .006: b = r.choice((0, 1, 2, 3)); [p.call('sfx_play', b) for p in (old, new)]
            for p in (old, new): p.cost += p.call('music_play'); p.most = max(p.most, p.cost)
            a, b = old.writes(), new.writes(); n_calls += 1; more.append(new.cost - old.cost)
            if a != b: bad += 1; d = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b))); print(f'WRONG tune {tune}, mode {mode}, scale {scale}, call {k}: demo {a[d:d + 3]}, game {b[d:d + 3]}\n      {line}'); return
    print(f'ok    {n_calls} calls, {shots} shots: the same. Longest call {old.most} -> {new.most} cycles, on average {sum(more) / len(more):+.0f}: {json.dumps({k: v for k, v in c.items() if k not in ("zs", "v", "versions")})}', flush=True)
def any_line(r):
    own = {w: r.randrange(-8, 9) for w in r.sample(T.WEAPONS, r.randrange(4))}
    return json.dumps(dict(zs='weapon-sounds', v=3, versions={w: r.choice((1, 2, 3, 1, 2, 3, 1, 2, 3, 0, *(['cone0', 'gun2'] * (w != 'charge')))) for w in T.WEAPONS}, own={w: n for w, n in own.items() if n}, music=r.choice((15, 15, r.randrange(3, 16))), chords=r.choice((10, r.randrange(1, 16))), shot=r.choice((15, 15, r.randrange(1, 16))), share=r.randrange(5), duck=r.randrange(2), tuned=r.randrange(2), grid=r.randrange(2)))
if __name__ == '__main__':
    r = random.Random(SEED); lines = [open('tools/sounds/valasztas.json', encoding='utf-8').read().strip()]
    try:
        while len(lines) <= LINES:
            l = any_line(r)
            try: choose.text(l); lines.append(l)
            except SystemExit: pass          # (more bytes than the disk has room for)
        for l in lines: compare(l, r)
    finally: shutil.rmtree(W)
    print(bad, 'wrong'); sys.exit(bad > 0)
