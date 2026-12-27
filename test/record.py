# Lets the robot play one game and writes its joystick moves: record.py OUT.json START_FRAME [PLAYERS] [SHOT_MODE 0-2]
import sys, json, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from robot import *
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
v = Vice(root + '/build/game-raw.prg', labels=root + '/build/game.lbl', sound=False)
begin, players, mode = int(sys.argv[2]), int((sys.argv + ['1'] * 2)[3]) if len(sys.argv) > 3 else 1, int(sys.argv[4]) if len(sys.argv) > 4 else 0
ev = []; last = {1: 0, 2: 0}; real = v.joy
def joy(bits, port=2):
    if bits != last[port]: ev.append([v.frame, bits, port]); real(bits, port); last[port] = bits
v.joy = joy
def tap(b): joy(b); v.run_frames(4); joy(0); v.run_frames(12)
v.run_to(begin); tap(FIRE); v.run_frames(110); [tap(RIGHT) for _ in range(players - 1)]; [tap(DOWN) for _ in range((2 if players == 1 else 3) if mode else 0)]; [tap(RIGHT) for _ in range(mode)]
v.run_frames(25); joy(FIRE); v.run_frames(4); joy(0); r = Robot(v)
while v.byte('state') == 1: r.play(2)
joy(0, 1); joy(0, 2); json.dump(ev, open(sys.argv[1], 'w'))
print(sys.argv[1:], 'eaten', v.byte('eaten_count'), 'crashed', v.byte('crash_count'), 'frame', v.frame, 'score', v.mem('score', 3)[::-1].hex(), 'hp', *v.mem('hp', 2), 'lost', v.byte('lost'), 'shot mode', v.byte('shot_mode')); v.close()
