#!/usr/bin/env python3
"""The big pictures that are loaded while the game runs, in VICE with a true 1541.
    python3 test/background.py [2 = two players] [kernal = a drive that cannot run our code] [f7 = the show wanted again and again]
        [vortex = the last stage chosen in the menu: a bar until the hole is there, RUN/STOP, no disk and the disk again]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); BUILD = os.path.join(os.path.dirname(HERE), 'build')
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
if 'vortex' in sys.argv:                        # the dragon with its bar until the hole is there
    waits = lambda: v.byte('state') == 7; menu = lambda: v.byte('state') == 0 and v.byte('idle') and not v.byte('fade'); v.joy(0, 1); v.joy(0, 2)
    bar = lambda: sum(1 for c in v.mem(0x6000 + 13 * 40, 40) if c == CH); CH = int(__import__('re').search(r'^CH_BEAM = (\d+)', open(BUILD + '/gfx.inc').read(), 8)[1]) + 4
    def fire(): v.joy(16); v.run_frames(5); v.joy(0)
    def stop(at): v.run_until(v.sym(at)); v.poke('stop_key', b'\1'); v.run_frames(3)
    def leave(): stop('play_frame'); until(menu, 3000, lambda: (fire(), v.run_frames(40)) if v.byte('state') else None); v.run_frames(100)
    def choose(): v.poke('set_stage', b'\4'); fire(); until(waits, 30)                    # (state is 1 for a moment, too)
    until(lambda: v.byte('state') == 4 and not v.byte('fade'), 2000); v.run_frames(30); fire(); until(menu, 500); v.run_frames(20)
    choose(); t = v.clock(); say(waits(), 'chosen before the hole is there: the bar'); long = [bar()]
    while waits() and len(long) < 1500:
        v.run_frames(1); long.append(bar())
        if len(long) in (40, 300, 500): shot('bar-%d' % len(long))
    full = max(long); say(there('STAGE-5') and v.byte('disk_have') == 4, 'its program is there after %.1f s' % ((v.clock() - t) / CPU_HZ)); say(16 < full <= 23 and all(b >= a for a, b in zip(long[:-2], long[1:-2])), 'the bar has grown to %d characters' % full)
    v.run_frames(10); say(v.byte('music_bar') < 9 and v.byte('state') == 1, 'the round begins with its song'); n = until(lambda: v.byte('hole_shown') < 4, 1000); shot('vortex')
    say(v.byte('stage') == 4 and v.byte('hole_shown') < 4, 'the hole is on the screen %.1f s later' % (n / 50.12)); leave(); t = v.clock(); choose(); n = until(lambda: not waits(), 1500); say(n < 1500 and v.byte('stage') == 4, 'once more (the table of the high scores was wanted meanwhile): it begins after %.1f s' % ((v.clock() - t) / CPU_HZ))
    leave(); v.poke('disk_have', b'\0'); choose(); v.run_frames(60); say(waits(), 'the bar again'); stop('load_frame'); n = until(menu, 600); say(menu(), 'RUN/STOP: the menu'); shot('stopped')
    a = load_labels(BUILD + '/loader.lbl')['sync'] + 5; assert drive_mem(v, a, 3) == b'\x2c\x00\x1c'; [drive_poke(v, a + i, x) for i, x in enumerate(b'\xa9\x80\xea')]
    v.run_frames(20); v.poke('disk_have', b'\0'); choose(); v.run_frames(1500); shot('missing'); say(waits() and v.byte('disk_missing'), 'no disk: it waits, and shows that (test/nodisk.py)'); [drive_poke(v, a + i, x) for i, x in enumerate(b'\x2c\x00\x1c')]; t = v.clock(); n = until(lambda: not waits(), 1500); say(n < 1500 and v.byte('state') == 1, 'the disk again: the round begins after %.1f s' % ((v.clock() - t) / CPU_HZ)); l.close(); print(bad, 'wrong'); sys.exit(bad > 0)
if 'f7' in sys.argv:                            # the show is not thrown away while it is on its way
    show = lambda: v.mem(0xffff, 1, 'ram') == b'\xc8'; dots = lambda: v.mem(0x6000 + 20 * 40 + 18, 3) == bytes([102]) * 3   # (CH_DOT)
   
    def f7(at): v.run_until(v.sym(at)); v.poke('f7_hit', b'\1'); v.run_frames(3); until(lambda: v.byte('state') == 6, 30); say(v.byte('state') == 6, 'F7: the table')
    def fire(): v.joy(16); v.run_frames(5); v.joy(0); v.run_frames(40)
    menu = lambda: v.byte('state') == 0 and v.byte('idle') and not v.byte('fade'); v.joy(0, 1); v.joy(0, 2); until(lambda: v.byte('state') == 4 and not v.byte('fade'), 2000); v.run_frames(30)
    fire(); until(menu, 500); t0 = v.clock(); half = lambda: v.byte('table_half')
    for k in range(2): f7('title_frame'); v.run_frames(60); say(dots(), 'three dots while it comes'); v.run_frames(60); fire(); until(menu, 500); v.run_frames(50); say(v.byte('disk_want') == 2 and not show(), 'back in the menu, it still comes: parts complete %d' % half())
    f7('title_frame'); n = until(show, 1500); say(show(), 'the show comes by itself, %.1f s after the menu' % ((v.clock() - t0) / CPU_HZ)); v.run_frames(200); shot('f7'); fire(); until(menu, 500); n = until(lambda: v.byte('disk_have') == 2 and not v.byte('disk_state'), 700); say(v.byte('disk_want') == 2 and v.byte('disk_have') == 2, 'it stays when it is over; the second part has come %.1f s later' % (n / 50.12))
    for k in range(4): v.run_frames(60 + 40 * k); f7('title_frame'); n = until(show, 100); say(show() and not v.byte('disk_state'), 'F7 again: it begins at once, %d pictures, nothing is loaded' % (n * 2)); v.run_frames(100 + 300 * k); fire(); until(menu, 500); n = until(lambda: v.byte('disk_have') == 2 and not v.byte('disk_state'), 300); say(n < 300 and v.mem(0x4f00, len(F['HIGH SCORES-2'][1]) - 2, 'ram')[:0xc00] == F['HIGH SCORES-2'][1][2:][:0xc00], 'and it is complete for the next time, %.1f s later' % (n / 50.12))
    v.run_frames(600); say(not v.byte('disk_state') and v.byte('disk_have') == 2, 'the drive has its rest'); l.close(); print(bad, 'wrong'); sys.exit(bad > 0)
robot.start(v, players); until(lambda: v.byte('state') == 1 and v.byte(1) == 0x35 and v.byte(0xd01a, 'io') & 1 and v.byte('music_bar') < 9, 4000); lost = v.byte('lost')
n = until(lambda: v.byte('disk_have') == 1, 1500, play); say(there('BLACK HOLE'), 'the hole came while playing: %.1f s, late frames %d' % (n * 2 / 50.12, v.byte('lost') - lost & 255))
if KERNAL: say(v.byte('disk_alive') == 0, 'by the KERNAL'); until(lambda: v.byte('music_bar') >= robot.HOLE + 12, 3000, play); shot('kernal'); say(v.byte('hole_shown') < 4, 'the hole is on the screen: size %d in bar %d, state %d' % (v.byte('hole_shown'), v.byte('music_bar'), v.byte('state'))); l.close(); sys.exit(bad > 0)
v.run_frames(20); say(not motor(), 'the motor is off')
def bar(b): return lambda: v.byte('music_bar') >= b or v.byte('state') != 1
n = until(bar(robot.HOLE + 12), 3000, play); shot('hole'); say(v.byte('hole_shown') < 4, 'the hole is on the screen: size %d in bar %d' % (v.byte('hole_shown'), v.byte('music_bar')))
v.poke('safe', b'\0\0'); v.joy(0, 1); v.joy(0, 2)
SHIELD = min(int(l.split()[1], 16) for l in open(BUILD + '/game.lbl') if l.split()[2] == '.shield')           # (another label has that name, too)
turn = [0]
def die():                                      # every rock is where the dragon is, so the round cannot be won meanwhile
    if v.byte('state') != 1: return
    v.poke('hp', b'\1\1'); v.poke('safe', b'\0\0'); v.poke(SHIELD, b'\0\0'); r = v.sym('r_kind'); ys, xs = v.mem('ship_y', 2), v.mem('ship_xh', 2); turn[0] += 1; fly = [q for q in range(players) if not v.mem('ship_mode', 2)[q]] or [0]
    for i, k in enumerate(v.mem(r, 30)):
        p = fly[(i + turn[0] // 4) % len(fly)]   # (at those that still fly; the game looks at half of the rocks in every frame, so not every other one)
        if k and k < 4: v.poke(r + 180 + i, ys[p:p + 1]); v.poke(v.sym('r_xh') + i, bytes([min(xs[p] + 8, 170)]))
until(lambda: v.byte('state') == 3, 4000, die); say(v.byte('state') == 3 and not v.byte('saved_count'), 'the question'); until(lambda: v.byte('scene') == 2, 900); say(v.byte('scene') == 2, 'nobody answers: the table of the round'); v.run_frames(100); say(v.byte('disk_file') >= 2 and motor(), 'the show of the table is being loaded')
count = [0]
def press(): count[0] += 1; v.joy(16 if count[0] % 40 < 4 else 0)
# back to the menu with a new high score: it is saved in the meantime. The disk is a copy: what is on it afterwards?
v.poke('table', bytes([L_A + ord(c) - 65 for c in 'PROBA']) + bytes(1) + b'\x50\x12\x03'); v.poke('unsaved', b'\1'); f0 = v.clock(); until(lambda: v.byte('state') == 0, 1500, press); v.joy(0); say(v.byte('state') == 0, 'the menu: %.2f s' % ((v.clock() - f0) / CPU_HZ))
if DOS: say(v.byte('disk_alive') == 0, 'saved by the KERNAL')
else:
    lost = v.byte('lost'); n = until(lambda: not v.byte('disk_save'), 1500); say(v.byte('disk_alive') == 1 and n < 1500, 'saved in the background: %.1f s, late frames %d' % (n / 50.12, v.byte('lost') - lost & 255))
shot('menu')
show = lambda: v.mem(0xffff, 1, 'ram') == b'\xc8'
n = until(lambda: v.byte('disk_have') == 2 and not v.byte('disk_state'), 1500); say(there('HIGH SCORES-1') and (show() or v.mem(0x4f00, len(F['HIGH SCORES-2'][1]) - 2, 'ram') == F['HIGH SCORES-2'][1][2:]), 'the show is there: %.1f s after the menu' % (n / 50.12))
until(show, 3000); v.run_frames(300); shot('table'); say(show(), 'and it is shown'); until(lambda: not show(), 1500); until(lambda: v.byte('state') == 0, 100)
busy = [0]; quiet = lambda: busy.__setitem__(0, busy[0] + (v.byte('disk_state') != 0))
n = until(show, 3000, quiet); v.run_frames(300); shot('again'); say(show() and busy[0] < 250, 'the menu left alone: the show once more after %.1f s, %.1f s of them loading what a flying name has written over' % (n / 50.12, busy[0] / 50.12)); until(lambda: not show(), 1500, quiet)
until(lambda: v.byte('state') == 0 and not v.byte('fade') and v.byte('idle'), 400, quiet); n = until(lambda: v.byte('disk_have') == 2 and not v.byte('disk_state'), 300); say(n < 300, 'and it is complete again %.1f s later' % (n / 50.12))
v.joy(16); v.run_frames(4); v.joy(0); until(lambda: v.byte('state') == 1, 300)
n = until(lambda: v.byte('disk_have') == 1, 1500, play); say(there('BLACK HOLE'), 'second game: the hole again'); 
globe_home = lambda: int(__import__('re').search(r'HOME_ITEM *= *(\d+)', open(BUILD + '/menu-languages.inc').read())[1])      # the country, not only the language (src/game/save.s)
l.close(); d = files(COPY); same = [n for n in d if d[n] != F[n]]; say(same == ['SAVED'] and len(d) == len(F), 'files that have changed on the disk: ' + ', '.join(same)); m = d['SAVED'][1]
say(len(m) == 67 and m[:2] == b'\x34\3' and m[3:5] == b'\x53\x0c' and m[2] == globe_home() | 128 and m[2 + 19:2 + 64].find(bytes([L_A + ord(c) - 65 for c in 'PROBA']) + b'\0\x50\x12\x03') in range(0, 45, 9), 'and it holds the new score')
a, b = open(COPY, 'rb').read(), open(drive.DISK, 'rb').read(); t, s = d['SAVED'][0][0]; say(all(a[i] == b[i] for i in range(len(b)) if not AT(t, s) <= i < AT(t, s) + 256), 'nothing else is different')
l = Load(disk=COPY, wait=170); v = l.v; l.choose(); l.finish(20); v.labels = L; v.run_frames(400); say(v.mem('table', 5) == bytes([L_A + ord(c) - 65 for c in 'PROBA']), 'loaded again: the score is in the table'); l.close(); print(bad, 'wrong'); sys.exit(bad > 0)
