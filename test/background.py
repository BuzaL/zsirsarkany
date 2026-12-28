#!/usr/bin/env python3
"""The version that loads its big pictures while it runs (make background), in VICE with a true 1541.
    python3 test/background.py [2 = two players] [kernal = a drive that cannot run our code]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); BUILD = os.path.join(os.path.dirname(HERE), 'build', 'background', 'build')
sys.path[:0] = [os.path.join(HERE, 'drive'), HERE]
import drive
drive.BUILD = BUILD; drive.DISK = os.path.join(BUILD, 'zsirsarkany.d64')
from drive import *
import robot
players = 2 if '2' in sys.argv else 1; bad = 0
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
KERNAL = 'kernal' in sys.argv                   # a drive that does not run our program
if KERNAL:
    b = open(stub(), 'rb').read(); assert b.count(b'\x6c\x52\x00') == 1; deaf = WORK + '/deaf.bin'; open(deaf, 'wb').write(b.replace(b'\x6c\x52\x00', b'\x60\xea\xea'))
l = Load(disk=drive.DISK, wait=170, **(dict(stubrom=deaf) if KERNAL else {})); v = l.v; l.choose(); t = l.finish(300 if KERNAL else 20); say(t is not None, 'the game is loaded: %s s' % t)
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
def die():
    if v.byte('state') == 1: v.poke('hp', b'\1\1'); v.poke('safe', b'\0\0')
until(lambda: v.byte('state') == 3, 4000, die); say(v.byte('state') == 3, 'the end screen'); v.run_frames(100); say(v.byte('disk_file') == 0 and motor(), 'the picture is being loaded')
# back to the menu with a new high score: saving in between
v.poke('unsaved', b'\1'); f0 = v.clock(); v.poke('stop_key', b'\1'); until(lambda: v.byte('state') == 0, 1500); say(v.byte('state') == 0, 'the menu, after saving: %.1f s' % ((v.clock() - f0) / CPU_HZ))
say(v.byte('disk_alive') == 1, 'our program is in the drive again'); shot('menu')
n = until(lambda: v.byte('disk_have') == 0, 1500); say(there('LOGO'), 'the picture is back: %.1f s after the menu' % (n / 50.12))
n = until(lambda: v.byte('state') == 4, 3000); v.run_frames(100); shot('logo'); say(v.byte('state') == 4, 'and shown after %.1f s' % (n / 50.12))
v.joy(16); v.run_frames(8); v.joy(0); until(lambda: v.byte('state') == 0 and not v.byte('fade') and v.byte('idle'), 400); v.joy(16); v.run_frames(4); v.joy(0); until(lambda: v.byte('state') == 1, 300)
n = until(lambda: v.byte('disk_have') == 1, 1500, play); say(there('HOLE'), 'second game: the hole again'); 
l.close(); print(bad, 'wrong'); sys.exit(bad > 0)
