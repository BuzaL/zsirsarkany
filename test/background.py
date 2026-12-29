#!/usr/bin/env python3
"""The big pictures that are loaded while the game runs, in VICE with a true 1541.
    python3 test/background.py [2 = two players] [kernal = a drive that cannot run our code]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); BUILD = os.path.join(os.path.dirname(HERE), 'build')
sys.path[:0] = [os.path.join(HERE, 'drive'), HERE]
import drive
drive.BUILD = BUILD; drive.DISK = os.path.join(BUILD, 'zsirsarkany-40.d64')
from drive import *
import robot
players = 2 if '2' in sys.argv else 1; bad = 0
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
KERNAL = 'kernal' in sys.argv                   # a drive that does not run our program
if KERNAL:
    b = open(stub(), 'rb').read(); assert b.count(b'\x6c\x52\x00') == 1; deaf = WORK + '/deaf.bin'; open(deaf, 'wb').write(b.replace(b'\x6c\x52\x00', b'\x60\xea\xea'))
DOS = False; L_A = 65; COPY = WORK + '/copy.d64'; __import__('shutil').copy(drive.DISK, COPY)
l = Load(disk=COPY, rw=True, wait=170, **(dict(stubrom=deaf) if KERNAL else {})); v = l.v; l.choose(); t = l.finish(300 if KERNAL else 20); say(t is not None, 'the game is loaded: %s s' % t)
L = load_labels(BUILD + '/game.lbl'); v.labels = L; v.frame = 0; F = files(drive.DISK); pilot = robot.Robot(v); shots = []
def shot(n): v.screenshot('/tmp/bg-%s.png' % n)
def motor(): return drive_mem(v, 0x1c00)[0] & 4 != 0
def there(name): return v.mem(0xe000, len(F[name][1]) - 2, 'ram') == F[name][1][2:]
def until(cond, limit, each=lambda: None):
    n = 0
    while not cond() and n < limit: each(); v.run_frames(1); n += 1
    return n
def play(): pilot.play(1); v.poke('safe', b'\x40\x40')
robot.start(v, players); until(lambda: v.byte('state') == 1 and v.byte(1) == 0x35 and v.byte(0xd01a, 'io') & 1 and v.byte('music_bar') < 9, 4000); lost = v.byte('lost')
n = until(lambda: v.byte('disk_have') == 1, 1500, play); say(there('HOLE'), 'the hole came while playing: %.1f s, late frames %d' % (n * 2 / 50.12, v.byte('lost') - lost & 255))
if KERNAL: say(v.byte('disk_alive') == 0, 'by the KERNAL'); until(lambda: v.byte('music_bar') >= robot.HOLE + 12, 3000, play); shot('kernal'); say(v.byte('hole_shown') < 4, 'the hole is on the screen: size %d in bar %d, state %d' % (v.byte('hole_shown'), v.byte('music_bar'), v.byte('state'))); l.close(); sys.exit(bad > 0)
v.run_frames(20); say(not motor(), 'the motor is off')
def bar(b): return lambda: v.byte('music_bar') >= b or v.byte('state') != 1
n = until(bar(robot.HOLE + 12), 3000, play); shot('hole'); say(v.byte('hole_shown') < 4, 'the hole is on the screen: size %d in bar %d' % (v.byte('hole_shown'), v.byte('music_bar')))
v.poke('safe', b'\0\0'); v.joy(0, 1); v.joy(0, 2)
def die():                                      # every rock flies at the height of the dragon, so the round cannot be won meanwhile
    if v.byte('state') != 1: return
    v.poke('hp', b'\1\1'); v.poke('safe', b'\0\0'); r = v.sym('r_kind'); y = v.mem('ship_y', 1)
    for i, k in enumerate(v.mem(r, 30)):
        if k: v.poke(r + 180 + i, y)
until(lambda: v.byte('state') == 3, 4000, die); say(v.byte('state') == 3, 'the question'); until(lambda: v.byte('scene') == 2, 900); say(v.byte('scene') == 2, 'nobody answers: the table of the round'); v.run_frames(100); say(v.byte('disk_file') >= 2 and motor(), 'the show of the table is being loaded')
count = [0]
def press(): count[0] += 1; v.joy(16 if count[0] % 40 < 4 else 0)
# back to the menu with a new high score: it is saved in the meantime. The disk is a copy: what is on it afterwards?
v.poke('table', bytes([L_A + ord(c) - 65 for c in 'PROBA']) + bytes(1) + b'\x50\x12\x03'); v.poke('unsaved', b'\1'); f0 = v.clock(); until(lambda: v.byte('state') == 0, 1500, press); say(v.byte('state') == 0, 'the menu: %.2f s' % ((v.clock() - f0) / CPU_HZ))
if DOS: say(v.byte('disk_alive') == 0, 'saved by the KERNAL')
else:
    lost = v.byte('lost'); n = until(lambda: not v.byte('disk_save'), 1500); say(v.byte('disk_alive') == 1 and n < 1500, 'saved in the background: %.1f s, late frames %d' % (n / 50.12, v.byte('lost') - lost & 255))
shot('menu')
show = lambda: v.mem(0xffff, 1, 'ram') == b'\xe0'
n = until(lambda: v.byte('disk_have') == 2 and not v.byte('disk_state'), 1500); say(there('TOP1') and v.mem(0x4f00, len(F['TOP2'][1]) - 2, 'ram') == F['TOP2'][1][2:], 'the show is there: %.1f s after the menu' % (n / 50.12))
until(show, 3000); v.run_frames(300); shot('table'); say(show(), 'and it is shown'); until(lambda: not show(), 1500); until(lambda: v.byte('state') == 0, 100)
n = until(lambda: v.byte('disk_have') == 0, 1500); say(there('LOGO'), 'the picture is back: %.1f s after the menu' % (n / 50.12))
n = until(lambda: v.byte('state') == 4, 3000); v.run_frames(100); shot('logo'); say(v.byte('state') == 4, 'and shown after %.1f s' % (n / 50.12))
v.joy(16); v.run_frames(8); v.joy(0); until(lambda: v.byte('state') == 0 and not v.byte('fade') and v.byte('idle'), 400); v.joy(16); v.run_frames(4); v.joy(0); until(lambda: v.byte('state') == 1, 300)
n = until(lambda: v.byte('disk_have') == 1, 1500, play); say(there('HOLE'), 'second game: the hole again'); 
l.close(); d = files(COPY); same = [n for n in d if d[n] != F[n]]; say(same == ['MENTES'] and len(d) == len(F), 'files that have changed on the disk: ' + ', '.join(same)); m = d['MENTES'][1]
say(len(m) == 67 and m[:5] == bytes([0x34, 3, 0x5a, 0x53, 12]) and m[2 + 19:2 + 28] == bytes([L_A + ord(c) - 65 for c in 'PROBA']) + b'\0\x50\x12\x03', 'and it holds the new score')
a, b = open(COPY, 'rb').read(), open(drive.DISK, 'rb').read(); t, s = d['MENTES'][0][0]; say(all(a[i] == b[i] for i in range(len(b)) if not AT(t, s) <= i < AT(t, s) + 256), 'nothing else is different')
l = Load(disk=COPY, wait=170); v = l.v; l.choose(); l.finish(20); v.labels = L; v.run_frames(400); say(v.mem('table', 5) == bytes([L_A + ord(c) - 65 for c in 'PROBA']), 'loaded again: the score is in the table'); l.close(); print(bad, 'wrong'); sys.exit(bad > 0)
