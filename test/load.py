# How many frames the game misses in every part of the song, and how full the others are:
# load.py ROUND PLAYERS [god]
import os, sys, collections; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from robot import *
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rd, players, god = int(sys.argv[1]), int(sys.argv[2]), len(sys.argv) > 3
v = Vice(root + '/build/game-raw.prg', labels=root + '/build/game.lbl', sound=False)
start(v, players); v.poke('round', rd); r = Robot(v); f = most = prev = pebbles = 0; lost = collections.Counter(); waits = pw = 0; full = collections.defaultdict(list); hits = []; og = v.mem('grease', 2); end = None
while v.byte('state') == 1 and f < 4000:
    r.play(2); f += 2; r.player = 0; g = r.sees()[5]; n = g('lost'); lost[g('part')] += (n - prev) & 255; prev = n; w = g('pebble_waits'); waits += (w - pw) & 255; pw = w
    d = v.mem('busy', 2); line = d[0] + ((d[1] & 128) << 1); full[g('part')].append(((line - 245) % 312) / 312)
    most = max(most, sum(1 for q in v.mem('r_kind', 30) if q)); pebbles = max(pebbles, sum(v.mem('pb_on', 16)))
    gr = v.mem('grease', 2)
    if any(a < b for a, b in zip(gr, og)): hits.append(v.byte('music_bar'))
    og = gr
    if god: v.poke('grease', [3, 3]); og = bytes([3, 3])
    if v.byte('flying') == 0 and not end: end = (f, v.byte('music_bar'))
print('round', rd, 'players', players, '| lost frames per part', dict(lost), '| frame used, average %', {k: round(100 * sum(a) / len(a)) for k, a in full.items()}, '| pebbles waited', waits, '| most rocks', most, 'pebbles', pebbles, '| hits in bars', hits, 'end', end, 'score', v.mem('score', 3)[::-1].hex()); v.close()
