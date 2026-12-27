# Builds every version of the tunes and of the explosions into out/: one .sid each for victory, menu, lead-in and
# explosions (three versions = three songs in it), and an MP3 of every version, all equally loud.
#   python3 tools/variants.py [win|menu|lead|boom ...] [--sid]     --sid: no MP3s
# Each version is the same block that the game gets, only linked to an address of its own.
import subprocess, os, sys, re, numpy as np, soundfile as sf
from scipy import signal
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')); W = 'build/variants'; os.makedirs(W, exist_ok=True); SR = 44100
GROUPS = {'win': ('gyozelem', 'WIN_TUNE', 0, 'Zsirsarkany gyozelem', 75), 'menu': ('menu', 'MENU_TUNE', 1, 'Zsirsarkany menu', 90),
          'lead': ('felvezeto', 'LEAD_IN', 2, 'Zsirsarkany felvezeto', 0), 'boom': ('robbanas', 'EXPLOSIONS', 3, 'Zsirsarkany robbanas', 0)}
CONFIG = open('src/config.inc').read()
chosen = {k: int(re.search(rf'^{k}\s*=\s*(\d+)', CONFIG, re.M)[1]) for k in ('LEAD_IN', 'WIN_TUNE', 'MENU_TUNE', 'EXPLOSIONS')}
def run(*a, env=None, out=None):
    r = subprocess.run([str(x) for x in a], capture_output=True, text=True, env={**os.environ, **{k: str(v) for k, v in (env or {}).items()}})
    if r.returncode: raise SystemExit(f'{" ".join(map(str, a))}\n{r.stderr}')
    if out: open(out, 'w').write(r.stdout)
    return r
S1, S2, SMALL, MEDIUM, BIG, BLIP = 1, 2, 4, 8, 16, 32
def script():  # when does what happen, in calls (10 ms) from the first bar of the part
    calm = [(60, S1), (170, S2), (300, SMALL), (400, SMALL), (520, MEDIUM), (660, MEDIUM), (820, BIG), (1000, BIG)]
    for t, what in ((1200, SMALL), (1340, MEDIUM)): calm += [(t, S1), (t + 16, what)]
    calm += [(1490, S1), (1506, BLIP), (1516, S1), (1532, BLIP), (1542, S1), (1558, BIG), (1720, SMALL), (1790, MEDIUM), (1880, BIG), (1905, SMALL), (1990, S1 | S2)]
    fight = [(t, S1) for t in range(20, 900, 26)] + [(t, S2) for t in range(140, 1500, 26)] + [(t, S1) for t in range(1010, 2060, 26)]
    fight += [(60, SMALL), (112, MEDIUM), (165, SMALL), (232, BIG), (262, SMALL), (300, MEDIUM), (390, SMALL), (430, SMALL), (500, MEDIUM), (508, SMALL), (590, BIG), (640, MEDIUM), (760, SMALL),
              (800, MEDIUM), (870, SMALL), (930, SMALL), (985, BIG), (1000, SMALL), (1100, MEDIUM), (1150, MEDIUM), (1230, SMALL), (1290, BIG), (1310, BIG), (1420, SMALL), (1470, MEDIUM), (1530, SMALL),
              (1570, SMALL), (1610, SMALL), (1680, MEDIUM), (1740, BIG), (1770, MEDIUM), (1775, SMALL), (1890, SMALL), (1950, MEDIUM), (2010, SMALL)]
    out = f'FIRST = {FIRST}\n'
    for name, ev in (('half0', calm), ('half1', fight)): out += table(name, ev)
    return out
FIRST = 20
def table(name, ev):
    times = {}
    for t, w in ev: times[t] = times.get(t, 0) | w
    out = f'{name}:\n'; keys = sorted(times); now = FIRST
    rows = []; 
    if keys[0] > now: rows.append([0, now])
    rows += [[times[t], t] for t in keys]
    for i, (w, t) in enumerate(rows):
        gap = rows[i + 1][1] - t if i + 1 < len(rows) else 0
        while gap > 255: out += f'  .byte {w}, 200\n'; w = 0; gap -= 200
        out += f'  .byte {w}, {gap}\n'
    return out
def version(what, base, bss, choice, name, defs=()):  # one block at an address of its own; returns the addresses of init and play
    env = {**chosen, **choice}; d = [x for k, v in env.items() for x in ('-D', f'{k}={v}')] + [x for k in defs for x in ('-D', k)]
    run('node', 'tools/song2sid.js', env=env, out=f'{W}/data.s'); run('node', 'tools/song2sid.js', '--inc', f'{W}/song.inc', env=env)
    open(f'{W}/script.inc', 'w').write(script() if what == 3 else f'FIRST = {FIRST}\n' + table('half0', [(100 * k + 40, 4 << k) for k in range(3)] + [(340 + 100 * k, 1 << k) for k in range(2)]) + table('half1', [(20, 0)]))
    for f, src in (('player', 'src/music/player.s'), ('instruments', 'src/music/instruments.s'), ('data', f'{W}/data.s'), ('demo', 'tools/demo.s')):
        run('ca65', '-g', *d, '-D', f'WHAT={what}', '-I', W, '-I', 'src', '-o', f'{W}/{f}.o', src)
    cfg = open('cfg/sid.cfg').read().replace('start = $1000', f'start = ${base:04x}').replace('start = $CF00', f'start = ${bss:04x}').replace('file = %O;\n  MUSIC', 'file = "";\n  MUSIC').replace('load = HEADER,', 'load = HEADER, optional = yes,')
    open(f'{W}/v.cfg', 'w').write(cfg)
    run('ld65', '-C', f'{W}/v.cfg', '-Ln', f'{W}/{name}.lbl', '-o', f'{W}/{name}.bin', *(f'{W}/{f}.o' for f in ('player', 'instruments', 'data', 'demo')))
    lab = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(f'{W}/{name}.lbl')}
    return open(f'{W}/{name}.bin', 'rb').read(), lab['demo_init'], lab['demo_play']
def sid(path, blocks, title, delay=0):  # blocks: three of [bytes, init, play], at $1000, $3000, $5000
    open(f'{W}/head.inc', 'w').write(''.join(f'I{i + 1} = {b[1]}\nP{i + 1} = {b[2]}\n' for i, b in enumerate(blocks)) + f'.define TITLE "{title}"\nDELAY = {delay}\n')
    run('ca65', '-I', W, '-I', 'src', '-o', f'{W}/head.o', 'tools/demohead.s')
    open(f'{W}/h.cfg', 'w').write(open('cfg/sid.cfg').read().replace('start = $1000, size = $2000', 'start = $0fc0, size = $0040'))
    run('ld65', '-C', f'{W}/h.cfg', '-o', f'{W}/head.bin', f'{W}/head.o'); out = open(f'{W}/head.bin', 'rb').read()
    for i, b in enumerate(blocks):
        out = out.ljust(0x7e + 0x40 + i * 0x2000, b'\0'); assert len(b[0]) <= 0x2000; out += b[0]
    open(path, 'wb').write(out)
    if not delay: os.makedirs(f'{W}/rec', exist_ok=True); sid(f'{W}/rec/{os.path.basename(path)}', blocks, title, DELAY)  # its twin for recording
DELAY = 40; SWALLOWED = .0855  # sidplayfp writes two seconds of silence and loses the first moment of the tune: so the twin waits first
def build(group, defs=()):
    file, const, what, title, _ = GROUPS[group]
    blocks = [version(what, 0x1000 + 0x2000 * i, 0xcf00 - 0x100 * i, {const: i + 1}, f'{file}-{i + 1}', defs) for i in range(3)]
    sid(f'out/{file}.sid', blocks, title); print(f'out/{file}.sid', os.path.getsize(f'out/{file}.sid'), 'bytes; blocks', [len(b[0]) for b in blocks]); return f'out/{file}.sid'
def wav(path, song, seconds, mute=()):  # a recording of a file made by sid(), from its very first moment
    run('sidplayfp', '-q', '--delay=0', f'-os{song}', f'-t{seconds + 3}', '-mof', '-vpf', f'-f{SR}', *mute, f'-w{W}/x.wav', f'{W}/rec/{os.path.basename(path)}')
    x = sf.read(f'{W}/x.wav')[0]; x = x if x.ndim == 1 else x.mean(1); a = 2 + DELAY * 63 * 156 / 985248 - SWALLOWED; return x[int(a * SR):int((a + seconds) * SR)]
def clean(x): return signal.sosfiltfilt(signal.butter(2, 28, 'high', fs=SR, output='sos'), x - x.mean())  # the 6581 thumps below hearing; the C64's output removes that too
def lufs(path):
    r = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', '-i', path, '-af', 'ebur128=peak=true', '-f', 'null', '-'], capture_output=True, text=True).stderr
    return float(re.findall(r'I:\s+(-?[\d.]+) LUFS', r)[-1]), float(re.findall(r'Peak:\s+(-?[\d.]+) dBFS', r)[-1])
def seconds(group, i):
    js = "const S=require('./tools/song.js'),g=(a,b)=>S.GRID[b*4]-S.GRID[a*4],p=S.PARTS.find(p=>p.id===process.argv[1]);console.log(g(p.from,p.end),g(p.loop,p.end))"
    whole, loop = map(float, run('node', '-e', js, {'win': 'win', 'menu': 'menu', 'lead': 'slow', 'boom': 'fast'}[group], env={**chosen, GROUPS[group][1]: i}).stdout.split())
    return {'win': whole + loop * 1.5, 'menu': whole * 2.2, 'lead': whole, 'boom': whole * 2}[group], whole, loop
TARGET = -17  # LUFS: as loud as music on a phone usually is
if __name__ == '__main__':
    want = [a for a in sys.argv[1:] if a in GROUPS] or list(GROUPS)
    for g in want:
        path = build(g)
        if '--sid' in sys.argv: continue
        for i in (1, 2, 3):
            t, whole, loop = seconds(g, i); x = wav(path, i, t); n = np.arange(len(x)) / SR; x = x * np.clip((t - n) / (1.5 if g != 'lead' else .3), 0, 1) * np.clip(n / .005, 0, 1)
            x = clean(x); sf.write(f'{W}/y.wav', x, SR); loud, peak = lufs(f'{W}/y.wav'); gain = TARGET - loud; mp3 = f'out/{GROUPS[g][0]}-{i}.mp3'
            run('ffmpeg', '-y', '-i', f'{W}/y.wav', '-af', f'volume={gain:.2f}dB,alimiter=limit=0.84:level=false', '-ac', '1', '-b:a', '160k', mp3)
            print(f'  {mp3}: {t:.0f} s (one round {loop:.1f} s), from the SID {loud:.1f} LUFS (peak {peak:.1f}), in the MP3 {lufs(mp3)[0]:.1f}, peak {lufs(mp3)[1]:.1f} dB')
