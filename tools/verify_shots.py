# Checks the player call by call on a 6502 simulator: the three laser sounds, looping parts, CPU time.
#   python3 tools/verify_shots.py [old.sid]     with an older .sid the song must match it write for write
import sys, json, subprocess, numpy as np
sys.stdout.reconfigure(line_buffering=True)
from py65.devices.mpu6502 import MPU
CALL_MS = 63 * 156 / 985.248; AUTOFIRE = 26; STEP = 7; MODES = ('classic', 'premix', 'inmix')
INIT, PLAY, SFX, SHOT, PART = 0x1000, 0x1003, 0x1006, 0x1009, 0x100c
LAB = {l.split()[2][1:]: int(l.split()[1], 16) for l in open('build/sid.lbl')}
SONG = json.loads(subprocess.run(['node', '-e', "const S=require('./tools/song.js');console.log(JSON.stringify({sec:S.SONG.sections,bars:S.SONG.bars.length,parts:S.PARTS.map(p=>p.from)}))"], capture_output=True, text=True, check=True).stdout)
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
    for n in range(3):
        q.call(INIT); r = Player('build/zsirsarkany.sid'); r.mode(n); r.call(INIT); bad = [i for i in range(N) if r.play()[1] != q.play()[1]]
        check(not bad and r.var('shot_mode') == n, f'{MODES[n]}: without shots every SID write equals {sys.argv[1]} {bad[:5]}')
    q.call(INIT); r.mode(0); r.call(INIT); bad = []
    for i in range(N):
        if i % 37 in (0, 11): q.call(SFX, 3); r.call(SHOT)
        if r.play()[1] != q.play()[1]: bad.append(i)
    check(not bad, f'classic: with shots every SID write equals the old sfx_play(3) {bad[:5]}')

# --- one shot from every call of the song ----------------------------------------------
def shooting():  # which voices play the laser now
    return {v for v in (0, 1) if p.var('prog', v) == 4} | ({1} if p.var('shot_slice') else set())
sections = [(s['feel'], s['from'], (SONG['sec'][i + 1]['from'] if i + 1 < len(SONG['sec']) else SONG['bars'])) for i, s in enumerate(SONG['sec'])]
AFTER = 60; bare = {i for i in range(N) if any(p == 4 for p in [state[i][0][LAB['prog'] + 1 - 0xcf00]])}  # the song's own zaps
def same(a, b, v):  # both silent, or the same pitch, control and envelope
    return not (a[7*v+4] | b[7*v+4]) & 1 or a[7*v:7*v+2] + a[7*v+4:7*v+7] == b[7*v:7*v+2] + b[7*v+4:7*v+7]
print(f'\nOne shot, fired at every {STEP}th call of the song: ms from fire to sound')
for n, name in enumerate(MODES):
    late = {}; onlead = {}; hurt = []; lost = []; cut = []; top = 0
    for i in range(0, N - AFTER, STEP):
        if i in bare: continue
        p.load(state[i]); p.mode(n); p.call(SHOT); start = None
        feel = next(f for f, a, b in sections if a <= bar[i] < b)
        for k in range(AFTER):
            j = i + k; c, _ = p.play(); top = max(top, c); on = shooting(); r = p.sid()
            if start is None and on and j not in bare:
                start = k; late.setdefault(feel, []).append(k * CALL_MS); onlead.setdefault(feel, []).append(0 in on)
                if n == 2 and 1 in on and ctl[j][1] and not p.var('seam'): cut.append(j)
            if ctl[j][0] and not same(r, ref[j], 0): hurt.append(j)
        if start is None: lost.append(i)
        if not all(same(r, ref[j], v) for v in range(3)): hurt.append(('end', i))
    a = [x for l in late.values() for x in l]
    print(f'{name:8} min {min(a):.0f} avg {np.mean(a):.0f} max {max(a):.0f} | avg/max by section: ' + ', '.join(f"{f} {np.mean(l):.0f}/{max(l):.0f}" + (f' ({np.mean(onlead[f]):.0%} on lead)' if any(onlead[f]) else '') for f, l in late.items()))
    check(not lost, f'{name}: every shot sounds {lost[:5]}')
    check(not hurt, f'{name}: lead notes untouched; {AFTER} calls later pitch, gates and envelopes are the song\'s own {hurt[:5]}')
    if n == 2: check(not cut, f'inmix: never starts inside an arpeggio note {cut[:5]}')
    print(f'      music_play with a shot: max {top} cycles')

# --- autofire through the whole song ----------------------------------------------------
notes = []  # arpeggio notes as spans of calls, without the song's own zaps
for i in range(N):
    if not ctl[i][1]: continue
    f = ref[i][7:9]
    if notes and notes[-1][1] == i and notes[-1][2] == f: notes[-1][1] = i + 1
    else: notes.append([i, i + 1, f])
print(f'\nAutofire, a shot every {AUTOFIRE} calls, 4 offsets: arpeggio notes still heard (20 ms or more of the note) / share of its time')
for n, name in enumerate(MODES):
    heard = {}; time = {}; cs = []; tune = []; fired = sounded = 0
    for offset in (0, 7, 13, 20):
        p.mode(n); p.call(INIT); regs = []; last = set()
        for i in range(N):
            if i % AUTOFIRE == offset: p.call(SHOT); fired += 1
            step = p.var('shot_step')
            cs.append(p.play()[0]); regs.append(p.sid()); on = shooting()
            first = (n == 1 and p.var('shot_pos') == 1 and p.var('shot_slice') and not last == {'s'}) or (n != 1 and any(p.var('prog', v) == 4 and p.var('prog_pos', v) == 2 for v in (0, 1)) and i not in bare)
            if n == 1 and p.var('shot_slice') and ctl[i][1]:  # semitones between the slice and the note it replaces
                f = [a[7] + 256 * a[8] for a in (regs[i], ref[i])]; tune.append((p.var('shot_step') == step, 12 * np.log2(f[0] / f[1]) % 12))
            sounded += bool(first); last = {'s'} if n == 1 and p.var('shot_pos') == 1 and p.var('shot_slice') else set()
        for a, b, f in notes:
            feel = next(x for x, s, e in sections if s <= bar[a] < e); k = sum(regs[i][7:9] == f and regs[i][11] & 1 for i in range(a, b))
            heard.setdefault(feel, []).append(k >= 2); time.setdefault(feel, []).append(k / (b - a))
    print(f'{name:8} ' + ', '.join(f'{f} {np.mean(heard[f]):.0%}/{np.mean(time[f]):.0%}' for f in heard) + f' | {sounded} of {fired} shots | cycles mean {np.mean(cs):.0f} max {max(cs)}')
    if tune: held = [t for k, t in tune if k]; check(all(min(t, 12 - t) < 0.1 for t in held), f'premix: slices settle on an octave of the arpeggio note ({len(held) / len(tune):.0%} of their time)')
    p.mode(n); p.call(INIT); bad = 0; rng = np.random.default_rng(1); shots = set(np.cumsum(rng.integers(3, 40, N // 3))); quiet = -99
    for i in range(N):
        if i in shots: p.call(SHOT); quiet = i
        p.play()
        if i - quiet > 35: bad += not all(same(p.sid(), ref[i], v) for v in range(3))
        if ctl[i][0]: bad += not same(p.sid(), ref[i], 0)
    check(not bad, f'{name}: irregular fire (every 3-40 calls) leaves lead and pauses intact {bad}')

# --- rests that INMIX could use -----------------------------------------------------------
print('\nRests per section (voice 2 = arpeggio, voice 1 = lead): number, longest wait between them')
for feel, a, b in sections:
    span = [i for i in range(N) if a <= bar[i] < b]; out = []
    for v in (1, 0):
        on = [ctl[i][2 * v] for i in span]; starts = [k for k in range(len(on)) if not on[k] and (k == 0 or on[k-1])]
        longest = max((len(x) for x in ''.join('x' if g else ' ' for g in on).split()), default=0)
        out.append(f'voice {v+1}: {len(starts)} rests, {np.mean([not x for x in on]):.0%} of the time, up to {longest * CALL_MS / 1000:.2f} s without one')
    print(f'{feel:8} ' + '; '.join(out))

# --- looping parts --------------------------------------------------------------------------
print(); ends = SONG['parts'][1:] + [SONG['bars']]
for k, (a, b) in enumerate(zip(SONG['parts'], ends)):
    p.mode(0); p.call(PART, k); seq = []; length = sum(a <= x < b for x in bar)
    for i in range(int(length * 2.2)):
        p.play(); x = p.var('music_bar')
        if not seq or seq[-1] != x: seq.append(x)
    want = (list(range(a, b)) * 3)[:len(seq)]
    check(seq == want and len(seq) > b - a, f'part {k + 1} loops bars {a}-{b - 1} ({length * CALL_MS / 1000:.1f} s)')
print('\nALL OK' if not failures else f'\n{len(failures)} PROBLEMS'); sys.exit(bool(failures))
