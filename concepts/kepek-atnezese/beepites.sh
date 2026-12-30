#!/bin/sh
# Builds the proposals into a copy of the project, for a try:   concepts/kepek-atnezese/beepites.sh TARGET A      (TARGET: a clone of this repository at commit 8161b7c or later; A, B, C or D: which dragon; then "make" there)
# javitasok/ has one patch for each, made one behind the other in this order:
#   4 letters   3 things to pick up   7 colours of the high scores   8 the grease pulses   5 pebbles   6 the stray black hole   1 the dragon   2 the introduction
# Alone they apply in any order as long as 4 comes before 5, and 3 and 1 before 2. The dragon on the pages of 2 is drawn after A; for another one DRAWN and LOW in tools/intro.js have to be drawn again.
# 1 brings the pictures of the films along (endings/*/gen, endings/a3/gfx/sprites.json: slim.js)
set -e; here=$(cd "$(dirname "$0")" && pwd)/javitasok; cd "$1"; d=${2:-A}
for p in 4-betuk 3-targyak 7-toplista-szinei 8-zsir-luktet 5-kavicsok 6-fekete-lyuk 1-sarkany-$d 2-tajekoztato; do git apply "$here/$p.patch"; echo "$p"; done
