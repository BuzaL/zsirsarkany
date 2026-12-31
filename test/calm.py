#!/usr/bin/env python3
"""The menu when nobody touches anything: what is loaded, and what is shown? Each file once; then the drive has its rest.
    python3 test/calm.py [1541 | 1571 | kernal ...] [SECONDS]        in VICE with our stand-in ROM; kernal: a drive that cannot run our program (1581, SD2IEC): it loads nothing here.
The show stays once it is there and is played every time; the opening picture is only there at the start (without the show, where nothing is loaded, it comes again)."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); BUILD = os.path.join(os.path.dirname(HERE), 'build'); sys.path[:0] = [HERE + '/drive', HERE]; bad = 0
import drive
drive.BUILD = BUILD; drive.DISK = BUILD + '/zsirsarkany.d64'
from drive import *
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
kinds = [a for a in sys.argv[1:] if not a.isdigit() or a in ('1541', '1571')] or ['1541', '1571', 'kernal']; seconds = next((int(a) for a in sys.argv[1:] if a.isdigit() and a not in kinds), 240)
NAMES = ('LOGO', 'BLACK HOLE', 'HIGH SCORES-1', 'HIGH SCORES-2', 'STAGE-5', 'RED ZONE', 'FILM LOADER', 'SAVED')
for kind in kinds:
    kw = {}
    if kind == '1571': kw = dict(extra=['-dos1571', stub(True), '-drive8type', '1571'])
    if kind == 'kernal': b = open(stub(), 'rb').read(); deaf = WORK + '/deaf.bin'; open(deaf, 'wb').write(b.replace(b'\x6c\x52\x00', b'\x60\xea\xea')); kw = dict(stubrom=deaf)
    l = Load(wait=170, **kw); v = l.v; l.choose(); assert l.finish(400 if kind == 'kernal' else 25); v.labels = load_labels(BUILD + '/game.lbl'); b = v.byte; loads, shown, motor, lost, t = [], [], 0, None, 0
    show = lambda: v.mem(0xffff, 1, 'ram') == b'\xc8'
    for n in range(seconds * 50 // 4):
        v.run_frames(4); s = 'show' if show() else {0: 'menu', 4: 'picture', 6: 'table'}.get(b('state'), b('state'))
        if n < 200 and s in (0, 'menu') and not shown: continue
        if not shown or shown[-1] != s: shown.append(s)
        if b('disk_state') in (1, 2, 3):
            f = NAMES[b('disk_file')]; t = n
            if not loads or loads[-1] != f: loads.append(f)
        motor += drive_mem(v, 0x1c00)[0] >> 2 & 1
    say(sorted(set(loads)) == ([] if kind == 'kernal' else ['HIGH SCORES-1', 'HIGH SCORES-2']) and loads.count('HIGH SCORES-1') < 2 and motor * 4 < 50 * 50, f'{kind}: {seconds} s in the menu; loaded: {", ".join(loads) or "nothing"}; the last block after {t * 4 / 50.12:.0f} s, the motor ran for {motor * 4 / 50.12:.0f} s')
    say(not drive_mem(v, 0x1c00)[0] & 4, '      the motor is off'); say((shown.count('show') == 0 and shown.count('picture') > 1 if kind == 'kernal' else shown.count('show') > 2 and shown.count('picture') == 1) and 'table' in shown, f'      shown: {", ".join(str(x) for x in shown)}'); l.close()
print(bad, 'wrong'); sys.exit(bad > 0)
