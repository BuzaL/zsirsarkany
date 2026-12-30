#!/usr/bin/env python3
"""The files for SID players in build/sid-release (make sid): header, memory, lengths, silence behind the end, sound on both kinds of SID chip, and the
same writes in three players: tools/sidrun.py, the emulator core of the browser version, sidplayfp.   python3 test/sidfiles.py"""
import glob, hashlib, os, re, subprocess, sys
import numpy as np, soundfile as sf
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [ROOT + '/tools']; os.chdir(ROOT)
from sidrun import Sid
import sidrelease as R
bad = 0
def say(ok, text): global bad; bad += not ok; print('ok   ' if ok else 'WRONG', text, flush=True)
def secs(t): m, s = t.split(':'); return int(m) * 60 + float(s)
db = {}; name = None
for l in open(R.OUT + '/Songlengths.md5').read().split('\n')[1:]:
    if l[:2] == '; ': name = l[3:]
    elif l: h, t = l.split('='); assert re.fullmatch(r'[0-9a-f]{32}', h); db[name] = h, [secs(x) for x in t.split(' ')]
files = sorted(glob.glob(R.OUT + '/*.sid')); say(sorted(db) == [os.path.basename(f) for f in files], f'{len(files)} files, all in Songlengths.md5')
play = lambda path, song, seconds, *more: (subprocess.run(['sidplayfp', '-q', '--delay=0', f'-os{song}', f'-t{int(seconds) + 1}', '-vpf', '-f22050', *more, f'-w{R.WORK}/t.wav', path], check=True, capture_output=True), sf.read(R.WORK + '/t.wav')[0])[1]
level = lambda x: 20 * np.log10(np.sqrt(np.mean((x - x.mean()) ** 2)) + 1e-6)
for f in files:
    n = os.path.basename(f); h, times = db[n]; big = n == 'zsirsarkany.sid'; s = Sid(f); size = open(f, 'rb').read()
    say(h == hashlib.md5(size).hexdigest() and s.songs == len(times) and s.flags == 0x14 and s.speed == (1 << s.songs) - 1 and s.first == 1, f'{n}: {len(size)} bytes, ${s.range[0]:04x}-${s.range[1] - 1:04x}, {s.songs} tune(s), "{s.title}", "{s.author}", "{s.released}"')
    say(open(f'{R.OUT}/SONGLENGTHS/{n[:-4]}.ssl', 'rb').read() == R.ssl(times), f'{n}: .ssl')
    for song, t in enumerate(times):
        writes = []; most = 0; first = None
        for seed in (37, 90):                                                        # whatever is in the RAM
            s = Sid(f, seed); s.init(song); out = [s.writes]; most = 0
            for _ in range(int(t * s.HZ) + 3): c, w = s.play(); out.append(w); most = max(most, c)
            if first is None: first = out
        lo, hi = s.range; stray = [a for a in s.mem.touched if not (lo <= a < hi or 0xfb <= a <= 0xfe or a in (0xdc04, 0xdc05))]
        loops = R.TUNES[song if big else int(n[:2]) - 1][4]; over = not any(s.play()[1] for _ in range(2000)) and s.silent()
        say(first == out and not stray and abs(s.HZ - 100.25) < .01 and most < 4000 and over == (not big or not loops), f'{n} {song + 1}: {s.HZ:.2f} calls a second, {most} cycles at most, writes only into itself {stray[:3]}, {"silent" if over else "goes on"} behind {t:.1f} s')
        if big: continue
        log = []; ours = R.recording(f, t + 3, log=log); flat = [w for o in first for w in o]
        k = next((i for i in range(len(log)) if log[i:i + 60] == flat[:60]), 0); m = min(len(log) - k, len(flat)); say(m > .99 * len(flat) and log[k:k + m] == flat[:m], f'{n}: {m} of {len(flat)} writes the same in the emulator')
        row = [f'core {level(ours[4410:int(t * 44100)]):.0f} / {level(ours[int((t + .8) * 44100):]):.0f}']; ok = level(ours[int((t + .8) * 44100):]) < -60
        for chip in ('-mof', '-mnf'):
            x = play(f, 1, t + 6, chip); x = x if x.ndim == 1 else x.mean(1); a, b = level(x[22050 * 2:int(t * 22050)]), level(x[int((t + 3.5) * 22050):]); ok = ok and a > -45 and b < -60; row.append(f'{"6581" if chip == "-mof" else "8580"} {a:.0f} / {b:.0f}')
        say(ok, f'{n}: dB during the tune / behind its end: {", ".join(row)}')
sys.exit(bool(bad))
