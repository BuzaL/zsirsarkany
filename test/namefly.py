#!/usr/bin/env python3
"""Somebody has just got into the high scores: his name flies away in the show, and its letters lie where a part of the show's own program was. F7 again and again,
left at different moments, in VICE with a true 1541. (test/table.py: where loading takes no time)
    python3 test/namefly.py [150 612 740 1400]      frames until it is left
    python3 test/namefly.py return [1 3 6 12 25]    a name is ended with return, which stays down for so many frames, and is saved: the show has to come and stay"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); BUILD = os.path.join(os.path.dirname(HERE), 'build'); sys.path[:0] = [os.path.join(HERE, 'drive'), HERE]; asked = sys.argv[1:]; RETURN = asked[:1] == ['return']; asked = asked[RETURN:]; sys.argv = sys.argv[:1] + ['x']
import drive
drive.BUILD = BUILD; drive.DISK = os.path.join(BUILD, 'zsirsarkany.d64')
from drive import *
import robot
bad = 0
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
if RETURN: import shutil; drive.DISK = shutil.copy(drive.DISK, '/tmp/namefly.d64')
l = Load(disk=drive.DISK, wait=170, rw=RETURN, extra=('-controlport1device', '0', '-controlport2device', '0') if RETURN else ()); v = l.v         # (VICE's joysticks hold down half of the keyboard)
if RETURN: v.joy = lambda j=0, p=2: v.key('return', bool(j))
l.choose(); l.finish(20); v.labels = load_labels(BUILD + '/game.lbl'); v.frame = 0; b = v.byte; show = lambda: v.mem(0xffff, 1, 'ram') == b'\xe0'; menu = lambda: b('state') == 0 and b('idle') and not b('fade') and not b('closed')
def until(cond, limit):
    n = 0
    while not cond() and n < limit: v.run_frames(1); n += 1
    return n
robot.start(v, 1, False); v.joy(0, 1); v.joy(0, 2); until(menu, 500); v.poke('table', bytes([65 + ord(c) - 65 for c in 'PROBA']) + b'\0\x50\x12\x03')
for down in [int(a) for a in asked] or (1, 3, 6, 12, 25) if RETURN else ():
    until(menu, 2500); v.joy(16); v.run_frames(6); v.joy(0); until(lambda: b('state') == 1, 2500); v.run_frames(60)
    while b('state') in (1, 2, 7): v.key('stop'); v.run_frames(6); v.key('stop', False); v.run_frames(30)
    v.run_frames(60); v.poke('score', b'\x50\x40\x09')
    for _ in range(60):
        if b('state') == 6 and b('naming'): break
        k = 'n' if b('scene') == 1 else 'return'; v.key(k); v.run_frames(4); v.key(k, False); v.run_frames(26)             # (n: no, he does not go on)
    until(lambda: b('disk_have') == 2 and not b('disk_state'), 2000); v.run_frames(60); ok = b('naming') == 1; v.key('return'); v.run_frames(down); v.key('return', False); n = until(show, 700); came = show(); v.run_frames(150); say(ok and came and show(), f'return down for {down} frames: ' + (f'the show after {n / 50.12:.1f} s' if came else f'no show, state {b("state")}'))
    v.joy(16); v.run_frames(6); v.joy(0); until(menu, 600)
for last in () if RETURN else (0, 0xff):
    for frames in [int(a) for a in asked] or (150, 612, 740, 1400):
        v.poke('last_entry', bytes([last])); what = f'{"a name flies" if not last else "no name"}, left after {frames} frames'; until(lambda: menu() and b('disk_have') == 2, 2500); v.run_until(v.sym('title_frame')); v.poke('f7_hit', b'\1'); n = until(show, 1500); ok = show()
        away = 0
        for k in range(frames): v.run_frames(1); away |= b('nm_state')
        ok &= show(); v.joy(16); v.run_frames(6); v.joy(0); m = until(menu, 600); say(ok and m < 600 and not show(), f'{what}: the show comes {n / 50.12:.1f} s after F7, then the menu{", it has flown" if away else ""}'); n = until(lambda: b('disk_have') == 2 and not b('disk_state'), 1500); say(n < 1500, f'      it is there again after {n / 50.12:.1f} s')
l.close(); print(bad, 'wrong'); sys.exit(bad > 0)
