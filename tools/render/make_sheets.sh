#!/bin/sh
# Renders everything again and writes gfx/sheets/*.png. THIS OVERWRITES HAND-MADE CHANGES in the sheets.
# Needs a C compiler, Python 3 with numpy and Pillow. The game itself does not need this step.
set -e
here=$(cd "$(dirname "$0")" && pwd); out=${1:-$here/../../gfx/sheets}; raw=$(mktemp -d); mkdir -p "$out"; trap 'rm -rf "$raw"' EXIT
${CC:-cc} -O3 -ffast-math -o "$raw/render" "$here/render.c" -lm
r() { "$raw/render" "$@"; }
#      name    seed radii         size  centre frames turns
r rock big     9    22   20  19   24 42 24 21  12 1  "$raw/big.f" &
r rock medium1 4    10.6 9.2 8.8  12 21 12 9.8 12 1  "$raw/medium1.f"
r rock medium2 8    10.6 8.8 9.4  12 21 12 9.8 8  1  "$raw/medium2.f"
r rock small   7    6.4  5.6 5.8  12 21 12 6   8  1  "$raw/small.f"
r boom 6 "$raw/boom.f"; r planet 72 40 "$raw/planet.f"
for n in 5 8 11 14; do r hole $n 4 "$raw/hole$n.f"; done
wait
[ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$raw"/*.f "$KEEP"
python3 "$here/reduce.py" "$raw" "$out"
python3 "$here/dragon.py" "$here/../.." "$out"
