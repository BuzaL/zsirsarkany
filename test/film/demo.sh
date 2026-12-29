#!/bin/sh
# The test film (demo.s) and a disk with it as END1: test/film/demo.sh OUT.d64. Everything else must have been built.
set -e
python3 -c "import random; random.seed(3); open('build/film-junk.bin','wb').write(bytes(random.randrange(256) for _ in range(0x4000)))"
ca65 -g -I src/film -I src -I build --bin-include-dir build -o build/film-demo.o test/film/demo.s
ld65 -C test/film/demo.cfg -o build/film-demo-raw.prg -Ln build/film-demo.lbl build/film-demo.o build/player.o build/instruments.o build/data.o
node tools/film.js build/film-demo.prg build/film-demo-raw.prg music text=$(sed -n 's/^al 00\(....\) .film_text$/\1/p' build/film-demo.lbl | head -1),endings/a3/texts
c1541 -format "zsirsarkany,26" d64 $1 -write build/loader.prg zsirsarkany > /dev/null
node tools/d64.js $1 languages build/languages.prg 1
node tools/d64.js $1 game build/game.prg 8 pace
node tools/d64.js $1 film build/film.prg 19 ${STEP:-5} 2
node tools/d64.js $1 end1 ${END1:-build/film-demo.prg} 20 pace
c1541 -attach $1 -write build/menu.prg menu $(for n in 1 2 3 4 5 6; do echo "-write build/flag-$n.prg flag.$n"; done) -write build/mentes.prg mentes -write build/logo.prg logo -write build/hole.prg hole -write build/top1.prg top1 -write build/top2.prg top2 > /dev/null
