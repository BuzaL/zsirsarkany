# Raster lines spent in every part of a frame (interrupts included): profile.py ROUND PLAYERS BAR,BAR,...
import os, sys, collections; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from robot import *
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
v = Vice(root + '/build/game-raw.prg', labels=root + '/build/game.lbl', sound=False)
start(v, int(sys.argv[2])); v.poke('round', int(sys.argv[1])); r = Robot(v); bars = [int(b) for b in sys.argv[3].split(',')]
at = ['play_frame', 'ships_update', 'beams_update', 'big_spawn', 'rocks_update', 'rocks_hits', 'stars_update', 'planet_update', 'hole_update', 'front_update', 'pebbles_update', 'frame_done']
A = [v.addr(n) for n in at]; table = {}
for b in bars:
    while v.byte('music_bar') < b: v.poke('hp', [40, 40]); r.play(2)
    T = collections.defaultdict(list)
    for _ in range(14):
        last = None
        for n in at:
            v.run_until(n); c = v.clock()
            if last: T[last[0]].append((c - last[1]) / 63)
            last = (n, c)
    table[b] = T, sum(1 for q in v.mem('r_kind', 30) if q)
print('bar             ', *(f'{b:>11}' for b in bars)); print('rocks           ', *(f'{table[b][1]:>11}' for b in bars))
for n in at[:-1]: print(f'{n:16}', *(f'{sum(table[b][0][n]) / 14:6.0f}/{max(table[b][0][n]):4.0f}' for b in bars))
print(f"{'sum':16}", *(f'{sum(sum(a) / len(a) for a in table[b][0].values()):6.0f}     ' for b in bars)); v.close()
