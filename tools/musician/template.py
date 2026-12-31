#!/usr/bin/env python3
"""The starting point for a musician (docs/ZENESZNEK.md, docs/FOR-MUSICIANS.md): the song of the first stage as a tracker module, with samples of the game's own
instruments, played on the emulated 6581 of the browser version.   python3 tools/musician/template.py   writes tools/musician/template.xm
(needs build/, webc64/build/core.so; python3 tools/sounds/render.py's parts)"""
import json, math, os, struct, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE)); sys.path[:0] = [ROOT + '/tools/sounds']
import render as R
SR = 22050; PAL = 985248; CALL = 9828
SCORE = json.loads(subprocess.run(['node', '-e', '''const S=require('./tools/song.js'),bars=S.heard(0).slice(0,S.heard(0).indexOf(S.SWALLOW)+2),T=(b)=>Math.round(b*8);
const inBar=(e)=>e.bar,v0=S.songEvents(0),lead=v0.map((e,i)=>({bar:e.bar,t:T(e.start)-e.bar*32,n:e.midi[0]??null,slide:e.midi.length>0&&i>0&&v0[i-1].midi.length>0&&T(e.end)-T(e.start)>=4}));
console.log(JSON.stringify({bars,swallow:S.SWALLOW,feel:bars.map((b)=>S.sectionOf(b).feel),name:bars.map((b)=>S.SONG.scenes[b]||''),bpm:bars.map((b)=>[0,1,2,3].map((i)=>S.rateAt(b*4+i)*160)),lead,
bass:S.songEvents(1).map((e)=>({bar:e.bar,t:T(e.start)-e.bar*32,n:e.midi[0]??null})),arp:S.arps().map((e)=>({bar:e.bar,t:T(e.start)-e.bar*32,n:e.midi})),drums:S.drumHits().map((d)=>({bar:Math.floor(d[0]/4),t:T(d[0])%32,d:d[1]}))}))'''],
    capture_output=True, text=True, check=True, cwd=ROOT).stdout)

# ---- samples: the registers as player.s writes them, call by call, into the emulated chip -----------------------------------------
R.build(); P = R.Player(); tab = lambda n, i: P.mem[P.lab[n] + i]; hz = lambda m: 440 * 2 ** ((m - 69) / 12)
FEEL = ['start', 'field', 'zig', 'field2', 'hole', 'horizon', 'void', 'sad', 'win', 'menu', 'vortex']
def tone(voice, feel, midi, attack, loop):                       # seconds before the loop (at least), of the loop (about; a whole number of waves)
    kind = FEEL.index(feel); i = 11 * voice + kind; f = round(hz(midi) * 2 ** 24 / PAL); chip = R.Chip(SR); out = []; env = tab('filt_env', kind); phase = 0
    for k in range(int((attack + 2 * loop + .2) * PAL / CALL)):
        phase = (phase + tab('inst_pwspeed', i)) & 255; x = phase if phase < 128 else 255 - phase; pw = (tab('inst_pwbase', i) << 8) + 16 * x if tab('inst_pwspeed', i) else tab('inst_pwbase', i) << 8; w = tab('inst_wave', i)
        r = [(24, 0x1f), (23, 0xf4 if voice == 2 else 0xf0), (22, min(255, tab('filt_base', kind) + env) if voice == 2 else 0), (14, f & 255), (15, f >> 8), (16, pw & 255), (17, pw >> 8 & 15)]; env -= env >> 3; env = max(0, env)
        if k == 0: r += [(19, tab('inst_ad', i)), (20, tab('inst_sr', i)), (18, w)]
        out.append(chip.step(r + [(18, w | 1)]))
    x = np.concatenate(out); x = x - x[-int(loop * SR):].mean(); wave = SR / (f * PAL / 2 ** 24); n = round(loop * SR / wave); at = int(attack * SR); length = int(round(n * wave)); fade = min(length, int(.03 * SR))
    ramp = np.linspace(0, 1, fade); end = at + length; x[end - fade:end] = x[end - fade:end] * (1 - ramp) + x[at - fade:at] * ramp if at >= fade else x[end - fade:end]          # no step where it goes round
    return x[:end], at, length, SR * hz(60) / (f * PAL / 2 ** 24)                                                 # samples, loop, the rate at which C-4 is a C-4
def drum(number, voice):                                         # a program of instruments.s
    a = P.mem[P.lab['prog_lo'] + number] + 256 * P.mem[P.lab['prog_hi'] + number]; chip = R.Chip(SR); out = []; wave = 0; k = 0; i = 11 * voice + 1
    while P.mem[a]:
        b = P.mem[a]
        if b >= 0xfd: wave = tab('prog_waves', b - 0xfd); a += 1; b = P.mem[a]
        r = [(24, 0x1f), (23, 0xf0)] if not k else []; r += [(18, wave), (19, tab('inst_ad', i)), (20, tab('inst_sr', i) | 0x40)] if not k else []
        out.append(chip.step(r + [(15, b), (14, 0), (16, 0), (17, 8), (18, wave | 1)])); a += 1; k += 1
    for _ in range(6): out.append(chip.step([(18, wave)]))
    x = np.concatenate(out); return x - x[-50:].mean(), 0, 0, SR
INSTRUMENTS = [('LEAD PULSE', tone(0, 'field', 72, .1, .85)), ('LEAD SAW', tone(0, 'hole', 72, .1, .25)), ('LEAD TRIANGLE', tone(0, 'sad', 72, .1, .25)), ('CHORD PULSE', tone(1, 'field', 60, .1, 2.55)), ('BASS SAW', tone(2, 'field', 36, .9, .25)), ('BASS PULSE', tone(2, 'horizon', 36, .9, .64)),
    ('KICK', drum(0, 2)), ('SNARE', drum(1, 2)), ('HAT', drum(2, 2)), ('ZAP', drum(3, 1))]
LEAD, LEAD_SAW, LEAD_TRI, CHORD, BASS, BASS_PUL, KICK, SNARE, HAT, ZAP = range(1, 11); DRUM = {'kick': KICK, 'snare': SNARE, 'hat': HAT, 'zap': ZAP}

# ---- notes: 16 rows a bar, four bars a pattern, speed 6: then BPM is what it says ----------------------------------------------------
ROWS = 16; OFF = 97; n_bars = len(SCORE['bars']); grid = [[[0, 0, 0, 0, 0] for _ in range(4)] for _ in range(ROWS * n_bars)]
note = lambda m: m - 11                                          # XM: C-4 is 49, middle C (MIDI 60)
def put(i, t, ch, n, ins, fx=0, par=0):                          # t in 32nds; what lies between two rows gets ED3
    row = i * ROWS + t // 2; c = grid[row][ch]
    if t & 1:
        if c[0]: return
        fx, par = 0x0e, 0xd3
    c[:] = [n, 0 if n == OFF else ins, 0, fx, par]
for i, b in enumerate(SCORE['bars']):
    feel = SCORE['feel'][i]; fall = b == SCORE['swallow']
    for e in SCORE['lead']:
        if e['bar'] == b: put(i, e['t'], 0, OFF if e['n'] is None else note(e['n']), LEAD_SAW if feel in ('hole', 'horizon') else LEAD, *((3, 0x10) if e['slide'] else (0, 0)))
    for e in SCORE['arp']:
        if e['bar'] == b: put(i, e['t'], 1, OFF if e['n'] is None else note(e['n']), CHORD)
    if not any(e['bar'] == b for e in SCORE['arp']): put(i, 0, 1, OFF, 0)
    for e in SCORE['bass']:
        if e['bar'] == b: put(i, e['t'], 2, OFF if e['n'] is None else note(e['n']), BASS_PUL if feel == 'horizon' else BASS)
    for e in SCORE['drums']:
        if e['bar'] == b: put(i, e['t'], 3, 49, DRUM[e['d']])
    for q in range(4):                                           # tempo: always in the fourth channel, on a beat
        bpm = SCORE['bpm'][i][q]
        if i == 0 and q == 0 or bpm != (SCORE['bpm'][i][q - 1] if q else SCORE['bpm'][i - 1][3]): grid[i * ROWS + q * 4][3][3:] = [0x0f, round(bpm)]
    if fall:
        for r in range(ROWS):
            for ch in (0, 2): c = grid[i * ROWS + r][ch]; c[3:] = [2, 7] if r else c[3:]
PATTERN = 4 * ROWS; patterns = [grid[k:k + PATTERN] for k in range(0, len(grid), PATTERN)]
def pack(p):
    out = b''
    for row in p:
        for c in row: bits = [j for j in range(5) if c[j]]; out += bytes([0x80 | sum(1 << j for j in bits)] + [c[j] for j in bits])
    return struct.pack('<IBHH', 9, 0, len(p), len(out)) + out
def instrument(name, s, loudest):
    x, at, length, rate = s; d = np.clip(np.round(x / loudest * 30000), -32768, 32767).astype(np.int16); st = 12 * math.log2(rate / 8363); rel = round(st); fine = round((st - rel) * 128); assert -96 <= rel <= 95
    head = struct.pack('<I22sBH', 263, name.encode(), 0, 1) + struct.pack('<I', 40) + bytes(96) + bytes(96) + bytes(14) + struct.pack('<H', 0) + bytes(22); assert len(head) == 263
    delta = np.diff(d.astype(np.int32), prepend=0).astype(np.int16).tobytes(); return head + struct.pack('<IIIBbBBbB22s', len(delta), at * 2, length * 2, 64, fine, 0x10 | (1 if length else 0), 128, rel, 0, name.encode()) + delta
loudest = max(np.abs(s[0]).max() for _, s in INSTRUMENTS)
xm = b'Extended Module: ' + b'Zsirsarkany stage 1'.ljust(20, b'\0') + b'\x1a' + b'BLZ & Claude 2026'.ljust(20) + struct.pack('<HIHHHHHHHH', 0x0104, 276, len(patterns), 0, 4, len(patterns), len(INSTRUMENTS), 1, 6, round(SCORE['bpm'][0][0])) + bytes(range(len(patterns))).ljust(256, b'\0')
xm += b''.join(map(pack, patterns)) + b''.join(instrument(n, s, loudest) for n, s in INSTRUMENTS); open(HERE + '/template.xm', 'wb').write(xm)
print(f'tools/musician/template.xm: {len(xm)} bytes, {len(patterns)} patterns, {n_bars} bars, {len(INSTRUMENTS)} instruments; patterns begin with: ' + ', '.join(f'{k} {SCORE["name"][k * 4] or "-"}' for k in range(len(patterns))))
