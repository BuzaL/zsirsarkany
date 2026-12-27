# Lets the robot play one game and writes its joystick moves: record.py OUT.json START_FRAME
import sys, json, os
sys.path.insert(0, os.path.dirname(__file__))
from robot import *
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
v = Vice(root + '/build/game-raw.prg', labels=root + '/build/game.lbl', sound=False)
start = int(sys.argv[2]); ev = []; last = 0
def joy(b):
    global last
    if b != last: ev.append([v.frame, b]); v.joy(b); last = b
v.run_to(start); joy(FIRE); v.run_frames(4); joy(0); r = Robot(v)
while v.byte('state') == 1: joy(r.think()); v.run_frames(2)
joy(0); json.dump(ev, open(sys.argv[1], 'w'))
print(sys.argv[2], 'crashed', v.byte('crashed'), 'bar', v.byte('music_bar'), 'frame', v.frame, 'score', v.mem('score', 3)[::-1].hex(), 'grease', v.byte('grease'), 'lost', v.byte('lost')); v.close()
