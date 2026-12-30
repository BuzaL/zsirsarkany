#!/bin/sh
# Renders the pictures of ending A3 and converts them into gfx/*.bin (in the project; "make end-a3" uses those).
# Needs a C compiler with OpenMP and Node.js; takes a few minutes.   endings/a3/art/render.sh [WORKDIR [PART...]]
set -e
here=$(cd "$(dirname "$0")" && pwd); W=${1:-$(mktemp -d)}; shift || true; P=${*:-picture hole sprites}; mkdir -p "$W" "$here/../gfx"
gcc -O3 -march=native -ffast-math -fopenmp "$here/dragon3d.c" -o "$W/dragon3d" -lm
r() { out=$1; shift; [ -f "$W/$out.pam" ] && [ "$(cat "$W/$out.txt" 2>/dev/null)" = "$*" ] && return; rm -f "$W/$out.txt"; "$W/dragon3d" "$W/$out.pam" "$@"; echo "$*" > "$W/$out.txt"; }
for p in $P; do case $p in
picture)
  D="s=25.6 x=118 y=81 fat=1.12 dout=9 hal=3 warm=.3 amb=.6 tex=2.1 bs=8.1 bb=1.55 br=-.37 bwin=.73"; F="1280 672 0 0 320 168 aa=1"
  r calm $F $D lid=.06 tooth=.9; U="lid=-.2 ma=1.0 pitch=.14 hdx=.05 hdy=.08 puff=.3"; r burp $F $D $U open=.66 midy=-.44
  r ajar $F $D $U open=.30 midy=-.36; r full $F $D lid=.06 open=.03 puff=1.5 midy=-.30 ma=.6 # (half open; he holds it back)
  r blink $F $D lid=-.42 tooth=.9
  for i in 0 1 2 3 4 5; do r belly-$i $F $D lid=.06 tooth=.9 phase=$(echo "$i/6" | bc -l); done
  node "$here/../tools/flipic.js" "$W" "$W/calm.pam" "$W/full.pam" "$W/ajar.pam" "$W/burp.pam" "$W/blink.pam" "$W"/belly-[0-5].pam; for f in calm.bin belly.bin turning.json heads.json; do cp "$W/$f" "$here/../gfx/"; done;;
hole)
  for i in 0 1 2 3 4 5 6 7; do r hole-$i 640 448 0 0 160 112 part=0 hole=1 hx=78 hy=55 hs=10 dout=9 tex=1.7 aa=2 phase=$(echo "$i/8" | bc -l); done
  node "$here/../tools/hole.js" "$W" 160 112 "$W"/hole-?.pam; cp "$W/hole.bin" "$here/../gfx/";;
sprites)
  B="part=1 drops=0 glow=0 aa=2 warm=.35 amb=.6"; H="part=2 drops=0 glow=0 aa=2 hal=1.2 warm=.35 amb=.8"
  b1() { n=$1; shift; r "$n" 288 168 0 0 72 42 $B hal=2.4 s=8.6 x=33 y=17 fat=.45 plates=2.8 groove=.40 "$@"; }
  b2() { n=$1; shift; r "$n" 384 252 0 0 96 63 $B hal=3 s=12.6 x=45 y=26 fat=1.05 plates=3.2 groove=.34 "$@"; }
  h1() { n=$1; shift; r "$n" 192 168 0 0 48 42 $H s=11.6 x=0 y=42 fat=.45 "$@"; }
  h2() { n=$1; shift; r "$n" 192 168 0 0 48 42 $H s=14 x=-4 y=51 fat=1.05 "$@"; }
  for k in 1 2; do
    b$k b$k-rest; b$k b$k-flap flap=.95; b$k b$k-wide squash=.10; b$k b$k-tall squash=-.07
    [ $k = 2 ] && b2 b2-mid squash=.05
    h$k h$k-grin; h$k h$k-open open=.66 midy=-.44 ma=1.0; h$k h$k-ajar open=.40 midy=-.36 ma=1.15
    h$k h$k-chew open=.05 puff=1 lid=-.15 midy=-.26 ma=.9; h$k h$k-chew2 open=.13 puff=1 lid=-.15 midy=-.36 ma=.8
    h$k h$k-shut lid=-.42 open=.06 midy=-.28 puff=.5; h$k h$k-wow open=.10 ma=.5 midy=-.45 lid=.3
  done
  h2 h2-burp lid=-.42 open=.72 midy=-.46 ma=.95; h2 h2-full open=.03 puff=1.7 lid=.3 midy=-.30 ma=.6
  node "$here/../tools/dragons.js" "$W"; cp "$W/sprites.json" "$here/../gfx/";;
esac; done
