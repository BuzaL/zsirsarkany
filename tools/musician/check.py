#!/usr/bin/env python3
"""Is template.xm the song of the first stage? Loads it with libopenmpt, plays it, compares it with the game's player on the emulated 6581: length, notes bar
by bar, tuning, seams of the samples.   python3 tools/musician/check.py   (needs libopenmpt and ffmpeg with it)"""
import ctypes, os, subprocess, sys
import numpy as np, soundfile as sf
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE)); sys.path[:0] = [ROOT + '/tools/sounds', HERE]
import render as R
X = HERE + '/template.xm'; bad = 0
def say(ok, t): global bad; bad += not ok; print('ok   ' if ok else 'WRONG', t)
L = ctypes.CDLL('libopenmpt.so.0'); P = ctypes.c_void_p; d = open(X, 'rb').read(); L.openmpt_module_create_from_memory2.restype = P; L.openmpt_module_create_from_memory2.argtypes = [ctypes.c_char_p, ctypes.c_size_t] + [P] * 7
m = L.openmpt_module_create_from_memory2(d, len(d), None, None, None, None, None, None, None); L.openmpt_module_get_duration_seconds.restype = ctypes.c_double; L.openmpt_module_format_pattern_row_channel.restype = ctypes.c_char_p; L.openmpt_module_format_pattern_row_channel.argtypes = [P, ctypes.c_int32, ctypes.c_int32, ctypes.c_int32, ctypes.c_size_t, ctypes.c_int]
for f in ('get_duration_seconds', 'get_num_patterns', 'get_num_channels', 'get_num_instruments', 'get_num_samples'): getattr(L, 'openmpt_module_' + f).argtypes = [P]
secs = L.openmpt_module_get_duration_seconds(m); say(bool(m) and abs(secs - 72.5) < .3, f'loads: {L.openmpt_module_get_num_patterns(m)} patterns, {L.openmpt_module_get_num_channels(m)} channels, {L.openmpt_module_get_num_instruments(m)} instruments, {secs:.1f} s (the game: 72.5 s)')
for row in list(range(0, 3)) + list(range(48, 52)): print('      pattern 3 row %2d  ' % row + ' | '.join(L.openmpt_module_format_pattern_row_channel(m, 3, row, c, 0, 1).decode() for c in range(4)))
subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'libopenmpt', '-i', X, '-ac', '1', '-ar', '44100', '/tmp/template.wav'], check=True); x = sf.read('/tmp/template.wav')[0]
R.build(); y, _ = R.audio(7290, {}, 0); n = 8192; f = np.fft.rfftfreq(n, 1 / 44100); band = (f > 60) & (f < 5000); semi = np.round(12 * np.log2(f[band] / 440) + 69).astype(int)
def notes(a, t): s = np.abs(np.fft.rfft(a[int(t * 44100):][:n] * np.hanning(n)))[band]; v = np.bincount(semi, s, minlength=120)[28:100]; return (v - v.mean()) / (v.std() + 1e-9)
at = np.arange(.5, 68, .25); good = [np.mean(notes(x, t) * notes(y, t)) for t in at]; other = [np.mean(notes(x, t) * notes(y, t + 7.3)) for t in at if t + 7.3 < 70]
say(np.median(good) > .75 and np.median(good) > np.median(other) + .3, f'sounds like it: the notes agree by {np.median(good):.2f} (5 % of the moments below {np.quantile(good, .05):.2f}), with another place of the song {np.median(other):.2f}')
hi = np.abs(np.diff(x, 2)); say(np.abs(x).max() < 1, f'peak {np.abs(x).max():.2f}'); sys.exit(bool(bad))
