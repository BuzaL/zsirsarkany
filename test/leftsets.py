#!/usr/bin/env python3
"""A round that begins while the show of the high scores is still coming or has just come (its second half lies where character sets
1 to 3 are): the blank character must be blank in all of them, else the picture is full of rubbish at the black hole.
    python3 test/leftsets.py        in the browser version's emulator core; a slow drive is played by hand: half of the show is put there"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from table import Game, ROOT, FIRE, file, AT
SHOW_REST = 0x4f00; bad = 0
rest = file('top2.prg')[2:]
def drive(g, have, want, half, running):              # as the background loader leaves it
    g.ram[SHOW_REST:SHOW_REST + len(rest)] = list(rest); g.poke('disk_file', running); g.poke('disk_have', have); g.poke('disk_want', want); g.poke('table_half', half); g.poke('disk_state', 0)
for name, args in (('only the second half', (255, 2, 1, 3)), ('the first half on its way', (255, 2, 1, 2)), ('all there', (2, 2, 1, 2)), ('the menu wants the picture again', (255, 0, 1, 0))):
    g = Game(ROOT + '/build/zsirsarkany-web.d64'); g.menu(); want = g.sets()[0][:8]; g.poke('disk_alive', 0); drive(g, *args); g.tap(FIRE); g.until(lambda: g.b('state') == 1, 600); g.run_frames(5)
    ok = g.b('state') == 1 and all(s[:8] == bytes(8) for s in g.sets()) and not g.b('table_half'); bad += not ok; print('ok   ' if ok else 'WRONG', name, [s[:8].hex() for s in g.sets()])
print(bad, 'wrong'); sys.exit(bad > 0)
