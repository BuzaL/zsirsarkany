#!/usr/bin/env python3
"""The last dragon falls behind the red front, and the round goes on from the beginning of that part of the song: is the hole there in time, and the red zone
again? In VICE with a true 1541.
    python3 test/fallen.py [2 3] [ask auto] [bar=50]        the stage; the question answered with yes, or going on by itself; the bar in which it falls"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); BUILD = os.path.join(os.path.dirname(HERE), 'build'); sys.path[:0] = [os.path.join(HERE, 'drive'), HERE]; asked = sys.argv[1:]; sys.argv = sys.argv[:1] + ['x']
import drive
drive.BUILD = BUILD; drive.DISK = os.path.join(BUILD, 'zsirsarkany.d64')
from drive import *
import robot
bad = 0; BAR = int(([a[4:] for a in asked if a.startswith('bar=')] or ['50'])[0]); F = files(drive.DISK); L = load_labels(BUILD + '/game.lbl'); FIRE = 16
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
def run(stage, how):
    l = Load(disk=drive.DISK, wait=170); v = l.v; l.choose(); l.finish(20); v.labels = L; v.frame = 0; b = v.byte; what = f'stage {stage}, {how}'
    def until(cond, limit, each=lambda: None):
        n = 0
        while not cond() and n < limit: each(); v.run_frames(1); n += 1
        return n
    there = lambda n: v.mem(0xe002, len(F[n][1]) - 4, 'ram') == F[n][1][4:]
    robot.start(v, 1, False); v.poke('set_players', b'\0'); v.poke('set_go_on', bytes([how == 'auto'])); v.poke('set_stage', bytes([stage - 1])); v.run_frames(3); v.joy(FIRE); v.run_frames(5); v.joy(0); until(lambda: b('state') == 1, 900)
    def safe(): v.poke('safe', b'\x40\x40'); v.poke('hp', b'\x28\x28'); v.poke('ship_xh', b'\x18'); v.poke('ship_y', b'\x40')
    n = until(lambda: b('bar') >= 9 and b('disk_have') == 1, 6000, safe); first = there('BLACK HOLE'); say(first, f'{what}: the hole is loaded')
    until(lambda: b('bar') == BAR, 9000, safe); say(b('disk_have') == 5 and b('front_on'), f'{what}: bar {b("bar")}, the zone is there ({b("disk_have")}), the front {b("front_on")}'); v.screenshot(f'/tmp/fallen-{stage}-{how}-0.png')
    def die(): v.poke('safe', b'\0\0'); v.poke('hp', b'\1\1'); v.poke('ship_xh', b'\x96'); v.poke('ship_y', b'\x40')
    until(lambda: not b('flying'), 900, die); t = v.clock(); s = lambda: (v.clock() - t) / CPU_HZ; [(v.run_frames(25), v.screenshot(f'/tmp/fallen-{stage}-{how}-1{q}.png')) for q in 'abcd' if b('state') == 1]; seen = {}; k = [0]
    def on():
        k[0] += 1; seen.setdefault(b('state'), s())
        if b('disk_have') == 1: seen.setdefault('hole', s())
        if b('state') == 3 and b('scene') == 1: v.poke('pick', b'\1'); v.joy(FIRE if k[0] % 40 < 4 else 0)
    n = until(lambda: b('state') == 1 and 36 <= b('bar') < 48 and b('flying'), 2500, on); v.joy(0); v.run_frames(3); going = s(); whole = there('BLACK HOLE')
    say(n < 2500 and b('bar') >= 36, f'{what}: it goes on after {going:.1f} s in bar {b("bar")}' + (f', the bar came after {seen[7]:.1f} s' if 7 in seen else '')); say(whole, f'{what}: the hole was there after {seen.get("hole", -1):.1f} s, all of it')
    at = b('bar'); n = until(lambda: b('hole_shown') < 4, 1500, safe); v.screenshot(f'/tmp/fallen-{stage}-{how}-2.png'); say(n < 400, f'{what}: the hole is on the screen {n / 50.12:.1f} s later, in bar {b("bar")}')
    until(lambda: b('bar') == 51 or b('state') != 1, 2500, safe); say(b('disk_have') == 5 and b('front_on'), f'{what}: bar {b("bar")}, the zone is there again'); v.screenshot(f'/tmp/fallen-{stage}-{how}-3.png'); say(not b('disk_missing'), f'{what}: nothing is missing'); l.close()
for st in [int(a) for a in asked if a in '234'] or (2, 3):
    for how in [a for a in asked if a in ('ask', 'auto')] or ('ask', 'auto'): run(st, how)
print(bad, 'wrong'); sys.exit(bad > 0)
