#!/bin/sh
# Puts the proposals of this folder into a copy of the project, for a try:   concepts/kepek-atnezese/beepites.sh TARGET      (TARGET: a copy of the project folder; then "make" there)
# uj/ has the drawings, uj/valtozasok.patch the lines of the programs that draw the rest. Single proposals:
#   1 dragon       uj/ship.txt, sad.txt, dragon-turn.png, and the films' sprites (the python3 and node lines below)
#   2 introduction the patch: tools/intro.js (its shield, bomb and headings belong to 3), src/fastload.s and src/globe.s (the bar)
#   3 pickups      uj/small.txt, grease.png            4 letters  the patch: gfx/font.txt, and OWN in tools/gfx.js (the logo stays)
#   5 pebbles      the patch: "peb" in tools/gfx.js    6 hole     the patch: endings/arrive/hole.py     7 names  the patch: src/game/table.s
set -e; here=$(cd "$(dirname "$0")" && pwd); cd "$1"
cp "$here"/uj/ship.txt "$here"/uj/sad.txt "$here"/uj/small.txt gfx/; cp "$here"/uj/dragon-turn.png "$here"/uj/grease.png gfx/sheets/; patch -p1 < "$here"/uj/valtozasok.patch
for s in a1/sprites a1/story a1/sky a1/skystory arrive/hole arrive/arrive a2/sprites2 a2/story2; do python3 endings/$s.py; done; python3 endings/a1/skystory.py look; python3 endings/a2/awards.py 3; node "$here"/slim.js
