# Raster lines spent in every part of a frame (interrupts included): profile.py ROUND PLAYERS BAR
import os, sys, collections; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from robot import *
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
v = Vice(root + '/build/game-raw.prg', labels=root + '/build/game.lbl', sound=False)
start(v, int(sys.argv[2])); v.poke('round', int(sys.argv[1])); r = Robot(v)
while v.byte('music_bar') < int(sys.argv[3]): v.poke('hp', [40, 40]); r.play(2)
at = ['play_frame', 'ships_update', 'beams_update', 'big_spawn', 'rocks_update', 'rocks_hits', 'stars_update', 'planet_update', 'hole_update', 'front_update', 'pebbles_update', 'frame_done']
T = collections.defaultdict(list)
for _ in range(12):
    last = None
    for n in at:
        v.run_until(n); c = v.clock()
        if last: T[last[0]].append((c - last[1]) / 63)
        last = (n, c)
print('rocks', sum(1 for q in v.mem('r_kind', 30) if q), 'pebbles', sum(1 for q in v.mem('pb_on', 14) if q))
for k, a in T.items(): print(f'{k:16} {sum(a)/len(a):6.1f} lines, most {max(a):6.1f}')
print('sum', round(sum(sum(a) / len(a) for a in T.values()), 1), 'of 312'); v.close()
