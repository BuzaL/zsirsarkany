# Checks the player call by call on a 6502 simulator: the two laser sounds, looping parts, CPU time.
#   python3 tools/verify_shots.py [old.sid]     with an older .sid the song must match it write for write
import sys, json, subprocess, numpy as np
sys.stdout.reconfigure(line_buffering=True)
from py65.devices.mpu6502 import MPU
CALL_MS = 63 * 156 / 985.248; AUTOFIRE = 26; STEP = 11; MODES = ('classic', 'premix')
INIT, PLAY, SFX, SHOT, PART = 0x1000, 0x1003, 0x1006, 0x1009, 0x100c
LAB = {l.split()[2][1:]: int(l.split()[1], 16) for l in open('build/sid.lbl')}
SONG = json.loads(subprocess.run(['node', '-e', "const S=require('./tools/song.js');console.log(JSON.stringify({sec:S.SONG.sections.filter(s=>s.from<S.MAIN_BARS),bars:S.MAIN_BARS,parts:S.PARTS}))"], capture_output=True, text=True, check=True).stdout)
failures = []
def check(ok, text):
    print(('ok    ' if ok else 'WRONG ') + text)
    if not ok: failures.append(text)

class Memory(list):
    def __init__(self): super().__init__([0] * 65536); self.log = []
    def __setitem__(self, a, v):
        list.__setitem__(self, a, v)
        if 0xd400 <= a <= 0xd418: self.log.append((a - 0xd400, v))
class Player:
    def __init__(self, sid):
        d = open(sid, 'rb').read()[0x7e:]; self.m = MPU(); self.mem = self.m.memory = Memory(); list.__setitem__(self.mem, slice(0x1000, 0x1000 + len(d)), d)
    def call(self, at, a=0):
        m = self.m; m.pc = at; m.a = a; m.sp = 0xfd; list.__setitem__(self.mem, slice(0x1fe, 0x200), [0xfe, 0xff]); c = m.processorCycles
        while m.pc != 0xffff and m.processorCycles - c < 20000: m.step()
        return m.processorCycles - c
    def play(self):  # one call: cycles and everything written to the SID
        self.mem.log.clear(); c = self.call(PLAY); return c, tuple(self.mem.log)
    def var(self, name, i=0): return self.mem[LAB[name] + i]
    def sid(self): return tuple(self.mem[0xd400:0xd419])
    def save(self): return self.mem[0xcf00:0xd000], self.mem[0xd400:0xd419]
    def load(self, s): list.__setitem__(self.mem, slice(0xcf00, 0xd000), s[0]); list.__setitem__(self.mem, slice(0xd400, 0xd419), s[1])
    def mode(self, n): self.mem[LAB['shot_mode']] = n

# --- the song alone: reference registers, one saved state per call -------------------
p = Player('build/zsirsarkany.sid'); p.call(INIT); ref = []; state = []; log = []; bar = []; cyc = []; ctl = []
while True:
    s = p.save(); c, w = p.play()
    if bar and p.var('music_bar') == 0 and bar[-1] > 0: break  # looped
    state.append(s); ref.append(p.sid()); log.append(w); bar.append(p.var('music_bar')); cyc.append(c)
    ctl.append((p.var('gate'), p.var('gate', 1) and not p.var('prog', 1), p.var('gate', 1)))  # is the lead, the arpeggio playing a note?
N = len(ref); print(f'whole song: {N} calls of {CALL_MS:.2f} ms, {bar[-1] + 1} bars, cycles mean {np.mean(cyc):.0f} max {max(cyc)}')
if len(sys.argv) > 1:
    q = Player(sys.argv[1])
    for n in range(2):
        q.call(INIT); r = Player('build/zsirsarkany.sid'); r.mode(n); r.call(INIT); bad = [i for i in range(N) if r.play()[1] != q.play()[1]]
        check(not bad and r.var('shot_mode') == n, f'{MODES[n]}: without shots every SID write equals {sys.argv[1]} {bad[:5]}')
    q.call(INIT); r.mode(0); r.call(INIT); bad = []; soft = lambda w: [(a, v & 15 if a == 13 else v) for a, v in w]
    for i in range(N):
        if i % 37 in (0, 11): q.call(SFX, 3); r.call(SHOT, 0)
        if soft(r.play()[1]) != soft(q.play()[1]): bad.append(i)
    check(not bad, f'classic: player 1 writes what the old sfx_play(3) wrote, only louder {bad[:5]}')

# --- one shot from many calls of the song ----------------------------------------------
LASER = range(7, 10)  # values of prog: the effects 6-8 in instruments.s
sections = [(s['feel'], s['from'], (SONG['sec'][i + 1]['from'] if i + 1 < len(SONG['sec']) else SONG['bars'])) for i, s in enumerate(SONG['sec'])]
AFTER = 60
def same(a, b, v):  # both silent, or the same pitch, control and envelope
    return not (a[7*v+4] | b[7*v+4]) & 1 or a[7*v:7*v+2] + a[7*v+4:7*v+7] == b[7*v:7*v+2] + b[7*v+4:7*v+7]
is_shot = lambda r: r[7] == 0 and r[9] == 0 and r[10] == 8  # an effect's line on voice 2
print(f'\nShots fired at every {STEP}th call of the song')
for n, name in enumerate(MODES):
    for who, players in (('player 1', (0,)), ('player 2', (1,)), ('both', (0, 1))):
        late = []; length = []; hurt = []; lost = []; cut = []; wrong = []; top = 0; turns = [0, 0]
        for i in range(0, N - AFTER, STEP):
            p.load(state[i]); p.mode(n); [p.call(SHOT, k) for k in players]; start = end = None
            for k in range(AFTER):
                j = i + k; c, w = p.play(); top = max(top, c); on = p.var('prog', 1) in LASER; r = p.sid()
                if on and start is None: start = k; late.append(k * CALL_MS)
                if on: end = k; shot = is_shot(r); turns[shot] += 1
                if on and not shot and ctl[j][1] and r[7:9] != ref[j][7:9]: wrong.append(j)  # an arpeggio slice with another note
                if on and n and k > start and ctl[j][1] and any(a == 11 and not v & 1 for a, v in w): cut.append(j)
                if not same(r, ref[j], 0) or not same(r, ref[j], 2): hurt.append(j)
            if start is None: lost.append(i)
            else: length.append((end - start + 1) * CALL_MS)
            if not same(r, ref[j], 1) or p.var('shot_mix') or r[13] != ref[j][13] and ctl[j][1]: hurt.append(('end', i))
        print(f'{name:8} {who:8} fire to sound max {max(late):.0f} ms, length {np.mean(length):.0f} ms, shot {turns[1] / sum(turns):.0%} of the calls, music_play max {top} cycles')
        lost = [i for i in lost if not state[i + 1][0][LAB['prog'] + 1 - 0xcf00] == 4]  # the song's own zap began in the same call
        check(not lost, f'{name} {who}: every shot sounds {lost[:5]}')
        check(not hurt, f'{name} {who}: other voices untouched, the arpeggio back in place {hurt[:5]}')
        if n: check(not cut, f'premix {who}: the gate stays on from slice to slice {cut[:5]}'); check(not wrong, f'premix {who}: the slices play the arpeggio\'s note of that moment {wrong[:5]}')

# --- autofire through the whole song ----------------------------------------------------
notes = []  # arpeggio notes as spans of calls, without the song's own zaps
for i in range(N):
    if not ctl[i][1]: continue
    f = ref[i][7:9]
    if notes and notes[-1][1] == i and notes[-1][2] == f: notes[-1][1] = i + 1
    else: notes.append([i, i + 1, f])
print(f'\nAutofire, a shot every {AUTOFIRE} calls: arpeggio notes still heard (10 ms / 20 ms or more of the note) / share of its time')
for n, name in enumerate(MODES):
    for who, delays in (('one player', (0,)), ('two at once', (0, 0)), ('two, half apart', (0, 13))):
        heard = {}; more = {}; time = {}; cs = []
        for offset in (0, 7, 13, 20):
            p.mode(n); p.call(INIT); regs = []
            for i in range(N):
                for k, d in enumerate(delays):
                    if (i - d) % AUTOFIRE == offset: p.call(SHOT, k)
                cs.append(p.play()[0]); regs.append(p.sid())
            for a, b, f in notes:
                feel = next(x for x, s, e in sections if s <= bar[a] < e); k = sum(regs[i][7:9] == f and regs[i][11] & 1 for i in range(a, b))
                heard.setdefault(feel, []).append(k >= 1); more.setdefault(feel, []).append(k >= 2); time.setdefault(feel, []).append(k / (b - a))
        print(f'{name:8} {who:16}' + ', '.join(f'{f} {np.mean(heard[f]):.0%}/{np.mean(more[f]):.0%}/{np.mean(time[f]):.0%}' for f in heard) + f' | cycles mean {np.mean(cs):.0f} max {max(cs)}')
    p.mode(n); p.call(INIT); bad = []; rng = np.random.default_rng(1); shots = {int(k): int(v) for k, v in zip(np.cumsum(rng.integers(3, 40, N // 3)), rng.integers(0, 2, N // 3))}; quiet = 0
    for i in range(N):
        if i in shots: p.call(SHOT, shots[i]); quiet = i
        p.play()
        if not all(same(p.sid(), ref[i], v) for v in ((0, 1, 2) if i - quiet > 30 else (0, 2))): bad.append(i)
    check(not bad, f'{name}: irregular fire of two players leaves the other voices and the pauses intact {bad[:5]}')

# --- looping parts --------------------------------------------------------------------------
print()
for k, part in enumerate(SONG['parts']):
    a, loop, b = part['from'], part['loop'], part['end']; p.mode(0); p.call(PART, k); seq = []; calls = 0
    while len(seq) < (b - a) + (b - loop) + 2:
        p.play(); calls += 1; x = p.var('music_bar')
        if not seq or seq[-1] != x: seq.append(x)
    want = (list(range(a, b)) + list(range(loop, b)) * 2)[:len(seq)]
    check(seq == want, f"part {k + 1} ({part['id']}) plays bars {a}-{b - 1}" + (f', then goes round from {loop}' if loop > a else ' in a loop'))
print('\nALL OK' if not failures else f'\n{len(failures)} PROBLEMS'); sys.exit(bool(failures))
